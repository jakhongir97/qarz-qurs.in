<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class FinalizeExpenseCoreAction
{
    /**
     * Locks + finalizes a DRAFT expense:
     * - validates scope ownership
     * - validates creator
     * - validates DRAFT state
     * - computes/persists shares (EQUAL) or validates (CUSTOM)
     * - preserves paid_by_user_id, total_paid=planned_amount, finalized_at, status=APPROVAL_PENDING
     *
     * Does NOT create obligations (wrapper decides depending on scope + bundle).
     *
     * @return array{expense: Expense, shares: array<int,int>}
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Expense $expense,
        int $actorId,
    ): array {
        return DB::transaction(function () use ($scopeType, $scopeId, $expense, $actorId): array {
            /** @var Expense $locked */
            $locked = Expense::query()
                ->whereKey($expense->id)
                ->lockForUpdate()
                ->firstOrFail();

            $expenseScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($expenseScopeType !== $scopeType->value || (int) $locked->scope_id !== (int) $scopeId) {
                throw new DomainException(
                    message: 'Expense does not belong to this scope.',
                    status: 404,
                    codeKey: 'expense.not_in_scope'
                );
            }

            if ((int) $locked->creator_id !== (int) $actorId) {
                throw new DomainException(
                    message: 'Only the expense creator can finalize.',
                    status: 403,
                    codeKey: 'expense.only_creator_allowed'
                );
            }

            if ($locked->status !== ExpenseStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Only draft expenses can be finalized.',
                    status: 409,
                    codeKey: 'expense.not_draft'
                );
            }

            $locked->load(['participants']);

            $participants = $locked->participants->sortBy('user_id')->values();
            if ($participants->isEmpty()) {
                throw new DomainException(
                    message: 'Expense has no participants.',
                    status: 422,
                    codeKey: 'expense.participants_required'
                );
            }

            $participantIds = $participants->pluck('user_id')->all();
            $paidByUserId = (int) ($locked->paid_by_user_id ?: $locked->creator_id);
            if ($paidByUserId <= 0) {
                throw new DomainException(
                    message: 'Paid-by user is invalid.',
                    status: 422,
                    codeKey: 'expense.paid_by_user_invalid'
                );
            }

            // Determine planned total (minor units) from expense or participants
            $plannedTotal = (int) ($locked->planned_amount ?? 0);

            if ($plannedTotal <= 0) {
                $plannedTotal = 0;
                foreach ($participants as $participant) {
                    $plannedTotal += (int) ($participant->planned_amount ?? $participant->share_amount ?? 0);
                }
            }

            if ($plannedTotal <= 0) {
                throw new DomainException(
                    message: 'Expense planned amount must be greater than zero.',
                    status: 422,
                    codeKey: 'expense.planned_amount_required'
                );
            }

            // Persist planned amount
            $locked->planned_amount = $plannedTotal;

            // Determine shares
            $shareByUserId = [];

            if ($locked->split_type === SplitTypeEnum::EQUAL) {
                $count = count($participantIds);
                $base = intdiv($plannedTotal, $count);
                $remainder = $plannedTotal % $count;

                foreach ($participants as $index => $participant) {
                    $uid = (int) $participant->user_id;
                    $shareByUserId[$uid] = $base + ($index < $remainder ? 1 : 0);
                }

                // Persist computed shares
                foreach ($participants as $participant) {
                    $uid = (int) $participant->user_id;
                    $participant->share_amount = $shareByUserId[$uid];
                    $participant->save();
                }
            } else {
                // CUSTOM
                $sum = 0;

                foreach ($participants as $participant) {
                    if ($participant->share_amount === null) {
                        throw new DomainException(
                            message: 'Custom split requires shares for all participants.',
                            status: 422,
                            codeKey: 'expense.custom_shares_incomplete'
                        );
                    }

                    $share = (int) $participant->share_amount;
                    if ($share < 0) {
                        throw new DomainException(
                            message: 'Share amount must be a non-negative integer.',
                            status: 422,
                            codeKey: 'expense.share_amount_invalid'
                        );
                    }

                    $uid = (int) $participant->user_id;
                    $shareByUserId[$uid] = $share;
                    $sum += $share;
                }

                if ($sum !== $plannedTotal) {
                    throw new DomainException(
                        message: 'Sum of custom shares must equal planned amount.',
                        status: 422,
                        codeKey: 'expense.custom_shares_sum_mismatch_planned'
                    );
                }
            }

            $locked->paid_by_user_id = $paidByUserId;
            $locked->total_paid = $plannedTotal;
            $locked->finalized_at = now();
            $locked->status = ExpenseStatusEnum::APPROVAL_PENDING;
            $locked->save();

            return [
                'expense' => $locked->refresh(),
                'shares' => $shareByUserId,
            ];
        });
    }
}
