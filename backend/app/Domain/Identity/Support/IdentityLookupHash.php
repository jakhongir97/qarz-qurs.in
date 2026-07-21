<?php

declare(strict_types=1);

namespace App\Domain\Identity\Support;

final class IdentityLookupHash
{
    private const PINFL_CONTEXT = 'qarz-qurs:identity:pinfl:v1';

    public static function pinfl(?string $pinfl): ?string
    {
        if ($pinfl === null) {
            return null;
        }

        return hash_hmac(
            'sha256',
            self::PINFL_CONTEXT."\0".trim($pinfl),
            self::key(),
        );
    }

    public static function assertConfigured(): void
    {
        self::key();
    }

    private static function key(): string
    {
        $configured = config('identity.lookup_key');
        if (! is_string($configured) || trim($configured) === '') {
            throw new \RuntimeException('IDENTITY_LOOKUP_KEY must be configured before identity data can be stored.');
        }

        $key = str_starts_with($configured, 'base64:')
            ? base64_decode(substr($configured, 7), true)
            : $configured;

        if (! is_string($key) || strlen($key) < 32) {
            throw new \RuntimeException('IDENTITY_LOOKUP_KEY must contain at least 32 bytes of secret key material.');
        }

        return $key;
    }
}
