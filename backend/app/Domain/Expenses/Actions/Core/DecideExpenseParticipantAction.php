<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Enums\ExpenseParticipantStatusEnum;
use App\Domain\Expenses\Enums\ExpenseStatusEnum;
use App\Domain\Expenses\Models\Expense;
use App\Domain\Expenses\Models\ExpenseParticipant;
use App\Domain\Obligations\Actions\BuildObligationAcceptanceDocumentAction;
use App\Domain\Obligations\Actions\CreateObligationsFromExpenseAction;
use App\Domain\Obligations\Actions\RecordObligationAcceptanceSnapshotAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class DecideExpenseParticipantAction
{
    public function __construct(
        private CreateObligationsFromExpenseAction $createObligationsFromExpenseAction,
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
        Expense $expense,
        int $actorId,
        ExpenseParticipantStatusEnum $decision,
        ?string $acceptedDocumentHash = null,
        array $acceptanceMetadata = [],
    ): array {
        if (! in_array($decision, [ExpenseParticipantStatusEnum::ACCEPTED, ExpenseParticipantStatusEnum::REJECTED], true)) {
            throw new DomainException(
                message: 'Invalid expense participant decision.',
                status: 422,
                codeKey: 'expense.participant_decision_invalid'
            );
        }

        /** @var array<string, mixed> $decisionResult */
        return DB::transaction(function () use ($scopeType, $scopeId, $expense, $actorId, $decision, $acceptedDocumentHash, $acceptanceMetadata): array {
            /** @var Expense $locked */
            $locked = Expense::query()
                ->whereKey($expense->id)
                ->lockForUpdate()
                ->firstOrFail();

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($lockedScopeType !== $scopeType->value || (int) $locked->scope_id !== $scopeId) {
                throw new DomainException(
                    message: 'Expense does not belong to this scope.',
                    status: 404,
                    codeKey: 'expense.not_in_scope'
                );
            }

            if ($locked->status === ExpenseStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Expense must be finalized before participants can decide.',
                    status: 409,
                    codeKey: 'expense.not_finalized'
                );
            }

            if (in_array($locked->status, [ExpenseStatusEnum::SETTLED, ExpenseStatusEnum::CLOSED], true)) {
                throw new DomainException(
                    message: 'Expense participant decisions are closed.',
                    status: 409,
                    codeKey: 'expense.participant_decision_closed'
                );
            }

            /** @var ExpenseParticipant|null $participant */
            $participant = $locked->participants()
                ->where('user_id', $actorId)
                ->lockForUpdate()
                ->first();

            if (! $participant instanceof ExpenseParticipant) {
                throw new DomainException(
                    message: 'You are not a participant in this expense.',
                    status: 403,
                    codeKey: 'expense.participant_not_found'
                );
            }

            $acceptanceSnapshot = null;
            if ($decision === ExpenseParticipantStatusEnum::ACCEPTED) {
                $document = $this->buildAcceptanceDocument->forExpense($locked, $actorId);
                $this->assertAcceptedDocumentHash($acceptedDocumentHash, $document['content_hash'] ?? null);
                $acceptanceSnapshot = $this->recordAcceptanceSnapshot->execute(
                    document: $document,
                    actorId: $actorId,
                    metadata: $acceptanceMetadata,
                );
            }

            if ($participant->status !== $decision) {
                if ($participant->status !== ExpenseParticipantStatusEnum::PENDING) {
                    throw new DomainException(
                        message: 'Expense participant decision cannot be changed.',
                        status: 409,
                        codeKey: 'expense.participant_decision_locked'
                    );
                }

                $participant->status = $decision;
                $participant->save();
            }

            $obligations = $this->createObligationsFromExpenseAction->execute($locked->refresh());
            $updated = $locked->refresh();

            return [
                'expense' => $updated,
                'expense_id' => (int) $updated->id,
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
