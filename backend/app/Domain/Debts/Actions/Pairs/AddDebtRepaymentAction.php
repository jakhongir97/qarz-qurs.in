<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\AddDebtRepaymentCoreAction;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Throwable;

/**
 * Pair wrapper: borrower repays a member for a REPAY_EXACT debt.
 *
 * Delegates all transactional logic to AddDebtRepaymentCoreAction.
 */
final readonly class AddDebtRepaymentAction
{
    public function __construct(
        private AddDebtRepaymentCoreAction $core,
    ) {
    }

    /**
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        Pair $pair,
        Debt $debt,
        int $memberId,
        int|string|float|null $amount,
        int $borrowerId,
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

        // Ensure both borrower and member are part of this pair.
        $this->assertPairMember($pair, $borrowerId);
        $this->assertPairMember($pair, $memberId);

        if ((int) $debt->borrower_id !== (int) $borrowerId) {
            throw new DomainException(
                message: 'Only borrower can repay this debt.',
                status: 403,
                codeKey: 'debt.repayment.forbidden'
            );
        }

        if ($debt->status !== DebtStatusEnum::ACTIVE) {
            throw new DomainException(
                message: 'Debt is not active.',
                status: 409,
                codeKey: 'debt.not_active'
            );
        }

        if ($debt->mode !== DebtModeEnum::REPAY_EXACT) {
            throw new DomainException(
                message: 'Debt is not repayable.',
                status: 409,
                codeKey: 'debt.not_repayable'
            );
        }

        return $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            debt: $debt,
            actorId: (int) $borrowerId,
            memberId: (int) $memberId,
            borrowerId: (int) $borrowerId,
            amount: $amount,
            idempotencyKey: $idempotencyKey,
        );
    }

    private function assertPairMember(Pair $pair, int $userId): void
    {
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
