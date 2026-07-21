<?php

declare(strict_types=1);

namespace App\Domain\Payments\Actions;

use App\Domain\Obligations\Actions\AllocateObligationPaymentCoreAction;
use App\Domain\Obligations\Actions\ApplyScopeAutoNettingAction;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Payments\Enums\CashPaymentRequestStatusEnum;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\CashPaymentRequestAllocation;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;

final readonly class ConfirmCashPaymentRequestAction
{
    public function __construct(
        private AllocateObligationPaymentCoreAction $allocator,
        private ApplyScopeAutoNettingAction $applyScopeAutoNetting,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {
    }

    public function execute(CashPaymentRequest $cashPaymentRequest, int $actorId): CashPaymentRequest
    {
        if ((int) $cashPaymentRequest->receiver_id !== $actorId) {
            throw new DomainException(
                message: 'Only the cash receiver can confirm this payment.',
                status: 403,
                codeKey: 'cash_payment.confirm.forbidden'
            );
        }

        $obligationIds = CashPaymentRequestAllocation::query()
            ->where('cash_payment_request_id', (int) $cashPaymentRequest->id)
            ->orderBy('obligation_id')
            ->pluck('obligation_id');
        $expired = false;

        /** @var CashPaymentRequest $updated */
        $updated = DB::transaction(function () use ($cashPaymentRequest, $obligationIds, &$expired): CashPaymentRequest {
            $expired = false;

            if ($obligationIds->isNotEmpty()) {
                $this->allocator->lockParentSourcesForObligations($obligationIds->all());
                Obligation::query()
                    ->whereIn('id', $obligationIds->all())
                    ->orderBy('id')
                    ->lockForUpdate()
                    ->get();
            }

            /** @var CashPaymentRequest $locked */
            $locked = CashPaymentRequest::query()
                ->whereKey((int) $cashPaymentRequest->id)
                ->lockForUpdate()
                ->firstOrFail();

            if ($locked->status === CashPaymentRequestStatusEnum::CONFIRMED) {
                return $locked->refresh()->load(['allocations.obligation']);
            }

            if ($locked->status === CashPaymentRequestStatusEnum::PENDING && $locked->isExpired()) {
                $locked->status = CashPaymentRequestStatusEnum::EXPIRED;
                if ($locked->failure_reason === null) {
                    $locked->failure_reason = 'Cash payment request expired before receiver confirmation.';
                }
                $locked->save();
                $expired = true;

                return $locked->refresh()->load(['allocations.obligation']);
            }

            if ($locked->status !== CashPaymentRequestStatusEnum::PENDING) {
                throw new DomainException(
                    message: 'Only pending cash payments can be confirmed.',
                    status: 409,
                    codeKey: 'cash_payment.confirm.invalid_state'
                );
            }

            $locked->load(['allocations']);
            if ($locked->allocations->isEmpty()) {
                throw new DomainException(
                    message: 'Cash payment request has no allocations.',
                    status: 409,
                    codeKey: 'cash_payment.confirm.no_allocations'
                );
            }

            $payment = ObligationPayment::create([
                'scope_type' => $locked->scope_type,
                'scope_id' => (int) $locked->scope_id,
                'payer_id' => (int) $locked->payer_id,
                'amount' => (int) $locked->amount,
                'paid_at' => now(),
                'idempotency_key' => null,
            ]);

            foreach ($locked->allocations as $allocation) {
                /** @var CashPaymentRequestAllocation $allocation */
                $this->allocator->allocateExistingPayment(
                    payment: $payment,
                    scopeType: $locked->scope_type,
                    scopeId: (int) $locked->scope_id,
                    obligationId: (int) $allocation->obligation_id,
                    payerId: (int) $locked->payer_id,
                    amountMinor: (int) $allocation->amount,
                );
            }

            $locked->status = CashPaymentRequestStatusEnum::CONFIRMED;
            $locked->confirmed_payment_id = (int) $payment->id;
            $locked->confirmed_at = now();
            $locked->save();

            $this->applyScopeAutoNetting->execute($locked->scope_type, (int) $locked->scope_id);

            return $locked->refresh()->load(['allocations.obligation']);
        }, 3);

        if ($expired) {
            $this->broadcastScopeUpdate->execute(
                scopeType: $updated->scope_type,
                scopeId: (int) $updated->scope_id,
                actorId: $actorId,
                type: 'cash_payment.expired',
                entityType: 'cash_payment_request',
                entityId: (int) $updated->id,
                payload: [
                    'status' => $updated->status->value,
                    'reason' => $updated->failure_reason,
                ],
            );

            throw new DomainException(
                message: 'This cash payment request expired before confirmation.',
                status: 409,
                codeKey: 'cash_payment.confirm.expired'
            );
        }

        $this->broadcastScopeUpdate->execute(
            scopeType: $updated->scope_type,
            scopeId: (int) $updated->scope_id,
            actorId: $actorId,
            type: 'cash_payment.confirmed',
            entityType: 'cash_payment_request',
            entityId: (int) $updated->id,
            payload: [
                'status' => $updated->status->value,
                'confirmed_payment_id' => $updated->confirmed_payment_id,
                'amount' => (int) $updated->amount,
                'currency_code' => $updated->currency_code->value,
            ],
        );

        return $updated;
    }
}
