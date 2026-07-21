<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;

final class ListUserGroupsAction
{
    /**
     * List groups where the user is an ACTIVE member.
     */
    public function execute(int $userId, int $perPage = 20): LengthAwarePaginator
    {
        return Group::query()
            ->where('status', GroupStatusEnum::ACTIVE)
            ->whereHas('members', static function ($query) use ($userId): void {
                $query
                    ->where('user_id', $userId)
                    ->where('status', GroupMemberStatusEnum::ACTIVE);
            })
            ->latest('id')
            ->paginate($perPage);
    }
}
