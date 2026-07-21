<?php

declare(strict_types=1);

namespace App\Domain\Pairs\Models;

use App\Domain\Users\Models\User;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;
use InvalidArgumentException;

/**
 * Class Pair
 *
 * Represents a direct 1:1 space between two users.
 * The pair is unique per two users (order-independent).
 *
 * @property int $id
 * @property int $user_min_id
 * @property int $user_max_id
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 * @property-read Collection<int, Obligation> $obligations
 * @property-read User $userMin
 * @property-read User $userMax
 */
final class Pair extends Model
{
    /** @var array<int, string> */
    protected $fillable = [
        'user_min_id',
        'user_max_id',
    ];

    /**
     * Lower user id (min).
     */
    public function userMin(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_min_id');
    }

    /**
     * Higher user id (max).
     */
    public function userMax(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_max_id');
    }

    public function obligations(): HasMany
    {
        return $this->hasMany(Obligation::class, 'scope_id')
            ->where('scope_type', ScopeTypeEnum::PAIR->value);
    }

    /**
     * Check if the given user belongs to this pair.
     */
    public function hasUser(int $userId): bool
    {
        return $this->user_min_id === $userId || $this->user_max_id === $userId;
    }

    /**
     * Get the other user id in the pair.
     *
     * @throws InvalidArgumentException
     */
    public function otherUserId(int $userId): int
    {
        if ($this->user_min_id === $userId) {
            return $this->user_max_id;
        }

        if ($this->user_max_id === $userId) {
            return $this->user_min_id;
        }

        throw new InvalidArgumentException('User is not part of this pair.');
    }
}
