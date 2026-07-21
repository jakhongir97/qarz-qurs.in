<?php

declare(strict_types=1);

namespace App\Domain\Users\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Users\Enums\UserBalanceTypeEnum;
use Illuminate\Support\Facades\DB;

final class SyncUserBalanceTotalsAction
{
    /**
     * Recalculate and persist current pay/receive totals per currency for the given users.
     *
     * Totals are derived from OPEN obligations remaining amounts:
     * - PAY: remaining where user is debtor
     * - RECEIVE: remaining where user is creditor
     *
     * @param array<int,int> $userIds
     */
    public function execute(array $userIds): void
    {
        $userIds = array_values(array_unique(array_filter(
            array_map(static fn ($id): int => (int) $id, $userIds),
            static fn (int $id): bool => $id > 0
        )));

        if ($userIds === []) {
            return;
        }

        $userIdSet = array_fill_keys($userIds, true);

        $remainingPerObligation = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->where(static function ($query) use ($userIds): void {
                $query->whereIn('o.debtor_id', $userIds)
                    ->orWhereIn('o.creditor_id', $userIds);
            })
            ->groupBy('o.id', 'o.debtor_id', 'o.creditor_id', 'o.amount', 'o.currency_code')
            ->selectRaw(
                'o.debtor_id, o.creditor_id, o.currency_code, CASE WHEN o.amount - COALESCE(SUM(a.amount), 0) > 0 THEN o.amount - COALESCE(SUM(a.amount), 0) ELSE 0 END as remaining'
            )
            ->get();

        /** @var array<int, array<string, array<string,int>>> $totalsByUser */
        $totalsByUser = [];

        foreach ($remainingPerObligation as $row) {
            $remaining = (int) $row->remaining;
            if ($remaining <= 0) {
                continue;
            }

            $currencyCode = strtoupper((string) $row->currency_code);
            if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                continue;
            }

            $debtorId = (int) $row->debtor_id;
            if (isset($userIdSet[$debtorId])) {
                $totalsByUser[$debtorId][UserBalanceTypeEnum::PAY->value][$currencyCode] =
                    (int) ($totalsByUser[$debtorId][UserBalanceTypeEnum::PAY->value][$currencyCode] ?? 0) + $remaining;
            }

            $creditorId = (int) $row->creditor_id;
            if (isset($userIdSet[$creditorId])) {
                $totalsByUser[$creditorId][UserBalanceTypeEnum::RECEIVE->value][$currencyCode] =
                    (int) ($totalsByUser[$creditorId][UserBalanceTypeEnum::RECEIVE->value][$currencyCode] ?? 0) + $remaining;
            }
        }

        $now = now();
        $rowsToInsert = [];

        foreach ($userIds as $userId) {
            foreach ([UserBalanceTypeEnum::PAY->value, UserBalanceTypeEnum::RECEIVE->value] as $balanceType) {
                $currencyTotals = $totalsByUser[$userId][$balanceType] ?? [];
                foreach ($currencyTotals as $currencyCode => $amountMinor) {
                    if ($amountMinor <= 0) {
                        continue;
                    }

                    $rowsToInsert[] = [
                        'user_id' => $userId,
                        'balance_type' => $balanceType,
                        'currency_code' => $currencyCode,
                        'amount_minor' => $amountMinor,
                        'created_at' => $now,
                        'updated_at' => $now,
                    ];
                }
            }
        }

        DB::transaction(function () use ($userIds, $rowsToInsert): void {
            DB::table('user_balance_totals')
                ->whereIn('user_id', $userIds)
                ->delete();

            if ($rowsToInsert === []) {
                return;
            }

            foreach (array_chunk($rowsToInsert, 1000) as $chunk) {
                DB::table('user_balance_totals')->insert($chunk);
            }
        });
    }
}
