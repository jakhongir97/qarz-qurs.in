<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\ExpenseBundles\Enums\ExpenseBundleStatusEnum;
use App\Domain\ExpenseBundles\Models\ExpenseBundle;
use App\Domain\ExpenseBundles\Models\ExpenseBundleItem;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Expenses\Models\ExpenseParticipant;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class CreateExpenseCoreAction
{
    /**
     * @param array{
     *     title: string,
     *     note?: string|null,
     *     period?: string|null,
     *     due_date?: string|null,
     *     planned_amount: int,
     *     paid_by_user_id?: int|null,
     *     split_type: int,
     *     bundle_id?: int|null,
     *     participants: array<int, int|array{user_id:int, share_amount?:int}>
     * } $data
     *
     * Core notes:
     * - No membership checks here (wrappers do that).
     * - ExpenseBundles are GROUP-only. If scope is PAIR and bundle_id is provided => error.
     *
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $creatorId,
        array $data,
    ): Expense {
        $plannedAmount = (int) ($data['planned_amount'] ?? 0);
        if ($plannedAmount <= 0) {
            throw new DomainException(
                message: 'Planned amount must be greater than zero.',
                status: 422,
                codeKey: 'expense.planned_amount_invalid'
            );
        }

        $splitType = SplitTypeEnum::from((int) $data['split_type']);
        $currencyCode = CurrencyCodeEnum::from((string) ($data['currency_code'] ?? CurrencyCodeEnum::UZS->value));
        $paidByUserId = isset($data['paid_by_user_id']) && $data['paid_by_user_id'] !== null
            ? (int) $data['paid_by_user_id']
            : $creatorId;

        if ($paidByUserId <= 0) {
            throw new DomainException(
                message: 'Paid-by user is invalid.',
                status: 422,
                codeKey: 'expense.paid_by_user_invalid'
            );
        }

        /** @var array<int, int> $customShares map[user_id => share_amount_minor] */
        $customShares = [];

        $rawParticipants = $data['participants'] ?? [];
        if (! is_array($rawParticipants) || $rawParticipants === []) {
            throw new DomainException(
                message: 'Participants are required.',
                status: 422,
                codeKey: 'expense.participants_required'
            );
        }

        $participantIds = [];
        foreach ($rawParticipants as $item) {
            if (is_int($item) || is_string($item)) {
                $participantIds[] = (int) $item;

                continue;
            }

            if (is_array($item) && isset($item['user_id'])) {
                $userId = (int) $item['user_id'];
                $participantIds[] = $userId;

                if (array_key_exists('share_amount', $item)) {
                    $customShares[$userId] = (int) $item['share_amount'];
                }

                continue;
            }

            throw new DomainException(
                message: 'Invalid participants format.',
                status: 422,
                codeKey: 'expense.participants_invalid_format'
            );
        }

        $participantIds = array_values(array_unique($participantIds));

        $paidByWasExplicit = array_key_exists('paid_by_user_id', $data) && $data['paid_by_user_id'] !== null;
        if (! in_array($paidByUserId, $participantIds, true) && ! $paidByWasExplicit) {
            if ($splitType === SplitTypeEnum::CUSTOM) {
                throw new DomainException(
                    message: 'Paid-by user must be included in participants for custom split.',
                    status: 422,
                    codeKey: 'expense.paid_by_required_for_custom_split'
                );
            }

            $participantIds[] = $paidByUserId;
        }

        $bundleId = isset($data['bundle_id']) ? (int) $data['bundle_id'] : null;

        if ($bundleId !== null && $scopeType !== ScopeTypeEnum::GROUP) {
            throw new DomainException(
                message: 'Expense bundles are only available for group expenses.',
                status: 422,
                codeKey: 'expense_bundle.scope_not_supported'
            );
        }

        $previewShares = $this->computePreviewShares(
            plannedAmount: $plannedAmount,
            splitType: $splitType,
            participantIds: $participantIds,
            customShares: $customShares,
        );

        return DB::transaction(function () use (
            $scopeType,
            $scopeId,
            $creatorId,
            $data,
            $splitType,
            $participantIds,
            $plannedAmount,
            $paidByUserId,
            $currencyCode,
            $previewShares,
            $bundleId,
        ): Expense {
            if ($bundleId !== null) {
                $this->lockEditableBundle(
                    groupId: $scopeId,
                    bundleId: $bundleId,
                    creatorId: $creatorId,
                );
            }

            /** @var Expense $expense */
            $expense = Expense::query()->create([
                'scope_type' => $scopeType,
                'scope_id' => $scopeId,
                'bundle_id' => $bundleId,
                'creator_id' => $creatorId,
                'paid_by_user_id' => $paidByUserId,
                'title' => (string) $data['title'],
                'note' => $data['note'] ?? null,
                'period' => $data['period'] ?? null,
                'due_date' => $data['due_date'] ?? null,
                'legalization_requested' => (bool) ($data['legalization_requested'] ?? true),
                'currency_code' => $currencyCode,
                'status' => ExpenseStatusEnum::DRAFT,
                'split_type' => $splitType,
                'planned_amount' => $plannedAmount,
            ]);

            if ($bundleId !== null) {
                ExpenseBundleItem::query()->firstOrCreate([
                    'bundle_id' => $bundleId,
                    'expense_id' => $expense->id,
                ]);
            }

            $participants = [];
            foreach ($participantIds as $userId) {
                $participants[] = ExpenseParticipant::query()->create([
                    'expense_id' => $expense->id,
                    'user_id' => (int) $userId,
                    'share_amount' => $previewShares[$userId] ?? null,
                    'status' => in_array((int) $userId, [(int) $creatorId, (int) $paidByUserId], true)
                        ? ExpenseParticipantStatusEnum::ACCEPTED
                        : ExpenseParticipantStatusEnum::PENDING,
                ]);
            }

            $expense->setRelation('participants', collect($participants));

            return $expense->refresh();
        });
    }

    private function lockEditableBundle(int $groupId, int $bundleId, int $creatorId): void
    {
        $bundle = ExpenseBundle::query()
            ->whereKey($bundleId)
            ->where('group_id', $groupId)
            ->lockForUpdate()
            ->first(['id', 'group_id', 'creator_id', 'status']);

        if (! $bundle || (int) $bundle->group_id !== $groupId) {
            throw new DomainException(
                message: 'Expense bundle not found in this group.',
                status: 404,
                codeKey: 'expense_bundle.not_found'
            );
        }

        if ((int) $bundle->creator_id !== $creatorId) {
            throw new DomainException(
                message: 'Only the bundle creator can add expenses.',
                status: 403,
                codeKey: 'expense_bundle.only_creator_can_edit'
            );
        }

        if ($bundle->status !== ExpenseBundleStatusEnum::DRAFT) {
            throw new DomainException(
                message: 'Bundle is not editable.',
                status: 409,
                codeKey: 'expense_bundle.not_editable'
            );
        }
    }

    /**
     * @param  int[]  $participantIds
     * @param  array<int, int>  $customShares
     * @return array<int, int>
     */
    private function computePreviewShares(int $plannedAmount, SplitTypeEnum $splitType, array $participantIds, array $customShares = []): array
    {
        return match ($splitType) {
            SplitTypeEnum::EQUAL => $this->splitEqualPreview($plannedAmount, $participantIds),
            SplitTypeEnum::CUSTOM => $this->splitCustomPreview($plannedAmount, $participantIds, $customShares),
            default => [],
        };
    }

    /** @param int[] $participantIds @return array<int, int> */
    private function splitEqualPreview(int $plannedAmount, array $participantIds): array
    {
        $n = count($participantIds);
        if ($n <= 0) {
            return [];
        }

        $base = intdiv($plannedAmount, $n);
        $remainder = $plannedAmount - ($base * $n);

        $result = [];
        foreach ($participantIds as $i => $userId) {
            $result[$userId] = $base + ($i < $remainder ? 1 : 0);
        }

        return $result;
    }

    /**
     * @param  int[]  $participantIds
     * @param  array<int, int>  $customShares
     * @return array<int, int>
     */
    private function splitCustomPreview(int $plannedAmount, array $participantIds, array $customShares): array
    {
        $result = [];
        $sum = 0;

        foreach ($participantIds as $userId) {
            if (! array_key_exists($userId, $customShares)) {
                throw new DomainException(
                    message: 'Custom share_amount is required for each participant.',
                    status: 422,
                    codeKey: 'expense.custom_share_required'
                );
            }

            $share = (int) $customShares[$userId];
            if ($share < 0) {
                throw new DomainException(
                    message: 'Custom share_amount cannot be negative.',
                    status: 422,
                    codeKey: 'expense.custom_share_negative'
                );
            }

            $result[$userId] = $share;
            $sum += $share;
        }

        if ($sum !== $plannedAmount) {
            throw new DomainException(
                message: 'Custom shares must sum to planned_amount.',
                status: 422,
                codeKey: 'expense.custom_shares_sum_mismatch'
            );
        }

        return $result;
    }
}
