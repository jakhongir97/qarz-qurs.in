<?php

declare(strict_types=1);

namespace App\Domain\Shared\Support;

use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final class CurrencyConverter
{
    private const RATE_SCALE = 1000000;

    public function __construct(
        private readonly CbuFxRateProvider $rateProvider,
    ) {
    }

    /**
     * Convert minor amount from one currency to another using configured rate.
     */
    public function convertMinor(int $amountMinor, CurrencyCodeEnum $from, CurrencyCodeEnum $to): int
    {
        if ($amountMinor < 0) {
            throw new DomainException(
                message: 'Amount must not be negative.',
                status: 422,
                codeKey: 'currency.amount_negative'
            );
        }

        if ($from === $to) {
            return $amountMinor;
        }

        $fromRateScaled = $this->decimalToScaled($this->rateProvider->rateToUzs($from->value));
        $toRateScaled = $this->decimalToScaled($this->rateProvider->rateToUzs($to->value));

        return $this->roundDivHalfUp($amountMinor * $fromRateScaled, $toRateScaled);
    }

    public function rateFromTo(CurrencyCodeEnum $from, CurrencyCodeEnum $to): string
    {
        return $this->rateProvider->rateFromTo($from->value, $to->value);
    }

    private function decimalToScaled(string $rawRate): int
    {
        $normalized = trim($rawRate);

        if ($normalized === '' || ! preg_match('/^\d+(?:\.\d{1,6})?$/', $normalized)) {
            throw new DomainException(
                message: 'FX rate is invalid.',
                status: 500,
                codeKey: 'currency.rate_invalid'
            );
        }

        [$whole, $fraction] = array_pad(explode('.', $normalized, 2), 2, '0');
        $fraction = str_pad(substr($fraction, 0, 6), 6, '0');
        $scaled = ((int) $whole * self::RATE_SCALE) + (int) $fraction;

        if ($scaled <= 0) {
            throw new DomainException(
                message: 'FX rate must be greater than zero.',
                status: 500,
                codeKey: 'currency.rate_invalid'
            );
        }

        return $scaled;
    }

    private function roundDivHalfUp(int $numerator, int $denominator): int
    {
        if ($denominator <= 0) {
            throw new DomainException(
                message: 'Currency divisor is invalid.',
                status: 500,
                codeKey: 'currency.rate_invalid'
            );
        }

        return intdiv($numerator + intdiv($denominator, 2), $denominator);
    }
}
