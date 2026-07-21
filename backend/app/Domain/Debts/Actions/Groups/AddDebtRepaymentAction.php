<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Groups;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Actions\Core\AddDebtRepaymentCoreAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Groups\Models\GroupMember;

final readonly class AddDebtRepaymentAction
{
    public function __construct(
        private AddDebtRepaymentCoreAction $core,
    ) {
    }

    public function execute(
        Group $group,
        Debt $debt,
        int $memberId,
        int $amount,
        int $borrowerId,
        ?string $idempotencyKey = null,
    ): array {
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

        if ((int) $debt->borrower_id !== (int) $borrowerId) {
            throw new DomainException(
                message: 'Only borrower can repay this debt.',
                status: 403,
                codeKey: 'debt.repayment.forbidden'
            );
        }

        if ((int) $memberId === (int) $borrowerId) {
            throw new DomainException(
                message: 'Borrower cannot repay to themselves.',
                status: 422,
                codeKey: 'debt.repayment.invalid_member'
            );
        }

        $borrowerIsMember = GroupMember::query()
            ->where('group_id', (int) $group->id)
            ->where('user_id', (int) $borrowerId)
            ->whereNull('left_at')
            ->exists();

        if (! $borrowerIsMember) {
            throw new DomainException(
                message: 'Borrower is not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        $memberIsMember = GroupMember::query()
            ->where('group_id', (int) $group->id)
            ->where('user_id', (int) $memberId)
            ->whereNull('left_at')
            ->exists();

        if (! $memberIsMember) {
            throw new DomainException(
                message: 'Member is not a member of this group.',
                status: 404,
                codeKey: 'group.member_not_found'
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
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            debt: $debt,
            actorId: (int) $borrowerId,
            memberId: (int) $memberId,
            borrowerId: (int) $borrowerId,
            amount: $amount,
            idempotencyKey: $idempotencyKey,
        );
    }
}
