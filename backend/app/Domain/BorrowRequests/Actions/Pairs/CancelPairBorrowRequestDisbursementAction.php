<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Actions\EnsurePairBorrowRequestAccessAction;
use App\Domain\BorrowRequests\Actions\RecordBorrowRequestEventAction;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\BorrowRequests\Models\BorrowRequestDisbursement;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class CancelPairBorrowRequestDisbursementAction
{
    public function __construct(
        private EnsurePairBorrowRequestAccessAction $ensureAccess,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private RecordBorrowRequestEventAction $recordEvent,
    ) {
    }

    public function execute(Pair $pair, BorrowRequest $borrowRequest, int $actorId, ?string $reason = null): BorrowRequest
    {
        $this->ensureAccess->execute($pair, $borrowRequest, $actorId);

        if ((int) $borrowRequest->lender_id !== $actorId) {
            throw new DomainException(
                message: 'Only the lender can cancel a disbursement attempt.',
                status: 403,
                codeKey: 'borrow_request.disbursement_cancel.forbidden'
            );
        }

        /** @var BorrowRequest $updated */
        $updated = DB::transaction(function () use ($borrowRequest, $actorId, $reason): BorrowRequest {
            /** @var BorrowRequest $locked */
            $locked = BorrowRequest::query()->lockForUpdate()->findOrFail((int) $borrowRequest->id);

            if ($locked->status !== BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS) {
                throw new DomainException(
                    message: 'Borrow request is not in a cancellable disbursement state.',
                    status: 409,
                    codeKey: 'borrow_request.disbursement_cancel.invalid_state'
                );
            }

            /** @var BorrowRequestDisbursement|null $disbursement */
            $disbursement = BorrowRequestDisbursement::query()
                ->where('borrow_request_id', (int) $locked->id)
                ->orderByDesc('id')
                ->lockForUpdate()
                ->first();

            if (! $disbursement instanceof BorrowRequestDisbursement) {
                throw new DomainException(
                    message: 'No active disbursement attempt found.',
                    status: 409,
                    codeKey: 'borrow_request.disbursement_cancel.missing_disbursement'
                );
            }

            if ($disbursement->status === BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER) {
                throw new DomainException(
                    message: 'Cash has already been marked as handed over. Borrower must confirm or dispute receipt.',
                    status: 409,
                    codeKey: 'borrow_request.disbursement_cancel.cash_already_handed_over'
                );
            }

            if ($disbursement->status !== BorrowRequestDisbursementStatusEnum::STARTED) {
                throw new DomainException(
                    message: 'Disbursement attempt cannot be cancelled in its current state.',
                    status: 409,
                    codeKey: 'borrow_request.disbursement_cancel.invalid_disbursement'
                );
            }

            $disbursement->status = BorrowRequestDisbursementStatusEnum::CANCELLED;
            $disbursement->failure_reason = $this->normalizeReason($reason) ?? 'Disbursement cancelled by lender before handover.';
            $disbursement->failed_at = now();
            $disbursement->save();

            $locked->status = BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT;
            $locked->save();

            $this->recordEvent->execute(
                borrowRequestId: (int) $locked->id,
                actorId: $actorId,
                type: 'borrow_request.disbursement_cancelled',
                payload: [
                    'disbursement_id' => (int) $disbursement->id,
                    'status' => (int) $locked->status->value,
                    'disbursement_status' => (int) $disbursement->status->value,
                ],
            );

            return $locked;
        }, 3);

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'borrow_request.disbursement_cancelled',
            entityType: 'borrow_request',
            entityId: (int) $updated->id,
            payload: [
                'status' => (int) $updated->status->value,
            ],
        );

        return $updated->refresh();
    }

    private function normalizeReason(?string $reason): ?string
    {
        if ($reason === null) {
            return null;
        }

        $reason = trim($reason);

        return $reason === '' ? null : $reason;
    }
}
