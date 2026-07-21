<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * CreateRepayObligationsFromDebtAction
 *
 * Purpose:
 * --------
 * Used ONLY for DebtMode::REPAY_EXACT.
 *
 * When the collection phase is fully PAID (participants paid the borrower),
 * the roles are reversed for repayment:
 *   - original borrower becomes the DEBTOR
 *   - original participants become CREDITORS
 *
 * This action creates reverse obligations so the borrower
 * must repay exact amounts back.
 *
 * Triggered AFTER the original obligation is SETTLED.
 */
final class CreateRepayObligationsFromDebtAction
{
    public function __construct(
        private readonly SyncUserBalanceTotalsAction $syncUserBalanceTotals,
    ) {
    }

    /**
     * Conditionally create repay obligations.
     *
     * Called from payment allocation logic after an obligation becomes SETTLED.
     *
     * It is a no-op unless:
     * - obligation.source_type is DEBT
     * - obligation is SETTLED
     * - debt.mode is REPAY_EXACT
     * - the settled obligation is part of the *collection* phase (creditor = borrower)
     *
     * @return array<int, array<string, mixed>>
     * @throws Throwable
     */
    public function maybeExecute(Obligation $settledObligation): array
    {
        if ($settledObligation->source_type !== ObligationSourceTypeEnum::DEBT) {
            return [];
        }

        if ($settledObligation->status !== ObligationStatusEnum::SETTLED) {
            return [];
        }

        /** @var Debt|null $debt */
        $debt = Debt::query()->find((int) $settledObligation->source_id);
        if (! $debt instanceof Debt) {
            return [];
        }

        if ($debt->mode !== DebtModeEnum::REPAY_EXACT) {
            return [];
        }

        // Only trigger on the collection-phase obligations (borrower is the creditor).
        if ((int) $settledObligation->creditor_id !== (int) $debt->borrower_id) {
            return [];
        }

        // Defensive: do not trigger on repayment-phase obligations (borrower is the debtor).
        if ((int) $settledObligation->debtor_id === (int) $debt->borrower_id) {
            return [];
        }

        $participantId = (int) $settledObligation->debtor_id;

        // If repay obligations already exist for this participant, do not recreate.
        $repayExists = Obligation::query()
            ->where('scope_type', $debt->scope_type)
            ->where('scope_id', (int) $debt->scope_id)
            ->where('source_type', ObligationSourceTypeEnum::DEBT)
            ->where('source_id', (int) $debt->id)
            ->where('debtor_id', (int) $debt->borrower_id)
            ->where('creditor_id', $participantId)
            ->exists();

        if ($repayExists) {
            return [];
        }

        if ($participantId <= 0 || $participantId === (int) $debt->borrower_id) {
            return [];
        }

        /** @var DebtParticipant|null $participant */
        $participant = $debt->participants()
            ->where('user_id', $participantId)
            ->first();

        if (! $participant instanceof DebtParticipant) {
            return [];
        }

        // planned_amount is decimal in DB; obligations store minor units (int).
        $amount = (int) round(((float) $participant->planned_amount) * 100);
        if ($amount <= 0) {
            return [];
        }

        $scopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        return DB::transaction(function () use ($debt, $scopeType, $participantId, $amount): array {
            /** @var Obligation $obligation */
            $obligation = Obligation::query()->updateOrCreate(
                [
                    'scope_type' => $scopeType,
                    'scope_id' => (int) $debt->scope_id,
                    'source_type' => ObligationSourceTypeEnum::DEBT,
                    'source_id' => (int) $debt->id,
                    // Repayment phase: borrower repays this specific participant
                    'creditor_id' => $participantId,
                    'debtor_id' => (int) $debt->borrower_id,
                ],
                [
                    'amount' => $amount,
                    'currency_code' => $debt->currency_code,
                    'status' => ObligationStatusEnum::OPEN,
                    'settled_at' => null,
                ]
            );

            $this->syncUserBalanceTotals->execute([
                (int) $participantId,
                (int) $debt->borrower_id,
            ]);

            return [[
                'obligation_id' => (int) $obligation->id,
                'creditor_id' => $participantId,
                'debtor_id' => (int) $debt->borrower_id,
                'currency_code' => (string) $obligation->currency_code->value,
                'amount' => $amount,
                'status' => (int) $obligation->statusEnum()->value,
            ]];
        });
    }

    /**
     * @return array<int, array<string, mixed>>
     *
     * @throws Throwable
     */
    public function execute(Debt $debt): array
    {
        if ($debt->mode !== DebtModeEnum::REPAY_EXACT) {
            throw new DomainException(
                message: 'Debt is not repay-exact.',
                status: 409,
                codeKey: 'debt.not_repay_exact'
            );
        }

        $scopeType = $debt->scope_type instanceof \BackedEnum
            ? $debt->scope_type->value
            : (int) $debt->scope_type;

        if (! in_array($scopeType, [ScopeTypeEnum::GROUP->value, ScopeTypeEnum::PAIR->value], true)) {
            throw new DomainException(
                message: 'Invalid debt scope.',
                status: 422,
                codeKey: 'debt.invalid_scope'
            );
        }

        $borrowerId = (int) $debt->borrower_id;
        if ($borrowerId <= 0) {
            throw new DomainException(
                message: 'Debt borrower is invalid.',
                status: 422,
                codeKey: 'debt.borrower_invalid'
            );
        }

        /** @var Collection<int, DebtParticipant> $participants */
        $participants = $debt->participants()->get();
        if ($participants->isEmpty()) {
            throw new DomainException(
                message: 'Debt has no participants.',
                status: 422,
                codeKey: 'debt.participants_required'
            );
        }

        return DB::transaction(function () use ($debt, $scopeType, $borrowerId, $participants): array {
            $created = [];
            $affectedUserIds = [$borrowerId];

            foreach ($participants as $participant) {
                $participantId = (int) $participant->user_id;

                // planned_amount is stored as decimal(?,2) in DebtParticipant, but obligations use minor units (int)
                $amount = (int) round(((float) $participant->planned_amount) * 100);

                if ($participantId === $borrowerId || $amount <= 0) {
                    continue;
                }

                $affectedUserIds[] = $participantId;

                // Create repay obligations per participant as soon as THEIR collection obligation is settled.
                // Collection phase obligation shape: creditor = borrower, debtor = participant.
                $participantCollected = Obligation::query()
                    ->where('scope_type', $scopeType)
                    ->where('scope_id', (int) $debt->scope_id)
                    ->where('source_type', ObligationSourceTypeEnum::DEBT)
                    ->where('source_id', (int) $debt->id)
                    ->where('creditor_id', $borrowerId)
                    ->where('debtor_id', $participantId)
                    ->where('status', ObligationStatusEnum::SETTLED)
                    ->exists();

                if (! $participantCollected) {
                    continue;
                }

                /** @var Obligation $obligation */
                $obligation = Obligation::query()->updateOrCreate(
                    [
                        'scope_type' => $scopeType,
                        'scope_id' => (int) $debt->scope_id,
                        'source_type' => ObligationSourceTypeEnum::DEBT,
                        'source_id' => (int) $debt->id,
                        // Repayment phase: borrower repays participants
                        'creditor_id' => $participantId,
                        'debtor_id' => $borrowerId,
                    ],
                    [
                        'amount' => $amount,
                        'currency_code' => $debt->currency_code,
                        'status' => ObligationStatusEnum::OPEN,
                        'settled_at' => null,
                    ]
                );

                $created[] = [
                    'obligation_id' => (int) $obligation->id,
                    'creditor_id' => $participantId,
                    'debtor_id' => $borrowerId,
                    'currency_code' => (string) $obligation->currency_code->value,
                    'amount' => $amount,
                    'status' => (int) $obligation->statusEnum()->value,
                ];
            }

            $this->syncUserBalanceTotals->execute($affectedUserIds);

            return $created;
        });
    }
}
