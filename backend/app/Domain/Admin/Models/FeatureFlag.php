<?php

declare(strict_types=1);

namespace App\Domain\Admin\Models;

use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * @property int $id
 * @property string $key
 * @property string $name
 * @property string|null $description
 * @property bool $enabled
 * @property bool $default_enabled
 * @property array<string, mixed>|null $metadata
 * @property int|null $updated_by
 */
final class FeatureFlag extends Model
{
    protected $fillable = [
        'key',
        'name',
        'description',
        'enabled',
        'default_enabled',
        'metadata',
        'updated_by',
    ];

    protected $casts = [
        'enabled' => 'bool',
        'default_enabled' => 'bool',
        'metadata' => 'array',
        'updated_by' => 'int',
    ];

    public function updatedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'updated_by');
    }
}
