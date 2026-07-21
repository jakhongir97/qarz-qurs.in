<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\DeleteDebtCoreAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Throwable;

final readonly class DeletePairDebtAction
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
    public function execute(Pair $pair, Debt $debt, int $actorId): array
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== ScopeTypeEnum::PAIR->value || (int) $debt->scope_id !== (int) $pair->id) {
            throw new DomainException(
                message: 'Debt does not belong to this pair.',
                status: 404,
                codeKey: 'pair.debt_not_found'
            );
        }

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            debt: $debt,
            actorId: $actorId,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'debt.deleted',
            entityType: 'debt',
            entityId: (int) $result['id'],
            payload: ['deleted' => true],
        );

        return $result;
    }
}
