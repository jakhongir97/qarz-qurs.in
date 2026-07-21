<?php

declare(strict_types=1);

namespace App\Http\Policies;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Users\Models\User;

class GroupPolicy
{
    public function view(User $user, Group $group): bool
    {
        return $group->members()
            ->where('user_id', $user->id)
            ->where('status', GroupMemberStatusEnum::ACTIVE)
            ->exists();
    }

    public function archive(User $user, Group $group): bool
    {
        return (int) $group->owner_id === (int) $user->id;
    }

    public function leave(User $user, Group $group): bool
    {
        $membership = $group->members()
            ->where('user_id', $user->id)
            ->where('status', GroupMemberStatusEnum::ACTIVE)
            ->first();

        if ($membership === null) {
            return false;
        }

        if ($membership->role === GroupMemberRoleEnum::OWNER) {
            // Owner normally cannot leave (must transfer ownership).
            // Exception: if the owner is the only active member, allow leaving
            // so the group can be archived/closed by the action layer.
            $activeMembersCount = $group->members()
                ->where('status', GroupMemberStatusEnum::ACTIVE)
                ->count();

            return $activeMembersCount === 1;
        }

        return true;
    }

    public function createExpenseBundle(User $user, Group $group): bool
    {
        return $group->members()
            ->where('user_id', $user->id)
            ->where('status', GroupMemberStatusEnum::ACTIVE)
            ->exists();
    }
}
