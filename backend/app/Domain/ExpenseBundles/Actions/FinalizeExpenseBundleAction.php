<?php

declare(strict_types=1);

namespace App\Domain\ExpenseBundles\Actions;

use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Expenses\Models\ExpenseParticipant;
use App\Domain\Groups\Models\Group;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Support\Facades\DB;
use Throwable;

final class FinalizeExpenseBundleAction
{
    public function __construct(
        private readonly SyncUserBalanceTotalsAction $syncUserBalanceTotals,
        private readonly BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * Finalize an expense bundle explicitly and generate FINAL net obligations (who owes whom).
     *
     * Bundled expenses do NOT create per-expense obligations.
     * Only FINAL net obligations are generated at bundle finalization.
     *
     * @return array{data: array<string, mixed>}
     * @throws Throwable
     */
    public function execute(Group $group, ExpenseBundle $bundle, int $actorId): array
    {
        if (! $group->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        if ((int) $bundle->group_id !== (int) $group->id) {
            throw new DomainException(
                message: 'Bundle not found.',
                status: 404,
                codeKey: 'expense_bundle.not_found'
            );
        }

        if ((int) $actorId !== (int) $bundle->creator_id) {
            throw new DomainException(
                message: 'Only the bundle creator can finalize the bundle.',
                status: 403,
                codeKey: 'expense_bundle.only_creator_can_finalize'
            );
        }

        return DB::transaction(function () use ($bundle, $actorId): array {
            /** @var ExpenseBundle $lockedBundle */
            $lockedBundle = ExpenseBundle::query()
                ->whereKey($bundle->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ((int) $actorId !== (int) $lockedBundle->creator_id) {
                throw new DomainException(
                    message: 'Only the bundle creator can finalize the bundle.',
                    status: 403,
                    codeKey: 'expense_bundle.only_creator_can_finalize'
                );
            }

            if ($lockedBundle->status === ExpenseBundleStatusEnum::ACTIVE) {
                $currencyCodes = Obligation::query()
                    ->where('scope_type', ScopeTypeEnum::GROUP->value)
                    ->where('scope_id', (int) $lockedBundle->group_id)
                    ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE)
                    ->where('source_id', (int) $lockedBundle->id)
                    ->select('currency_code')
                    ->distinct()
                    ->pluck('currency_code')
                    ->map(static fn (mixed $code): ?string => is_string($code) && $code !== '' ? strtoupper($code) : null)
                    ->filter(static fn (?string $code): bool => $code !== null)
                    ->values()
                    ->all();

                return [
                    'data' => [
                        'id' => $lockedBundle->id,
                        'status' => $lockedBundle->status->value,
                        'currency_code' => count($currencyCodes) === 1 ? $currencyCodes[0] : null,
                        'currency_codes' => $currencyCodes,
                        'finalized_at' => $lockedBundle->finalized_at?->toIso8601String(),
                        'obligations_count' => Obligation::query()
                            ->where('scope_type', ScopeTypeEnum::GROUP->value)
                            ->where('scope_id', (int) $lockedBundle->group_id)
                            ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE)
                            ->where('source_id', (int) $lockedBundle->id)
                            ->count(),
                    ],
                ];
            }

            $expenseIds = DB::table('expense_bundle_items')
                ->where('bundle_id', (int) $lockedBundle->id)
                ->orderBy('expense_id')
                ->lockForUpdate()
                ->pluck('expense_id')
                ->map(static fn (mixed $id): int => (int) $id)
                ->all();

            $expenses = Expense::query()
                ->whereIn('id', $expenseIds)
                ->orderBy('id')
                ->lockForUpdate()
                ->get();

            $participantsByExpense = ExpenseParticipant::query()
                ->whereIn('expense_id', $expenseIds)
                ->orderBy('expense_id')
                ->orderBy('id')
                ->lockForUpdate()
                ->get()
                ->groupBy('expense_id');

            foreach ($expenses as $expense) {
                $expense->setRelation(
                    'participants',
                    $participantsByExpense->get((int) $expense->id, collect())
                );
            }
            $lockedBundle->setRelation('expenses', $expenses);

            if ($lockedBundle->expenses->isEmpty()) {
                throw new DomainException(
                    message: 'Bundle has no expenses.',
                    status: 409,
                    codeKey: 'expense_bundle.no_expenses'
                );
            }

            $inconsistentExpense = $lockedBundle->expenses->first(
                static fn (Expense $expense): bool => (int) $expense->bundle_id !== (int) $lockedBundle->id
            );
            if ($inconsistentExpense !== null) {
                throw new DomainException(
                    message: 'Bundle contains an expense without an exclusive bundle assignment.',
                    status: 409,
                    codeKey: 'expense_bundle.integrity_conflict'
                );
            }

            $hasIndividualObligations = Obligation::query()
                ->where('scope_type', ScopeTypeEnum::GROUP->value)
                ->where('scope_id', (int) $lockedBundle->group_id)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE)
                ->whereIn('source_id', $lockedBundle->expenses->pluck('id')->all())
                ->exists();
            if ($hasIndividualObligations) {
                throw new DomainException(
                    message: 'Bundle contains an expense with individual obligations.',
                    status: 409,
                    codeKey: 'expense_bundle.integrity_conflict'
                );
            }

            $notFinalized = $lockedBundle->expenses->first(static fn (Expense $expense): bool => ! in_array(
                $expense->status,
                [ExpenseStatusEnum::ACTIVE, ExpenseStatusEnum::PARTIALLY_ACCEPTED],
                true
            )
            );

            if ($notFinalized !== null) {
                throw new DomainException(
                    message: 'All bundle expenses must be finalized before finalizing the bundle.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_not_finalized'
                );
            }

            $pendingParticipant = $lockedBundle->expenses->first(
                static fn (Expense $expense): bool => $expense->participants->contains(
                    static fn (ExpenseParticipant $participant): bool =>
                        $participant->status === ExpenseParticipantStatusEnum::PENDING
                )
            );

            if ($pendingParticipant !== null) {
                throw new DomainException(
                    message: 'Every participant must decide before the bundle can be finalized.',
                    status: 409,
                    codeKey: 'expense_bundle.participants_pending'
                );
            }

            $missingPaymentData = $lockedBundle->expenses->first(static fn (Expense $expense): bool =>
                $expense->paid_by_user_id === null || (int) $expense->total_paid <= 0
            );

            if ($missingPaymentData !== null) {
                throw new DomainException(
                    message: 'Every bundle expense must have paid_by_user_id and total_paid set.',
                    status: 409,
                    codeKey: 'expense_bundle.expense_missing_payment_data'
                );
            }

            foreach ($lockedBundle->expenses as $expense) {
                $missingShare = $expense->participants->first(static fn ($p): bool => $p->share_amount === null);

                if ($missingShare !== null) {
                    throw new DomainException(
                        message: 'Every expense participant must have share_amount before bundle finalization.',
                        status: 409,
                        codeKey: 'expense_bundle.expense_missing_share_amount'
                    );
                }
            }

            /** @var array<string, array<int,int>> $netByCurrency */
            $netByCurrency = [];

            foreach ($lockedBundle->expenses as $expense) {
                $currencyCode = (string) $expense->currency_code->value;
                $payerId = (int) $expense->paid_by_user_id;
                $acceptedTotal = 0;

                $net = $netByCurrency[$currencyCode] ?? [];

                foreach ($expense->participants as $participant) {
                    if ($participant->status !== ExpenseParticipantStatusEnum::ACCEPTED) {
                        continue;
                    }

                    $uid = (int) $participant->user_id;
                    $share = (int) $participant->share_amount;
                    $acceptedTotal += $share;
                    $net[$uid] = ($net[$uid] ?? 0) - $share;
                }

                $net[$payerId] = ($net[$payerId] ?? 0) + $acceptedTotal;
                $netByCurrency[$currencyCode] = $net;
            }
            $currencyCodes = array_values(array_unique(array_keys($netByCurrency)));
            sort($currencyCodes);

            $affectedUserIds = [];

            // Idempotency:
            // - If obligations already exist with any allocations, we must NOT delete them (would break payments).
            // - If obligations exist but have no allocations, we can safely regenerate.
            $existingObligations = Obligation::query()
                ->where('scope_type', ScopeTypeEnum::GROUP->value)
                ->where('scope_id', (int) $lockedBundle->group_id)
                ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE)
                ->where('source_id', (int) $lockedBundle->id)
                ->get(['id', 'creditor_id', 'debtor_id']);

            foreach ($existingObligations as $row) {
                $affectedUserIds[] = (int) $row->creditor_id;
                $affectedUserIds[] = (int) $row->debtor_id;
            }

            $existingObligationIds = $existingObligations->pluck('id')->all();
            if ($existingObligationIds !== []) {
                $hasAllocations = \App\Domain\Obligations\Models\ObligationPaymentAllocation::query()
                    ->whereIn('obligation_id', $existingObligationIds)
                    ->exists();

                if ($hasAllocations) {
                    throw new DomainException(
                        message: 'Bundle obligations already have payments and cannot be regenerated.',
                        status: 409,
                        codeKey: 'expense_bundle.obligations_already_paid'
                    );
                }

                Obligation::query()
                    ->whereIn('id', $existingObligationIds)
                    ->delete();
            }

            foreach ($netByCurrency as $currencyCode => $net) {
                /** @var array<int,int> $debtors */
                $debtors = [];
                /** @var array<int,int> $creditors */
                $creditors = [];

                foreach ($net as $uid => $amount) {
                    if ($amount < 0) {
                        $debtors[$uid] = -$amount;
                        continue;
                    }

                    if ($amount > 0) {
                        $creditors[$uid] = $amount;
                    }
                }

                foreach ($debtors as $fromUserId => $debt) {
                    foreach ($creditors as $toUserId => $credit) {
                        if ($debt === 0) {
                            break;
                        }

                        if ($credit === 0) {
                            continue;
                        }

                        $pay = min($debt, $credit);

                        Obligation::query()->create([
                            'scope_type' => ScopeTypeEnum::GROUP->value,
                            'scope_id' => (int) $lockedBundle->group_id,
                            'source_type' => ObligationSourceTypeEnum::EXPENSE_BUNDLE,
                            'source_id' => $lockedBundle->id,
                            'debtor_id' => $fromUserId,
                            'creditor_id' => $toUserId,
                            'amount' => $pay,
                            'currency_code' => strtoupper((string) $currencyCode),
                            'status' => ObligationStatusEnum::OPEN,
                            'settled_at' => null,
                        ]);

                        $affectedUserIds[] = (int) $fromUserId;
                        $affectedUserIds[] = (int) $toUserId;

                        $debt -= $pay;
                        $creditors[$toUserId] = $credit - $pay;
                    }
                }
            }

            $lockedBundle->update([
                'status' => ExpenseBundleStatusEnum::ACTIVE,
                'finalized_at' => now(),
            ]);

            $this->syncUserBalanceTotals->execute($affectedUserIds);

            $this->broadcastScopeUpdate->execute(
                scopeType: ScopeTypeEnum::GROUP,
                scopeId: (int) $lockedBundle->group_id,
                actorId: (int) $actorId,
                type: 'expense_bundle.finalized',
                entityType: 'expense_bundle',
                entityId: (int) $lockedBundle->id,
                payload: [
                    'status' => (int) $lockedBundle->status->value,
                    'currency_code' => count($currencyCodes) === 1 ? $currencyCodes[0] : null,
                    'currency_codes' => $currencyCodes,
                ],
            );

            return [
                'data' => [
                    'id' => $lockedBundle->id,
                    'status' => $lockedBundle->status->value,
                    'currency_code' => count($currencyCodes) === 1 ? $currencyCodes[0] : null,
                    'currency_codes' => $currencyCodes,
                    'finalized_at' => $lockedBundle->finalized_at?->toIso8601String(),
                    'obligations_count' => Obligation::query()
                        ->where('scope_type', ScopeTypeEnum::GROUP->value)
                        ->where('scope_id', (int) $lockedBundle->group_id)
                        ->where('source_type', ObligationSourceTypeEnum::EXPENSE_BUNDLE)
                        ->where('source_id', (int) $lockedBundle->id)
                        ->count(),
                ],
            ];
        });
    }
}
