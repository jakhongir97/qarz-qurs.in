<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final class DeleteExpenseCoreAction
{
    /**
     * Delete draft expense in a scope-safe and ledger-safe way.
     *
     * @return array{id:int,deleted:bool}
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Expense $expense,
        int $actorId,
    ): array {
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
                message: 'Only the expense creator can delete.',
                status: 403,
                codeKey: 'expense.only_creator_allowed'
            );
        }

        if ($expense->status !== ExpenseStatusEnum::DRAFT) {
            throw new DomainException(
                message: 'Only draft expenses can be deleted.',
                status: 409,
                codeKey: 'expense.not_draft'
            );
        }

        return DB::transaction(function () use ($scopeType, $scopeId, $expense, $actorId): array {
            /** @var Expense $locked */
            $locked = Expense::query()
                ->whereKey((int) $expense->id)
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
                    message: 'Only the expense creator can delete.',
                    status: 403,
                    codeKey: 'expense.only_creator_allowed'
                );
            }

            if ($locked->status !== ExpenseStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Only draft expenses can be deleted.',
                    status: 409,
                    codeKey: 'expense.not_draft'
                );
            }

            $hasObligations = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE->value)
                ->where('source_id', (int) $locked->id)
                ->exists();

            if ($hasObligations) {
                throw new DomainException(
                    message: 'Expense cannot be deleted after obligations are created.',
                    status: 409,
                    codeKey: 'expense.delete_has_obligations'
                );
            }

            $id = (int) $locked->id;
            $locked->delete();

            return [
                'id' => $id,
                'deleted' => true,
            ];
        });
    }
}
