<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Groups;

use App\Domain\Debts\Actions\Core\CreateDebtCoreAction;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Arr;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class CreateDebtAction
{
    public function __construct(
        private CreateDebtCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {}

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     *
     * @throws Throwable
     */
    public function execute(Group $group, int $actorId, array $data): array
    {
        $this->assertGroupMember($group->id, $actorId, 'group.not_member');

        $borrowerId = (int) $data['borrower_id'];
        $this->assertGroupMember($group->id, $borrowerId, 'debt.borrower_not_member');

        $modeValue = (int) ($data['mode'] ?? 0);

        $splitType = (int) $data['split_type'];

        if (! in_array($splitType, [SplitTypeEnum::EQUAL->value, SplitTypeEnum::CUSTOM->value], true)) {
            throw new DomainException(
                message: 'Invalid split_type.',
                status: 422,
                codeKey: 'debt.split_type_invalid'
            );
        }

        $plannedByUserId = [];

        if ($splitType === SplitTypeEnum::EQUAL->value) {
            /** @var array<int, int> $ids */
            $ids = $data['participants'];
            $participantIds = array_values(array_unique(array_map('intval', $ids)));

            $perMember = (float) $data['per_member_amount'];
            if ($perMember <= 0) {
                throw new DomainException(
                    message: 'per_member_amount must be greater than zero.',
                    status: 422,
                    codeKey: 'debt.per_member_amount_invalid'
                );
            }

            foreach ($participantIds as $uid) {
                $plannedByUserId[$uid] = number_format($perMember, 2, '.', '');
            }
        } else {
            /** @var array<int, array{user_id:int, planned_amount:string|int|float}> $rows */
            $rows = $data['participants'];

            foreach ($rows as $row) {
                $uid = (int) $row['user_id'];
                $amount = (float) $row['planned_amount'];

                if ($amount <= 0) {
                    throw new DomainException(
                        message: 'planned_amount must be greater than zero.',
                        status: 422,
                        codeKey: 'debt.participant_planned_amount_invalid'
                    );
                }

                if (isset($plannedByUserId[$uid])) {
                    throw new DomainException(
                        message: 'Duplicate participant user_id.',
                        status: 422,
                        codeKey: 'debt.participants_duplicate'
                    );
                }

                $plannedByUserId[$uid] = number_format($amount, 2, '.', '');
            }
        }

        if ($plannedByUserId === []) {
            throw new DomainException(
                message: 'Participants are required.',
                status: 422,
                codeKey: 'debt.participants_required'
            );
        }

        if (array_key_exists($borrowerId, $plannedByUserId)) {
            throw new DomainException(
                message: 'Borrower cannot be a participant.',
                status: 422,
                codeKey: 'debt.borrower_in_participants'
            );
        }

        foreach (array_keys($plannedByUserId) as $uid) {
            $this->assertGroupMember($group->id, (int) $uid, 'debt.participant_not_member');
        }

        return DB::transaction(function () use ($group, $actorId, $borrowerId, $modeValue, $splitType, $data, $plannedByUserId): array {
            $debt = $this->core->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: (int) $group->id,
                actorId: (int) $actorId,
                title: (string) $data['title'],
                note: Arr::get($data, 'note'),
                period: Arr::get($data, 'period'),
                dueDate: Arr::get($data, 'due_date'),
                legalizationRequested: true,
                mode: DebtModeEnum::from($modeValue),
                currencyCode: CurrencyCodeEnum::from((string) ($data['currency_code'] ?? CurrencyCodeEnum::UZS->value)),
                splitType: SplitTypeEnum::from($splitType),
                borrowerId: (int) $borrowerId,
            );

            $participantsPayload = [];
            foreach ($plannedByUserId as $uid => $amount) {
                $p = new DebtParticipant;
                $p->debt_id = (int) $debt->id;
                $p->user_id = (int) $uid;
                $p->planned_amount = (string) $amount;
                $p->status = DebtParticipantStatusEnum::PENDING;
                $p->save();

                $participantsPayload[] = [
                    'user_id' => (int) $p->user_id,
                    'planned_amount' => (string) $p->planned_amount,
                    'status' => $p->status,
                ];
            }

            $this->broadcastScopeUpdate->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: (int) $group->id,
                actorId: (int) $actorId,
                type: 'debt.created',
                entityType: 'debt',
                entityId: (int) $debt->id,
                payload: [
                    'status' => (int) $debt->status->value,
                    'mode' => (int) $debt->mode->value,
                    'currency_code' => (string) $debt->currency_code->value,
                    'split_type' => (int) $debt->split_type->value,
                    'legalization_requested' => (bool) $debt->legalization_requested,
                ],
            );

            return [
                'id' => (int) $debt->id,
                'scope_type' => $debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type,
                'scope_id' => (int) $debt->scope_id,
                'creator_id' => (int) $debt->creator_id,
                'borrower_id' => (int) $debt->borrower_id,
                'mode' => $debt->mode->value,
                'currency_code' => $debt->currency_code->value,
                'title' => (string) $debt->title,
                'note' => $debt->note,
                'period' => $debt->period,
                'due_date' => $debt->due_date?->toDateString(),
                'legalization_requested' => (bool) $debt->legalization_requested,
                'split_type' => $debt->split_type,
                'status' => $debt->status->value,
                'finalized_amount' => $debt->finalized_amount,
                'finalized_at' => null,
                'created_at' => $debt->created_at?->toIso8601String(),
                'participants' => $participantsPayload,
            ];
        });
    }

    private function assertGroupMember(int $groupId, int $userId, string $code): void
    {
        $exists = GroupMember::query()
            ->where('group_id', $groupId)
            ->where('user_id', $userId)
            ->whereNull('left_at')
            ->exists();

        if (! $exists) {
            throw new DomainException(
                message: 'User is not a member of this group.',
                status: 403,
                codeKey: $code
            );
        }
    }
}
