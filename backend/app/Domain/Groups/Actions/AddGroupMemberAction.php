<?php

declare(strict_types=1);

namespace App\Domain\Groups\Actions;

use App\Domain\Contacts\Actions\ResolveFinancialCounterpartyIdsAction;
use App\Domain\Groups\Enums\GroupMemberRoleEnum;
use App\Domain\Groups\Enums\GroupMemberStatusEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Models\User;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class AddGroupMemberAction
{
    public function __construct(
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private ResolveFinancialCounterpartyIdsAction $resolveCounterparties,
    ) {
    }

    /**
     * Add one or more users to a group as ACTIVE members.
     *
     * Rules:
     * - Only group owner can add members
     * - Each new member must be an active, verified, reciprocal contact
     * - Users already in the group are reported as failures
     *
     * Returns:
     * - added: list of created memberships
     * - failed: list of failures with message/code
     *
     * @param int[] $userIds
     *
     * @return array{added: array<int, array{user_id:int, role:int, status:int, joined_at: Carbon}>, failed: array<int, array{user_id:int, message:string, code:string}>}
     *
     * @throws DomainException|Throwable
     */
    public function execute(Group $group, int $actorId, array $userIds): array
    {
        if ($group->owner_id !== $actorId) {
            throw new DomainException(
                message: 'Only group owner can add members.',
                status: 403,
                codeKey: 'group.only_owner_allowed'
            );
        }

        $userIds = array_values(array_unique(array_map('intval', $userIds)));

        if ($userIds === []) {
            throw new DomainException(
                message: 'No users provided.',
                status: 422,
                codeKey: 'group.user_ids_required'
            );
        }

        $existingMemberIds = GroupMember::query()
            ->where('group_id', $group->id)
            ->whereIn('user_id', $userIds)
            ->pluck('user_id')
            ->map(static fn ($id) => (int) $id)
            ->all();

        $existingUserIds = User::query()
            ->whereIn('id', $userIds)
            ->pluck('id')
            ->map(static fn ($id) => (int) $id)
            ->all();

        $added = [];
        $failed = [];

        $missingUserIds = array_values(array_diff($userIds, $existingUserIds));
        foreach ($missingUserIds as $missingUserId) {
            $failed[] = [
                'user_id' => $missingUserId,
                'message' => 'User not found.',
                'code' => 'group.user_not_found',
            ];
        }

        $alreadyMemberIds = array_values(array_intersect($userIds, $existingMemberIds));
        foreach ($alreadyMemberIds as $alreadyMemberId) {
            $failed[] = [
                'user_id' => $alreadyMemberId,
                'message' => 'User is already a group member.',
                'code' => 'group.member_already_exists',
            ];
        }

        $candidateIds = array_values(array_diff($userIds, $missingUserIds, $alreadyMemberIds));
        $authorizedIds = [];

        if ($candidateIds !== []) {
            $now = now();

            DB::transaction(function () use ($group, $actorId, $candidateIds, $now, &$authorizedIds, &$added): void {
                $authorizedIds = $this->resolveCounterparties->execute($actorId, $candidateIds);

                foreach ($authorizedIds as $userId) {
                    $member = GroupMember::query()->create([
                        'group_id' => $group->id,
                        'user_id' => $userId,
                        'role' => GroupMemberRoleEnum::MEMBER,
                        'status' => GroupMemberStatusEnum::ACTIVE,
                        'joined_at' => $now,
                    ]);

                    $role = $member->role instanceof GroupMemberRoleEnum ? $member->role->value : (int) $member->role;
                    $status = $member->status instanceof GroupMemberStatusEnum ? $member->status->value : (int) $member->status;

                    $added[] = [
                        'user_id' => (int) $member->user_id,
                        'role' => $role,
                        'status' => $status,
                        'joined_at' => $member->joined_at,
                    ];
                }
            });
        }

        $unauthorizedIds = array_values(array_diff($candidateIds, $authorizedIds));

        foreach ($unauthorizedIds as $unauthorizedId) {
            $failed[] = [
                'user_id' => $unauthorizedId,
                'message' => 'User is not an eligible reciprocal contact.',
                'code' => 'financial_counterparty.not_authorized',
            ];
        }

        if ($added !== []) {
            $this->broadcastScopeUpdate->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: (int) $group->id,
                actorId: $actorId,
                type: 'group.member_added',
                entityType: 'group_member',
                entityId: null,
                payload: [
                    'added_user_ids' => array_values(array_map(static fn (array $row): int => (int) $row['user_id'], $added)),
                    'added_count' => count($added),
                ],
            );
        }

        return [
            'added' => $added,
            'failed' => $failed,
        ];
    }
}
