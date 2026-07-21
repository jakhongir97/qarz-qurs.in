<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class CancelCashPaymentRequestAction
{
    public function __construct(
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    public function execute(CashPaymentRequest $cashPaymentRequest, int $actorId, ?string $reason = null): CashPaymentRequest
    {
        if ((int) $cashPaymentRequest->payer_id !== $actorId) {
            throw new DomainException(
                message: 'Only the payer can cancel this cash payment.',
                status: 403,
                codeKey: 'cash_payment.cancel.forbidden'
            );
        }

        /** @var CashPaymentRequest $updated */
        $updated = DB::transaction(function () use ($cashPaymentRequest, $reason): CashPaymentRequest {
            /** @var CashPaymentRequest $locked */
            $locked = CashPaymentRequest::query()
                ->whereKey((int) $cashPaymentRequest->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($locked->status !== CashPaymentRequestStatusEnum::PENDING) {
                throw new DomainException(
                    message: 'Only pending cash payments can be cancelled.',
                    status: 409,
                    codeKey: 'cash_payment.cancel.invalid_state'
                );
            }

            $locked->status = CashPaymentRequestStatusEnum::CANCELLED;
            $locked->cancelled_at = now();
            $locked->failure_reason = $this->normalizeReason($reason);
            $locked->save();

            return $locked->refresh()->load(['allocations.obligation']);
        });

        $this->broadcastScopeUpdate->execute(
            scopeType: $updated->scope_type,
            scopeId: (int) $updated->scope_id,
            actorId: $actorId,
            type: 'cash_payment.cancelled',
            entityType: 'cash_payment_request',
            entityId: (int) $updated->id,
            payload: [
                'status' => $updated->status->value,
                'reason' => $updated->failure_reason,
            ],
        );

        return $updated;
    }

    private function normalizeReason(?string $reason): ?string
    {
        $reason = is_string($reason) ? trim($reason) : '';

        return $reason === '' ? null : mb_substr($reason, 0, 255);
    }
}
