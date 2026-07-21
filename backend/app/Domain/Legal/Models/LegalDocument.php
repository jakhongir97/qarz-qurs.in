<?php

declare(strict_types=1);

namespace App\Domain\Legal\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

/**
 * @property int $id
 * @property string $code
 * @property string $type
 * @property string $title
 * @property string|null $description
 * @property string|null $active_slot
 */
final class LegalDocument extends Model
{
    protected $fillable = [
        'code',
        'type',
        'title',
        'description',
        'active_slot',
    ];

    public function versions(): HasMany
    {
        return $this->hasMany(LegalDocumentVersion::class, 'legal_document_id');
    }

    public function currentVersion(): HasOne
    {
        return $this->hasOne(LegalDocumentVersion::class, 'legal_document_id')
            ->where('is_current', true);
    }
}
