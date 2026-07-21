<?php

declare(strict_types=1);

namespace App\Domain\Shared\Support;

use Illuminate\Http\Request;
use Illuminate\Support\Str;

final class CorrelationId
{
    public static function fromRequest(Request $request, ?string $fallback = null): string
    {
        foreach (['X-Correlation-ID', 'X-Request-ID'] as $header) {
            $value = $request->headers->get($header);
            $normalized = is_string($value) ? self::normalize($value) : null;

            if ($normalized !== null) {
                return $normalized;
            }
        }

        $fallback = is_string($fallback) ? self::normalize($fallback) : null;

        if ($fallback !== null) {
            return $fallback;
        }

        $attribute = $request->attributes->get('correlation_id');
        $attribute = is_string($attribute) ? self::normalize($attribute) : null;

        if ($attribute !== null) {
            return $attribute;
        }

        return 'corr_'.(string) Str::uuid();
    }

    private static function normalize(string $value): ?string
    {
        $normalized = trim(preg_replace('/[^\w.:-]+/', '', $value) ?? '');

        if ($normalized === '') {
            return null;
        }

        return Str::limit($normalized, 191, '');
    }
}
