<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions\Core;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Payments\Enums\PayModeEnum;
use App\Domain\Payments\Enums\PayStrategyEnum;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * PreviewPayCoreAction
 *
 * Domain responsibility:
 * ----------------------
 * Simulates how a payment amount would be allocated across
 * a user's open obligations within a scope (GROUP or PAIR),
 * without creating any payments or modifying database state.
 *
 * Purpose:
 * --------
 * - Used to show users a payment preview ("what will be paid")
 * - Used by ExecutePayCoreAction to deterministically allocate payments
 * - Ensures consistent allocation logic for preview and execution
 *
 * Behavior:
 * ---------
 * - Selects OPEN obligations where debtor = payer
 * - Supports:
 *   - PayMode::ALL    → allocate across all obligations
 *   - PayMode::TARGET → allocate only to a specific source (debt/expense/bundle)
 * - Allocates money oldest-first (created_at, id)
 * - Stops when payment amount is exhausted
 *
 * Does NOT:
 * ----------
 * - Create ObligationPayment records
 * - Create allocations
 * - Change obligation state
 * - Perform access control
 *
 * Output:
 * -------
 * Returns a plan describing:
 * - which obligations will be paid
 * - how much will be allocated to each
 * - remaining unpaid amounts
 */
final readonly class PreviewPayCoreAction
{
    public function totalDue(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?string $sourceCurrencyCode = null,
    ): int {
        $this->resolveSourceCurrency(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            sourceCurrencyCode: $sourceCurrencyCode,
        );

        $obligations = $this->buildOpenObligationsQuery(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            sourceCurrencyCode: $sourceCurrencyCode,
        )
            ->get();

        $total = 0;
        $availabilityAt = now();
        foreach ($obligations as $obligation) {
            $total += $this->availableRemainingAmount($obligation, at: $availabilityAt);
        }

        return $total;
    }

    /**
     * @return array{
     *   allocations: array<int,array<string,mixed>>,
     *   total_allocated:int,
     *   amount_left:int
     * }
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        int $amount,
        PayModeEnum $mode,
        ?array $target,
        ?string $sourceCurrencyCode = null,
        PayStrategyEnum $strategy = PayStrategyEnum::OLDEST_FIRST,
        bool $lockForReservation = false,
    ): array {
        if (! $lockForReservation) {
            $this->resolveSourceCurrency(
                scopeType: $scopeType,
                scopeId: $scopeId,
                payerId: $payerId,
                mode: $mode,
                target: $target,
                sourceCurrencyCode: $sourceCurrencyCode,
            );
        }

        $query = $this->buildOpenObligationsQuery(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            sourceCurrencyCode: $sourceCurrencyCode,
        );

        if ($lockForReservation) {
            // Lock every payment path in primary-key order; allocation ordering is
            // restored in memory after the lock is held.
            $query->orderBy('id')->lockForUpdate();
        } else {
            $query->orderBy('created_at')->orderBy('id');
        }

        /** @var Collection<int, Obligation> $obligations */
        $obligations = $query->get();

        if ($lockForReservation) {
            $obligations = $obligations
                ->sortBy(static fn (Obligation $obligation): string => sprintf(
                    '%s:%020d',
                    $obligation->created_at?->format('Y-m-d H:i:s.u') ?? '',
                    (int) $obligation->id,
                ))
                ->values();
            $this->ensureSingleCurrency($obligations);
        }

        $left = $amount;
        $allocated = [];
        $total = 0;
        $availabilityAt = now();
        $sourceTitles = $this->sourceTitlesByObligationId($obligations);

        foreach ($obligations as $obligation) {
            if ($left <= 0) {
                break;
            }

            $remaining = $this->availableRemainingAmount($obligation, $lockForReservation, $availabilityAt);
            if ($remaining <= 0) {
                continue;
            }

            $take = min($remaining, $left);

            $allocated[] = [
                'obligation_id' => $obligation->id,
                'source_type' => $obligation->source_type->value,
                'source_id' => $obligation->source_id,
                'source_title' => $sourceTitles[(int) $obligation->id] ?? null,
                'creditor_id' => $obligation->creditor_id,
                'currency_code' => (string) $obligation->currency_code->value,
                'remaining_before' => $remaining,
                'allocate_amount' => $take,
                'remaining_after' => $remaining - $take,
            ];

            $left -= $take;
            $total += $take;
        }

        return [
            'allocations' => $allocated,
            'total_allocated' => $total,
            'amount_left' => $left,
        ];
    }

    public function resolveSourceCurrency(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?string $sourceCurrencyCode = null,
    ): ?CurrencyCodeEnum {
        $normalizedFilter = null;
        if (is_string($sourceCurrencyCode) && trim($sourceCurrencyCode) !== '') {
            $normalizedFilter = strtoupper(trim($sourceCurrencyCode));
        }

        $codes = $this->buildOpenObligationsQuery(
            scopeType: $scopeType,
            scopeId: $scopeId,
            payerId: $payerId,
            mode: $mode,
            target: $target,
            sourceCurrencyCode: $normalizedFilter,
        )
            ->select('currency_code')
            ->distinct()
            ->pluck('currency_code')
            ->map(static function (mixed $value): ?string {
                if ($value instanceof \BackedEnum) {
                    return strtoupper((string) $value->value);
                }

                if (is_string($value) && $value !== '') {
                    return strtoupper($value);
                }

                return null;
            })
            ->filter(static fn (?string $value): bool => $value !== null)
            ->values()
            ->all();

        if ($codes === []) {
            return null;
        }

        $uniqueCodes = array_values(array_unique($codes));
        if (count($uniqueCodes) > 1) {
            throw new DomainException(
                message: 'Selected obligations contain different currencies. Specify source_currency_code.',
                status: 409,
                codeKey: 'payment.multi_currency_not_supported'
            );
        }

        try {
            return CurrencyCodeEnum::from((string) $uniqueCodes[0]);
        } catch (\ValueError) {
            throw new DomainException(
                message: 'Unsupported obligation currency.',
                status: 422,
                codeKey: 'payment.currency_not_supported'
            );
        }
    }

    private function buildOpenObligationsQuery(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $payerId,
        PayModeEnum $mode,
        ?array $target,
        ?string $sourceCurrencyCode = null,
    ): Builder {
        $q = Obligation::query()
            ->where('scope_type', $scopeType->value)
            ->where('scope_id', $scopeId)
            ->where('debtor_id', $payerId)
            ->where('status', ObligationStatusEnum::OPEN->value);

        if (is_string($sourceCurrencyCode) && trim($sourceCurrencyCode) !== '') {
            $q->where('currency_code', strtoupper(trim($sourceCurrencyCode)));
        }

        if ($mode !== PayModeEnum::TARGET) {
            return $q;
        }

        if (! is_array($target) || ! isset($target['source_type'], $target['source_id'])) {
            // Invalid target shape: produce empty result deterministically.
            return $q->whereRaw('1 = 0');
        }

        return $q->where('source_type', (int) $target['source_type'])
            ->where('source_id', (int) $target['source_id']);
    }

    /**
     * @param Collection<int, Obligation> $obligations
     */
    private function ensureSingleCurrency(Collection $obligations): void
    {
        $codes = $obligations
            ->map(static fn (Obligation $obligation): string => $obligation->currency_code->value)
            ->unique()
            ->values();

        if ($codes->count() > 1) {
            throw new DomainException(
                message: 'Selected obligations contain different currencies. Specify source_currency_code.',
                status: 409,
                codeKey: 'payment.multi_currency_not_supported'
            );
        }
    }

    /**
     * Display metadata is resolved in one query so allocation count never causes
     * one source lookup per row. It is deliberately excluded from review hashes.
     *
     * @param Collection<int, Obligation> $obligations
     * @return array<int, string|null>
     */
    private function sourceTitlesByObligationId(Collection $obligations): array
    {
        $obligationIds = $obligations->modelKeys();

        if ($obligationIds === []) {
            return [];
        }

        return DB::table('obligations as source_obligation')
            ->leftJoin('debts as debt', static function ($join): void {
                $join->on('debt.id', '=', 'source_obligation.source_id')
                    ->where('source_obligation.source_type', ObligationSourceTypeEnum::DEBT->value);
            })
            ->leftJoin('expenses as expense', static function ($join): void {
                $join->on('expense.id', '=', 'source_obligation.source_id')
                    ->where('source_obligation.source_type', ObligationSourceTypeEnum::EXPENSE->value);
            })
            ->leftJoin('expense_bundles as bundle', static function ($join): void {
                $join->on('bundle.id', '=', 'source_obligation.source_id')
                    ->where('source_obligation.source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE->value);
            })
            ->leftJoin('borrow_requests as borrow_request', static function ($join): void {
                $join->on('borrow_request.id', '=', 'source_obligation.source_id')
                    ->where('source_obligation.source_type', ObligationSourceTypeEnum::BORROW_REQUEST->value);
            })
            ->leftJoin('obligation_consolidation_proposals as consolidation', static function ($join): void {
                $join->on('consolidation.id', '=', 'source_obligation.source_id')
                    ->where('source_obligation.source_type', ObligationSourceTypeEnum::CONSOLIDATION->value);
            })
            ->whereIn('source_obligation.id', $obligationIds)
            ->selectRaw('
                source_obligation.id as obligation_id,
                CASE
                    WHEN source_obligation.source_type = ? THEN debt.title
                    WHEN source_obligation.source_type = ? THEN expense.title
                    WHEN source_obligation.source_type = ? THEN bundle.title
                    WHEN source_obligation.source_type = ? THEN borrow_request.title
                    WHEN source_obligation.source_type = ? THEN consolidation.title
                    ELSE NULL
                END as source_title
            ', [
                ObligationSourceTypeEnum::DEBT->value,
                ObligationSourceTypeEnum::EXPENSE->value,
                ObligationSourceTypeEnum::EXPENSE_BUNDLE->value,
                ObligationSourceTypeEnum::BORROW_REQUEST->value,
                ObligationSourceTypeEnum::CONSOLIDATION->value,
            ])
            ->get()
            ->mapWithKeys(static function (object $row): array {
                $title = trim((string) ($row->source_title ?? ''));

                return [(int) $row->obligation_id => $title === '' ? null : $title];
            })
            ->all();
    }

    private function availableRemainingAmount(
        Obligation $obligation,
        bool $lockForReservation = false,
        ?Carbon $at = null,
    ): int
    {
        $remaining = (int) $obligation->remainingAmount();
        if ($remaining <= 0) {
            return 0;
        }

        $at ??= now();
        $query = DB::table('cash_payment_request_allocations as cpra')
            ->join('cash_payment_requests as cpr', 'cpr.id', '=', 'cpra.cash_payment_request_id')
            ->where('cpra.obligation_id', (int) $obligation->id);
        ActiveCashPaymentRequestQuery::apply($query, $at);

        $pendingCash = $lockForReservation
            ? (int) $query->lockForUpdate()->pluck('cpra.amount')->sum()
            : (int) $query->sum('cpra.amount');

        return max($remaining - $pendingCash, 0);
    }
}
