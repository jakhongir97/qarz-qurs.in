<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Groups\Enums\GroupStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\FinancialExitGuardAction;
use Illuminate\Support\Facades\DB;

final class ArchiveGroupAction
{
    public function __construct(
        private readonly FinancialExitGuardAction $financialExitGuard,
    ) {}

    /**
     * Archive a group.
     *
     * Rules:
     * - Only owner can archive
     * - Group must not already be archived
     * - Group must not have unresolved financial state
     *
     * @throws DomainException
     */
    public function execute(Group $group, int $actorId): Group
    {
        return DB::transaction(function () use ($group, $actorId): Group {
            $locked = Group::query()->lockForUpdate()->findOrFail((int) $group->id);

            if ($locked->status === GroupStatusEnum::ARCHIVED) {
                throw new DomainException(
                    message: 'Group is already archived.',
                    status: 409,
                    codeKey: 'group.already_archived'
                );
            }

            if ((int) $locked->owner_id !== $actorId) {
                throw new DomainException(
                    message: 'Only group owner can archive the group.',
                    status: 403,
                    codeKey: 'group.only_owner_allowed'
                );
            }

            $this->financialExitGuard->assertGroupCanBeArchived((int) $locked->id);

            $locked->update([
                'status' => GroupStatusEnum::ARCHIVED,
            ]);

            return $locked->fresh();
        });
    }
}
