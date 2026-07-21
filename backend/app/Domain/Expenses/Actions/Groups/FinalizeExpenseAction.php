<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\FinalizeExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Actions\CreateObligationsFromExpenseAction;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Throwable;

final readonly class FinalizeExpenseAction
{
    public function __construct(
        private FinalizeExpenseCoreAction $core,
        private CreateObligationsFromExpenseAction $createObligationsFromExpenseAction,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {}

    /**
     * Finalize a DRAFT expense:
     * - validate membership and ownership
     * - compute shares (EQUAL) or validate shares (CUSTOM)
     * - move the expense into participant approval
     * - materialize obligations only for already accepted participants
     *
     * @return array<string, mixed>
     *
     * @throws Throwable
     */
    public function execute(
        Group $group,
        Expense $expense,
        int $userId,
    ): array {
        // Scope ownership check (Option A)
        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== ScopeTypeEnum::GROUP->value || (int) $expense->scope_id !== (int) $group->id) {
            throw new DomainException(
                message: 'Expense does not belong to this group.',
                status: 404,
                codeKey: 'expense.not_in_group'
            );
        }

        // Membership check remains GROUP-specific
        $isMember = $group->members()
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

        // Delegate to core: locks + validates creator + draft + computes/persists shares + finalizes fields
        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            expense: $expense,
            actorId: (int) $userId,
        );

        /** @var Expense $finalized */
        $finalized = $result['expense'];
        $shares = $result['shares'];

        $obligationsResult = [];
        if ($finalized->bundle_id === null) {
            $obligationsResult = $this->createObligationsFromExpenseAction->execute(
                expense: $finalized,
            );
            $finalized = $finalized->refresh();
        }

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: (int) $userId,
            type: 'expense.finalized',
            entityType: 'expense',
            entityId: (int) $finalized->id,
            payload: [
                'status' => (int) $finalized->status->value,
                'split_type' => (int) $finalized->split_type->value,
                'currency_code' => (string) $finalized->currency_code->value,
                'planned_amount' => Money::fromMinor((int) $finalized->planned_amount),
                'bundle_id' => $finalized->bundle_id === null ? null : (int) $finalized->bundle_id,
            ],
        );

        $obligationsPayload = $obligationsResult;
        if (isset($obligationsPayload['obligations']) && is_array($obligationsPayload['obligations'])) {
            $obligationsPayload['obligations'] = collect($obligationsPayload['obligations'])
                ->map(static fn (array $row): array => [
                    ...$row,
                    'amount' => isset($row['amount']) ? Money::fromMinor((int) $row['amount']) : null,
                ])
                ->values()
                ->all();
        }

        return [
            'id' => (int) $finalized->id,
            'status' => $finalized->status->value,
            'period' => $finalized->period,
            'due_date' => $finalized->due_date?->toDateString(),
            'legalization_requested' => (bool) $finalized->legalization_requested,
            'split_type' => $finalized->split_type->value,
            'currency_code' => (string) $finalized->currency_code->value,
            'planned_amount' => Money::fromMinor((int) $finalized->planned_amount),
            'paid_by_user_id' => (int) $finalized->paid_by_user_id,
            'total_paid' => Money::fromMinor((int) $finalized->total_paid),
            'finalized_at' => $finalized->finalized_at?->toIso8601String(),
            'shares' => collect($shares)
                ->map(fn (int $shareAmount, int $uid) => [
                    'user_id' => (int) $uid,
                    'share_amount' => Money::fromMinor($shareAmount),
                ])
                ->values(),
            'obligations' => $obligationsPayload,
        ];
    }
}
