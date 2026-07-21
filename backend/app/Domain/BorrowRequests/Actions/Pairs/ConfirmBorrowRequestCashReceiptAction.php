<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Actions\CreateBorrowRequestObligationAction;
use App\Domain\BorrowRequests\Actions\EnsurePairBorrowRequestAccessAction;
use App\Domain\BorrowRequests\Actions\RecordBorrowRequestEventAction;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementMethodEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestDisbursementStatusEnum;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\BorrowRequests\Models\BorrowRequestDisbursement;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class ConfirmBorrowRequestCashReceiptAction
{
    public function __construct(
        private EnsurePairBorrowRequestAccessAction $ensureAccess,
        private CreateBorrowRequestObligationAction $createBorrowRequestObligation,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private RecordBorrowRequestEventAction $recordEvent,
    ) {
    }

    public function execute(Pair $pair, BorrowRequest $borrowRequest, int $actorId): BorrowRequest
    {
        $this->ensureAccess->execute($pair, $borrowRequest, $actorId);

        if ((int) $borrowRequest->borrower_id !== $actorId) {
            throw new DomainException(
                message: 'Only the borrower can confirm cash receipt.',
                status: 403,
                codeKey: 'borrow_request.cash_receipt.forbidden'
            );
        }

        /** @var BorrowRequest $updated */
        $updated = DB::transaction(function () use ($borrowRequest, $actorId): BorrowRequest {
            /** @var BorrowRequest $locked */
            $locked = BorrowRequest::query()->lockForUpdate()->findOrFail((int) $borrowRequest->id);

            if ($locked->status !== BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS) {
                throw new DomainException(
                    message: 'Borrow request is not waiting for receipt confirmation.',
                    status: 409,
                    codeKey: 'borrow_request.cash_receipt.invalid_state'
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
                    message: 'Cash disbursement is not ready for receipt confirmation.',
                    status: 409,
                    codeKey: 'borrow_request.cash_receipt.invalid_disbursement'
                );
            }

            $disbursement->status = BorrowRequestDisbursementStatusEnum::SUCCEEDED;
            $disbursement->received_by_user_id = $actorId;
            $disbursement->completed_at = now();
            $disbursement->save();

            $locked->status = BorrowRequestStatusEnum::FUNDED;
            $locked->funded_at = now();
            $locked->save();

            $obligation = $this->createBorrowRequestObligation->execute($locked);
            $locked = $locked->refresh();

            $this->recordEvent->execute(
                borrowRequestId: (int) $locked->id,
                actorId: $actorId,
                type: 'borrow_request.funded',
                payload: [
                    'disbursement_id' => (int) $disbursement->id,
                    'obligation_id' => (int) $obligation->id,
                    'status' => (int) $locked->status->value,
                ],
            );

            return $locked;
        }, 3);

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'borrow_request.funded',
            entityType: 'borrow_request',
            entityId: (int) $updated->id,
            payload: [
                'status' => (int) $updated->status->value,
            ],
        );

        return $updated->refresh();
    }
}
