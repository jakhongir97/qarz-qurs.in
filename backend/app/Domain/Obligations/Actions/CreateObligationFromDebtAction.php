<?php

declare(strict_types=1);

namespace App\Domain\Obligations\Actions;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Users\Actions\SyncUserBalanceTotalsAction;
use Illuminate\Support\Facades\DB;
use Throwable;

final class CreateObligationFromDebtAction
{
    public function __construct(
        private readonly SyncUserBalanceTotalsAction $syncUserBalanceTotals,
        private readonly ApplyScopeAutoNettingAction $applyScopeAutoNetting,
    ) {
    }

    /**
     * Creates COLLECT obligations from a debt:
     *
     * - COLLECT_ONLY: participant owes creator
     * - REPAY_EXACT:  participant owes borrower (collect phase)
     * - Only accepted participants create obligations.
     *
     * Repay obligations (borrower owes participants) MUST be created in a separate action later.
     *
     * @return array<string,mixed>
     * @throws Throwable
     */
    public function execute(Debt $debt): array
    {
        $scopeType = $debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type;

        if (! in_array($scopeType, [ScopeTypeEnum::GROUP->value, ScopeTypeEnum::PAIR->value], true)) {
            throw new DomainException('Debt has invalid scope type.', 422, 'debt.invalid_scope_type');
        }

        $this->assertCanMaterialize($debt->status);

        $participants = $debt->relationLoaded('participants')
            ? $debt->participants
            : $debt->participants()->get();

        if ($participants->isEmpty()) {
            throw new DomainException('Debt must have participants.', 422, 'debt.participants_required');
        }

        $creditorId = match ($debt->mode) {
            DebtModeEnum::COLLECT_ONLY => (int) $debt->creator_id,
            DebtModeEnum::REPAY_EXACT => (int) $debt->borrower_id, // collect phase
        };

        if ($creditorId <= 0) {
            throw new DomainException('Debt creditor is invalid.', 422, 'debt.creditor_invalid');
        }

        // Validate participants: no one can owe themselves
        foreach ($participants as $p) {
            $debtorId = (int) $p->user_id;

            if ($debtorId <= 0) {
                throw new DomainException('Debt participant is invalid.', 422, 'debt.participants_invalid');
            }

            if ($debtorId === $creditorId) {
                throw new DomainException(
                    message: 'Creditor cannot be included in participants.',
                    status: 422,
                    codeKey: 'debt.participants_include_creditor'
                );
            }

            $amountMinor = $this->amountToMinor((string) $p->planned_amount);
            if ($amountMinor <= 0) {
                throw new DomainException(
                    message: 'Participant planned amount must be greater than zero.',
                    status: 422,
                    codeKey: 'debt.participant_amount_invalid'
                );
            }
        }

        $result = DB::transaction(function () use ($debt, $scopeType, $creditorId): array {
            /** @var Debt $locked */
            $locked = Debt::query()->whereKey($debt->id)->lockForUpdate()->firstOrFail();

            $lockedScopeType = $locked->scope_type instanceof \BackedEnum ? $locked->scope_type->value : (int) $locked->scope_type;

            if ($lockedScopeType !== $scopeType) {
                throw new DomainException('Debt has invalid scope type.', 422, 'debt.invalid_scope_type');
            }

            // Load participants under lock
            $participants = $locked->participants()->lockForUpdate()->get();
            $locked->status = $this->resolveApprovalStatus($participants);
            $locked->save();

            $existing = Obligation::query()
                ->where('scope_type', $lockedScopeType)
                ->where('scope_id', (int) $locked->scope_id)
                ->where('source_type', ObligationSourceTypeEnum::DEBT)
                ->where('source_id', (int) $locked->id)
                ->where('creditor_id', (int) $creditorId)
                ->lockForUpdate()
                ->get();

            $existingIds = $existing->pluck('id')->all();
            $allocatedLookup = [];
            if ($existingIds !== []) {
                $allocatedLookup = array_flip(
                    ObligationPaymentAllocation::query()
                        ->whereIn('obligation_id', $existingIds)
                        ->select('obligation_id')
                        ->distinct()
                        ->pluck('obligation_id')
                        ->map(static fn (mixed $id): int => (int) $id)
                        ->all()
                );
            }

            $existingByDebtorId = $existing->keyBy(static fn (Obligation $row): int => (int) $row->debtor_id);
            $obligations = [];
            $expectedDebtorIds = [];
            $affectedUserIds = [$creditorId];

            foreach ($existing as $row) {
                $affectedUserIds[] = (int) $row->creditor_id;
                $affectedUserIds[] = (int) $row->debtor_id;
            }

            foreach ($participants as $p) {
                $debtorId = (int) $p->user_id;
                $affectedUserIds[] = $debtorId;

                if (! $this->participantIsAccepted($p)) {
                    continue;
                }

                $amountMinor = $this->amountToMinor((string) $p->planned_amount);

                $expectedDebtorIds[] = $debtorId;

                /** @var Obligation|null $obligation */
                $obligation = $existingByDebtorId->get($debtorId);
                if ($obligation instanceof Obligation) {
                    $hasAllocations = array_key_exists((int) $obligation->id, $allocatedLookup);

                    if (
                        $hasAllocations
                        && (
                            (int) $obligation->amount !== $amountMinor
                            || (string) $obligation->currency_code->value !== (string) $locked->currency_code->value
                        )
                    ) {
                        throw new DomainException(
                            message: 'Cannot change an accepted debt obligation after payments exist.',
                            status: 409,
                            codeKey: 'debt.obligations_locked_by_payments'
                        );
                    }

                    if (! $hasAllocations) {
                        $obligation->forceFill([
                            'amount' => $amountMinor,
                            'currency_code' => $locked->currency_code,
                            'status' => ObligationStatusEnum::OPEN,
                            'settled_at' => null,
                        ])->save();
                    }
                } else {
                    /** @var Obligation $obligation */
                    $obligation = Obligation::query()->create([
                        'scope_type' => $lockedScopeType,
                        'scope_id' => (int) $locked->scope_id,
                        'source_type' => ObligationSourceTypeEnum::DEBT,
                        'source_id' => (int) $locked->id,
                        'creditor_id' => (int) $creditorId,
                        'debtor_id' => $debtorId,
                        'amount' => $amountMinor,
                        'currency_code' => $locked->currency_code,
                        'status' => ObligationStatusEnum::OPEN,
                        'settled_at' => null,
                    ]);
                }

                $obligations[] = [
                    'obligation_id' => (int) $obligation->id,
                    'creditor_id' => (int) $obligation->creditor_id,
                    'debtor_id' => (int) $obligation->debtor_id,
                    'currency_code' => (string) $obligation->currency_code->value,
                    'amount' => (int) $obligation->amount,
                    'status' => (int) $obligation->statusEnum()->value,
                ];
            }

            foreach ($existing as $row) {
                if (in_array((int) $row->debtor_id, $expectedDebtorIds, true)) {
                    continue;
                }

                if (array_key_exists((int) $row->id, $allocatedLookup)) {
                    throw new DomainException(
                        message: 'Cannot remove a debt obligation after payments exist.',
                        status: 409,
                        codeKey: 'debt.obligations_locked_by_payments'
                    );
                }

                $row->delete();
            }

            $this->syncUserBalanceTotals->execute($affectedUserIds);

            return [
                'debt_id' => (int) $locked->id,
                'mode' => (int) $locked->mode->value,
                'scope_type' => (int) $lockedScopeType,
                'scope_id' => (int) $locked->scope_id,
                'creditor_id' => (int) $creditorId,
                'status' => (int) $locked->status->value,
                'created_count' => count($obligations),
                'obligations' => $obligations,
            ];
        });

        if (in_array($scopeType, [ScopeTypeEnum::PAIR->value, ScopeTypeEnum::GROUP->value], true)) {
            $this->applyScopeAutoNetting->execute(
                scopeType: ScopeTypeEnum::from($scopeType),
                scopeId: (int) $debt->scope_id,
            );
        }

        return $result;
    }

    /**
     * Your DebtParticipant uses decimal:2.
     * Obligations in your codebase are ints (minor units).
     */
    private function amountToMinor(string $amount): int
    {
        // "2000.00" -> 200000
        // Using float is not ideal; if you have BCMath, we can do it safer.
        return (int) round(((float) $amount) * 100);
    }

    private function assertCanMaterialize(DebtStatusEnum $status): void
    {
        if (! in_array($status, [
            DebtStatusEnum::ACTIVE,
            DebtStatusEnum::APPROVAL_PENDING,
            DebtStatusEnum::PARTIALLY_ACCEPTED,
            DebtStatusEnum::REJECTED,
        ], true)) {
            throw new DomainException(
                message: 'Debt must be finalized before obligations can be created.',
                status: 409,
                codeKey: 'debt.not_finalized'
            );
        }
    }

    private function participantIsAccepted(DebtParticipant $participant): bool
    {
        return in_array($participant->status, [
            DebtParticipantStatusEnum::ACCEPTED,
            DebtParticipantStatusEnum::FULFILLED,
        ], true);
    }

    /**
     * @param iterable<int, DebtParticipant> $participants
     */
    private function resolveApprovalStatus(iterable $participants): DebtStatusEnum
    {
        $accepted = 0;
        $pending = 0;
        $rejected = 0;

        foreach ($participants as $participant) {
            if ($this->participantIsAccepted($participant)) {
                $accepted++;
                continue;
            }

            if ($participant->status === DebtParticipantStatusEnum::REJECTED) {
                $rejected++;
                continue;
            }

            $pending++;
        }

        if ($accepted > 0 && $pending === 0 && $rejected === 0) {
            return DebtStatusEnum::ACTIVE;
        }

        if ($accepted > 0) {
            return DebtStatusEnum::PARTIALLY_ACCEPTED;
        }

        if ($pending > 0) {
            return DebtStatusEnum::APPROVAL_PENDING;
        }

        return DebtStatusEnum::REJECTED;
    }
}
