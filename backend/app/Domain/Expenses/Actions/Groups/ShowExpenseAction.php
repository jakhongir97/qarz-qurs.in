<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\ShowExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class ShowExpenseAction
{
    public function __construct(
        private ShowExpenseCoreAction $core,
    ) {
    }

    /** @return array<string, mixed> */
    public function execute(Group $group, Expense $expense, int $userId): array
    {
        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== ScopeTypeEnum::GROUP->value || (int) $expense->scope_id !== (int) $group->id) {
            throw new DomainException(
                message: 'Expense does not belong to this group.',
                status: 404,
                codeKey: 'expense.not_in_group'
            );
        }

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
            actorId: $userId,
        );
    }
}
