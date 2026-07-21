<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\FinalizeDebtCoreAction;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;

final readonly class FinalizePairDebtAction
{
    public function __construct(
        private FinalizeDebtCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    public function execute(
        Pair $pair,
        Debt $debt,
        int $actorId,
    ): Debt {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $scopeType = $debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type;

        if ($scopeType !== ScopeTypeEnum::PAIR->value || (int) $debt->scope_id !== (int) $pair->id) {
            throw new DomainException(
                message: 'Debt does not belong to this pair.',
                status: 404,
                codeKey: 'pair.debt_not_found'
            );
        }

        if ((int) $debt->creator_id !== $actorId) {
            throw new DomainException(
                message: 'Only the debt creator can finalize.',
                status: 403,
                codeKey: 'debt.only_creator_allowed'
            );
        }

        if ($debt->status !== DebtStatusEnum::DRAFT) {
            throw new DomainException(
                message: 'Debt already finalized.',
                status: 409,
                codeKey: 'pair.debt_already_finalized'
            );
        }

        $finalized = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            debt: $debt,
            actorId: $actorId,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'debt.finalized',
            entityType: 'debt',
            entityId: (int) $finalized->id,
            payload: [
                'status' => (int) $finalized->status->value,
                'mode' => (int) $finalized->mode->value,
                'currency_code' => (string) $finalized->currency_code->value,
                'finalized_amount' => (string) $finalized->finalized_amount,
            ],
        );

        return $finalized;
    }
}
