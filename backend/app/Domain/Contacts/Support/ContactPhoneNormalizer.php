<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Support;

final class ContactPhoneNormalizer
{
    public static function normalize(mixed $value): ?string
    {
        if (! is_string($value)) {
            return null;
        }

        $phone = trim($value);
        if ($phone === '' || preg_match('/^\+?[0-9()\-\p{Zs}\t]+$/uD', $phone) !== 1) {
            return null;
        }

        $digits = preg_replace('/\D+/', '', $phone);
        if (! is_string($digits)) {
            return null;
        }

        if (strlen($digits) === 9) {
            $digits = '998'.$digits;
        }

        return preg_match('/^998\d{9}$/D', $digits) === 1 ? $digits : null;
    }
}
