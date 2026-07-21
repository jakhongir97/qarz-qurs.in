<?php

declare(strict_types=1);

namespace App\Domain\Pairs\Actions;

use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Support\CurrencyConverter;
use App\Domain\Shared\Support\Money;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Support\Facades\DB;

final class ListPairsAction
{
    public function __construct(
        private readonly CurrencyConverter $converter,
    ) {
    }

    /**
     * List all pairs for the given actor.
     *
     * @return LengthAwarePaginator<int, array<string, mixed>>
     */
    public function execute(int $actorId, int $perPage = 20): LengthAwarePaginator
    {
        $pairs = Pair::query()
            ->where(static function ($q) use ($actorId): void {
                $q->where('user_min_id', $actorId)
                  ->orWhere('user_max_id', $actorId);
            })
            ->with([
                'userMin:id,first_name,last_name',
                'userMax:id,first_name,last_name',
            ])
            ->orderByDesc('updated_at')
            ->paginate($perPage);

        $balancesCurrency = CurrencyCodeEnum::from((string) config('currency.default_code', CurrencyCodeEnum::UZS->value));
        $balancesByPairId = $this->loadBalancesByPairId(
            $pairs->getCollection()->map(static fn (Pair $pair): int => (int) $pair->id)->all(),
            $actorId,
            $balancesCurrency,
        );

        return $pairs->through(static function (Pair $pair) use ($actorId, $balancesCurrency, $balancesByPairId): array {
            if (! $pair->hasUser((int) $actorId)) {
                // Defensive: should never happen due to query filter, but avoids exceptions.
                return [
                    'id' => (int) $pair->id,
                    'user_min_id' => (int) $pair->user_min_id,
                    'user_max_id' => (int) $pair->user_max_id,
                    'balances_currency_code' => $balancesCurrency->value,
                    'current_user_owes_sum' => Money::fromMinor(0),
                    'current_user_takes_sum' => Money::fromMinor(0),
                    'current_user_owes_by_currency' => self::formatCurrencyBalances([]),
                    'current_user_takes_by_currency' => self::formatCurrencyBalances([]),
                    'other' => [
                        'id' => 0,
                        'full_name' => '',
                    ],
                    'created_at' => $pair->created_at?->toIso8601String(),
                    'updated_at' => $pair->updated_at?->toIso8601String(),
                ];
            }

            $otherId = $pair->otherUserId((int) $actorId);
            $other = $otherId === (int) $pair->user_min_id
                ? $pair->userMin
                : $pair->userMax;
            $balance = $balancesByPairId[(int) $pair->id] ?? [
                'owes_minor' => 0,
                'takes_minor' => 0,
                'owes_by_currency' => [],
                'takes_by_currency' => [],
            ];

            return [
                'id' => (int) $pair->id,
                'user_min_id' => (int) $pair->user_min_id,
                'user_max_id' => (int) $pair->user_max_id,
                'balances_currency_code' => $balancesCurrency->value,
                'current_user_owes_sum' => Money::fromMinor($balance['owes_minor']),
                'current_user_takes_sum' => Money::fromMinor($balance['takes_minor']),
                'current_user_owes_by_currency' => self::formatCurrencyBalances($balance['owes_by_currency']),
                'current_user_takes_by_currency' => self::formatCurrencyBalances($balance['takes_by_currency']),
                'other' => [
                    'id' => (int) $otherId,
                    'full_name' => $other?->full_name,
                ],
                'created_at' => $pair->created_at?->toIso8601String(),
                'updated_at' => $pair->updated_at?->toIso8601String(),
            ];
        });
    }

    /**
     * @param  list<int>  $pairIds
     * @return array<int, array{
     *     owes_minor:int,
     *     takes_minor:int,
     *     owes_by_currency:array<string, int>,
     *     takes_by_currency:array<string, int>
     * }>
     */
    private function loadBalancesByPairId(
        array $pairIds,
        int $actorId,
        CurrencyCodeEnum $balancesCurrency,
    ): array {
        if ($pairIds === []) {
            return [];
        }

        $balances = [];
        foreach ($pairIds as $pairId) {
            $balances[$pairId] = [
                'owes_minor' => 0,
                'takes_minor' => 0,
                'owes_by_currency' => [],
                'takes_by_currency' => [],
            ];
        }

        $rows = DB::table('obligations as o')
            ->leftJoin('obligation_payment_allocations as a', 'a.obligation_id', '=', 'o.id')
            ->where('o.scope_type', ScopeTypeEnum::PAIR->value)
            ->whereIn('o.scope_id', $pairIds)
            ->where('o.status', ObligationStatusEnum::OPEN->value)
            ->where(static function ($query) use ($actorId): void {
                $query->where('o.debtor_id', $actorId)
                    ->orWhere('o.creditor_id', $actorId);
            })
            ->groupBy(
                'o.id',
                'o.scope_id',
                'o.debtor_id',
                'o.creditor_id',
                'o.amount',
                'o.currency_code',
            )
            ->selectRaw(
                'o.scope_id, o.debtor_id, o.creditor_id, o.currency_code, '
                .'GREATEST(o.amount - COALESCE(SUM(a.amount), 0), 0) as remaining'
            )
            ->get();

        foreach ($rows as $row) {
            $pairId = (int) $row->scope_id;
            $remaining = (int) $row->remaining;
            if ($remaining <= 0 || ! array_key_exists($pairId, $balances)) {
                continue;
            }

            $rawCurrencyCode = strtoupper((string) $row->currency_code);
            $obligationCurrency = CurrencyCodeEnum::tryFrom($rawCurrencyCode) ?? $balancesCurrency;
            $converted = $this->converter->convertMinor($remaining, $obligationCurrency, $balancesCurrency);

            if ((int) $row->debtor_id === $actorId) {
                $balances[$pairId]['owes_minor'] += $converted;
                if ($obligationCurrency->value === $rawCurrencyCode) {
                    $balances[$pairId]['owes_by_currency'][$rawCurrencyCode] =
                        ($balances[$pairId]['owes_by_currency'][$rawCurrencyCode] ?? 0) + $remaining;
                }
            }

            if ((int) $row->creditor_id === $actorId) {
                $balances[$pairId]['takes_minor'] += $converted;
                if ($obligationCurrency->value === $rawCurrencyCode) {
                    $balances[$pairId]['takes_by_currency'][$rawCurrencyCode] =
                        ($balances[$pairId]['takes_by_currency'][$rawCurrencyCode] ?? 0) + $remaining;
                }
            }
        }

        return $balances;
    }

    /**
     * @param  array<string, int>  $balances
     * @return array<string, string>|object
     */
    private static function formatCurrencyBalances(array $balances): array|object
    {
        ksort($balances);

        $formatted = array_map(static fn (int $minor): string => Money::fromMinor($minor), $balances);

        return $formatted === [] ? (object) [] : $formatted;
    }
}
