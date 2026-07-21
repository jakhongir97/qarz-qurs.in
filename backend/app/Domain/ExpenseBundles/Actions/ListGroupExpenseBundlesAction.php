<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Actions;

use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Exceptions\DomainException;

final class ListGroupExpenseBundlesAction
{
    /**
     * List all expense bundles for a group.
     *
     * Rules:
     * - Requester must be an active member of the group
     *
     * @return array<int, array<string, mixed>>
     */
    public function execute(Group $group, int $userId): array
    {
        $isMember = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $userId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        return ExpenseBundle::query()
            ->where('group_id', $group->id)
            ->orderBy('created_at')
            ->get()
            ->map(static fn (ExpenseBundle $bundle) => [
                'id' => $bundle->id,
                'group_id' => $bundle->group_id,
                'creator_id' => $bundle->creator_id,
                'title' => $bundle->title,
                'note' => $bundle->note,
                'status' => $bundle->status->value,
                'finalized_at' => $bundle->finalized_at?->toIso8601String(),
                'settled_at' => $bundle->settled_at?->toIso8601String(),
                'created_at' => $bundle->created_at?->toIso8601String(),
            ])
            ->values()
            ->all();
    }
}
