<?php

declare(strict_types=1);

namespace App\Domain\Auth\Models;

use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int|null $user_id
 * @property string $phone
 * @property string $otp_hash
 * @property string|null $confirmation_token_hash
 * @property Carbon $expires_at
 * @property Carbon|null $verified_at
 * @property int $attempts
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
final class PhoneOtpChallenge extends Model
{
    protected $fillable = [
        'user_id',
        'phone',
        'otp_hash',
        'confirmation_token_hash',
        'expires_at',
        'verified_at',
        'attempts',
    ];

    protected $casts = [
        'user_id' => 'int',
        'expires_at' => 'datetime',
        'verified_at' => 'datetime',
        'attempts' => 'int',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }
}
