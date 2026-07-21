<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Obligations\Actions\AllocateObligationPaymentCoreAction;
use App\Domain\Obligations\Actions\ApplyScopeAutoNettingAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * Core repayment logic for debts (REPAY_EXACT).
 *
 * - Scope-agnostic: works for GROUP and PAIR via (scope_type, scope_id).
 * - No membership checks (wrappers must do that).
 * - Borrower repays a specific member (creditor) via the repayment obligation:
 *   debtor = borrower, creditor = member.
 */
final readonly class AddDebtRepaymentCoreAction
{
    public function __construct(
        private AllocateObligationPaymentCoreAction $allocatePaymentCore,
        private ApplyScopeAutoNettingAction $applyScopeAutoNetting,
    ) {
    }

    /**
     * @param int $amount Minor units (int). Must be >= 1.
     *
     * @return array<string, mixed>
     *
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Debt $debt,
        int $actorId,
        int $memberId,
        int $borrowerId,
        int $amount,
        ?string $idempotencyKey = null,
    ): array {
        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== $scopeType->value || (int) $debt->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Debt does not belong to this scope.',
                status: 404,
                codeKey: 'debt.not_in_scope'
            );
        }

        // Authorization rule stays here because it is debt-level (not membership-level).
        if ((int) $debt->borrower_id !== (int) $borrowerId || (int) $actorId !== (int) $borrowerId) {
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

        $result = DB::transaction(function () use (
            $scopeType,
            $scopeId,
            $debt,
            $memberId,
            $borrowerId,
            $amount,
            $idempotencyKey,
        ): array {
            /** @var Debt $lockedDebt */
            $lockedDebt = Debt::query()->lockForUpdate()->findOrFail((int) $debt->id);

            /** @var Obligation|null $obligation */
            $obligation = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::DEBT)
                ->where('source_id', (int) $lockedDebt->id)
                ->where('debtor_id', (int) $borrowerId)   // repayment direction: borrower -> member
                ->where('creditor_id', (int) $memberId)
                ->lockForUpdate()
                ->first();

            if ($obligation === null) {
                throw new DomainException(
                    message: 'Repayment obligation not found for this member.',
                    status: 404,
                    codeKey: 'debt.repayment_obligation_not_found'
                );
            }

            if ($obligation->statusEnum() !== ObligationStatusEnum::OPEN) {
                throw new DomainException(
                    message: 'Repayment obligation is already settled.',
                    status: 409,
                    codeKey: 'debt.repayment_obligation_settled'
                );
            }

            $remaining = (int) $obligation->remainingAmount();
            if ($remaining <= 0) {
                throw new DomainException(
                    message: 'Repayment obligation is already settled.',
                    status: 409,
                    codeKey: 'debt.repayment_obligation_settled'
                );
            }

            $amountMinor = (int) $amount;

            if ($amountMinor <= 0) {
                throw new DomainException(
                    message: 'Payment amount must be greater than zero.',
                    status: 422,
                    codeKey: 'obligation.payment_amount_invalid'
                );
            }

            if ($amountMinor > $remaining) {
                throw new DomainException(
                    message: 'Repayment exceeds remaining amount.',
                    status: 422,
                    codeKey: 'debt.repayment_exceeds_remaining'
                );
            }

            $allocationResult = $this->allocatePaymentCore->execute(
                scopeType: $scopeType,
                scopeId: (int) $scopeId,
                obligationId: $obligation->id,
                payerId: (int) $borrowerId,
                amountMinor: (int) $amountMinor,
                paidAt: now(),
                idempotencyKey: $idempotencyKey,
            );

            $obligation->refresh();

            // SETTLED only when: no open funding obligations AND no open repayment obligations
            $hasOpenFundingObligations = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::DEBT)
                ->where('source_id', (int) $lockedDebt->id)
                ->where('creditor_id', (int) $lockedDebt->borrower_id) // funding direction: member -> borrower
                ->where('status', ObligationStatusEnum::OPEN)
                ->exists();

            $hasOpenRepaymentObligations = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::DEBT)
                ->where('source_id', (int) $lockedDebt->id)
                ->where('debtor_id', (int) $lockedDebt->borrower_id) // repayment direction: borrower -> member
                ->where('status', ObligationStatusEnum::OPEN)
                ->exists();

            if (! $hasOpenFundingObligations && ! $hasOpenRepaymentObligations) {
                $lockedDebt->update(['status' => DebtStatusEnum::SETTLED]);
            }

            $amountPaid = (int) $obligation->allocations()->sum('amount');
            $remainingAfter = max(((int) $obligation->amount) - $amountPaid, 0);

            return [
                'debt_id' => (int) $lockedDebt->id,
                'borrower_id' => (int) $borrowerId,
                'member_id' => (int) $memberId,
                'amount' => (int) $amountMinor,
                'allocation' => [
                    'payment_id' => (int) ($allocationResult['payment_id'] ?? 0),
                    'idempotency_key' => $allocationResult['idempotency_key'] ?? $idempotencyKey,
                    'obligation_id' => (int) ($allocationResult['obligation_id'] ?? (int) $obligation->id),
                    'payer_id' => (int) ($allocationResult['payer_id'] ?? (int) $borrowerId),
                    'amount' => (int) ($allocationResult['amount'] ?? (int) $amountMinor),
                    'paid_at' => $allocationResult['paid_at'] ?? null,
                    'obligation_amount' => (int) ($allocationResult['obligation_amount'] ?? (int) $obligation->amount),
                    'obligation_amount_paid' => (int) ($allocationResult['obligation_amount_paid'] ?? $amountPaid),
                    'obligation_remaining' => (int) ($allocationResult['obligation_remaining'] ?? $remainingAfter),
                    'obligation_status' => (static function ($status): int {
                        if ($status instanceof ObligationStatusEnum) {
                            return $status->value;
                        }

                        return (int) $status;
                    })($allocationResult['obligation_status'] ?? $obligation->status),
                ],
                'debt_status' => ($lockedDebt->refresh()->status instanceof \BackedEnum)
                    ? $lockedDebt->status->value
                    : (int) $lockedDebt->status,
            ];
        });

        $this->applyScopeAutoNetting->execute($scopeType, $scopeId);

        return $result;
    }

}
