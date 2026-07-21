<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\CreateExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;

final readonly class CreateExpenseAction
{
    public function __construct(
        private CreateExpenseCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {}

    /**
     * @param array{
     *     title: string,
     *     note?: string|null,
     *     period?: string|null,
     *     due_date?: string|null,
     *     planned_amount: int,
     *     paid_by_user_id?: int|null,
     *     split_type: int,
     *     bundle_id?: int|null,
     *     participants: array<int, int|array{user_id:int, share_amount:int}>
     * } $data
     *
     * @throws \Throwable
     */
    public function execute(Group $group, int $creatorId, array $data): Expense
    {
        $this->assertCreatorIsActiveMember($group->id, $creatorId);

        // Ensure all participants and the paid-by user are active group members.
        $participantIds = $this->extractParticipantIds($data['participants'] ?? []);
        $paidByUserId = isset($data['paid_by_user_id']) && $data['paid_by_user_id'] !== null
            ? (int) $data['paid_by_user_id']
            : $creatorId;
        $participantIds[] = $paidByUserId;
        $participantIds = array_values(array_unique(array_map('intval', $participantIds)));

        $this->assertParticipantsAreActiveMembers($group->id, $participantIds);

        $expense = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            creatorId: $creatorId,
            data: $data,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: $creatorId,
            type: 'expense.created',
            entityType: 'expense',
            entityId: (int) $expense->id,
            payload: [
                'status' => (int) $expense->status->value,
                'split_type' => (int) $expense->split_type->value,
                'currency_code' => (string) $expense->currency_code->value,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'bundle_id' => $expense->bundle_id === null ? null : (int) $expense->bundle_id,
                'legalization_requested' => (bool) $expense->legalization_requested,
            ],
        );

        return $expense;
    }

    /**
     * @return int[]
     */
    private function extractParticipantIds(mixed $raw): array
    {
        if (! is_array($raw) || $raw === []) {
            throw new DomainException(
                message: 'Participants are required.',
                status: 422,
                codeKey: 'expense.participants_required'
            );
        }

        $ids = [];
        foreach ($raw as $item) {
            if (is_int($item) || is_string($item)) {
                $ids[] = (int) $item;

                continue;
            }

            if (is_array($item) && isset($item['user_id'])) {
                $ids[] = (int) $item['user_id'];

                continue;
            }

            throw new DomainException(
                message: 'Invalid participants format.',
                status: 422,
                codeKey: 'expense.participants_invalid_format'
            );
        }

        return array_values(array_unique($ids));
    }

    private function assertCreatorIsActiveMember(int $groupId, int $creatorId): void
    {
        $isMember = GroupMember::query()
            ->where('group_id', $groupId)
            ->where('user_id', $creatorId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }
    }

    /** @param int[] $participantIds */
    private function assertParticipantsAreActiveMembers(int $groupId, array $participantIds): void
    {
        $count = GroupMember::query()
            ->where('group_id', $groupId)
            ->whereIn('user_id', $participantIds)
            ->whereNull('left_at')
            ->distinct('user_id')
            ->count('user_id');

        if ($count !== count($participantIds)) {
            throw new DomainException(
                message: 'One or more participants are not active members of the group.',
                status: 422,
                codeKey: 'expense.participants_invalid'
            );
        }
    }
}
