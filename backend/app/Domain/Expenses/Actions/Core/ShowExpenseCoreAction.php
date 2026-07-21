<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Actions\BuildObligationAcceptanceDocumentAction;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;

final class ShowExpenseCoreAction
{
    public function __construct(
        private readonly BuildObligationAcceptanceDocumentAction $buildAcceptanceDocument,
    ) {}

    /** @return array<string, mixed> */
    public function execute(ScopeTypeEnum $scopeType, int $scopeId, Expense $expense, ?int $actorId = null): array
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

        $expense->load([
            'participants.user',
            'obligations.allocations',
        ]);

        // IMPORTANT: Obligation has NO amount_paid column. Paid is sum(allocations.amount).
        $totalPaid = 0;
        $remainingTotal = 0;

        foreach ($expense->obligations as $o) {
            $paid = (int) $o->allocations->sum('amount');
            $remaining = max(0, (int) $o->amount - $paid);

            $totalPaid += $paid;
            $remainingTotal += $remaining;
        }

        $actorParticipant = $actorId === null
            ? null
            : $expense->participants->first(static fn ($p): bool => (int) $p->user_id === $actorId);
        $acceptanceDocument = $actorParticipant !== null
            && $actorParticipant->status === ExpenseParticipantStatusEnum::PENDING
            ? $this->buildAcceptanceDocument->forExpense($expense, $actorId)
            : null;
        $settled = $expense->settled_at !== null;

        return [
            'id' => (int) $expense->id,
            'scope_type' => $scopeType->value,
            'scope_id' => (int) $scopeId,

            'creator_id' => (int) $expense->creator_id,
            'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
            'title' => (string) $expense->title,
            'note' => $expense->note,
            'period' => $expense->period,
            'due_date' => $expense->due_date?->toDateString(),
            'legalization_requested' => (bool) $expense->legalization_requested,
            'overdue' => OverdueBucket::fromDueDate($expense->due_date, $settled),
            'currency_code' => (string) $expense->currency_code->value,
            'status' => $expense->status->value,
            'split_type' => $expense->split_type->value,
            'bundle_id' => $expense->bundle_id,
            'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
            'total_paid' => Money::fromMinor($totalPaid),
            'remaining_amount' => Money::fromMinor($remainingTotal),
            'finalized_at' => $expense->finalized_at?->toIso8601String(),
            'settled_at' => $expense->settled_at?->toIso8601String(),
            'created_at' => $expense->created_at?->toIso8601String(),
            'acceptance_document' => $acceptanceDocument,

            'participants' => $expense->participants->map(static fn ($p) => [
                'user_id' => (int) $p->user_id,
                'full_name' => (string) ($p->user?->full_name ?? ''),
                'share_amount' => $p->share_amount === null ? null : Money::fromMinor((int) $p->share_amount),
                'status' => (int) $p->status->value,
                'status_label' => $p->status->label(),
            ])->values()->all(),

            'obligations' => $expense->obligations->map(static fn ($o) => [
                'id' => (int) $o->id,
                'creditor_id' => (int) $o->creditor_id,
                'debtor_id' => (int) $o->debtor_id,
                'currency_code' => (string) $o->currency_code->value,
                'amount' => Money::fromMinor((int) $o->amount),
                'amount_paid' => Money::fromMinor((int) $o->allocations->sum('amount')),
                'remaining_amount' => Money::fromMinor((int) $o->remainingAmount()),
                'status' => $o->statusEnum()->value,
            ])->values()->all(),
        ];
    }
}
