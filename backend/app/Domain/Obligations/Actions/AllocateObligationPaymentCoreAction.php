<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\ObligationConsolidations\Models\ObligationConsolidationProposal;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class AllocateObligationPaymentCoreAction
{
    public function __construct(
        private RecalculateObligationStateAction $recalculateObligationState,
        private SyncUserBalanceTotalsAction $syncUserBalanceTotals,
    ) {
    }

    /**
     * Scope-agnostic core allocator.
     *
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $obligationId,
        int $payerId,
        int $amountMinor,
        ?Carbon $paidAt = null,
        ?string $idempotencyKey = null,
    ): array {
        if ($amountMinor <= 0) {
            throw new DomainException(
                message: 'Payment amount must be greater than zero.',
                status: 422,
                codeKey: 'obligation.payment_amount_invalid'
            );
        }

        return DB::transaction(function () use ($scopeType, $scopeId, $obligationId, $payerId, $amountMinor, $paidAt, $idempotencyKey): array {
            // Idempotency is optional. We only enforce it when a client-provided key is present.
            $idempotencyKey = $idempotencyKey !== null && $idempotencyKey !== ''
                ? $idempotencyKey
                : null;

            if ($idempotencyKey !== null) {
                $existingPayment = ObligationPayment::query()
                    ->where('scope_type', $scopeType->value)
                    ->where('scope_id', $scopeId)
                    ->where('payer_id', $payerId)
                    ->where('idempotency_key', $idempotencyKey)
                    ->lockForUpdate()
                    ->first();

                if ($existingPayment !== null) {
                    $existingAllocation = ObligationPaymentAllocation::query()
                        ->where('payment_id', $existingPayment->id)
                        ->where('obligation_id', $obligationId)
                        ->first();

                    if ($existingAllocation === null) {
                        throw new DomainException(
                            message: 'Idempotency key was already used for a different payment allocation.',
                            status: 409,
                            codeKey: 'obligation.idempotency_key_reused'
                        );
                    }

                    /** @var Obligation $obligation */
                    $obligation = Obligation::query()->whereKey($obligationId)->firstOrFail();

                    return $this->formatAllocationResult(
                        payment: $existingPayment,
                        obligation: $obligation,
                        amountMinor: (int) $existingAllocation->amount,
                    );
                }
            }

            $payment = ObligationPayment::create([
                'scope_type' => $scopeType->value,
                'scope_id' => $scopeId,
                'payer_id' => $payerId,
                'amount' => $amountMinor,
                'paid_at' => $paidAt ?? now(),
                'idempotency_key' => $idempotencyKey,
            ]);

            return $this->allocateExistingPayment(
                payment: $payment,
                scopeType: $scopeType,
                scopeId: $scopeId,
                obligationId: $obligationId,
                payerId: $payerId,
                amountMinor: $amountMinor,
            );
        }, 3);
    }

    /**
     * Allocate part of an already-created payment row to one obligation.
     *
     * This lets higher-level payment flows model one user payment with many
     * allocation rows while still reusing the obligation validation/state logic.
     *
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function allocateExistingPayment(
        ObligationPayment $payment,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $obligationId,
        int $payerId,
        int $amountMinor,
    ): array {
        if ($amountMinor <= 0) {
            throw new DomainException(
                message: 'Payment amount must be greater than zero.',
                status: 422,
                codeKey: 'obligation.payment_amount_invalid'
            );
        }

        return DB::transaction(function () use ($payment, $scopeType, $scopeId, $obligationId, $payerId, $amountMinor): array {
            /** @var ObligationPayment $lockedPayment */
            $lockedPayment = ObligationPayment::query()
                ->whereKey((int) $payment->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ((int) $lockedPayment->scope_type !== $scopeType->value
                || (int) $lockedPayment->scope_id !== $scopeId
                || (int) $lockedPayment->payer_id !== $payerId) {
                throw new DomainException(
                    message: 'Payment does not belong to this scope or payer.',
                    status: 404,
                    codeKey: 'obligation.payment_not_in_scope'
                );
            }

            return $this->allocatePaymentToObligation(
                payment: $lockedPayment,
                scopeType: $scopeType,
                scopeId: $scopeId,
                obligationId: $obligationId,
                amountMinor: $amountMinor,
            );
        });
    }

    /**
     * Lock source parents in a stable order before any child obligation lock.
     *
     * @param  array<int,int>  $obligationIds
     */
    public function lockParentSourcesForObligations(array $obligationIds): void
    {
        $obligationIds = array_values(array_unique(array_filter(
            array_map(static fn (mixed $id): int => (int) $id, $obligationIds),
            static fn (int $id): bool => $id > 0,
        )));

        if ($obligationIds === []) {
            return;
        }

        $sourceIdsByType = Obligation::query()
            ->whereIn('id', $obligationIds)
            ->orderBy('source_type')
            ->orderBy('source_id')
            ->get(['source_type', 'source_id'])
            ->groupBy(static fn (Obligation $obligation): int => $obligation->source_type->value)
            ->map(static fn ($obligations): array => $obligations
                ->pluck('source_id')
                ->map(static fn (mixed $id): int => (int) $id)
                ->unique()
                ->sort()
                ->values()
                ->all());

        foreach (ObligationSourceTypeEnum::cases() as $sourceType) {
            $sourceIds = $sourceIdsByType->get($sourceType->value, []);
            if ($sourceIds === []) {
                continue;
            }

            match ($sourceType) {
                ObligationSourceTypeEnum::DEBT => Debt::query()->whereIn('id', $sourceIds)->orderBy('id')->lockForUpdate()->get(),
                ObligationSourceTypeEnum::EXPENSE => Expense::query()->whereIn('id', $sourceIds)->orderBy('id')->lockForUpdate()->get(),
                ObligationSourceTypeEnum::EXPENSE_BUNDLE => ExpenseBundle::query()->whereIn('id', $sourceIds)->orderBy('id')->lockForUpdate()->get(),
                ObligationSourceTypeEnum::BORROW_REQUEST => BorrowRequest::query()->whereIn('id', $sourceIds)->orderBy('id')->lockForUpdate()->get(),
                ObligationSourceTypeEnum::CONSOLIDATION => ObligationConsolidationProposal::query()->whereIn('id', $sourceIds)->orderBy('id')->lockForUpdate()->get(),
            };
        }
    }

    /**
     * @return array<string, mixed>
     */
    private function allocatePaymentToObligation(
        ObligationPayment $payment,
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $obligationId,
        int $amountMinor,
    ): array {
        /** @var Obligation $obligationSnapshot */
        $obligationSnapshot = Obligation::query()
            ->whereKey($obligationId)
            ->firstOrFail();

        if (($obligationSnapshot->scope_type instanceof \BackedEnum ? $obligationSnapshot->scope_type->value : (int) $obligationSnapshot->scope_type) !== $scopeType->value
            || (int) $obligationSnapshot->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Obligation does not belong to this scope.',
                status: 404,
                codeKey: 'obligation.not_in_scope'
            );
        }

        // Parent-before-child ordering serializes sibling settlements for one source.
        $this->lockParentSourcesForObligations([(int) $obligationSnapshot->id]);

        /** @var Obligation $obligation */
        $obligation = Obligation::query()
            ->whereKey($obligationId)
            ->lockForUpdate()
            ->firstOrFail();

        if (($obligation->scope_type instanceof \BackedEnum ? $obligation->scope_type->value : (int) $obligation->scope_type) !== $scopeType->value
            || (int) $obligation->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Obligation does not belong to this scope.',
                status: 404,
                codeKey: 'obligation.not_in_scope'
            );
        }

        $existingAllocation = ObligationPaymentAllocation::query()
            ->where('payment_id', (int) $payment->id)
            ->where('obligation_id', (int) $obligation->id)
            ->first();

        if ($existingAllocation !== null) {
            return $this->formatAllocationResult(
                payment: $payment,
                obligation: $obligation,
                amountMinor: (int) $existingAllocation->amount,
            );
        }

        if ($obligation->status !== ObligationStatusEnum::OPEN) {
            throw new DomainException(
                message: 'Payments are allowed only for open obligations.',
                status: 409,
                codeKey: 'obligation.not_payable'
            );
        }

        $allocatedOnPayment = (int) $payment->allocations()->sum('amount');
        if ($allocatedOnPayment + $amountMinor > (int) $payment->amount) {
            throw new DomainException(
                message: 'Payment allocations exceed payment amount.',
                status: 409,
                codeKey: 'obligation.payment_allocation_exceeds_payment'
            );
        }

        $remaining = (int) $obligation->remainingAmount();
        if ($remaining <= 0) {
            throw new DomainException(
                message: 'Obligation is already covered.',
                status: 409,
                codeKey: 'obligation.already_settled'
            );
        }

        if ($amountMinor > $remaining) {
            throw new DomainException(
                message: 'Payment amount exceeds remaining obligation amount.',
                status: 422,
                codeKey: 'obligation.payment_exceeds_remaining'
            );
        }

        ObligationPaymentAllocation::create([
            'payment_id' => $payment->id,
            'obligation_id' => $obligation->id,
            'amount' => $amountMinor,
        ]);

        $obligation = $this->recalculateObligationState->execute($obligation);
        $this->afterObligationRecalculated($obligation);
        $this->syncBalancesForObligation($obligation);

        return $this->formatAllocationResult(
            payment: $payment,
            obligation: $obligation,
            amountMinor: $amountMinor,
        );
    }

    /**
     * @return array<string, mixed>
     */
    private function formatAllocationResult(
        ObligationPayment $payment,
        Obligation $obligation,
        int $amountMinor,
    ): array {
        return [
            'payment_id' => (int) $payment->id,
            'obligation_id' => (int) $obligation->id,
            'payer_id' => (int) $payment->payer_id,
            'amount' => $amountMinor,
            'paid_at' => $payment->paid_at?->toIso8601String(),
            'idempotency_key' => $payment->idempotency_key,
            'obligation_amount' => (int) $obligation->amount,
            'obligation_amount_paid' => (int) $obligation->allocations()->sum('amount'),
            'obligation_remaining' => (int) $obligation->remainingAmount(),
            'obligation_status' => $obligation->status,
        ];
    }

    private function afterObligationRecalculated(Obligation $obligation): void
    {
        if ($obligation->status !== ObligationStatusEnum::SETTLED) {
            return;
        }

        if ($obligation->source_type === ObligationSourceTypeEnum::DEBT) {
            $this->maybeCreateRepayObligationForSettledDebtCollection($obligation);
            $this->maybeSettleDebtIfComplete($obligation);
            return;
        }

        if ($obligation->source_type === ObligationSourceTypeEnum::EXPENSE) {
            $this->maybeSettleExpenseIfComplete($obligation);
            return;
        }

        if ($obligation->source_type === ObligationSourceTypeEnum::EXPENSE_BUNDLE) {
            $this->maybeSettleBundleIfComplete($obligation);
            return;
        }

        if ($obligation->source_type === ObligationSourceTypeEnum::BORROW_REQUEST) {
            $this->maybeSettleBorrowRequestIfComplete($obligation);
        }
    }

    private function maybeCreateRepayObligationForSettledDebtCollection(Obligation $settledObligation): void
    {
        /** @var Debt|null $debt */
        $debt = Debt::query()->find((int) $settledObligation->source_id);
        if (! $debt instanceof Debt) {
            return;
        }

        if ($debt->mode !== DebtModeEnum::REPAY_EXACT) {
            return;
        }

        // Collection obligation shape: participant (debtor) -> borrower (creditor)
        if ((int) $settledObligation->creditor_id !== (int) $debt->borrower_id) {
            return;
        }

        $participantId = (int) $settledObligation->debtor_id;
        $borrowerId = (int) $debt->borrower_id;

        if ($participantId <= 0 || $borrowerId <= 0 || $participantId === $borrowerId) {
            return;
        }

        // Repay obligation: borrower becomes debtor, participant becomes creditor.
        Obligation::query()->updateOrCreate(
            [
                'scope_type' => ($debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type),
                'scope_id' => (int) $debt->scope_id,
                'source_type' => ObligationSourceTypeEnum::DEBT,
                'source_id' => (int) $debt->id,
                'creditor_id' => $participantId,
                'debtor_id' => $borrowerId,
            ],
            [
                // Repay EXACT for this participant = what was collected from this participant
                'amount' => (int) $settledObligation->amount,
                'currency_code' => $settledObligation->currency_code,
                'status' => ObligationStatusEnum::OPEN,
                'settled_at' => null,
            ]
        );
    }

    private function maybeSettleDebtIfComplete(Obligation $anyDebtObligation): void
    {
        /** @var Debt|null $debt */
        $debt = Debt::query()
            ->lockForUpdate()
            ->find((int) $anyDebtObligation->source_id);
        if (! $debt instanceof Debt) {
            return;
        }

        if ($this->hasUnsettledSourceObligations(
            sourceType: ObligationSourceTypeEnum::DEBT,
            sourceId: (int) $debt->id,
        )) {
            return;
        }

        $hasUnacceptedParticipants = $debt->participants()
            ->orderBy('id')
            ->lockForUpdate()
            ->get(['debt_participants.id', 'debt_participants.status'])
            ->contains(static fn ($participant): bool => ! in_array($participant->status, [
                DebtParticipantStatusEnum::ACCEPTED,
                DebtParticipantStatusEnum::FULFILLED,
            ], true));

        if ($hasUnacceptedParticipants) {
            return;
        }

        if ($debt->status !== DebtStatusEnum::SETTLED) {
            $debt->status = DebtStatusEnum::SETTLED;
            $debt->settled_at ??= now();
            $debt->save();
        }
    }

    private function maybeSettleExpenseIfComplete(Obligation $anyExpenseObligation): void
    {
        /** @var Expense|null $expense */
        $expense = Expense::query()
            ->lockForUpdate()
            ->find((int) $anyExpenseObligation->source_id);
        if (! $expense instanceof Expense) {
            return;
        }

        if ($this->hasUnsettledSourceObligations(
            sourceType: ObligationSourceTypeEnum::EXPENSE,
            sourceId: (int) $expense->id,
        )) {
            return;
        }

        $paidByUserId = (int) ($expense->paid_by_user_id ?: $expense->creator_id);

        $hasUnacceptedParticipants = $expense->participants()
            ->where('user_id', '!=', $paidByUserId)
            ->orderBy('id')
            ->lockForUpdate()
            ->get(['expense_participants.id', 'expense_participants.status'])
            ->contains(static fn ($participant): bool => $participant->status !== ExpenseParticipantStatusEnum::ACCEPTED);

        if ($hasUnacceptedParticipants) {
            return;
        }

        if ($expense->status !== ExpenseStatusEnum::SETTLED) {
            $expense->status = ExpenseStatusEnum::SETTLED;
            $expense->settled_at ??= now();
            $expense->save();
        }
    }

    private function maybeSettleBundleIfComplete(Obligation $anyBundleObligation): void
    {
        /** @var ExpenseBundle|null $bundle */
        $bundle = ExpenseBundle::query()
            ->lockForUpdate()
            ->find((int) $anyBundleObligation->source_id);
        if (! $bundle instanceof ExpenseBundle) {
            return;
        }

        if ($this->hasUnsettledSourceObligations(
            sourceType: ObligationSourceTypeEnum::EXPENSE_BUNDLE,
            sourceId: (int) $bundle->id,
        )) {
            return;
        }

        if ($bundle->status !== ExpenseBundleStatusEnum::SETTLED) {
            $bundle->status = ExpenseBundleStatusEnum::SETTLED;
            $bundle->settled_at ??= now();
            $bundle->save();
        }
    }

    private function maybeSettleBorrowRequestIfComplete(Obligation $anyBorrowRequestObligation): void
    {
        /** @var BorrowRequest|null $borrowRequest */
        $borrowRequest = BorrowRequest::query()
            ->lockForUpdate()
            ->find((int) $anyBorrowRequestObligation->source_id);
        if (! $borrowRequest instanceof BorrowRequest) {
            return;
        }

        if ($this->hasUnsettledSourceObligations(
            sourceType: ObligationSourceTypeEnum::BORROW_REQUEST,
            sourceId: (int) $borrowRequest->id,
        )) {
            return;
        }

        if ($borrowRequest->status !== BorrowRequestStatusEnum::SETTLED) {
            $borrowRequest->status = BorrowRequestStatusEnum::SETTLED;
            $borrowRequest->settled_at ??= now();
            $borrowRequest->save();
        }
    }

    private function hasUnsettledSourceObligations(
        ObligationSourceTypeEnum $sourceType,
        int $sourceId,
    ): bool {
        return Obligation::query()
            ->where('source_type', $sourceType->value)
            ->where('source_id', $sourceId)
            ->orderBy('id')
            ->lockForUpdate()
            ->get(['id', 'status'])
            ->contains(static fn (Obligation $obligation): bool => $obligation->status !== ObligationStatusEnum::SETTLED);
    }

    private function syncBalancesForObligation(Obligation $obligation): void
    {
        $this->syncUserBalanceTotals->execute([
            (int) $obligation->debtor_id,
            (int) $obligation->creditor_id,
        ]);
    }
}
