<?php

declare(strict_types=1);

namespace App\Domain\Payments\Support;

use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use Illuminate\Database\Query\Builder;
use Illuminate\Support\Carbon;

final class ActiveCashPaymentRequestQuery
{
    public static function apply(Builder $query, Carbon $at, string $tableAlias = 'cpr'): Builder
    {
        $legacyCutoff = $at->copy()->subMinutes(self::expiryMinutes());

        return $query
            ->where($tableAlias.'.status', CashPaymentRequestStatusEnum::PENDING->value)
            ->where(static function (Builder $query) use ($at, $legacyCutoff, $tableAlias): void {
                $query->where($tableAlias.'.expires_at', '>', $at)
                    ->orWhere(static function (Builder $legacy) use ($legacyCutoff, $tableAlias): void {
                        $legacy->whereNull($tableAlias.'.expires_at')
                            ->where($tableAlias.'.requested_at', '>', $legacyCutoff);
                    });
            });
    }

    public static function expiryMinutes(): int
    {
        return max((int) config('payments.cash_requests.expires_minutes', 1440), 1);
    }
}
