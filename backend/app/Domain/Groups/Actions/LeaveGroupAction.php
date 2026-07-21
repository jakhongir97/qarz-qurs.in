<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\FinancialExitGuardAction;
use Illuminate\Support\Facades\DB;
use Throwable;

final class LeaveGroupAction
{
    public function __construct(
        private readonly FinancialExitGuardAction $financialExitGuard,
    ) {
    }

    /**
     * Leave a group.
     *
     * Rules:
     * - User must be a group member
     * - Member must be ACTIVE
     * - OWNER cannot leave if other ACTIVE members exist
     *
     * @param Group $group
     * @param int $actorId
     * @return void
     *
     * @throws DomainException|Throwable
     */
    public function execute(Group $group, int $actorId): void
    {
        /** @var GroupMember|null $member */
        $member = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $actorId)
            ->first();

        if (! $member) {
            throw new DomainException(
                message: 'User is not a member of the group.',
                status: 404,
                codeKey: 'group.member_not_found'
            );
        }

        if ($member->status !== GroupMemberStatusEnum::ACTIVE) {
            throw new DomainException(
                message: 'Only active members can leave the group.',
                status: 409,
                codeKey: 'group.member_not_active'
            );
        }

        if ($member->role === GroupMemberRoleEnum::OWNER) {
            $otherActiveMembers = GroupMember::query()
                ->where('group_id', $group->id)
                ->where('user_id', '!=', $actorId)
                ->where('status', GroupMemberStatusEnum::ACTIVE)
                ->exists();

            if ($otherActiveMembers) {
                throw new DomainException(
                    message: 'Owner must transfer ownership before leaving the group.',
                    status: 409,
                    codeKey: 'group.owner_cannot_leave'
                );
            }
        }

        $this->financialExitGuard->assertUserCanLeaveGroup(
            userId: $actorId,
            groupId: (int) $group->id,
        );

        DB::transaction(function () use ($member): void {
            $member->update([
                'status' => GroupMemberStatusEnum::LEFT,
                'left_at' => now(),
            ]);
        });
    }
}
