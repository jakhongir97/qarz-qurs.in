<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Expenses\Models\ExpenseParticipant;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * Materialize obligations from an accepted expense share set (reimbursement model), scope-agnostic.
 *
 * Meaning:
 * - The expense paid_by_user_id is treated as the party who paid upfront.
 * - Accepted non-payer participants owe the payer their share (participant.share_amount).
 * - Pending/rejected participants do not create obligations.
 *
 * Scope:
 * - Works for GROUP and PAIR (Option A) using (scope_type, scope_id).
 * - No membership checks here; wrappers (Group/Pair) are responsible for access control.
 *
 * Rules:
 * - Expense must be finalized into an approval/materialization state.
 * - Expense must have participants.
 * - Each participant must have non-null share_amount.
 * - Creates one obligation per accepted non-payer participant (debtor).
 * - Idempotent: safe to call multiple times.
 */
final class CreateObligationsFromExpenseAction
{
    public function __construct(
        private readonly SyncUserBalanceTotalsAction $syncUserBalanceTotals,
        private readonly ApplyScopeAutoNettingAction $applyScopeAutoNetting,
    ) {
    }

    /**
     * @return array<string, mixed>
     *
     * @throws Throwable
     */
    public function execute(Expense $expense): array
    {
        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if (! in_array($expenseScopeType, [ScopeTypeEnum::GROUP->value, ScopeTypeEnum::PAIR->value], true)) {
            throw new DomainException(
                message: 'Expense has invalid scope type.',
                status: 422,
                codeKey: 'expense.invalid_scope_type'
            );
        }

        $this->assertCanMaterialize($expense->status);

        $creditorId = $this->resolvePaidByUserId($expense);
        if ($creditorId <= 0) {
            throw new DomainException(
                message: 'Expense paid-by user is invalid.',
                status: 422,
                codeKey: 'expense.paid_by_user_invalid'
            );
        }

        // Load participants (prefer already eager-loaded, but ensure available)
        $participants = $expense->relationLoaded('participants')
            ? $expense->participants
            : $expense->participants()->get();

        if ($participants->isEmpty()) {
            throw new DomainException(
                message: 'Expense must have participants.',
                status: 422,
                codeKey: 'expense.participants_required'
            );
        }

        // Validate shares
        foreach ($participants as $participant) {
            if ($participant->share_amount === null) {
                throw new DomainException(
                    message: 'Expense shares must be finalized before obligations can be created.',
                    status: 409,
                    codeKey: 'expense.shares_not_finalized'
                );
            }
        }

        $result = DB::transaction(function () use ($expense, $expenseScopeType, $creditorId): array {
            /** @var Expense $locked */
            $locked = Expense::query()
                ->whereKey($expense->id)
                ->lockForUpdate()
                ->firstOrFail();

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($lockedScopeType !== $expenseScopeType || (int) $locked->scope_id !== (int) $expense->scope_id) {
                throw new DomainException(
                    message: 'Expense does not belong to this scope.',
                    status: 404,
                    codeKey: 'expense.not_in_scope'
                );
            }

            $this->assertCanMaterialize($locked->status);

            $creditorId = $this->resolvePaidByUserId($locked);
            if ($creditorId <= 0) {
                throw new DomainException(
                    message: 'Expense paid-by user is invalid.',
                    status: 422,
                    codeKey: 'expense.paid_by_user_invalid'
                );
            }

            $participants = $locked->participants()->lockForUpdate()->get();
            if ($participants->isEmpty()) {
                throw new DomainException(
                    message: 'Expense must have participants.',
                    status: 422,
                    codeKey: 'expense.participants_required'
                );
            }

            foreach ($participants as $participant) {
                if ($participant->share_amount === null) {
                    throw new DomainException(
                        message: 'Expense shares must be finalized before obligations can be created.',
                        status: 409,
                        codeKey: 'expense.shares_not_finalized'
                    );
                }
            }

            $locked->status = $this->resolveApprovalStatus($participants, $creditorId);
            $locked->save();

            $existing = Obligation::query()
                ->where('scope_type', $lockedScopeType)
                ->where('scope_id', (int) $locked->scope_id)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
                ->where('source_id', (int) $locked->id)
                ->where('creditor_id', (int) $creditorId)
                ->lockForUpdate()
                ->get();

            $existingIds = $existing->pluck('id')->all();
            $allocatedLookup = [];
            if ($existingIds !== []) {
                $allocatedLookup = array_flip(
                    ObligationPaymentAllocation::query()
                        ->whereIn('obligation_id', $existingIds)
                        ->select('obligation_id')
                        ->distinct()
                        ->pluck('obligation_id')
                        ->map(static fn (mixed $id): int => (int) $id)
                        ->all()
                );
            }

            $existingByDebtorId = $existing->keyBy(static fn (Obligation $row): int => (int) $row->debtor_id);
            $obligations = [];
            $expectedDebtorIds = [];
            $affectedUserIds = [$creditorId];

            foreach ($existing as $row) {
                $affectedUserIds[] = (int) $row->creditor_id;
                $affectedUserIds[] = (int) $row->debtor_id;
            }

            foreach ($participants as $participant) {
                $debtorId = (int) $participant->user_id;
                $affectedUserIds[] = $debtorId;

                // Skip payer: they are the creditor/upfront payer.
                if ($debtorId === $creditorId) {
                    continue;
                }

                // Bundled expenses are approved individually but materialized only at bundle finalization.
                if ($locked->bundle_id !== null) {
                    continue;
                }

                if ($participant->status !== ExpenseParticipantStatusEnum::ACCEPTED) {
                    continue;
                }

                $amount = (int) $participant->share_amount;
                if ($amount <= 0) {
                    throw new DomainException(
                        message: 'Participant share amount must be greater than zero.',
                        status: 422,
                        codeKey: 'expense.share_amount_invalid'
                    );
                }

                $expectedDebtorIds[] = $debtorId;

                /** @var Obligation|null $obligation */
                $obligation = $existingByDebtorId->get($debtorId);
                if ($obligation instanceof Obligation) {
                    $hasAllocations = array_key_exists((int) $obligation->id, $allocatedLookup);

                    if (
                        $hasAllocations
                        && (
                            (int) $obligation->amount !== $amount
                            || (string) $obligation->currency_code->value !== (string) $locked->currency_code->value
                        )
                    ) {
                        throw new DomainException(
                            message: 'Cannot change an accepted expense obligation after payments exist.',
                            status: 409,
                            codeKey: 'expense.obligations_locked_by_payments'
                        );
                    }

                    if (! $hasAllocations) {
                        $obligation->forceFill([
                            'amount' => $amount,
                            'currency_code' => $locked->currency_code,
                            'status' => ObligationStatusEnum::OPEN,
                            'settled_at' => null,
                        ])->save();
                    }
                } else {
                    /** @var Obligation $obligation */
                    $obligation = Obligation::query()->create([
                        'scope_type' => $lockedScopeType,
                        'scope_id' => (int) $locked->scope_id,
                        'source_type' => ObligationSourceTypeEnum::EXPENSE,
                        'source_id' => (int) $locked->id,
                        'creditor_id' => $creditorId,
                        'debtor_id' => $debtorId,
                        'amount' => $amount,
                        'currency_code' => $locked->currency_code,
                        'status' => ObligationStatusEnum::OPEN,
                        'settled_at' => null,
                    ]);
                }

                $obligations[] = [
                    'obligation_id' => (int) $obligation->id,
                    'debtor_id' => $debtorId,
                    'creditor_id' => $creditorId,
                    'currency_code' => (string) $obligation->currency_code->value,
                    'amount' => $amount,
                    'status' => (int) $obligation->statusEnum()->value,
                ];
            }

            foreach ($existing as $row) {
                if (in_array((int) $row->debtor_id, $expectedDebtorIds, true)) {
                    continue;
                }

                if (array_key_exists((int) $row->id, $allocatedLookup)) {
                    throw new DomainException(
                        message: 'Cannot remove an expense obligation after payments exist.',
                        status: 409,
                        codeKey: 'expense.obligations_locked_by_payments'
                    );
                }

                $row->delete();
            }

            $this->syncUserBalanceTotals->execute($affectedUserIds);

            return [
                'expense_id' => (int) $locked->id,
                'scope_type' => (int) $lockedScopeType,
                'scope_id' => (int) $locked->scope_id,
                'creditor_id' => $creditorId,
                'status' => (int) $locked->status->value,
                'created_count' => count($obligations),
                'obligations' => $obligations,
            ];
        });

        if (in_array($expenseScopeType, [ScopeTypeEnum::PAIR->value, ScopeTypeEnum::GROUP->value], true)) {
            $this->applyScopeAutoNetting->execute(
                scopeType: ScopeTypeEnum::from($expenseScopeType),
                scopeId: (int) $expense->scope_id,
            );
        }

        return $result;
    }

    private function assertCanMaterialize(ExpenseStatusEnum $status): void
    {
        if (! in_array($status, [
            ExpenseStatusEnum::ACTIVE,
            ExpenseStatusEnum::APPROVAL_PENDING,
            ExpenseStatusEnum::PARTIALLY_ACCEPTED,
            ExpenseStatusEnum::REJECTED,
        ], true)) {
            throw new DomainException(
                message: 'Expense must be finalized before obligations can be created.',
                status: 409,
                codeKey: 'expense.not_finalized'
            );
        }
    }

    /**
     * @param iterable<int, ExpenseParticipant> $participants
     */
    private function resolvePaidByUserId(Expense $expense): int
    {
        return (int) ($expense->paid_by_user_id ?: $expense->creator_id);
    }

    private function resolveApprovalStatus(iterable $participants, int $paidByUserId): ExpenseStatusEnum
    {
        $accepted = 0;
        $pending = 0;
        $rejected = 0;
        $total = 0;

        foreach ($participants as $participant) {
            if ((int) $participant->user_id === $paidByUserId) {
                continue;
            }

            $total++;

            match ($participant->status) {
                ExpenseParticipantStatusEnum::ACCEPTED => $accepted++,
                ExpenseParticipantStatusEnum::REJECTED => $rejected++,
                default => $pending++,
            };
        }

        if ($total === 0) {
            return ExpenseStatusEnum::ACTIVE;
        }

        if ($accepted > 0 && $pending === 0 && $rejected === 0) {
            return ExpenseStatusEnum::ACTIVE;
        }

        if ($accepted > 0) {
            return ExpenseStatusEnum::PARTIALLY_ACCEPTED;
        }

        if ($pending > 0) {
            return ExpenseStatusEnum::APPROVAL_PENDING;
        }

        return ExpenseStatusEnum::REJECTED;
    }
}
