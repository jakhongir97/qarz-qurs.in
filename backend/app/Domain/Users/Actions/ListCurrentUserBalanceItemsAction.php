<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\CurrencyConverter;
use App\Domain\Shared\Support\Money;
use App\Domain\Users\Enums\UserBalanceTypeEnum;
use Illuminate\Support\Facades\DB;

final readonly class ListCurrentUserBalanceItemsAction
{
    public function __construct(
        private SyncUserBalanceTotalsAction $syncUserBalanceTotals,
        private GetUserBalanceTotalsAction $getUserBalanceTotals,
        private CurrencyConverter $converter,
    ) {
    }

    /**
     * @param array{
     *     scope_type?: int|null,
     *     scope_id?: int|null,
     *     source_type?: int|null,
     *     source_id?: int|null,
     *     counterparty_user_id?: int|null,
     *     limit?: int|null
     * } $filters
     * @return array<string, mixed>
     */
    public function execute(int $userId, UserBalanceTypeEnum $type, array $filters = []): array
    {
        $this->syncUserBalanceTotals->execute([$userId]);
        $totals = $this->getUserBalanceTotals->execute($userId);
        $selectedCurrencyCode = strtoupper((string) $totals['currency_code']);
        $payByCurrencyMinor = (array) $totals['pay_by_currency_minor'];
        $receiveByCurrencyMinor = (array) $totals['receive_by_currency_minor'];
        $globalBalancesByCurrency = $this->formatBalancesByCurrency($payByCurrencyMinor, $receiveByCurrencyMinor);
        $globalTotalsByViewCurrency = $this->buildTotalsByViewCurrency(
            payByCurrencyMinor: $payByCurrencyMinor,
            receiveByCurrencyMinor: $receiveByCurrencyMinor,
            selectedCurrencyCode: $selectedCurrencyCode,
        );

        $paidSubquery = DB::table('obligation_payment_allocations')
            ->selectRaw('obligation_id, COALESCE(SUM(amount), 0) as paid_minor')
            ->groupBy('obligation_id');

        $query = DB::table('obligations as o')
            ->leftJoinSub($paidSubquery, 'pay', static fn ($join) => $join->on('pay.obligation_id', '=', 'o.id'))
            ->leftJoin('users as debtor', 'debtor.id', '=', 'o.debtor_id')
            ->leftJoin('users as creditor', 'creditor.id', '=', 'o.creditor_id')
            ->leftJoin('groups as g', static function ($join): void {
                $join->on('g.id', '=', 'o.scope_id')
                    ->where('o.scope_type', ScopeTypeEnum::GROUP->value);
            })
            ->leftJoin('debts as d', static function ($join): void {
                $join->on('d.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::DEBT->value);
            })
            ->leftJoin('borrow_requests as br', static function ($join): void {
                $join->on('br.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::BORROW_REQUEST->value);
            })
            ->leftJoin('expenses as e', static function ($join): void {
                $join->on('e.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE->value);
            })
            ->leftJoin('expense_bundles as b', static function ($join): void {
                $join->on('b.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE->value);
            })
            ->leftJoin('obligation_consolidation_proposals as cp', static function ($join): void {
                $join->on('cp.id', '=', 'o.source_id')
                    ->where('o.source_type', ObligationSourceTypeEnum::CONSOLIDATION->value);
            })
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->whereRaw('o.amount > COALESCE(pay.paid_minor, 0)');

        if ($type === UserBalanceTypeEnum::PAY) {
            $query->where('o.debtor_id', $userId);
        } else {
            $query->where('o.creditor_id', $userId);
        }

        if (! empty($filters['scope_type'])) {
            $query->where('o.scope_type', (int) $filters['scope_type']);
        }

        if (! empty($filters['scope_id'])) {
            $query->where('o.scope_id', (int) $filters['scope_id']);
        }

        if (! empty($filters['source_type'])) {
            $query->where('o.source_type', (int) $filters['source_type']);
        }

        if (! empty($filters['source_id'])) {
            $query->where('o.source_id', (int) $filters['source_id']);
        }

        if (! empty($filters['counterparty_user_id'])) {
            $counterpartyUserId = (int) $filters['counterparty_user_id'];
            if ($type === UserBalanceTypeEnum::PAY) {
                $query->where('o.creditor_id', $counterpartyUserId);
            } else {
                $query->where('o.debtor_id', $counterpartyUserId);
            }
        }

        $limit = max(1, min((int) ($filters['limit'] ?? 100), 200));
        $rows = $query
            ->orderByDesc('o.id')
            ->limit($limit)
            ->selectRaw('
                o.id as obligation_id,
                o.scope_type,
                o.scope_id,
                o.source_type,
                o.source_id,
                o.creditor_id,
                o.debtor_id,
                o.currency_code,
                o.amount as amount_minor,
                COALESCE(pay.paid_minor, 0) as paid_minor,
                GREATEST(o.amount - COALESCE(pay.paid_minor, 0), 0) as remaining_minor,
                CASE
                    WHEN o.source_type = 1 THEN d.title
                    WHEN o.source_type = 2 THEN e.title
                    WHEN o.source_type = 3 THEN b.title
                    WHEN o.source_type = 4 THEN br.title
                    WHEN o.source_type = 5 THEN cp.title
                    ELSE NULL
                END as source_title,
                CASE
                    WHEN o.source_type = 1 THEN d.due_date
                    WHEN o.source_type = 2 THEN e.due_date
                    WHEN o.source_type = 5 THEN cp.due_date
                    ELSE NULL
                END as due_date,
                CASE
                    WHEN o.scope_type = 1 THEN g.title
                    ELSE NULL
                END as group_title,
                TRIM(CONCAT(COALESCE(debtor.first_name, \'\'), \' \', COALESCE(debtor.last_name, \'\'))) as debtor_full_name,
                TRIM(CONCAT(COALESCE(creditor.first_name, \'\'), \' \', COALESCE(creditor.last_name, \'\'))) as creditor_full_name
            ')
            ->get();

        /** @var array<string,int> $typeAmountsByCurrencyMinor */
        $typeAmountsByCurrencyMinor = [];
        foreach ($rows as $row) {
            $currencyCode = strtoupper((string) $row->currency_code);
            if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                continue;
            }

            $typeAmountsByCurrencyMinor[$currencyCode] = (int) ($typeAmountsByCurrencyMinor[$currencyCode] ?? 0)
                + (int) $row->remaining_minor;
        }

        $typePayByCurrencyMinor = $type === UserBalanceTypeEnum::PAY ? $typeAmountsByCurrencyMinor : [];
        $typeReceiveByCurrencyMinor = $type === UserBalanceTypeEnum::RECEIVE ? $typeAmountsByCurrencyMinor : [];
        $typeBalancesByCurrency = $this->formatBalancesByCurrency($typePayByCurrencyMinor, $typeReceiveByCurrencyMinor);
        $typeTotalsByViewCurrency = $this->buildTotalsByViewCurrency(
            payByCurrencyMinor: $typePayByCurrencyMinor,
            receiveByCurrencyMinor: $typeReceiveByCurrencyMinor,
            selectedCurrencyCode: $selectedCurrencyCode,
        );

        $items = [];
        foreach ($rows as $row) {
            $counterpartyId = $type === UserBalanceTypeEnum::PAY
                ? (int) $row->creditor_id
                : (int) $row->debtor_id;

            $counterpartyName = $type === UserBalanceTypeEnum::PAY
                ? trim((string) $row->creditor_full_name)
                : trim((string) $row->debtor_full_name);

            if ($counterpartyName === '') {
                $counterpartyName = 'User #' . $counterpartyId;
            }

            $scopeType = (int) $row->scope_type;
            $scopeTitle = $scopeType === ScopeTypeEnum::PAIR->value
                ? $counterpartyName
                : (string) ($row->group_title ?? '');

            $sourceType = (int) $row->source_type;
            $items[] = [
                'obligation_id' => (int) $row->obligation_id,
                'type' => $type->value,
                'title' => (string) ($row->source_title ?? ''),
                'amount' => Money::fromMinor((int) $row->remaining_minor),
                'currency_code' => strtoupper((string) $row->currency_code),
                'due_date' => $row->due_date === null ? null : (string) $row->due_date,
                'overdue' => OverdueBucket::fromDueDate($row->due_date),
                'scope' => [
                    'type' => $scopeType,
                    'id' => (int) $row->scope_id,
                    'title' => $scopeTitle,
                ],
                'source' => [
                    'type' => $sourceType,
                    'id' => (int) $row->source_id,
                    'title' => (string) ($row->source_title ?? ''),
                ],
                'counterparty' => [
                    'user_id' => $counterpartyId,
                    'full_name' => $counterpartyName,
                ],
                'amounts' => [
                    'total' => Money::fromMinor((int) $row->amount_minor),
                    'paid' => Money::fromMinor((int) $row->paid_minor),
                    'remaining' => Money::fromMinor((int) $row->remaining_minor),
                ],
            ];
        }

        return [
            'type' => $type->value,
            'totals' => [
                'selected_currency_code' => $selectedCurrencyCode,
                'totals_by_view_currency' => $typeTotalsByViewCurrency,
                'balances_by_currency' => $typeBalancesByCurrency,
                'global_totals_by_view_currency' => $globalTotalsByViewCurrency,
                'global_balances_by_currency' => $globalBalancesByCurrency,
            ],
            'items_count' => count($items),
            'items' => $items,
        ];
    }

    /**
     * @param array<string,int> $payByCurrencyMinor
     * @param array<string,int> $receiveByCurrencyMinor
     * @return array<int,array{currency_code:string,pay:string,receive:string,balance:string}>
     */
    private function formatBalancesByCurrency(array $payByCurrencyMinor, array $receiveByCurrencyMinor): array
    {
        $currencyCodes = $this->sortedCurrencyCodes(array_merge(
            [CurrencyCodeEnum::UZS->value, CurrencyCodeEnum::USD->value],
            array_keys($payByCurrencyMinor),
            array_keys($receiveByCurrencyMinor),
        ));

        $balances = [];
        foreach ($currencyCodes as $currencyCode) {
            $payMinor = (int) ($payByCurrencyMinor[$currencyCode] ?? 0);
            $receiveMinor = (int) ($receiveByCurrencyMinor[$currencyCode] ?? 0);
            $balances[] = [
                'currency_code' => $currencyCode,
                'pay' => Money::fromMinor($payMinor),
                'receive' => Money::fromMinor($receiveMinor),
                'balance' => Money::fromMinor($receiveMinor - $payMinor),
            ];
        }

        return $balances;
    }

    /**
     * @return array<string,array{pay:string,receive:string,balance:string}>
     */
    private function buildTotalsByViewCurrency(
        array $payByCurrencyMinor,
        array $receiveByCurrencyMinor,
        string $selectedCurrencyCode,
    ): array
    {
        $selectedCurrency = CurrencyCodeEnum::tryFrom($selectedCurrencyCode) ?? CurrencyCodeEnum::UZS;
        $viewCurrencies = [CurrencyCodeEnum::UZS, CurrencyCodeEnum::USD];
        if (! in_array($selectedCurrency, $viewCurrencies, true)) {
            $viewCurrencies[] = $selectedCurrency;
        }

        $totalsByViewCurrency = [];
        foreach ($viewCurrencies as $viewCurrency) {
            $payMinor = $this->sumConvertedByCurrency($payByCurrencyMinor, $viewCurrency);
            $receiveMinor = $this->sumConvertedByCurrency($receiveByCurrencyMinor, $viewCurrency);

            $totalsByViewCurrency[$viewCurrency->value] = [
                'pay' => Money::fromMinor($payMinor),
                'receive' => Money::fromMinor($receiveMinor),
                'balance' => Money::fromMinor($receiveMinor - $payMinor),
            ];
        }

        return $totalsByViewCurrency;
    }

    /**
     * @param array<string,int> $amountsByCurrencyMinor
     */
    private function sumConvertedByCurrency(array $amountsByCurrencyMinor, CurrencyCodeEnum $targetCurrency): int
    {
        $total = 0;

        foreach ($amountsByCurrencyMinor as $currencyCode => $minor) {
            $amountMinor = (int) $minor;
            if ($amountMinor <= 0) {
                continue;
            }

            $sourceCurrency = CurrencyCodeEnum::tryFrom((string) $currencyCode);
            if (! $sourceCurrency instanceof CurrencyCodeEnum) {
                continue;
            }

            $total += $this->converter->convertMinor($amountMinor, $sourceCurrency, $targetCurrency);
        }

        return $total;
    }

    /**
     * @param array<int|string,mixed> $currencyCodes
     * @return array<int,string>
     */
    private function sortedCurrencyCodes(array $currencyCodes): array
    {
        $unique = [];
        foreach ($currencyCodes as $code) {
            $currencyCode = strtoupper(trim((string) $code));
            if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                continue;
            }

            $unique[$currencyCode] = true;
        }

        $codes = array_keys($unique);
        usort($codes, static function (string $a, string $b): int {
            $priority = static fn (string $code): int => match ($code) {
                CurrencyCodeEnum::UZS->value => 0,
                CurrencyCodeEnum::USD->value => 1,
                default => 2,
            };

            $pa = $priority($a);
            $pb = $priority($b);

            if ($pa !== $pb) {
                return $pa <=> $pb;
            }

            return $a <=> $b;
        });

        return array_values($codes);
    }
}
