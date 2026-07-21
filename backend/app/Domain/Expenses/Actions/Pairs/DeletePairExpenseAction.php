<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Pairs;

use App\Domain\Expenses\Actions\Core\DeleteExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Throwable;

final readonly class DeletePairExpenseAction
{
    public function __construct(
        private DeleteExpenseCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * @return array{id:int,deleted:bool}
     * @throws Throwable
     */
    public function execute(Pair $pair, Expense $expense, int $actorId): array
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

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            expense: $expense,
            actorId: $actorId,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'expense.deleted',
            entityType: 'expense',
            entityId: (int) $result['id'],
            payload: ['deleted' => true],
        );

        return $result;
    }
}
