<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Database\Query\Builder;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

final readonly class NetGroupSameCurrencyObligationsAction
{
    public function __construct(
        private AllocateObligationPaymentCoreAction $allocator,
    ) {
    }

    /**
     * Auto-net opposite open obligations inside one group, currency by currency.
     *
     * Netting is reciprocal and same-currency only:
     * - if A->B has remaining X and B->A has remaining Y in the same currency
     * - both sides are reduced by min(X, Y)
     *
     * @return array{group_id:int, netted_minor:int, currencies:array<string,int>}
     */
    public function execute(int $groupId): array
    {
        $groupId = (int) $groupId;
        if ($groupId <= 0) {
            return [
                'group_id' => 0,
                'netted_minor' => 0,
                'currencies' => [],
            ];
        }

        return DB::transaction(function () use ($groupId): array {
            $at = now();
            $this->lockPaymentState($groupId, $at);
            $rows = $this->openObligationsWithPaymentState($groupId, $at)->get();

            /** @var array<string,int> $directionalTotals */
            $directionalTotals = [];

            foreach ($rows as $row) {
                $remainingMinor = $this->availableRemainingMinor($row);
                if ($remainingMinor <= 0) {
                    continue;
                }

                $currencyCode = strtoupper((string) $row->currency_code);
                if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                    continue;
                }

                $debtorId = (int) $row->debtor_id;
                $creditorId = (int) $row->creditor_id;
                if ($debtorId <= 0 || $creditorId <= 0 || $debtorId === $creditorId) {
                    continue;
                }

                $directionKey = $this->directionKey(
                    currencyCode: $currencyCode,
                    debtorId: $debtorId,
                    creditorId: $creditorId,
                );

                $directionalTotals[$directionKey] = (int) ($directionalTotals[$directionKey] ?? 0) + $remainingMinor;
            }

            $processedPairs = [];
            $nettedByCurrency = [];

            foreach ($directionalTotals as $directionKey => $totalMinor) {
                if ($totalMinor <= 0) {
                    continue;
                }

                [$currencyCode, $debtorRaw, $creditorRaw] = explode('|', $directionKey);
                $debtorId = (int) $debtorRaw;
                $creditorId = (int) $creditorRaw;

                $reverseKey = $this->directionKey(
                    currencyCode: $currencyCode,
                    debtorId: $creditorId,
                    creditorId: $debtorId,
                );

                $reverseTotalMinor = (int) ($directionalTotals[$reverseKey] ?? 0);
                if ($reverseTotalMinor <= 0) {
                    continue;
                }

                $pairGuardKey = $this->pairGuardKey(
                    currencyCode: $currencyCode,
                    userA: $debtorId,
                    userB: $creditorId,
                );

                if (isset($processedPairs[$pairGuardKey])) {
                    continue;
                }

                $processedPairs[$pairGuardKey] = true;

                $offsetMinor = min($totalMinor, $reverseTotalMinor);
                if ($offsetMinor <= 0) {
                    continue;
                }

                $this->allocateDirectionOffset(
                    groupId: $groupId,
                    currencyCode: $currencyCode,
                    debtorId: $debtorId,
                    creditorId: $creditorId,
                    offsetMinor: $offsetMinor,
                    at: $at,
                );

                $this->allocateDirectionOffset(
                    groupId: $groupId,
                    currencyCode: $currencyCode,
                    debtorId: $creditorId,
                    creditorId: $debtorId,
                    offsetMinor: $offsetMinor,
                    at: $at,
                );

                $nettedByCurrency[$currencyCode] = (int) ($nettedByCurrency[$currencyCode] ?? 0) + $offsetMinor;
            }

            ksort($nettedByCurrency);

            return [
                'group_id' => $groupId,
                'netted_minor' => array_sum($nettedByCurrency),
                'currencies' => $nettedByCurrency,
            ];
        }, 3);
    }

    private function allocateDirectionOffset(
        int $groupId,
        string $currencyCode,
        int $debtorId,
        int $creditorId,
        int $offsetMinor,
        Carbon $at,
    ): void {
        $remainingToAllocate = $offsetMinor;
        if ($remainingToAllocate <= 0) {
            return;
        }

        $rows = $this->openObligationsWithPaymentState($groupId, $at)
            ->where('o.debtor_id', $debtorId)
            ->where('o.creditor_id', $creditorId)
            ->whereRaw('UPPER(o.currency_code) = ?', [$currencyCode])
            ->orderBy('o.id')
            ->get();

        foreach ($rows as $row) {
            if ($remainingToAllocate <= 0) {
                break;
            }

            $obligationId = (int) $row->id;
            $obligationRemaining = $this->availableRemainingMinor($row);
            if ($obligationRemaining <= 0) {
                continue;
            }

            $allocateMinor = min($remainingToAllocate, $obligationRemaining);
            if ($allocateMinor <= 0) {
                continue;
            }

            $this->allocator->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: $groupId,
                obligationId: $obligationId,
                payerId: $debtorId,
                amountMinor: $allocateMinor,
                paidAt: now(),
                idempotencyKey: null,
            );

            $remainingToAllocate -= $allocateMinor;
        }
    }

    private function lockPaymentState(int $groupId, Carbon $at): void
    {
        $obligationIds = DB::table('obligations')
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', $groupId)
            ->where('status', ObligationStatusEnum::OPEN->value)
            ->orderBy('id')
            ->pluck('id')
            ->all();

        if ($obligationIds === []) {
            return;
        }

        $this->allocator->lockParentSourcesForObligations($obligationIds);
        DB::table('obligations')
            ->whereIn('id', $obligationIds)
            ->orderBy('id')
            ->lockForUpdate()
            ->get(['id']);

        $reservations = DB::table('cash_payment_request_allocations as cpra')
            ->join('cash_payment_requests as cpr', 'cpr.id', '=', 'cpra.cash_payment_request_id')
            ->whereIn('cpra.obligation_id', $obligationIds);

        ActiveCashPaymentRequestQuery::apply($reservations, $at)
            ->orderBy('cpra.obligation_id')
            ->orderBy('cpra.id')
            ->lockForUpdate()
            ->get(['cpra.id']);
    }

    private function openObligationsWithPaymentState(int $groupId, Carbon $at): Builder
    {
        $payments = DB::table('obligation_payment_allocations')
            ->selectRaw('obligation_id, SUM(amount) as paid_minor')
            ->groupBy('obligation_id');
        $reservations = DB::table('cash_payment_request_allocations as cpra')
            ->join('cash_payment_requests as cpr', 'cpr.id', '=', 'cpra.cash_payment_request_id');

        ActiveCashPaymentRequestQuery::apply($reservations, $at)
            ->selectRaw('cpra.obligation_id, SUM(cpra.amount) as reserved_minor')
            ->groupBy('cpra.obligation_id');

        return DB::table('obligations as o')
            ->leftJoinSub($payments, 'paid', 'paid.obligation_id', '=', 'o.id')
            ->leftJoinSub($reservations, 'reserved', 'reserved.obligation_id', '=', 'o.id')
            ->where('o.scope_type', ScopeTypeEnum::GROUP->value)
            ->where('o.scope_id', $groupId)
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->selectRaw('
                o.id,
                o.debtor_id,
                o.creditor_id,
                UPPER(o.currency_code) as currency_code,
                o.amount,
                COALESCE(paid.paid_minor, 0) as paid_minor,
                COALESCE(reserved.reserved_minor, 0) as reserved_minor
            ');
    }

    private function availableRemainingMinor(object $row): int
    {
        return max((int) $row->amount - (int) $row->paid_minor - (int) $row->reserved_minor, 0);
    }

    private function directionKey(string $currencyCode, int $debtorId, int $creditorId): string
    {
        return $currencyCode . '|' . $debtorId . '|' . $creditorId;
    }

    private function pairGuardKey(string $currencyCode, int $userA, int $userB): string
    {
        $min = min($userA, $userB);
        $max = max($userA, $userB);

        return $currencyCode . '|' . $min . '|' . $max;
    }
}
