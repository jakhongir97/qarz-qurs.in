<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Pairs;

use App\Domain\Expenses\Actions\Core\DecideExpenseParticipantAction as CoreDecideExpenseParticipantAction;
use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Throwable;

final readonly class DecidePairExpenseParticipantAction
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
        Pair $pair,
        Expense $expense,
        int $actorId,
        ExpenseParticipantStatusEnum $decision,
        ?string $acceptedDocumentHash = null,
        array $acceptanceMetadata = [],
    ): array {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== ScopeTypeEnum::PAIR->value || (int) $expense->scope_id !== (int) $pair->id) {
            throw new DomainException(
                message: 'Expense does not belong to this pair.',
                status: 404,
                codeKey: 'pair.expense_not_found'
            );
        }

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            expense: $expense,
            actorId: $actorId,
            decision: $decision,
            acceptedDocumentHash: $acceptedDocumentHash,
            acceptanceMetadata: $acceptanceMetadata,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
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
