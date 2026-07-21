<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

/**
 * Create a group and add the owner as the first active member.
 */
final class CreateGroupAction
{
    /**
     * @throws DomainException
     */
    public function execute(int $ownerId, string $title, ?string $description = null): Group
    {
        $title = trim($title);

        if ($ownerId <= 0) {
            throw new DomainException(
                message: 'ownerId is required.',
                status: 422,
                codeKey: 'group.owner_required'
            );
        }

        if ($title === '') {
            throw new DomainException(
                message: 'title is required.',
                status: 422,
                codeKey: 'group.title_required'
            );
        }

        return DB::transaction(function () use ($ownerId, $title, $description): Group {
            /** @var Group $group */
            $group = Group::query()->create([
                'owner_id' => $ownerId,
                'title' => $title,
                'description' => $description,
                'status' => GroupStatusEnum::ACTIVE,
            ]);

            GroupMember::query()->create([
                'group_id' => $group->id,
                'user_id' => $ownerId,
                'role' => GroupMemberRoleEnum::OWNER,
                'status' => GroupMemberStatusEnum::ACTIVE,
                'joined_at' => now(),
            ]);

            return $group->fresh();
        });
    }
}
