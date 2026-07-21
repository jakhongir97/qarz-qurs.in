<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Models\Debt;
use App\Domain\Obligations\Actions\AllocateObligationPaymentCoreAction;
use App\Domain\Obligations\Actions\ApplyScopeAutoNettingAction;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * Core contribution logic for debts.
 *
 * - Scope-agnostic: works for GROUP and PAIR via (scope_type, scope_id).
 * - Does NOT perform membership checks (wrappers must do that).
 * - Finds the payable obligation (actor -> borrower) and allocates payment.
 */
final readonly class AddDebtContributionCoreAction
{
    public function __construct(
        private AllocateObligationPaymentCoreAction $allocatePaymentCore,
        private ApplyScopeAutoNettingAction $applyScopeAutoNetting,
    ) {
    }

    /**
     * @param int|string|float $amount major units (e.g. 12.50) or minor units (int). If string/float, it is treated as major units.
     *
     * @return array<string, mixed>
     *
     * @throws Throwable
     */
    public function execute(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        Debt $debt,
        int $actorId,
        int|string|float $amount,
        ?string $idempotencyKey = null,
    ): array {
        // Basic scope ownership check (wrappers also gate by route scope; this prevents cross-scope access).
        $debtScopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if ($debtScopeType !== $scopeType->value || (int) $debt->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Debt does not belong to this scope.',
                status: 404,
                codeKey: 'debt.not_in_scope'
            );
        }

        $amountMinor = $this->toMinorUnits($amount);
        if ($amountMinor <= 0) {
            throw new DomainException(
                message: 'Payment amount must be greater than zero.',
                status: 422,
                codeKey: 'obligation.payment_amount_invalid'
            );
        }

        $result = DB::transaction(function () use ($scopeType, $scopeId, $debt, $actorId, $amountMinor, $idempotencyKey): array {
            /** @var Debt $lockedDebt */
            $lockedDebt = Debt::query()->lockForUpdate()->findOrFail((int) $debt->id);

            // Find the payable obligation for this actor (member) -> borrower (creditor)
            $obligation = Obligation::query()
                ->where('scope_type', $scopeType->value)
                ->where('scope_id', $scopeId)
                ->where('source_type', ObligationSourceTypeEnum::DEBT)
                ->where('source_id', (int) $lockedDebt->id)
                ->where('creditor_id', (int) $lockedDebt->borrower_id)
                ->where('debtor_id', (int) $actorId)
                ->lockForUpdate()
                ->first();

            if ($obligation === null) {
                throw new DomainException(
                    message: 'No payable obligation found for this debt and user.',
                    status: 404,
                    codeKey: 'debt.obligation_not_found'
                );
            }

            // Remaining is derived from allocations (model method)
            $remaining = (int) $obligation->remainingAmount();
            if ($remaining <= 0) {
                throw new DomainException(
                    message: 'Obligation is already covered.',
                    status: 409,
                    codeKey: 'obligation.already_settled'
                );
            }

            if ($amountMinor > $remaining) {
                throw new DomainException(
                    message: 'Payment amount exceeds remaining obligation amount.',
                    status: 422,
                    codeKey: 'obligation.payment_exceeds_remaining'
                );
            }

            // Allocate payment through the obligations core allocator.
            // NOTE: this is the single place that should create ObligationPayment / allocations.
            $payment = $this->allocatePaymentCore->execute(
                scopeType: $scopeType,
                scopeId: $scopeId,
                obligationId: $obligation->id,
                payerId: $actorId,
                amountMinor: $amountMinor,
                idempotencyKey: $idempotencyKey,
            );

            // Refresh obligation state after allocation
            $obligation->refresh();

            $amountPaid = (int) $obligation->allocations()->sum('amount');
            $remainingAfter = max(((int) $obligation->amount) - $amountPaid, 0);

            return [
                'debt_id' => (int) $lockedDebt->id,
                'scope_type' => $scopeType->value,
                'scope_id' => (int) $scopeId,
                'mode' => $lockedDebt->mode instanceof \BackedEnum ? $lockedDebt->mode->value : (int) $lockedDebt->mode,
                'obligation' => [
                    'id' => (int) $obligation->id,
                    'creditor_id' => (int) $obligation->creditor_id,
                    'debtor_id' => (int) $obligation->debtor_id,
                    'amount' => (int) $obligation->amount,
                    'amount_paid' => $amountPaid,
                    'remaining_amount' => $remainingAfter,
                    'status' => (int) $obligation->statusEnum()->value,
                ],
                'payment' => $payment,
            ];
        });

        $this->applyScopeAutoNetting->execute($scopeType, $scopeId);

        return $result;
    }

    /**
     * Convert provided amount into minor units (int).
     * - If int is provided, it is assumed to already be minor units.
     * - If string/float is provided, it is treated as major units with up to 2 decimals.
     */
    private function toMinorUnits(int|string|float $amount): int
    {
        if (is_int($amount)) {
            return $amount;
        }

        // Normalize string/float -> string
        $value = is_float($amount) ? number_format($amount, 2, '.', '') : trim((string) $amount);

        // Allow "12", "12.3", "12.34"
        if (! preg_match('/^\d+(?:\.\d{1,2})?$/', $value)) {
            throw new DomainException(
                message: 'Invalid amount format.',
                status: 422,
                codeKey: 'amount.invalid_format'
            );
        }

        if (! str_contains($value, '.')) {
            return ((int) $value) * 100;
        }

        [$whole, $fraction] = explode('.', $value, 2);
        $fraction = str_pad($fraction, 2, '0');

        return ((int) $whole) * 100 + (int) $fraction;
    }
}
