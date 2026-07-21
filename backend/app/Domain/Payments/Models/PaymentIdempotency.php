<?php

declare(strict_types=1);

namespace App\Domain\Payments\Models;

use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * @property int $id
 * @property int $payer_id
 * @property string $idempotency_key
 * @property ScopeTypeEnum $scope_type
 * @property int $scope_id
 * @property string $request_fingerprint
 * @property array<string, mixed> $request_payload
 * @property array<string, mixed>|null $response_payload
 */
final class PaymentIdempotency extends Model
{
    protected $fillable = [
        'payer_id',
        'idempotency_key',
        'scope_type',
        'scope_id',
        'request_fingerprint',
        'request_payload',
        'response_payload',
    ];

    protected $casts = [
        'payer_id' => 'int',
        'scope_type' => ScopeTypeEnum::class,
        'scope_id' => 'int',
        'request_payload' => 'array',
        'response_payload' => 'array',
    ];

    public function payer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'payer_id');
    }
}
