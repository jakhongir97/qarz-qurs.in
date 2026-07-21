<?php

declare(strict_types=1);

namespace App\Domain\Groups\Models;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Users\Models\User;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * App Models GroupMember
 *
 * @property int $id
 * @property int $group_id
 * @property int $user_id
 * @property GroupMemberRoleEnum $role
 * @property GroupMemberStatusEnum $status
 * @property Carbon|null $joined_at
 * @property Carbon|null $left_at
 * @property array|null $settings
 * @property Carbon $created_at
 * @property Carbon $updated_at
 *
 * Relations
 * @property-read Group $group
 * @property-read User $user
 */
final class GroupMember extends Model
{
    protected $fillable = [
        'group_id',
        'user_id',
        'role',
        'status',
        'joined_at',
        'left_at',
        'settings',
    ];

    protected $casts = [
        'role' => GroupMemberRoleEnum::class,
        'status' => GroupMemberStatusEnum::class,
        'joined_at' => 'datetime',
        'left_at' => 'datetime',
        'settings' => 'array',
    ];

    public function group(): BelongsTo
    {
        return $this->belongsTo(Group::class);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
