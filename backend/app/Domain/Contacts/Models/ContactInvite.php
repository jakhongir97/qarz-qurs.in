<?php

declare(strict_types=1);

namespace App\Domain\Contacts\Models;

use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\MassPrunable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $inviter_id
 * @property string $invited_phone
 * @property string $token_hash
 * @property int|null $accepted_user_id
 * @property Carbon $expires_at
 * @property Carbon|null $accepted_at
 */
final class ContactInvite extends Model
{
    use MassPrunable;

    protected $fillable = [
        'inviter_id',
        'invited_phone',
        'token_hash',
        'accepted_user_id',
        'expires_at',
        'accepted_at',
    ];

    protected $hidden = ['token_hash'];

    protected $casts = [
        'expires_at' => 'datetime',
        'accepted_at' => 'datetime',
    ];

    public function prunable(): Builder
    {
        $retentionDays = max(1, (int) config('contacts.invite_retention_days', 30));

        return static::query()->where('expires_at', '<=', now()->subDays($retentionDays));
    }

    public function inviter(): BelongsTo
    {
        return $this->belongsTo(User::class, 'inviter_id');
    }

    public function acceptedUser(): BelongsTo
    {
        return $this->belongsTo(User::class, 'accepted_user_id');
    }
}
