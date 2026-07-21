<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Actions\AllocateObligationPaymentCoreAction;
use App\Domain\Obligations\Actions\ApplyScopeAutoNettingAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class AddExpensePaymentCoreAction
{
    public function __construct(
        private AllocateObligationPaymentCoreAction $allocatePaymentCore,
        private ApplyScopeAutoNettingAction $applyScopeAutoNetting,
    ) {
    }

    /**
     * Add a payment to an accepted expense obligation.
     *
     * Core rules:
     * - Works for GROUP and PAIR via (scope_type, scope_id)
     * - No membership checks here (wrappers must do that)
     * - Expense must be ACTIVE or PARTIALLY_ACCEPTED
     * - Amount must be positive
     * - Allocates payment to the payer's own open obligation for this expense (debtor = payer)
     * - Auto-sets expense to SETTLED when all obligations for this expense are settled
     *
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Expense $expense,
        int $payerId,
        int $amount,
        ?string $idempotencyKey = null,
    ): array {
        $this->assertPositiveAmount($amount);
        $this->assertExpensePayable($scopeType, $scopeId, $expense);

        $result = DB::transaction(function () use ($scopeType, $scopeId, $expense, $payerId, $amount, $idempotencyKey): array {
            /** @var Expense $expense */
            $expense = Expense::query()
                ->whereKey($expense->id)
                ->lockForUpdate()
                ->firstOrFail();

            $this->assertExpensePayable($scopeType, $scopeId, $expense);

            $creditorId = (int) ($expense->paid_by_user_id ?: $expense->creator_id);

            // Find payer's open obligation for this expense (paid-by user is creditor, payer is debtor)
            /** @var Obligation|null $obligation */
            $obligation = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
                ->where('source_id', (int) $expense->id)
                ->where('creditor_id', $creditorId)
                ->where('debtor_id', (int) $payerId)
                ->lockForUpdate()
                ->first();

            if (! $obligation instanceof Obligation) {
                throw new DomainException(
                    message: 'No payable obligation found for this expense and payer.',
                    status: 404,
                    codeKey: 'expense.obligation_not_found'
                );
            }

            $payment = $this->allocatePaymentCore->execute(
                scopeType: $scopeType,
                scopeId: (int) $scopeId,
                obligationId: $obligation->id,
                payerId: (int) $payerId,
                amountMinor: (int) $amount,
                idempotencyKey: $idempotencyKey,
            );

            // Auto-settle expense when all obligations for this expense are settled
            $hasOpen = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', (int) $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
                ->where('source_id', (int) $expense->id)
                ->where('status', ObligationStatusEnum::OPEN->value)
                ->exists();

            $hasUnacceptedParticipants = $expense->participants()
                ->where('user_id', '!=', $creditorId)
                ->where('status', '!=', ExpenseParticipantStatusEnum::ACCEPTED->value)
                ->exists();

            if (! $hasOpen && ! $hasUnacceptedParticipants) {
                $expense->status = ExpenseStatusEnum::SETTLED;
                $expense->save();
            }

            return [
                'expense_id' => (int) $expense->id,
                'scope_type' => (int) $scopeType->value,
                'scope_id' => (int) $scopeId,
                'payer_id' => (int) $payerId,
                'amount' => (int) $amount,
                'planned_amount' => (int) $expense->planned_amount,
                'payment' => $payment,
                'expense_status' => $expense->status instanceof \BackedEnum ? $expense->status->value : (int) $expense->status,
            ];
        });

        $this->applyScopeAutoNetting->execute($scopeType, $scopeId);

        return $result;
    }

    private function assertPositiveAmount(int $amount): void
    {
        if ($amount <= 0) {
            throw new DomainException(
                message: 'Payment amount must be greater than zero.',
                status: 422,
                codeKey: 'expense.payment_amount_invalid'
            );
        }
    }

    private function assertExpensePayable(ScopeTypeEnum $scopeType, int $scopeId, Expense $expense): void
    {
        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== $scopeType->value || (int) $expense->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Expense does not belong to this scope.',
                status: 404,
                codeKey: 'expense.not_in_scope'
            );
        }

        if (! in_array($expense->status, [ExpenseStatusEnum::ACTIVE, ExpenseStatusEnum::PARTIALLY_ACCEPTED], true)) {
            throw new DomainException(
                message: 'Payments are allowed only for payable expenses.',
                status: 409,
                codeKey: 'expense.not_payable'
            );
        }

        if ((int) $expense->planned_amount <= 0) {
            throw new DomainException(
                message: 'Expense planned amount must be greater than zero.',
                status: 422,
                codeKey: 'expense.planned_amount_required'
            );
        }
    }
}
