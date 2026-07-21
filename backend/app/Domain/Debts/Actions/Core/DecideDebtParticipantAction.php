<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Obligations\Actions\BuildObligationAcceptanceDocumentAction;
use App\Domain\Obligations\Actions\CreateObligationFromDebtAction;
use App\Domain\Obligations\Actions\RecordObligationAcceptanceSnapshotAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class DecideDebtParticipantAction
{
    public function __construct(
        private CreateObligationFromDebtAction $createObligationFromDebtAction,
        private BuildObligationAcceptanceDocumentAction $buildAcceptanceDocument,
        private RecordObligationAcceptanceSnapshotAction $recordAcceptanceSnapshot,
    ) {
    }

    /**
     * @return array<string, mixed>
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Debt $debt,
        int $actorId,
        DebtParticipantStatusEnum $decision,
        ?string $acceptedDocumentHash = null,
        array $acceptanceMetadata = [],
    ): array {
        if (! in_array($decision, [DebtParticipantStatusEnum::ACCEPTED, DebtParticipantStatusEnum::REJECTED], true)) {
            throw new DomainException(
                message: 'Invalid debt participant decision.',
                status: 422,
                codeKey: 'debt.participant_decision_invalid'
            );
        }

        return DB::transaction(function () use ($scopeType, $scopeId, $debt, $actorId, $decision, $acceptedDocumentHash, $acceptanceMetadata): array {
            /** @var Debt $locked */
            $locked = Debt::query()
                ->whereKey($debt->id)
                ->lockForUpdate()
                ->firstOrFail();

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($lockedScopeType !== $scopeType->value || (int) $locked->scope_id !== $scopeId) {
                throw new DomainException(
                    message: 'Debt does not belong to this scope.',
                    status: 404,
                    codeKey: 'debt.not_in_scope'
                );
            }

            if ($locked->status === DebtStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Debt must be finalized before participants can decide.',
                    status: 409,
                    codeKey: 'debt.not_finalized'
                );
            }

            if (in_array($locked->status, [DebtStatusEnum::SETTLED, DebtStatusEnum::CANCELLED], true)) {
                throw new DomainException(
                    message: 'Debt participant decisions are closed.',
                    status: 409,
                    codeKey: 'debt.participant_decision_closed'
                );
            }

            /** @var DebtParticipant|null $participant */
            $participant = $locked->participants()
                ->where('user_id', $actorId)
                ->lockForUpdate()
                ->first();

            if (! $participant instanceof DebtParticipant) {
                throw new DomainException(
                    message: 'You are not a participant in this debt.',
                    status: 403,
                    codeKey: 'debt.participant_not_found'
                );
            }

            $acceptanceSnapshot = null;
            if ($decision === DebtParticipantStatusEnum::ACCEPTED) {
                $document = $this->buildAcceptanceDocument->forDebt($locked, $actorId);
                $this->assertAcceptedDocumentHash($acceptedDocumentHash, $document['content_hash'] ?? null);
                $acceptanceSnapshot = $this->recordAcceptanceSnapshot->execute(
                    document: $document,
                    actorId: $actorId,
                    metadata: $acceptanceMetadata,
                );
            }

            if ($participant->status !== $decision) {
                if ($participant->status !== DebtParticipantStatusEnum::PENDING) {
                    throw new DomainException(
                        message: 'Debt participant decision cannot be changed.',
                        status: 409,
                        codeKey: 'debt.participant_decision_locked'
                    );
                }

                $participant->status = $decision;
                $participant->save();
            }

            $obligations = $this->createObligationFromDebtAction->execute($locked->refresh());
            $updated = $locked->refresh();

            return [
                'debt' => $updated,
                'debt_id' => (int) $updated->id,
                'status' => (int) $updated->status->value,
                'participant_status' => (int) $participant->status->value,
                'obligations' => $obligations,
                'acceptance_snapshot' => $acceptanceSnapshot === null ? null : [
                    'id' => (int) $acceptanceSnapshot->id,
                    'document_version' => (string) $acceptanceSnapshot->document_version,
                    'document_hash' => (string) $acceptanceSnapshot->document_hash,
                    'accepted_at' => $acceptanceSnapshot->accepted_at?->toIso8601String(),
                ],
            ];
        });
    }

    private function assertAcceptedDocumentHash(?string $acceptedDocumentHash, mixed $currentDocumentHash): void
    {
        if (! is_string($acceptedDocumentHash) || trim($acceptedDocumentHash) === '') {
            throw new DomainException(
                message: 'Accepted obligation document hash is required.',
                status: 422,
                codeKey: 'obligation_acceptance.document_hash_required'
            );
        }

        if (! is_string($currentDocumentHash) || ! hash_equals($currentDocumentHash, $acceptedDocumentHash)) {
            throw new DomainException(
                message: 'Accepted obligation document is outdated. Refresh the preview and try again.',
                status: 409,
                codeKey: 'obligation_acceptance.document_hash_mismatch'
            );
        }
    }
}
