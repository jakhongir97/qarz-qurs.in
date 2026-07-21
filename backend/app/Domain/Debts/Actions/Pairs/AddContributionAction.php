<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\AddDebtContributionCoreAction;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Throwable;

/**
 * Pair wrapper: add a funding contribution to a debt.
 *
 * Delegates all transactional logic to AddDebtContributionCoreAction.
 * This wrapper only:
 * - checks the debt belongs to this pair scope
 * - checks the actor is a pair member
 * - checks debt is ACTIVE
 */
final readonly class AddContributionAction
{
    public function __construct(
        private AddDebtContributionCoreAction $core,
    ) {
    }

    /**
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        Pair $pair,
        Debt $debt,
        int $actorId,
        int|string|float|null $amount,
        ?string $idempotencyKey = null,
    ): array {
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

        $this->assertPairMember($pair, $actorId);

        if ($debt->status !== DebtStatusEnum::ACTIVE) {
            throw new DomainException(
                message: 'Debt is not active.',
                status: 409,
                codeKey: 'debt.not_active'
            );
        }

        return $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            debt: $debt,
            actorId: $actorId,
            amount: $amount,
            idempotencyKey: $idempotencyKey,
        );
    }

    private function assertPairMember(Pair $pair, int $userId): void
    {
        // Pair is a 1:1 relation between two users. Project convention: user_min_id/user_max_id.
        $minId = (int) ($pair->user_min_id ?? 0);
        $maxId = (int) ($pair->user_max_id ?? 0);

        if ($userId !== $minId && $userId !== $maxId) {
            throw new DomainException(
                message: 'User is not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }
    }
}
