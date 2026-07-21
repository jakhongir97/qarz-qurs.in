<?php

declare(strict_types=1);

namespace App\Domain\Identity\Models;

use App\Domain\Identity\Casts\EncryptedDecimal;
use App\Domain\Identity\Enums\UserIdentityVerificationStatusEnum;
use App\Domain\Legal\Models\LegalAcceptance;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int|null $user_id
 * @property string $provider
 * @property UserIdentityVerificationStatusEnum $status
 * @property string $external_id
 * @property string|null $completion_token_hash
 * @property Carbon|null $completion_token_expires_at
 * @property string|null $provider_session_id
 * @property string|null $result_code
 * @property string|null $comparison_value
 * @property Carbon|null $requested_at
 * @property Carbon|null $completed_at
 * @property Carbon|null $failed_at
 * @property Carbon|null $consent_at
 * @property array<string,mixed>|null $sdk_payload
 * @property array<string,mixed>|null $profile_payload
 * @property array<string,mixed>|null $provider_payload
 */
final class UserIdentityVerification extends Model
{
    protected $fillable = [
        'user_id',
        'provider',
        'status',
        'external_id',
        'completion_token_hash',
        'completion_token_expires_at',
        'provider_session_id',
        'result_code',
        'comparison_value',
        'requested_at',
        'completed_at',
        'failed_at',
        'consent_at',
        'sdk_payload',
        'profile_payload',
        'provider_payload',
    ];

    protected $casts = [
        'user_id' => 'int',
        'status' => UserIdentityVerificationStatusEnum::class,
        'completion_token_expires_at' => 'datetime',
        'provider_session_id' => 'encrypted',
        'comparison_value' => EncryptedDecimal::class.':4',
        'requested_at' => 'datetime',
        'completed_at' => 'datetime',
        'failed_at' => 'datetime',
        'consent_at' => 'datetime',
        'sdk_payload' => 'encrypted:array',
        'profile_payload' => 'encrypted:array',
        'provider_payload' => 'encrypted:array',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function legalAcceptances(): HasMany
    {
        return $this->hasMany(LegalAcceptance::class, 'user_identity_verification_id');
    }

    public function myIdResponses(): HasMany
    {
        return $this->hasMany(MyIdResponse::class, 'user_identity_verification_id');
    }
}
