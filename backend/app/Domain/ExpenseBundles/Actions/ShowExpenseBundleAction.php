<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Actions;

use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;

final class ShowExpenseBundleAction
{
    /**
     * Show a single expense bundle with its expenses.
     *
     * Rules:
     * - Bundle must belong to the group
     * - Requester must be an active group member
     *
     * @return array<string, mixed>
     */
    public function execute(Group $group, ExpenseBundle $bundle, int $userId): array
    {
        if ($bundle->group_id !== $group->id) {
            throw new DomainException(
                message: 'Expense bundle does not belong to this group.',
                status: 404,
                codeKey: 'expense_bundle.not_in_group'
            );
        }

        $isMember = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $userId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        $bundle->load(['expenses:id,bundle_id,scope_type,scope_id,creator_id,paid_by_user_id,title,period,currency_code,planned_amount,split_type,status,total_paid,created_at']);

        $totalsByCurrency = $bundle->expenses
            ->groupBy(static fn (Expense $expense): string => (string) $expense->currency_code->value)
            ->map(static fn ($expenses, string $currencyCode): array => [
                'currency_code' => $currencyCode,
                'total_planned_amount' => Money::fromMinor((int) $expenses->sum('planned_amount')),
                'total_paid' => Money::fromMinor((int) $expenses->sum('total_paid')),
            ])
            ->values()
            ->all();

        $singleCurrencyTotals = count($totalsByCurrency) === 1 ? $totalsByCurrency[0] : null;

        return [
            'id' => $bundle->id,
            'group_id' => $bundle->group_id,
            'creator_id' => $bundle->creator_id,
            'title' => $bundle->title,
            'note' => $bundle->note,
            'status' => $bundle->status->value,
            'finalized_at' => $bundle->finalized_at?->toIso8601String(),
            'settled_at' => $bundle->settled_at?->toIso8601String(),
            'created_at' => $bundle->created_at?->toIso8601String(),
            'expenses' => $bundle->expenses->map(static fn (Expense $expense) => [
                'id' => $expense->id,
                'bundle_id' => $expense->bundle_id,
                'scope_type' => $expense->scope_type instanceof \BackedEnum ? $expense->scope_type->value : (int) $expense->scope_type,
                'scope_id' => (int) $expense->scope_id,
                'creator_id' => $expense->creator_id,
                'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                'title' => $expense->title,
                'period' => $expense->period,
                'currency_code' => $expense->currency_code->value,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'split_type' => $expense->split_type->value,
                'status' => $expense->status->value,
                'total_paid' => Money::fromMinor((int) $expense->total_paid),
                'settled_at' => $expense->settled_at?->toIso8601String(),
                'created_at' => $expense->created_at?->toIso8601String(),
            ])->values()->all(),
            'summary' => [
                'expenses_count' => $bundle->expenses->count(),
                'total_planned_amount' => $singleCurrencyTotals['total_planned_amount'] ?? null,
                'total_paid' => $singleCurrencyTotals['total_paid'] ?? null,
                'totals_by_currency' => $totalsByCurrency,
            ],
        ];
    }
}
