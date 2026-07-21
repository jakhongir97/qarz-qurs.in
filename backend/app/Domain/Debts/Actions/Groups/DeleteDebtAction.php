<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Groups;

use App\Domain\Debts\Actions\Core\DeleteDebtCoreAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Throwable;

final readonly class DeleteDebtAction
{
    public function __construct(
        private DeleteDebtCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * @return array{id:int,deleted:bool}
     * @throws Throwable
     */
    public function execute(Group $group, Debt $debt, int $actorId): array
    {
        if (! $group->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== ScopeTypeEnum::GROUP->value || (int) $debt->scope_id !== (int) $group->id) {
            throw new DomainException(
                message: 'Debt does not belong to this group.',
                status: 404,
                codeKey: 'debt.not_in_group'
            );
        }

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            debt: $debt,
            actorId: $actorId,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: $actorId,
            type: 'debt.deleted',
            entityType: 'debt',
            entityId: (int) $result['id'],
            payload: ['deleted' => true],
        );

        return $result;
    }
}
