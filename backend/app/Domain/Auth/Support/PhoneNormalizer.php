<?php

declare(strict_types=1);

namespace App\Domain\Auth\Support;

final class PhoneNormalizer
{
    public static function normalize(mixed $value): ?string
    {
        if (! is_string($value)) {
            return null;
        }

        $digits = preg_replace('/\D+/', '', $value);
        if (! is_string($digits) || $digits === '') {
            return null;
        }

        if (str_starts_with($digits, '998') && strlen($digits) === 12) {
            return $digits;
        }

        if (strlen($digits) === 9) {
            return '998'.$digits;
        }

        return null;
    }
}
