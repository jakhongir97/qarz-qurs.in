<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Support\OverdueBucket;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Illuminate\Support\Collection;

final readonly class ListGroupExpensesAction
{
    /** @return Collection<int, array<string, mixed>> */
    public function execute(Group $group, int $userId): Collection
    {
        $isMember = GroupMember::query()
            ->where('group_id', $group->id)
            ->where('user_id', $userId)
            ->whereNull('left_at')
            ->exists();

        if (! $isMember) {
            throw new DomainException('You are not a member of this group.', 403, 'group.not_member');
        }

        return Expense::query()
            ->where('scope_type', ScopeTypeEnum::GROUP->value)
            ->where('scope_id', (int) $group->id)
            ->latest('id')
            ->get([
                'id',
                'scope_type',
                'scope_id',
                'creator_id',
                'paid_by_user_id',
                'title',
                'note',
                'period',
                'due_date',
                'legalization_requested',
                'currency_code',
                'status',
                'split_type',
                'planned_amount',
                'bundle_id',
                'total_paid',
                'finalized_at',
                'settled_at',
                'created_at',
            ])
            ->map(static fn ($expense) => [
                'id' => (int) $expense->id,
                'scope_type' => $expense->scope_type instanceof \BackedEnum ? $expense->scope_type->value : (int) $expense->scope_type,
                'scope_id' => (int) $expense->scope_id,
                'creator_id' => (int) $expense->creator_id,
                'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                'title' => (string) $expense->title,
                'note' => $expense->note,
                'period' => $expense->period,
                'due_date' => $expense->due_date?->toDateString(),
                'legalization_requested' => (bool) $expense->legalization_requested,
                'overdue' => OverdueBucket::fromDueDate($expense->due_date, $expense->settled_at !== null),
                'currency_code' => $expense->currency_code->value,
                'status' => $expense->status instanceof \BackedEnum ? $expense->status->value : (int) $expense->status,
                'split_type' => $expense->split_type instanceof \BackedEnum ? $expense->split_type->value : (int) $expense->split_type,
                'bundle_id' => $expense->bundle_id !== null ? (int) $expense->bundle_id : null,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'total_paid' => Money::fromMinor((int) $expense->total_paid),
                'finalized_at' => $expense->finalized_at?->toIso8601String(),
                'settled_at' => $expense->settled_at?->toIso8601String(),
                'created_at' => $expense->created_at?->toIso8601String(),
            ])
            ->values();
    }
}
