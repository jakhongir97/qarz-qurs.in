<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Debts\Actions\Core\ShowDebtCoreAction;
use App\Domain\Debts\Models\Debt;
use App\Domain\Shared\Enums\ScopeTypeEnum;

final readonly class ShowPairDebtAction
{
    public function __construct(
        private ShowDebtCoreAction $core,
    ) {
    }

    public function execute(Pair $pair, Debt $debt, int $actorId): Debt
    {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        return $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            debt: $debt,
        );
    }
}
