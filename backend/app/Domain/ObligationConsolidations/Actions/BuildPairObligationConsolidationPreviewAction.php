<?php

declare(strict_types=1);

namespace App\Domain\ObligationConsolidations\Actions;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CurrencyConverter;
use App\Domain\Shared\Support\Money;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;

final readonly class BuildPairObligationConsolidationPreviewAction
{
    private const DOCUMENT_VERSION = '2026-05-03';

    public function __construct(
        private EnsureObligationConsolidationEnabledAction $featureGate,
        private CurrencyConverter $converter,
    ) {}

    /**
     * @param  array<int,int>|null  $obligationIds
     * @return array<string,mixed>
     */
    public function execute(
        Pair $pair,
        int $actorId,
        CurrencyCodeEnum $targetCurrency,
        ?array $obligationIds = null,
        ?string $title = null,
        ?string $dueDate = null,
    ): array {
        $this->featureGate->execute();

        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $debtorId = $actorId;
        $creditorId = $pair->otherUserId($actorId);
        $selectedIds = $this->normalizeIds($obligationIds);
        $rows = $this->openObligationRows(
            pairId: (int) $pair->id,
            debtorId: $debtorId,
            creditorId: $creditorId,
            obligationIds: $selectedIds,
        );

        if ($selectedIds !== null && $rows->count() !== count($selectedIds)) {
            throw new DomainException(
                message: 'One or more obligations cannot be consolidated.',
                status: 422,
                codeKey: 'obligation_consolidation.obligations_invalid'
            );
        }

        if ($rows->isEmpty()) {
            throw new DomainException(
                message: 'There are no open obligations to consolidate.',
                status: 422,
                codeKey: 'obligation_consolidation.no_open_obligations'
            );
        }

        $items = [];
        $sourceTotalsMinor = [];
        $targetAmountMinor = 0;

        foreach ($rows as $row) {
            $sourceCurrency = CurrencyCodeEnum::tryFrom(strtoupper((string) $row->currency_code));
            if (! $sourceCurrency instanceof CurrencyCodeEnum) {
                throw new DomainException(
                    message: 'Obligation currency is not supported.',
                    status: 422,
                    codeKey: 'obligation_consolidation.currency_not_supported'
                );
            }

            $remainingMinor = (int) $row->remaining_amount;
            if ($remainingMinor <= 0) {
                continue;
            }

            $convertedMinor = $this->converter->convertMinor($remainingMinor, $sourceCurrency, $targetCurrency);
            $fxRate = $this->converter->rateFromTo($sourceCurrency, $targetCurrency);
            $sourceType = (int) $row->source_type;
            $sourceTitle = trim((string) ($row->source_title ?? ''));
            if ($sourceTitle === '') {
                $sourceTitle = ObligationSourceTypeEnum::tryFrom($sourceType)?->label() ?? 'Obligation';
            }

            $item = [
                'obligation_id' => (int) $row->id,
                'source_type' => $sourceType,
                'source_type_label' => ObligationSourceTypeEnum::tryFrom($sourceType)?->label(),
                'source_id' => (int) $row->source_id,
                'title' => $sourceTitle,
                'period' => $row->source_period === null ? null : (string) $row->source_period,
                'due_date' => $row->source_due_date === null ? null : (string) $row->source_due_date,
                'original_amount' => Money::fromMinor((int) $row->amount),
                'original_amount_minor' => (int) $row->amount,
                'remaining_amount' => Money::fromMinor($remainingMinor),
                'remaining_amount_minor' => $remainingMinor,
                'original_currency_code' => $sourceCurrency->value,
                'target_currency_code' => $targetCurrency->value,
                'converted_amount' => Money::fromMinor($convertedMinor),
                'converted_amount_minor' => $convertedMinor,
                'fx_rate' => $fxRate,
            ];

            $items[] = $item;
            $sourceTotalsMinor[$sourceCurrency->value] = (int) ($sourceTotalsMinor[$sourceCurrency->value] ?? 0) + $remainingMinor;
            $targetAmountMinor += $convertedMinor;
        }

        if ($targetAmountMinor <= 0) {
            throw new DomainException(
                message: 'Consolidated amount must be greater than zero.',
                status: 422,
                codeKey: 'obligation_consolidation.amount_invalid'
            );
        }

        ksort($sourceTotalsMinor);

        $sourceTotals = [];
        foreach ($sourceTotalsMinor as $currencyCode => $minor) {
            $sourceTotals[] = [
                'currency_code' => $currencyCode,
                'amount' => Money::fromMinor($minor),
                'amount_minor' => $minor,
            ];
        }

        $period = $this->summarizePeriod(array_column($items, 'period'));
        $resolvedTitle = $this->resolveTitle($title);
        $acceptanceText = 'I reviewed the listed obligations, original periods, amounts, currencies, FX rates, and total. I agree to replace them with one consolidated obligation in the selected currency.';

        $document = [
            'document_type' => 'obligation_consolidation_proposal',
            'version' => self::DOCUMENT_VERSION,
            'title' => 'Pair obligation consolidation proposal',
            'pair_id' => (int) $pair->id,
            'requester_id' => $actorId,
            'reviewer_id' => $creditorId,
            'debtor_id' => $debtorId,
            'creditor_id' => $creditorId,
            'summary' => [
                'title' => $resolvedTitle,
                'period' => $period,
                'due_date' => $dueDate,
                'source_items_count' => count($items),
            ],
            'target_currency_code' => $targetCurrency->value,
            'target_amount' => Money::fromMinor($targetAmountMinor),
            'target_amount_minor' => $targetAmountMinor,
            'source_totals' => $sourceTotals,
            'source_items' => $items,
            'acceptance_text' => $acceptanceText,
            'checkbox_label' => 'I reviewed the proposal and agree to replace the listed obligations with one consolidated obligation.',
            'legal_note' => 'If accepted, the listed obligations will no longer be payable separately. They will be replaced by one new obligation. Qarz-Qurs does not submit claims to court automatically.',
        ];

        $document = $this->withHash($document);

        return [
            'pair_id' => (int) $pair->id,
            'requester_id' => $actorId,
            'reviewer_id' => $creditorId,
            'debtor_id' => $debtorId,
            'creditor_id' => $creditorId,
            'title' => $resolvedTitle,
            'period' => $period,
            'due_date' => $dueDate,
            'target_currency_code' => $targetCurrency->value,
            'target_amount' => Money::fromMinor($targetAmountMinor),
            'target_amount_minor' => $targetAmountMinor,
            'source_totals' => $sourceTotals,
            'items' => $items,
            'acceptance_text' => $acceptanceText,
            'acceptance_document' => $document,
        ];
    }

    /**
     * @param  array<int,int>|null  $obligationIds
     * @return \Illuminate\Support\Collection<int,object>
     */
    public function openObligationRows(int $pairId, int $debtorId, int $creditorId, ?array $obligationIds = null)
    {
        $at = now();
        $paidSubquery = DB::table('obligation_payment_allocations')
            ->selectRaw('obligation_id, COALESCE(SUM(amount), 0) as paid_minor')
            ->groupBy('obligation_id');

        $query = DB::table('obligations as o')
            ->leftJoinSub($paidSubquery, 'pay', static fn ($join) => $join->on('pay.obligation_id', '=', 'o.id'))
            ->leftJoin('debts as d', static function ($join): void {
                $join->on('d.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::DEBT->value);
            })
            ->leftJoin('expenses as e', static function ($join): void {
                $join->on('e.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE->value);
            })
            ->leftJoin('expense_bundles as b', static function ($join): void {
                $join->on('b.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE->value);
            })
            ->leftJoin('borrow_requests as br', static function ($join): void {
                $join->on('br.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::BORROW_REQUEST->value);
            })
            ->leftJoin('obligation_consolidation_proposals as cp', static function ($join): void {
                $join->on('cp.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::CONSOLIDATION->value);
            })
            ->where('o.scope_type', ScopeTypeEnum::PAIR->value)
            ->where('o.scope_id', $pairId)
            ->where('o.debtor_id', $debtorId)
            ->where('o.creditor_id', $creditorId)
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->whereRaw('o.amount > COALESCE(pay.paid_minor, 0)')
            ->whereNotExists(static function ($query) use ($at): void {
                $query->selectRaw('1')
                    ->from('cash_payment_request_allocations as cpa')
                    ->join('cash_payment_requests as cpr', 'cpr.id', '=', 'cpa.cash_payment_request_id')
                    ->whereColumn('cpa.obligation_id', 'o.id');
                ActiveCashPaymentRequestQuery::apply($query, $at);
            });

        if ($obligationIds !== null) {
            $query->whereIn('o.id', $obligationIds);
        }

        return $query
            ->orderBy('o.id')
            ->selectRaw('
                o.id,
                o.source_type,
                o.source_id,
                o.amount,
                UPPER(o.currency_code) as currency_code,
                o.amount - COALESCE(pay.paid_minor, 0) as remaining_amount,
                CASE
                    WHEN o.source_type = 1 THEN d.title
                    WHEN o.source_type = 2 THEN e.title
                    WHEN o.source_type = 3 THEN b.title
                    WHEN o.source_type = 4 THEN br.title
                    WHEN o.source_type = 5 THEN cp.title
                    ELSE NULL
                END as source_title,
                CASE
                    WHEN o.source_type = 1 THEN d.period
                    WHEN o.source_type = 2 THEN e.period
                    WHEN o.source_type = 5 THEN cp.period
                    ELSE NULL
                END as source_period,
                CASE
                    WHEN o.source_type = 1 THEN d.due_date
                    WHEN o.source_type = 2 THEN e.due_date
                    WHEN o.source_type = 5 THEN cp.due_date
                    ELSE NULL
                END as source_due_date
            ')
            ->get();
    }

    /**
     * @param  array<int,int>|null  $obligationIds
     * @return array<int,int>|null
     */
    private function normalizeIds(?array $obligationIds): ?array
    {
        if ($obligationIds === null || $obligationIds === []) {
            return null;
        }

        $ids = array_values(array_unique(array_filter(
            array_map(static fn ($id): int => (int) $id, $obligationIds),
            static fn (int $id): bool => $id > 0
        )));

        if ($ids === []) {
            throw new DomainException(
                message: 'At least one obligation must be selected.',
                status: 422,
                codeKey: 'obligation_consolidation.obligations_required'
            );
        }

        return $ids;
    }

    private function resolveTitle(?string $title): string
    {
        $title = trim((string) $title);

        return $title === '' ? 'Consolidated obligation' : $title;
    }

    /**
     * @param  array<int,string|null>  $periods
     */
    private function summarizePeriod(array $periods): ?string
    {
        $unique = array_values(array_unique(array_filter(
            array_map(static fn ($period): string => trim((string) $period), $periods),
            static fn (string $period): bool => $period !== ''
        )));

        if ($unique === []) {
            return null;
        }

        if (count($unique) === 1) {
            return $unique[0];
        }

        $monthKeys = [];
        foreach ($unique as $period) {
            $timestamp = strtotime('1 '.$period);
            if ($timestamp === false || date('F Y', $timestamp) !== $period) {
                return 'Multiple periods';
            }

            $monthKeys[] = date('Y-m', $timestamp);
        }

        sort($monthKeys);

        return date('F Y', strtotime($monthKeys[0].'-01'))
            .' - '
            .date('F Y', strtotime($monthKeys[count($monthKeys) - 1].'-01'));
    }

    /**
     * @param  array<string,mixed>  $payload
     * @return array<string,mixed>
     */
    private function withHash(array $payload): array
    {
        $canonical = $this->canonicalize($payload);
        $hash = hash('sha256', json_encode($canonical, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE));

        return [
            ...$payload,
            'content_hash' => $hash,
        ];
    }

    private function canonicalize(mixed $value): mixed
    {
        if (! is_array($value)) {
            return $value;
        }

        $result = [];
        foreach ($value as $key => $item) {
            if ($key === 'content_hash') {
                continue;
            }

            $result[$key] = $this->canonicalize($item);
        }

        if (! Arr::isList($result)) {
            ksort($result);
        }

        return $result;
    }
}
