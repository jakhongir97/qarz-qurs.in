<?php

declare(strict_types=1);

namespace App\Domain\Pairs\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Support\Money;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\CurrencyConverter;
use Illuminate\Support\Facades\DB;

final class ShowPairAction
{
    public function __construct(
        private readonly CurrencyConverter $converter,
    ) {
    }

    /**
     * @return array<string, mixed>
     *
     * @throws DomainException
     */
    public function execute(int $actorId, Pair $pair): array
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not allowed to access this pair.',
                status: 403,
                codeKey: 'pair.access_denied'
            );
        }

        $pair->load([
            'userMin:id,first_name,last_name',
            'userMax:id,first_name,last_name',
        ]);

        $balancesCurrency = CurrencyCodeEnum::from((string) config('currency.default_code', CurrencyCodeEnum::UZS->value));

        $currentUserOwes = $this->sumRemainingForActor(
            pairId: (int) $pair->id,
            actorId: $actorId,
            side: 'debtor',
            balancesCurrency: $balancesCurrency,
        );

        $currentUserTakes = $this->sumRemainingForActor(
            pairId: (int) $pair->id,
            actorId: $actorId,
            side: 'creditor',
            balancesCurrency: $balancesCurrency,
        );

        $currentUserOwesByCurrency = $this->sumRemainingByCurrencyForActor(
            pairId: (int) $pair->id,
            actorId: $actorId,
            side: 'debtor',
        );

        $currentUserTakesByCurrency = $this->sumRemainingByCurrencyForActor(
            pairId: (int) $pair->id,
            actorId: $actorId,
            side: 'creditor',
        );

        return [
            'id' => (int) $pair->id,
            'balances_currency_code' => $balancesCurrency->value,
            'current_user_owes_sum' => Money::fromMinor($currentUserOwes),
            'current_user_takes_sum' => Money::fromMinor($currentUserTakes),
            'current_user_owes_by_currency' => $currentUserOwesByCurrency,
            'current_user_takes_by_currency' => $currentUserTakesByCurrency,
            'users' => [
                [
                    'id' => (int) $pair->userMin?->id,
                    'full_name' => $pair->userMin?->full_name,
                ],
                [
                    'id' => (int) $pair->userMax?->id,
                    'full_name' => $pair->userMax?->full_name,
                ],
            ],
            'created_at' => $pair->created_at?->toIso8601String(),
            'updated_at' => $pair->updated_at?->toIso8601String(),
        ];
    }

    private function sumRemainingForActor(
        int $pairId,
        int $actorId,
        string $side,
        CurrencyCodeEnum $balancesCurrency,
    ): int {
        $rows = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.scope_type', 2)
            ->where('o.scope_id', $pairId)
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
        int $pairId,
        int $actorId,
        string $side,
    ): array {
        $rows = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.scope_type', 2)
            ->where('o.scope_id', $pairId)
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
