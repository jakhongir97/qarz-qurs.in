<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Pairs;

use App\Domain\Expenses\Actions\Core\FinalizeExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Actions\CreateObligationsFromExpenseAction;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Throwable;

/**
 * Pair wrapper: finalize an Expense in PAIR scope.
 *
 * Uses core finalization (locks, validates scope ownership, validates creator, computes/persists shares)
 * and then materializes obligations for accepted participants.
 */
final readonly class FinalizePairExpenseAction
{
    public function __construct(
        private FinalizeExpenseCoreAction $finalizeCore,
        private CreateObligationsFromExpenseAction $createObligationsFromExpenseAction,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * @throws Throwable
     */
    public function execute(
        Pair $pair,
        Expense $expense,
        int $actorId
    ): Expense {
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

        /** @var array{expense: Expense, shares: array<int,int>} $result */
        $result = $this->finalizeCore->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            expense: $expense,
            actorId: $actorId,
        );

        /** @var Expense $finalized */
        $finalized = $result['expense'];

        // After expense enters approval, create obligations only for accepted participants.
        $this->createObligationsFromExpenseAction->execute($finalized);

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'expense.finalized',
            entityType: 'expense',
            entityId: (int) $finalized->id,
            payload: [
                'status' => (int) $finalized->status->value,
                'split_type' => (int) $finalized->split_type->value,
                'currency_code' => (string) $finalized->currency_code->value,
                'planned_amount' => Money::fromMinor((int) $finalized->planned_amount),
            ],
        );

        return $finalized->refresh();
    }
}
