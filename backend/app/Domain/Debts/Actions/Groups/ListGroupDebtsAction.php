<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Groups;

use App\Domain\Debts\Actions\Core\ListScopeDebtsCoreAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class ListGroupDebtsAction
{
    public function __construct(
        private ListScopeDebtsCoreAction $core,
    ) {}

    /**
     * @return array<int, array<string, mixed>>
     */
    public function execute(Group $group, int $actorId): array
    {
        $isMember = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $actorId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        $debts = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
        );

        return $debts->map(static fn (Debt $debt) => [
            'id' => (int) $debt->id,
            'scope_type' => ($debt->scope_type instanceof \BackedEnum) ? $debt->scope_type->value : (int) $debt->scope_type,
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
            'overdue' => OverdueBucket::fromDueDate($debt->due_date, $debt->settled_at !== null),
            'split_type' => ($debt->split_type instanceof \BackedEnum) ? $debt->split_type->value : (int) $debt->split_type,
            'status' => $debt->status->value,
            'finalized_amount' => $debt->finalized_amount,
            'finalized_at' => $debt->finalized_at?->toIso8601String(),
            'settled_at' => $debt->settled_at?->toIso8601String(),
            'created_at' => $debt->created_at?->toIso8601String(),
        ])->values()->all();
    }
}
