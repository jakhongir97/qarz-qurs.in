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

final readonly class StartPairBorrowRequestDisbursementAction
{
    public function __construct(
        private EnsurePairBorrowRequestAccessAction $ensureAccess,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private RecordBorrowRequestEventAction $recordEvent,
    ) {
    }

    public function execute(
        Pair $pair,
        BorrowRequest $borrowRequest,
        int $actorId,
        BorrowRequestDisbursementMethodEnum $method,
    ): BorrowRequest {
        $this->ensureAccess->execute($pair, $borrowRequest, $actorId);

        if ((int) $borrowRequest->lender_id !== $actorId) {
            throw new DomainException(
                message: 'Only the lender can start disbursement.',
                status: 403,
                codeKey: 'borrow_request.disbursement.forbidden'
            );
        }

        if ($method === BorrowRequestDisbursementMethodEnum::ONLINE_TRANSFER) {
            throw new DomainException(
                message: 'Online transfer is not available yet.',
                status: 409,
                codeKey: 'borrow_request.disbursement.online_transfer_unavailable'
            );
        }

        /** @var BorrowRequest $updated */
        $updated = DB::transaction(function () use ($borrowRequest, $actorId, $method): BorrowRequest {
            /** @var BorrowRequest $locked */
            $locked = BorrowRequest::query()->lockForUpdate()->findOrFail((int) $borrowRequest->id);

            if (! in_array($locked->status, [
                BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT,
                BorrowRequestStatusEnum::FAILED_RETRYABLE,
            ], true)) {
                throw new DomainException(
                    message: 'Borrow request cannot start disbursement in its current state.',
                    status: 409,
                    codeKey: 'borrow_request.disbursement.invalid_state'
                );
            }

            $activeDisbursementExists = BorrowRequestDisbursement::query()
                ->where('borrow_request_id', (int) $locked->id)
                ->whereIn('status', [
                    BorrowRequestDisbursementStatusEnum::STARTED->value,
                    BorrowRequestDisbursementStatusEnum::CASH_HANDED_OVER->value,
                ])
                ->lockForUpdate()
                ->exists();

            if ($activeDisbursementExists) {
                throw new DomainException(
                    message: 'Borrow request already has an active disbursement attempt.',
                    status: 409,
                    codeKey: 'borrow_request.disbursement.already_active'
                );
            }

            BorrowRequestDisbursement::query()->create([
                'borrow_request_id' => (int) $locked->id,
                'method' => $method,
                'status' => BorrowRequestDisbursementStatusEnum::STARTED,
                'started_by_user_id' => $actorId,
                'started_at' => now(),
            ]);

            $locked->status = BorrowRequestStatusEnum::DISBURSEMENT_IN_PROGRESS;
            $locked->save();

            $this->recordEvent->execute(
                borrowRequestId: (int) $locked->id,
                actorId: $actorId,
                type: 'borrow_request.disbursement_started',
                payload: [
                    'status' => (int) $locked->status->value,
                    'method' => (int) $method->value,
                ],
            );

            return $locked;
        }, 3);

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'borrow_request.disbursement_started',
            entityType: 'borrow_request',
            entityId: (int) $updated->id,
            payload: [
                'status' => (int) $updated->status->value,
                'method' => (int) $method->value,
            ],
        );

        return $updated->refresh();
    }
}
