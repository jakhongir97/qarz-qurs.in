<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Support\CurrencyConverter;
use App\Domain\Shared\Support\Money;
use Illuminate\Support\Facades\DB;

final class ShowGroupAction
{
    public function __construct(
        private readonly CurrencyConverter $converter,
    ) {
    }

    /**
     * Load full group snapshot for viewing.
     */
    public function execute(Group $group, int $currentUserId): array
    {
        $group->load([
                'members',
                'members.user:id,first_name,last_name',
            ]);

        $balancesCurrency = CurrencyCodeEnum::from((string) config('currency.default_code', CurrencyCodeEnum::UZS->value));

        return [
            'group' => $group,
            'balances_currency_code' => $balancesCurrency->value,
            'current_user_owes_sum_minor' => $this->sumRemainingForActor(
                groupId: (int) $group->id,
                actorId: $currentUserId,
                side: 'debtor',
                balancesCurrency: $balancesCurrency,
            ),
            'current_user_owes_by_currency' => $this->sumRemainingByCurrencyForActor(
                groupId: (int) $group->id,
                actorId: $currentUserId,
                side: 'debtor',
            ),
            'current_user_takes_sum_minor' => $this->sumRemainingForActor(
                groupId: (int) $group->id,
                actorId: $currentUserId,
                side: 'creditor',
                balancesCurrency: $balancesCurrency,
            ),
            'current_user_takes_by_currency' => $this->sumRemainingByCurrencyForActor(
                groupId: (int) $group->id,
                actorId: $currentUserId,
                side: 'creditor',
            ),
        ];
    }

    private function sumRemainingForActor(
        int $groupId,
        int $actorId,
        string $side,
        CurrencyCodeEnum $balancesCurrency,
    ): int {
        $rows = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.scope_type', 1)
            ->where('o.scope_id', $groupId)
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->where($side === 'debtor' ? 'o.debtor_id' : 'o.creditor_id', $actorId)
            ->groupBy('o.id', 'o.amount', 'o.currency_code')
            ->selectRaw('o.currency_code, GREATEST(o.amount - COALESCE(SUM(a.amount), 0), 0) as remaining')
            ->get();

        $total = 0;
        foreach ($rows as $row) {
            $remaining = (int) $row->remaining;
            if ($remaining <= 0) {
                continue;
            }

            $obligationCurrency = CurrencyCodeEnum::tryFrom(strtoupper((string) $row->currency_code)) ?? $balancesCurrency;
            $total += $this->converter->convertMinor($remaining, $obligationCurrency, $balancesCurrency);
        }

        return $total;
    }

    /**
     * @return array<string, string>
     */
    private function sumRemainingByCurrencyForActor(
        int $groupId,
        int $actorId,
        string $side,
    ): array {
        $rows = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.scope_type', 1)
            ->where('o.scope_id', $groupId)
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->where($side === 'debtor' ? 'o.debtor_id' : 'o.creditor_id', $actorId)
            ->groupBy('o.id', 'o.amount', 'o.currency_code')
            ->selectRaw('o.currency_code, GREATEST(o.amount - COALESCE(SUM(a.amount), 0), 0) as remaining')
            ->get();

        $totals = [];
        foreach ($rows as $row) {
            $remaining = (int) $row->remaining;
            if ($remaining <= 0) {
                continue;
            }

            $currencyCode = strtoupper((string) $row->currency_code);
            if (! preg_match('/^[A-Z]{3}$/', $currencyCode)) {
                continue;
            }

            $totals[$currencyCode] = (int) ($totals[$currencyCode] ?? 0) + $remaining;
        }

        ksort($totals);

        $formatted = [];
        foreach ($totals as $currencyCode => $minor) {
            $formatted[$currencyCode] = Money::fromMinor($minor);
        }

        return $formatted;
    }
}
