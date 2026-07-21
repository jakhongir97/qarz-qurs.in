<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Pairs;

use App\Domain\Expenses\Actions\Core\CloseExpenseCoreAction;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

/**
 * Pair wrapper: close a settled expense in PAIR scope.
 */
final readonly class ClosePairExpenseAction
{
    public function __construct(
        private CloseExpenseCoreAction $core,
    ) {
    }

    public function execute(Pair $pair, Expense $expense, int $actorId): Expense
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== ScopeTypeEnum::PAIR->value || (int) $expense->scope_id !== (int) $pair->id) {
            throw new DomainException(
                message: 'Expense does not belong to this pair.',
                status: 404,
                codeKey: 'pair.expense_not_found'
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
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            expense: $expense,
            actorId: $actorId,
        );
    }
}
