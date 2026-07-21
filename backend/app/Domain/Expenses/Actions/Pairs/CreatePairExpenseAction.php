<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Pairs;

use App\Domain\Expenses\Actions\Core\CreateExpenseCoreAction;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;

/**
 * Pair wrapper: create a draft Expense in PAIR scope.
 *
 * Notes:
 * - Pair expenses are stored in the shared `expenses` table (Option A) using (scope_type=PAIR, scope_id=pair.id).
 * - No ExpenseBundle support for PAIR scope.
 */
final readonly class CreatePairExpenseAction
{
    public function __construct(
        private CreateExpenseCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {}

    /**
     * Create a draft pair expense.
     */
    public function execute(
        Pair $pair,
        int $actorId,
        string $title,
        int $amount,
        ?string $note = null,
        ?string $period = null,
        ?string $dueDate = null,
        bool $legalizationRequested = false,
        SplitTypeEnum $splitType = SplitTypeEnum::EQUAL,
        CurrencyCodeEnum $currencyCode = CurrencyCodeEnum::UZS,
        ?int $paidByUserId = null,
        ?array $customParticipants = null,
    ): Expense {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $pairUserIds = [
            (int) $pair->user_min_id,
            (int) $pair->user_max_id,
        ];

        sort($pairUserIds);
        $paidByUserId ??= $actorId;

        if (! in_array($paidByUserId, $pairUserIds, true)) {
            throw new DomainException(
                message: 'Paid-by user must be a pair member.',
                status: 422,
                codeKey: 'pair.expense.paid_by_not_member'
            );
        }

        // Pair: participants are always the two users in the pair.
        $participants = $pairUserIds;

        if ($splitType === SplitTypeEnum::CUSTOM) {
            if (! is_array($customParticipants) || count($customParticipants) !== 2) {
                throw new DomainException(
                    message: 'Custom split requires shares for both pair users.',
                    status: 422,
                    codeKey: 'pair.expense.custom_shares_required'
                );
            }

            $sharesByUserId = [];
            foreach ($customParticipants as $row) {
                if (! is_array($row) || ! isset($row['user_id']) || ! array_key_exists('share_amount', $row)) {
                    throw new DomainException(
                        message: 'Invalid custom participants format.',
                        status: 422,
                        codeKey: 'pair.expense.custom_participants_invalid'
                    );
                }

                $userId = (int) $row['user_id'];
                if (! in_array($userId, $pairUserIds, true)) {
                    throw new DomainException(
                        message: 'Custom participant must be a pair member.',
                        status: 422,
                        codeKey: 'pair.expense.custom_participant_not_member'
                    );
                }

                if (isset($sharesByUserId[$userId])) {
                    throw new DomainException(
                        message: 'Duplicate participant user_id in custom split.',
                        status: 422,
                        codeKey: 'pair.expense.custom_participant_duplicate'
                    );
                }

                $sharesByUserId[$userId] = (int) $row['share_amount'];
            }

            if (count($sharesByUserId) !== 2) {
                throw new DomainException(
                    message: 'Custom split must include both pair users.',
                    status: 422,
                    codeKey: 'pair.expense.custom_participants_incomplete'
                );
            }

            $participants = [];
            foreach ($pairUserIds as $userId) {
                $participants[] = [
                    'user_id' => $userId,
                    'share_amount' => $sharesByUserId[$userId],
                ];
            }
        }

        $expense = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            creatorId: (int) $actorId,
            data: [
                'title' => $title,
                'note' => $note,
                'period' => $period,
                'due_date' => $dueDate,
                'legalization_requested' => $legalizationRequested,
                'currency_code' => $currencyCode->value,
                'planned_amount' => $amount,
                'paid_by_user_id' => $paidByUserId,
                'split_type' => $splitType->value,
                'participants' => $participants,
                'bundle_id' => null,
            ],
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'expense.created',
            entityType: 'expense',
            entityId: (int) $expense->id,
            payload: [
                'status' => (int) $expense->status->value,
                'split_type' => (int) $expense->split_type->value,
                'currency_code' => (string) $expense->currency_code->value,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'legalization_requested' => (bool) $expense->legalization_requested,
            ],
        );

        return $expense;
    }
}
