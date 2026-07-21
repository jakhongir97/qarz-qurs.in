<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final class CloseExpenseCoreAction
{
    /**
     * Close a settled expense (scope-agnostic).
     *
     * Rules:
     * - Expense must belong to the given scope (scope_type + scope_id)
     * - Only the expense creator can close it
     * - Expense must be SETTLED
     *
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Expense $expense,
        int $actorId,
    ): Expense {
        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== $scopeType->value || (int) $expense->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Expense does not belong to this scope.',
                status: 404,
                codeKey: 'expense.not_in_scope'
            );
        }

        if ((int) $expense->creator_id !== (int) $actorId) {
            throw new DomainException(
                message: 'Only the expense creator can close the expense.',
                status: 403,
                codeKey: 'expense.only_creator_allowed'
            );
        }

        if ($expense->status !== ExpenseStatusEnum::SETTLED) {
            throw new DomainException(
                message: 'Only settled expenses can be closed.',
                status: 409,
                codeKey: 'expense.not_settled'
            );
        }

        return DB::transaction(function () use ($scopeType, $scopeId, $expense, $actorId): Expense {
            /** @var Expense $locked */
            $locked = Expense::query()
                ->whereKey($expense->id)
                ->lockForUpdate()
                ->firstOrFail();

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($lockedScopeType !== $scopeType->value || (int) $locked->scope_id !== (int) $scopeId) {
                throw new DomainException(
                    message: 'Expense does not belong to this scope.',
                    status: 404,
                    codeKey: 'expense.not_in_scope'
                );
            }

            if ((int) $locked->creator_id !== (int) $actorId) {
                throw new DomainException(
                    message: 'Only the expense creator can close the expense.',
                    status: 403,
                    codeKey: 'expense.only_creator_allowed'
                );
            }

            if ($locked->status !== ExpenseStatusEnum::SETTLED) {
                throw new DomainException(
                    message: 'Only settled expenses can be closed.',
                    status: 409,
                    codeKey: 'expense.not_settled'
                );
            }

            $locked->status = ExpenseStatusEnum::CLOSED;
            $locked->settled_at = now();
            $locked->save();

            return $locked->refresh();
        });
    }
}
