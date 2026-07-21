<?php

declare(strict_types=1);

namespace App\Domain\Payments\Support;

use App\Domain\Obligations\Models\Obligation;
use App\Domain\Payments\Models\CashPaymentRequest;
use App\Domain\Payments\Models\CashPaymentRequestAllocation;
use App\Domain\Shared\Support\Money;

final class CashPaymentRequestFormatter
{
    /**
     * @return array<string, mixed>
     */
    public static function format(CashPaymentRequest $request): array
    {
        $request->loadMissing(['allocations.obligation']);

        return [
            'id' => (int) $request->id,
            'scope_type' => $request->scope_type->value,
            'scope_id' => (int) $request->scope_id,
            'payer_id' => (int) $request->payer_id,
            'receiver_id' => (int) $request->receiver_id,
            'amount' => Money::fromMinor((int) $request->amount),
            'currency_code' => $request->currency_code->value,
            'tender_amount' => $request->tender_amount !== null
                ? Money::fromMinor((int) $request->tender_amount)
                : null,
            'tender_currency_code' => $request->tender_currency_code?->value,
            'reviewed_fx_rate' => $request->reviewed_fx_rate,
            'status' => $request->status->value,
            'status_label' => $request->status->label(),
            'idempotency_key' => $request->idempotency_key,
            'confirmed_payment_id' => $request->confirmed_payment_id,
            'failure_reason' => $request->failure_reason,
            'requested_at' => $request->requested_at?->toIso8601String(),
            'confirmed_at' => $request->confirmed_at?->toIso8601String(),
            'cancelled_at' => $request->cancelled_at?->toIso8601String(),
            'disputed_at' => $request->disputed_at?->toIso8601String(),
            'expires_at' => $request->expires_at?->toIso8601String(),
            'allocations' => $request->allocations
                ->map(static fn (CashPaymentRequestAllocation $allocation): array => self::formatAllocation($allocation))
                ->values()
                ->all(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private static function formatAllocation(CashPaymentRequestAllocation $allocation): array
    {
        /** @var Obligation|null $obligation */
        $obligation = $allocation->obligation;

        return [
            'obligation_id' => (int) $allocation->obligation_id,
            'source_type' => $obligation?->source_type->value,
            'source_id' => $obligation?->source_id,
            'creditor_id' => $obligation?->creditor_id,
            'debtor_id' => $obligation?->debtor_id,
            'amount' => Money::fromMinor((int) $allocation->amount),
            'currency_code' => $obligation?->currency_code->value,
        ];
    }
}
