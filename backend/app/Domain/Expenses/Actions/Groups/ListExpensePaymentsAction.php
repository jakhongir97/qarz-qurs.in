<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\ListExpensePaymentsCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class ListExpensePaymentsAction
{
    public function __construct(
        private ListExpensePaymentsCoreAction $core,
    ) {
    }

    /**
     * List payments for an expense.
     *
     * Rules:
     * - Expense must belong to the group
     * - Requester must be an active group member
     *
     * @return array<int, array<string, mixed>>
     * Each payment contains an "allocations" list describing which obligations were reduced.
     */
    public function execute(Group $group, Expense $expense, int $userId): array
    {
        $isMember = $group->members()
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

        return $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            expense: $expense,
        );
    }
}
