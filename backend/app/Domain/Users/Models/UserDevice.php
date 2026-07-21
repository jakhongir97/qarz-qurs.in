<?php

declare(strict_types=1);

namespace App\Domain\Users\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * @property int $id
 * @property int $user_id
 * @property string $platform
 * @property string $device_token
 * @property string $app_env
 * @property bool $is_active
 * @property Carbon|null $last_seen_at
 * @property Carbon|null $created_at
 * @property Carbon|null $updated_at
 *
 * @property-read User $user
 */
final class UserDevice extends Model
{
    protected $fillable = [
        'user_id',
        'platform',
        'device_token',
        'app_env',
        'is_active',
        'last_seen_at',
    ];

    protected $casts = [
        'user_id' => 'int',
        'is_active' => 'bool',
        'last_seen_at' => 'datetime',
    ];

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }
}
