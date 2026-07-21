<?php

declare(strict_types=1);

namespace App\Domain\Legal\Models;

use App\Domain\Identity\Models\UserIdentityVerification;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int|null $user_id
 * @property int|null $user_identity_verification_id
 * @property int $legal_document_version_id
 * @property string $context
 * @property Carbon $accepted_at
 * @property string|null $ip_address
 * @property string|null $user_agent
 * @property string|null $device_id
 * @property string|null $app_version
 * @property string|null $locale
 * @property string $content_hash
 * @property array<string,mixed>|null $metadata
 * @property-read LegalDocumentVersion $legalDocumentVersion
 */
final class LegalAcceptance extends Model
{
    protected $fillable = [
        'user_id',
        'user_identity_verification_id',
        'legal_document_version_id',
        'context',
        'accepted_at',
        'ip_address',
        'user_agent',
        'device_id',
        'app_version',
        'locale',
        'content_hash',
        'metadata',
    ];

    protected $casts = [
        'accepted_at' => 'datetime',
        'metadata' => 'array',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function identityVerification(): BelongsTo
    {
        return $this->belongsTo(UserIdentityVerification::class, 'user_identity_verification_id');
    }

    public function legalDocumentVersion(): BelongsTo
    {
        return $this->belongsTo(LegalDocumentVersion::class, 'legal_document_version_id');
    }

    /**
     * @return array<string,mixed>
     */
    public function publicPayload(): array
    {
        $version = $this->relationLoaded('legalDocumentVersion')
            ? $this->legalDocumentVersion
            : $this->legalDocumentVersion()->with('document')->firstOrFail();

        if (! $version->relationLoaded('document')) {
            $version->load('document');
        }

        return [
            'code' => $version->document->code,
            'version' => $version->version,
            'title' => $version->title,
            'content_hash' => $this->content_hash,
            'accepted_at' => $this->accepted_at->toIso8601String(),
            'context' => $this->context,
        ];
    }
}
