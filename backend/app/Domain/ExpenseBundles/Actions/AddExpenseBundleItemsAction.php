<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Actions;

use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Groups\Models\GroupMember;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Payments\Support\ActiveCashPaymentRequestQuery;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class AddExpenseBundleItemsAction
{
    public function __construct(
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private SyncUserBalanceTotalsAction $syncUserBalanceTotals,
    ) {
    }

    /**
     * @param Group $group
     * @param ExpenseBundle $bundle
     * @param int $userId
     * @param int[] $expenseIds
     * @return array
     * @throws Throwable
     */
    public function execute(Group $group, ExpenseBundle $bundle, int $userId, array $expenseIds): array
    {
        $this->assertUserIsActiveMember($group->id, $userId);

        if ($bundle->group_id !== $group->id) {
            // Extra safety (scopeBindings should already enforce this)
            throw new DomainException(
                message: 'Expense bundle not found in this group.',
                status: 404,
                codeKey: 'expense_bundle.not_found'
            );
        }

        $ids = array_values(array_unique(array_map('intval', $expenseIds)));
        if ($ids === []) {
            throw new DomainException(
                message: 'No expense IDs provided.',
                status: 422,
                codeKey: 'expense_bundle.no_expense_ids'
            );
        }

        return DB::transaction(function () use ($group, $bundle, $ids, $userId): array {
            /** @var ExpenseBundle $lockedBundle */
            $lockedBundle = ExpenseBundle::query()
                ->whereKey($bundle->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ((int) $lockedBundle->group_id !== (int) $group->id) {
                throw new DomainException(
                    message: 'Expense bundle not found in this group.',
                    status: 404,
                    codeKey: 'expense_bundle.not_found'
                );
            }

            if ((int) $lockedBundle->creator_id !== $userId) {
                throw new DomainException(
                    message: 'Only the bundle creator can add expenses.',
                    status: 403,
                    codeKey: 'expense_bundle.only_creator_can_edit'
                );
            }

            if ($lockedBundle->status !== ExpenseBundleStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Bundle is not editable.',
                    status: 409,
                    codeKey: 'expense_bundle.not_editable'
                );
            }

            $expenses = Expense::query()
                ->where('scope_type', ScopeTypeEnum::GROUP->value)
                ->where('scope_id', (int) $group->id)
                ->whereIn('id', $ids)
                ->orderBy('id')
                ->lockForUpdate()
                ->get(['id', 'status', 'paid_by_user_id', 'total_paid', 'bundle_id']);

            if ($expenses->count() !== count($ids)) {
                throw new DomainException(
                    message: 'One or more expenses not found in this group.',
                    status: 422,
                    codeKey: 'expense_bundle.expenses_not_found'
                );
            }

            $notFinalized = $expenses->first(static fn (Expense $expense): bool => ! in_array(
                $expense->status,
                [ExpenseStatusEnum::ACTIVE, ExpenseStatusEnum::PARTIALLY_ACCEPTED],
                true
            )
            );

            if ($notFinalized !== null) {
                throw new DomainException(
                    message: 'Only finalized expenses can be added to a bundle.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_not_finalized'
                );
            }

            $missingPaymentData = $expenses->first(static fn (Expense $expense): bool =>
                $expense->paid_by_user_id === null || (int) $expense->total_paid <= 0
            );

            if ($missingPaymentData !== null) {
                throw new DomainException(
                    message: 'Every bundled expense must have paid_by_user_id and total_paid set.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_missing_payment_data'
                );
            }

            $assignedElsewhere = $expenses->first(
                static fn (Expense $expense): bool => $expense->bundle_id !== null
                    && (int) $expense->bundle_id !== (int) $lockedBundle->id
            );
            $linkedElsewhere = DB::table('expense_bundle_items')
                ->whereIn('expense_id', $ids)
                ->where('bundle_id', '!=', (int) $lockedBundle->id)
                ->exists();

            if ($assignedElsewhere !== null || $linkedElsewhere) {
                throw new DomainException(
                    message: 'An expense can belong to only one bundle.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_already_bundled'
                );
            }

            $individualObligations = Obligation::query()
                ->where('scope_type', ScopeTypeEnum::GROUP->value)
                ->where('scope_id', (int) $group->id)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
                ->whereIn('source_id', $ids)
                ->orderBy('id')
                ->lockForUpdate()
                ->get(['id', 'creditor_id', 'debtor_id']);
            $individualObligationIds = $individualObligations->pluck('id')->all();

            if ($individualObligationIds !== []
                && ObligationPaymentAllocation::query()
                    ->whereIn('obligation_id', $individualObligationIds)
                    ->exists()) {
                throw new DomainException(
                    message: 'An expense with payment history cannot be moved into a bundle.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_has_payments'
                );
            }

            $reservations = DB::table('cash_payment_request_allocations as cpra')
                    ->join('cash_payment_requests as cpr', 'cpr.id', '=', 'cpra.cash_payment_request_id')
                    ->whereIn('cpra.obligation_id', $individualObligationIds);
            $hasActiveCashReservation = $individualObligationIds !== []
                && ActiveCashPaymentRequestQuery::apply($reservations, now())
                    ->lockForUpdate()
                    ->exists();

            if ($hasActiveCashReservation) {
                throw new DomainException(
                    message: 'An expense reserved by a pending cash payment cannot be moved into a bundle.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_has_active_cash_reservation'
                );
            }

            $affectedUserIds = $individualObligations
                ->flatMap(static fn (Obligation $obligation): array => [
                    (int) $obligation->creditor_id,
                    (int) $obligation->debtor_id,
                ])
                ->all();

            if ($individualObligationIds !== []) {
                Obligation::query()->whereIn('id', $individualObligationIds)->delete();
            }

            Expense::query()
                ->whereIn('id', $ids)
                ->update(['bundle_id' => (int) $lockedBundle->id]);

            $lockedBundle->expenses()->syncWithoutDetaching($ids);
            $this->syncUserBalanceTotals->execute($affectedUserIds);

            $this->broadcastScopeUpdate->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: (int) $group->id,
                actorId: (int) $userId,
                type: 'expense_bundle.items_added',
                entityType: 'expense_bundle',
                entityId: (int) $lockedBundle->id,
                payload: [
                    'added_expense_ids' => $ids,
                ],
            );

            return [
                'bundle_id' => $lockedBundle->id,
                'added_expense_ids' => $ids,
            ];
        }, 3);
    }

    private function assertUserIsActiveMember(int $groupId, int $userId): void
    {
        $isMember = GroupMember::query()
            ->where('group_id', $groupId)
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
    }
}
