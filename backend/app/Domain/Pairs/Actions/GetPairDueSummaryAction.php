<?php

declare(strict_types=1);

namespace App\Domain\Pairs\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CurrencyConverter;
use App\Domain\Shared\Support\Money;
use Illuminate\Support\Facades\DB;

final class GetPairDueSummaryAction
{
    public function __construct(
        private readonly CurrencyConverter $converter,
    ) {
    }

    /**
     * Returns how much the actor currently owes in this pair.
     *
     * @return array{
     *     pair_id:int,
     *     actor_id:int,
     *     other_user_id:int,
     *     currency_code:string,
     *     total_due:string,
     *     total_due_by_currency:array<string,string>
     * }
     */
    public function execute(int $actorId, Pair $pair): array
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $otherUserId = $pair->otherUserId($actorId);

        // Total due = sum of remaining amounts on OPEN obligations where actor is debtor
        // within this pair scope. Remaining is derived from allocations (not cached).
        $rows = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.scope_type', 2)
            ->where('o.scope_id', (int) $pair->id)
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->where('o.debtor_id', $actorId)
            ->groupBy('o.id', 'o.amount', 'o.currency_code')
            ->selectRaw('o.currency_code, GREATEST(o.amount - COALESCE(SUM(a.amount), 0), 0) as remaining')
            ->get();

        $balancesCurrency = CurrencyCodeEnum::from((string) config('currency.default_code', CurrencyCodeEnum::UZS->value));
        $totalDue = 0;
        foreach ($rows as $row) {
            $remaining = (int) $row->remaining;
            if ($remaining <= 0) {
                continue;
            }

            $obligationCurrency = CurrencyCodeEnum::tryFrom(strtoupper((string) $row->currency_code)) ?? $balancesCurrency;
            $totalDue += $this->converter->convertMinor($remaining, $obligationCurrency, $balancesCurrency);
        }

        $dueByCurrency = $this->sumRemainingByCurrency($rows);

        return [
            'pair_id' => (int) $pair->id,
            'actor_id' => $actorId,
            'other_user_id' => (int) $otherUserId,
            'currency_code' => $balancesCurrency->value,
            'total_due' => Money::fromMinor($totalDue),
            'total_due_by_currency' => $dueByCurrency,
        ];
    }

    /**
     * @param \Illuminate\Support\Collection<int, object{currency_code:mixed,remaining:mixed}> $rows
     * @return array<string, string>
     */
    private function sumRemainingByCurrency(\Illuminate\Support\Collection $rows): array
    {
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
