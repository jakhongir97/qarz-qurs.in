<?php

declare(strict_types=1);

namespace App\Domain\Identity\Models;

use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property string|null $correlation_id
 * @property int|null $user_id
 * @property int|null $user_identity_verification_id
 * @property string $provider
 * @property string $response_type
 * @property string|null $endpoint
 * @property int|null $http_status
 * @property Carbon $received_at
 * @property array<string,mixed> $response_payload
 * @property array<string,mixed>|null $profile_payload
 */
final class MyIdResponse extends Model
{
    public const string TYPE_SESSION = 'session';

    public const string TYPE_SESSION_FAILED = 'session_failed';

    public const string TYPE_ACCESS_TOKEN_FAILED = 'access_token_failed';

    public const string TYPE_VERIFICATION_DATA = 'verification_data';

    public const string TYPE_VERIFICATION_DATA_FAILED = 'verification_data_failed';

    protected $fillable = [
        'user_id',
        'correlation_id',
        'user_identity_verification_id',
        'provider',
        'response_type',
        'endpoint',
        'http_status',
        'received_at',
        'response_payload',
        'profile_payload',
    ];

    protected $casts = [
        'user_id' => 'int',
        'user_identity_verification_id' => 'int',
        'http_status' => 'int',
        'received_at' => 'datetime',
        'response_payload' => 'encrypted:array',
        'profile_payload' => 'encrypted:array',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function identityVerification(): BelongsTo
    {
        return $this->belongsTo(UserIdentityVerification::class, 'user_identity_verification_id');
    }
}
