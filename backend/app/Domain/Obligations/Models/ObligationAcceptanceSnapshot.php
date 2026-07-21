<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Models;

use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property ScopeTypeEnum $scope_type
 * @property int $scope_id
 * @property ObligationSourceTypeEnum $source_type
 * @property int $source_id
 * @property int $participant_user_id
 * @property int $accepted_by_user_id
 * @property string $document_version
 * @property string $document_title
 * @property string $acceptance_text
 * @property array<string,mixed> $document_payload
 * @property string $document_hash
 * @property Carbon $accepted_at
 */
final class ObligationAcceptanceSnapshot extends Model
{
    protected $fillable = [
        'scope_type',
        'scope_id',
        'source_type',
        'source_id',
        'participant_user_id',
        'accepted_by_user_id',
        'document_version',
        'document_title',
        'acceptance_text',
        'document_payload',
        'document_hash',
        'accepted_at',
        'ip_address',
        'user_agent',
        'device_id',
        'app_version',
        'locale',
    ];

    protected $casts = [
        'scope_type' => ScopeTypeEnum::class,
        'scope_id' => 'int',
        'source_type' => ObligationSourceTypeEnum::class,
        'source_id' => 'int',
        'participant_user_id' => 'int',
        'accepted_by_user_id' => 'int',
        'document_payload' => 'array',
        'accepted_at' => 'datetime',
    ];

    public function participant(): BelongsTo
    {
        return $this->belongsTo(User::class, 'participant_user_id');
    }

    public function acceptedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'accepted_by_user_id');
    }
}
