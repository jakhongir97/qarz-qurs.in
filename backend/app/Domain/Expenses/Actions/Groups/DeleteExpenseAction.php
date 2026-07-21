<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\DeleteExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Throwable;

final readonly class DeleteExpenseAction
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
    public function execute(Group $group, Expense $expense, int $actorId): array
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

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            expense: $expense,
            actorId: $actorId,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: $actorId,
            type: 'expense.deleted',
            entityType: 'expense',
            entityId: (int) $result['id'],
            payload: ['deleted' => true],
        );

        return $result;
    }
}
