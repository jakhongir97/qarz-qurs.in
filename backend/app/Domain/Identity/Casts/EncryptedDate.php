<?php

declare(strict_types=1);

namespace App\Domain\Identity\Casts;

use Illuminate\Contracts\Database\Eloquent\CastsAttributes;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Crypt;

/**
 * @implements CastsAttributes<Carbon|null,\DateTimeInterface|string|null>
 */
final class EncryptedDate implements CastsAttributes
{
    /**
     * @param  array<string,mixed>  $attributes
     */
    public function get(Model $model, string $key, mixed $value, array $attributes): ?Carbon
    {
        if ($value === null) {
            return null;
        }

        return $this->date(Crypt::decryptString((string) $value));
    }

    /**
     * @param  array<string,mixed>  $attributes
     */
    public function set(Model $model, string $key, mixed $value, array $attributes): ?string
    {
        if ($value === null) {
            return null;
        }

        $date = $value instanceof \DateTimeInterface
            ? $value->format('Y-m-d')
            : (string) $value;

        return Crypt::encryptString($this->date($date)->toDateString());
    }

    private function date(string $value): Carbon
    {
        if (! preg_match('/^(\d{4})-(\d{2})-(\d{2})$/', $value, $matches)
            || ! checkdate((int) $matches[2], (int) $matches[3], (int) $matches[1])) {
            throw new \UnexpectedValueException('Encrypted identity date must use the Y-m-d format.');
        }

        return Carbon::create(
            (int) $matches[1],
            (int) $matches[2],
            (int) $matches[3],
            0,
            0,
            0,
            (string) config('app.timezone', 'UTC'),
        );
    }
}
