<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Groups;

use App\Domain\Expenses\Actions\Core\DecideExpenseParticipantAction as CoreDecideExpenseParticipantAction;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Groups\Models\Group;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Throwable;

final readonly class DecideExpenseParticipantAction
{
    public function __construct(
        private CoreDecideExpenseParticipantAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        Group $group,
        Expense $expense,
        int $actorId,
        ExpenseParticipantStatusEnum $decision,
        ?string $acceptedDocumentHash = null,
        array $acceptanceMetadata = [],
    ): array {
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

        if (! $group->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this group.',
                status: 403,
                codeKey: 'group.not_member'
            );
        }

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            expense: $expense,
            actorId: $actorId,
            decision: $decision,
            acceptedDocumentHash: $acceptedDocumentHash,
            acceptanceMetadata: $acceptanceMetadata,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: (int) $group->id,
            actorId: $actorId,
            type: $decision === ExpenseParticipantStatusEnum::ACCEPTED
                ? 'expense.participant_accepted'
                : 'expense.participant_rejected',
            entityType: 'expense',
            entityId: (int) $result['expense_id'],
            payload: [
                'status' => (int) $result['status'],
                'participant_user_id' => $actorId,
                'participant_status' => (int) $result['participant_status'],
            ],
        );

        return $this->formatResult($result);
    }

    /** @param array<string, mixed> $result */
    private function formatResult(array $result): array
    {
        $obligations = $result['obligations'] ?? [];
        if (isset($obligations['obligations']) && is_array($obligations['obligations'])) {
            $obligations['obligations'] = collect($obligations['obligations'])
                ->map(static fn (array $row): array => [
                    ...$row,
                    'amount' => isset($row['amount']) ? Money::fromMinor((int) $row['amount']) : null,
                ])
                ->values()
                ->all();
        }

        return [
            'data' => [
                'expense_id' => (int) $result['expense_id'],
                'status' => (int) $result['status'],
                'participant_status' => (int) $result['participant_status'],
                'obligations' => $obligations,
                'acceptance_snapshot' => $result['acceptance_snapshot'] ?? null,
            ],
        ];
    }
}
