<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\CloseExpenseCoreAction;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

/**
 * Group wrapper: close a settled expense in GROUP scope.
 */
final readonly class CloseExpenseAction
{
    public function __construct(
        private CloseExpenseCoreAction $core,
    ) {
    }

    public function execute(Group $group, Expense $expense, int $actorId): Expense
    {
        if (! $group->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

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

        if ($expense->status !== ExpenseStatusEnum::SETTLED) {
            throw new DomainException(
                message: 'Only settled expenses can be closed.',
                status: 409,
                codeKey: 'expense.not_settled'
            );
        }

        return $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            expense: $expense,
            actorId: $actorId,
        );
    }
}
