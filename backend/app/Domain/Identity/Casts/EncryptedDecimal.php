<?php

declare(strict_types=1);

namespace App\Domain\Identity\Casts;

use Illuminate\Contracts\Database\Eloquent\CastsAttributes;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Crypt;

/**
 * @implements CastsAttributes<string|null,float|int|string|null>
 */
final readonly class EncryptedDecimal implements CastsAttributes
{
    public function __construct(private int $scale = 4) {}

    /**
     * @param  array<string,mixed>  $attributes
     */
    public function get(Model $model, string $key, mixed $value, array $attributes): ?string
    {
        return $value === null
            ? null
            : $this->decimal(Crypt::decryptString((string) $value));
    }

    /**
     * @param  array<string,mixed>  $attributes
     */
    public function set(Model $model, string $key, mixed $value, array $attributes): ?string
    {
        return $value === null
            ? null
            : Crypt::encryptString($this->decimal($value));
    }

    private function decimal(mixed $value): string
    {
        if (! is_numeric($value) || ! is_finite((float) $value)) {
            throw new \UnexpectedValueException('Encrypted identity comparison value must be numeric.');
        }

        return number_format((float) $value, $this->scale, '.', '');
    }
}
