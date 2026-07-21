<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Core;

use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Obligations\Actions\CreateObligationFromDebtAction;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use Illuminate\Support\Facades\DB;
use Throwable;

final readonly class FinalizeDebtCoreAction
{
    public function __construct(
        private CreateObligationFromDebtAction $createObligationFromDebtAction,
    ) {
    }

    /**
     * @throws Throwable
     */
    public function execute(ScopeTypeEnum $scopeType, int $scopeId, Debt $debt, int $actorId): Debt
    {
        return DB::transaction(function () use ($scopeType, $scopeId, $debt, $actorId): Debt {
            /** @var Debt $locked */
            $locked = Debt::query()->lockForUpdate()->findOrFail((int) $debt->id);

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum
                ? $locked->scope_type->value
                : (int) $locked->scope_type;

            if ($lockedScopeType !== $scopeType->value || (int) $locked->scope_id !== $scopeId) {
                throw new DomainException(
                    message: 'Debt does not belong to this scope.',
                    status: 404,
                    codeKey: 'debt.not_in_scope'
                );
            }

            if ((int) $locked->creator_id !== $actorId) {
                throw new DomainException(
                    message: 'Only the debt creator can finalize.',
                    status: 403,
                    codeKey: 'debt.only_creator_allowed'
                );
            }

            if ($locked->status !== DebtStatusEnum::DRAFT) {
                throw new DomainException(
                    message: 'Debt cannot be finalized in current state.',
                    status: 409,
                    codeKey: 'debt.invalid_state'
                );
            }

            // Compute finalized amount from participants in minor units to avoid truncating decimals.
            $participants = $locked->relationLoaded('participants')
                ? $locked->participants
                : $locked->participants()->get();

            $finalizedAmountMinor = (int) $participants->sum(
                fn (DebtParticipant $p): int => $this->decimalToMinor((string) $p->planned_amount)
            );

            if ($finalizedAmountMinor <= 0) {
                throw new DomainException(
                    message: 'Debt finalized amount must be greater than zero.',
                    status: 422,
                    codeKey: 'debt.finalized_amount_required'
                );
            }

            // Persist finalize state first; participant decisions materialize obligations.
            $locked->finalized_amount = number_format($finalizedAmountMinor / 100, 2, '.', '');
            $locked->finalized_at = now();
            $locked->status = DebtStatusEnum::APPROVAL_PENDING;
            $locked->save();

            // Sync approval status and materialize only already accepted participants.
            $this->createObligationFromDebtAction->execute(debt: $locked->refresh());

            return $locked->refresh();
        });
    }

    private function decimalToMinor(string $amount): int
    {
        $normalized = trim($amount);
        $negative = str_starts_with($normalized, '-');

        if ($negative) {
            $normalized = substr($normalized, 1);
        }

        [$whole, $fraction] = array_pad(explode('.', $normalized, 2), 2, '0');
        $whole = $whole === '' ? '0' : $whole;
        $fraction = substr(str_pad($fraction, 2, '0'), 0, 2);

        $minor = ((int) $whole * 100) + (int) $fraction;

        return $negative ? -$minor : $minor;
    }
}
