<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\DecideDebtParticipantAction as CoreDecideDebtParticipantAction;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Throwable;

final readonly class DecidePairDebtParticipantAction
{
    public function __construct(
        private CoreDecideDebtParticipantAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    /**
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        Pair $pair,
        Debt $debt,
        int $actorId,
        DebtParticipantStatusEnum $decision,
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

        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== ScopeTypeEnum::PAIR->value || (int) $debt->scope_id !== (int) $pair->id) {
            throw new DomainException(
                message: 'Debt does not belong to this pair.',
                status: 404,
                codeKey: 'pair.debt_not_found'
            );
        }

        $result = $this->core->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            debt: $debt,
            actorId: $actorId,
            decision: $decision,
            acceptedDocumentHash: $acceptedDocumentHash,
            acceptanceMetadata: $acceptanceMetadata,
        );

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: $decision === DebtParticipantStatusEnum::ACCEPTED
                ? 'debt.participant_accepted'
                : 'debt.participant_rejected',
            entityType: 'debt',
            entityId: (int) $result['debt_id'],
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
                'debt_id' => (int) $result['debt_id'],
                'status' => (int) $result['status'],
                'participant_status' => (int) $result['participant_status'],
                'obligations' => $obligations,
                'acceptance_snapshot' => $result['acceptance_snapshot'] ?? null,
            ],
        ];
    }
}
