<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Actions\EnsurePairBorrowRequestAccessAction;
use App\Domain\BorrowRequests\Actions\RecordBorrowRequestEventAction;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\BorrowRequests\Models\BorrowRequestDisbursement;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class DisputeBorrowRequestCashReceiptAction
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

        if ((int) $borrowRequest->borrower_id !== $actorId) {
            throw new DomainException(
                message: 'Only the borrower can dispute cash receipt.',
                status: 403,
                codeKey: 'borrow_request.cash_receipt_dispute.forbidden'
            );
        }

        /** @var BorrowRequest $updated */
        $updated = DB::transaction(function () use ($borrowRequest, $actorId, $reason): BorrowRequest {
            /** @var BorrowRequest $locked */
            $locked = BorrowRequest::query()->lockForUpdate()->findOrFail((int) $borrowRequest->id);

            if ($locked->status !== BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS) {
                throw new DomainException(
                    message: 'Borrow request is not waiting for cash receipt resolution.',
                    status: 409,
                    codeKey: 'borrow_request.cash_receipt_dispute.invalid_state'
                );
            }

            /** @var BorrowRequestDisbursement|null $disbursement */
            $disbursement = BorrowRequestDisbursement::query()
                ->where('borrow_request_id', (int) $locked->id)
                ->orderByDesc('id')
                ->lockForUpdate()
                ->first();

            if (! $disbursement instanceof BorrowRequestDisbursement
                || $disbursement->method !== BorrowRequestDisbursementMethodEnum::CASH
                || $disbursement->status !== BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER) {
                throw new DomainException(
                    message: 'Cash receipt cannot be disputed in its current state.',
                    status: 409,
                    codeKey: 'borrow_request.cash_receipt_dispute.invalid_disbursement'
                );
            }

            $disbursement->status = BorrowRequestDisbursementStatusEnum::DISPUTED;
            $disbursement->failure_reason = $this->normalizeReason($reason) ?? 'Borrower disputed cash receipt.';
            $disbursement->failed_at = now();
            $disbursement->save();

            $locked->status = BorrowRequestStatusEnum::DISPUTED;
            $locked->save();

            $this->recordEvent->execute(
                borrowRequestId: (int) $locked->id,
                actorId: $actorId,
                type: 'borrow_request.cash_receipt_disputed',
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
            type: 'borrow_request.cash_receipt_disputed',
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
