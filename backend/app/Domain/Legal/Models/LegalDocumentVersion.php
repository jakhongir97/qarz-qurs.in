<?php

declare(strict_types=1);

namespace App\Domain\Legal\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $legal_document_id
 * @property string $version
 * @property string $title
 * @property array<int,string>|null $summary
 * @property string|null $acceptance_text
 * @property string $body_format
 * @property string $body
 * @property string $content_hash
 * @property bool $is_current
 * @property bool $requires_reacceptance
 * @property Carbon|null $effective_at
 * @property Carbon|null $published_at
 * @property-read LegalDocument $document
 */
final class LegalDocumentVersion extends Model
{
    protected $fillable = [
        'legal_document_id',
        'version',
        'title',
        'summary',
        'acceptance_text',
        'body_format',
        'body',
        'content_hash',
        'is_current',
        'requires_reacceptance',
        'effective_at',
        'published_at',
    ];

    protected $casts = [
        'summary' => 'array',
        'is_current' => 'bool',
        'requires_reacceptance' => 'bool',
        'effective_at' => 'datetime',
        'published_at' => 'datetime',
    ];

    public function document(): BelongsTo
    {
        return $this->belongsTo(LegalDocument::class, 'legal_document_id');
    }

    public function acceptances(): HasMany
    {
        return $this->hasMany(LegalAcceptance::class, 'legal_document_version_id');
    }

    /**
     * @return array<string,mixed>
     */
    public function publicPayload(): array
    {
        $document = $this->relationLoaded('document')
            ? $this->document
            : $this->document()->firstOrFail();

        return [
            'code' => $document->code,
            'type' => $document->type,
            'version' => $this->version,
            'title' => $this->title,
            'summary' => $this->summary ?? [],
            'acceptance_text' => $this->acceptance_text,
            'body_format' => $this->body_format,
            'body' => $this->body,
            'content_hash' => $this->content_hash,
            'requires_reacceptance' => $this->requires_reacceptance,
            'effective_at' => $this->effective_at?->toIso8601String(),
            'published_at' => $this->published_at?->toIso8601String(),
        ];
    }
}
