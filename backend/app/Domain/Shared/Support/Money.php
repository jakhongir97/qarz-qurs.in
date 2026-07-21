<?php

declare(strict_types=1);

namespace App\Domain\Shared\Support;

use InvalidArgumentException;

final class Money
{
    public static function toMinor(int|float|string $amount): int
    {
        $value = self::normalizeInput($amount);
        [$whole, $fraction] = self::splitDecimal($value);

        return ((int) $whole * 100) + (int) $fraction;
    }

    public static function fromMinor(int|float|string $amountMinor): string
    {
        return number_format(((int) $amountMinor) / 100, 2, '.', '');
    }

    public static function normalizeDecimal(int|float|string $amount): string
    {
        return self::fromMinor(self::toMinor($amount));
    }

    private static function normalizeInput(int|float|string $amount): string
    {
        if (is_int($amount)) {
            return (string) $amount;
        }

        if (is_float($amount)) {
            return number_format($amount, 2, '.', '');
        }

        $value = trim($amount);

        if ($value === '' || ! preg_match('/^\d+(?:\.\d{1,2})?$/', $value)) {
            throw new InvalidArgumentException('Invalid money format. Use 12, 12.5, or 12.55.');
        }

        return $value;
    }

    /**
     * @return array{0:string,1:string}
     */
    private static function splitDecimal(string $value): array
    {
        [$whole, $fraction] = array_pad(explode('.', $value, 2), 2, '0');
        $fraction = substr(str_pad($fraction, 2, '0'), 0, 2);

        return [$whole, $fraction];
    }
}
