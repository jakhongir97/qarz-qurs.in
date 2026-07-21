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

final readonly class MarkBorrowRequestCashHandedOverAction
{
    public function __construct(
        private EnsurePairBorrowRequestAccessAction $ensureAccess,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private RecordBorrowRequestEventAction $recordEvent,
    ) {
    }

    public function execute(Pair $pair, BorrowRequest $borrowRequest, int $actorId): BorrowRequest
    {
        $this->ensureAccess->execute($pair, $borrowRequest, $actorId);

        if ((int) $borrowRequest->lender_id !== $actorId) {
            throw new DomainException(
                message: 'Only the lender can mark cash as handed over.',
                status: 403,
                codeKey: 'borrow_request.cash_handover.forbidden'
            );
        }

        /** @var BorrowRequest $updated */
        $updated = DB::transaction(function () use ($borrowRequest, $actorId): BorrowRequest {
            /** @var BorrowRequest $locked */
            $locked = BorrowRequest::query()->lockForUpdate()->findOrFail((int) $borrowRequest->id);

            if ($locked->status !== BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS) {
                throw new DomainException(
                    message: 'Borrow request is not waiting for cash handover.',
                    status: 409,
                    codeKey: 'borrow_request.cash_handover.invalid_state'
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
                || $disbursement->status !== BorrowRequestDisbursementStatusEnum::STARTED) {
                throw new DomainException(
                    message: 'Cash disbursement is not ready for handover confirmation.',
                    status: 409,
                    codeKey: 'borrow_request.cash_handover.invalid_disbursement'
                );
            }

            $disbursement->status = BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER;
            $disbursement->handed_over_by_user_id = $actorId;
            $disbursement->handed_over_at = now();
            $disbursement->save();

            $this->recordEvent->execute(
                borrowRequestId: (int) $locked->id,
                actorId: $actorId,
                type: 'borrow_request.cash_handed_over',
                payload: [
                    'disbursement_id' => (int) $disbursement->id,
                    'status' => (int) $disbursement->status->value,
                ],
            );

            return $locked;
        }, 3);

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'borrow_request.cash_handed_over',
            entityType: 'borrow_request',
            entityId: (int) $updated->id,
            payload: [],
        );

        return $updated->refresh();
    }
}
