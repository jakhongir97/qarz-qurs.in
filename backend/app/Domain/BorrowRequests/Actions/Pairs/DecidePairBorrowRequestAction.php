<?php

declare(strict_types=1);

namespace App\Domain\BorrowRequests\Actions\Pairs;

use App\Domain\BorrowRequests\Actions\EnsurePairBorrowRequestAccessAction;
use App\Domain\BorrowRequests\Actions\RecordBorrowRequestEventAction;
use App\Domain\BorrowRequests\Enums\BorrowRequestStatusEnum;
use App\Domain\BorrowRequests\Models\BorrowRequest;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class DecidePairBorrowRequestAction
{
    public function __construct(
        private EnsurePairBorrowRequestAccessAction $ensureAccess,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
        private RecordBorrowRequestEventAction $recordEvent,
    ) {
    }

    public function execute(Pair $pair, BorrowRequest $borrowRequest, int $actorId, string $decision): BorrowRequest
    {
        $this->ensureAccess->execute($pair, $borrowRequest, $actorId);

        if ((int) $borrowRequest->lender_id !== $actorId) {
            throw new DomainException(
                message: 'Only the lender can decide this request.',
                status: 403,
                codeKey: 'borrow_request.decision.forbidden'
            );
        }

        if (! in_array($decision, ['accept', 'reject'], true)) {
            throw new DomainException(
                message: 'Invalid borrow request decision.',
                status: 422,
                codeKey: 'borrow_request.decision.invalid'
            );
        }

        /** @var BorrowRequest $updated */
        $updated = DB::transaction(function () use ($borrowRequest, $actorId, $decision): BorrowRequest {
            /** @var BorrowRequest $locked */
            $locked = BorrowRequest::query()->lockForUpdate()->findOrFail((int) $borrowRequest->id);

            if ($locked->status !== BorrowRequestStatusEnum::PENDING) {
                throw new DomainException(
                    message: 'Borrow request cannot be decided in its current state.',
                    status: 409,
                    codeKey: 'borrow_request.decision.invalid_state'
                );
            }

            if ($decision === 'accept') {
                $locked->status = BorrowRequestStatusEnum::APPROVED_AWAITING_DISBURSEMENT;
                $locked->accepted_at = now();
            } else {
                $locked->status = BorrowRequestStatusEnum::REJECTED;
                $locked->rejected_at = now();
            }

            $locked->save();

            $eventType = $decision === 'accept'
                ? 'borrow_request.accepted'
                : 'borrow_request.rejected';

            $this->recordEvent->execute(
                borrowRequestId: (int) $locked->id,
                actorId: $actorId,
                type: $eventType,
                payload: [
                    'status' => (int) $locked->status->value,
                ],
            );

            return $locked;
        });

        $eventType = $decision === 'accept'
            ? 'borrow_request.accepted'
            : 'borrow_request.rejected';

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: $eventType,
            entityType: 'borrow_request',
            entityId: (int) $updated->id,
            payload: [
                'status' => (int) $updated->status->value,
            ],
        );

        return $updated->refresh();
    }
}
