<?php

declare(strict_types=1);

namespace Database\Seeders;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Enums\DebtStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Enums\ObligationStatusEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use Illuminate\Database\Seeder;
use Illuminate\Support\Carbon;

final class DebtSeeder extends Seeder
{
    public function run(): void
    {
        $groupId = 1;
        $pairId = $this->ensurePairId(userA: 1, userB: 2);

        $this->seedScopeLifecycleMatrix(
            scopeType: ScopeTypeEnum::GROUP,
            scopeId: $groupId,
            scopeLabel: 'Group',
            creatorId: 1,
            borrowerId: 1,
            equalParticipants: [
                2 => '40.00',
                3 => '40.00',
            ],
            customParticipants: [
                2 => '12.25',
                3 => '27.50',
            ],
        );

        $this->seedScopeLifecycleMatrix(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: $pairId,
            scopeLabel: 'Pair',
            creatorId: 1,
            borrowerId: 1,
            equalParticipants: [
                2 => '55.00',
            ],
            customParticipants: [
                2 => '31.75',
            ],
        );
    }

    /**
     * @param array<int, string> $equalParticipants user_id => decimal amount
     * @param array<int, string> $customParticipants user_id => decimal amount
     */
    private function seedScopeLifecycleMatrix(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        string $scopeLabel,
        int $creatorId,
        int $borrowerId,
        array $equalParticipants,
        array $customParticipants,
    ): void {
        $this->seedLifecycleForModeAndSplit(
            scopeType: $scopeType,
            scopeId: $scopeId,
            scopeLabel: $scopeLabel,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: DebtModeEnum::COLLECT_ONLY,
            splitType: SplitTypeEnum::EQUAL,
            participants: $equalParticipants,
        );

        $this->seedLifecycleForModeAndSplit(
            scopeType: $scopeType,
            scopeId: $scopeId,
            scopeLabel: $scopeLabel,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: DebtModeEnum::COLLECT_ONLY,
            splitType: SplitTypeEnum::CUSTOM,
            participants: $customParticipants,
        );

        $this->seedLifecycleForModeAndSplit(
            scopeType: $scopeType,
            scopeId: $scopeId,
            scopeLabel: $scopeLabel,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: DebtModeEnum::REPAY_EXACT,
            splitType: SplitTypeEnum::EQUAL,
            participants: $equalParticipants,
        );

        $this->seedLifecycleForModeAndSplit(
            scopeType: $scopeType,
            scopeId: $scopeId,
            scopeLabel: $scopeLabel,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: DebtModeEnum::REPAY_EXACT,
            splitType: SplitTypeEnum::CUSTOM,
            participants: $customParticipants,
        );
    }

    /**
     * @param array<int, string> $participants user_id => decimal amount
     */
    private function seedLifecycleForModeAndSplit(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        string $scopeLabel,
        int $creatorId,
        int $borrowerId,
        DebtModeEnum $mode,
        SplitTypeEnum $splitType,
        array $participants,
    ): void {
        $modeLabel = $mode === DebtModeEnum::COLLECT_ONLY ? 'collect-only' : 'repay-exact';
        $splitLabel = $splitType === SplitTypeEnum::EQUAL ? 'equal' : 'custom';
        $titleBase = sprintf('%s debt %s %s', $scopeLabel, $modeLabel, $splitLabel);

        $draftDebt = $this->createDebtWithParticipants(
            scopeType: $scopeType,
            scopeId: $scopeId,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: $mode,
            splitType: $splitType,
            status: DebtStatusEnum::DRAFT,
            title: $titleBase.' draft',
            note: 'Draft case',
            participants: $participants,
            finalizedAt: null,
            settledAt: null,
        );

        $activeDebt = $this->createDebtWithParticipants(
            scopeType: $scopeType,
            scopeId: $scopeId,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: $mode,
            splitType: $splitType,
            status: DebtStatusEnum::ACTIVE,
            title: $titleBase.' active unpaid',
            note: 'Active unpaid case',
            participants: $participants,
            finalizedAt: now()->subDays(3),
            settledAt: null,
        );

        $this->seedActiveLedger(
            debt: $activeDebt,
            participants: $participants,
        );

        $settledDebt = $this->createDebtWithParticipants(
            scopeType: $scopeType,
            scopeId: $scopeId,
            creatorId: $creatorId,
            borrowerId: $borrowerId,
            mode: $mode,
            splitType: $splitType,
            status: DebtStatusEnum::SETTLED,
            title: $titleBase.' settled',
            note: 'Settled case',
            participants: $participants,
            finalizedAt: now()->subDays(7),
            settledAt: now()->subDays(5),
        );

        $this->seedSettledLedger(
            debt: $settledDebt,
            participants: $participants,
        );

        // Keep explicit references to avoid accidental optimization eliminating variables.
        unset($draftDebt);
    }

    /**
     * @param array<int, string> $participants user_id => decimal amount
     */
    private function createDebtWithParticipants(
        ScopeTypeEnum $scopeType,
        int $scopeId,
        int $creatorId,
        int $borrowerId,
        DebtModeEnum $mode,
        SplitTypeEnum $splitType,
        DebtStatusEnum $status,
        string $title,
        ?string $note,
        array $participants,
        ?Carbon $finalizedAt,
        ?Carbon $settledAt,
    ): Debt {
        $finalizedAmount = null;
        if ($status !== DebtStatusEnum::DRAFT) {
            $finalizedAmount = $this->minorToDecimal($this->sumParticipantsMinor($participants));
        }

        $dueDate = match ($status) {
            DebtStatusEnum::DRAFT => Carbon::now()->addDays(14),
            DebtStatusEnum::ACTIVE => Carbon::now()->subDays(10),
            DebtStatusEnum::SETTLED => ($settledAt ?? Carbon::now())->copy(),
            default => Carbon::now()->addDays(30),
        };

        /** @var Debt $debt */
        $debt = Debt::query()->create([
            'scope_type' => $scopeType,
            'scope_id' => $scopeId,
            'creator_id' => $creatorId,
            'borrower_id' => $borrowerId,
            'mode' => $mode,
            'title' => $title,
            'note' => $note,
            'due_date' => $dueDate->toDateString(),
            'split_type' => $splitType,
            'status' => $status,
            'finalized_amount' => $finalizedAmount,
            'finalized_at' => $finalizedAt,
            'settled_at' => $settledAt,
        ]);

        $participantStatus = match ($status) {
            DebtStatusEnum::ACTIVE => DebtParticipantStatusEnum::ACCEPTED,
            DebtStatusEnum::SETTLED => DebtParticipantStatusEnum::FULFILLED,
            default => DebtParticipantStatusEnum::PENDING,
        };

        foreach ($participants as $userId => $amount) {
            DebtParticipant::query()->create([
                'debt_id' => (int) $debt->id,
                'user_id' => (int) $userId,
                'planned_amount' => $amount,
                'status' => $participantStatus,
            ]);
        }

        return $debt;
    }

    /**
     * Active debts are intentionally left unpaid/open.
     * For collect+custom, first participant gets partial payment to seed "partially paid but still open".
     *
     * @param array<int, string> $participants user_id => decimal amount
     */
    private function seedActiveLedger(Debt $debt, array $participants): void
    {
        $collectionCreditorId = $debt->mode === DebtModeEnum::COLLECT_ONLY
            ? (int) $debt->creator_id
            : (int) $debt->borrower_id;

        $isCollectCustom = $debt->mode === DebtModeEnum::COLLECT_ONLY
            && $debt->split_type === SplitTypeEnum::CUSTOM;

        $index = 0;
        foreach ($participants as $userId => $amount) {
            $amountMinor = $this->decimalToMinor($amount);
            $paidMinor = 0;

            if ($isCollectCustom && $index === 0) {
                $paidMinor = max(1, intdiv($amountMinor, 2));
            }

            $this->createObligationWithOptionalPayment(
                debt: $debt,
                creditorId: $collectionCreditorId,
                debtorId: (int) $userId,
                amountMinor: $amountMinor,
                status: ObligationStatusEnum::OPEN,
                settledAt: null,
                paidMinor: $paidMinor,
                payerId: (int) $userId,
                paidAt: now()->subDay(),
            );

            $index++;
        }
    }

    /**
     * @param array<int, string> $participants user_id => decimal amount
     */
    private function seedSettledLedger(Debt $debt, array $participants): void
    {
        $settledAt = $debt->settled_at ?? now()->subDay();
        $collectionCreditorId = $debt->mode === DebtModeEnum::COLLECT_ONLY
            ? (int) $debt->creator_id
            : (int) $debt->borrower_id;

        foreach ($participants as $userId => $amount) {
            $amountMinor = $this->decimalToMinor($amount);

            // Collection direction: participant -> collector/borrower.
            $this->createObligationWithOptionalPayment(
                debt: $debt,
                creditorId: $collectionCreditorId,
                debtorId: (int) $userId,
                amountMinor: $amountMinor,
                status: ObligationStatusEnum::SETTLED,
                settledAt: $settledAt,
                paidMinor: $amountMinor,
                payerId: (int) $userId,
                paidAt: $settledAt,
            );

            if ($debt->mode === DebtModeEnum::REPAY_EXACT) {
                // Repay direction: borrower -> participant.
                $this->createObligationWithOptionalPayment(
                    debt: $debt,
                    creditorId: (int) $userId,
                    debtorId: (int) $debt->borrower_id,
                    amountMinor: $amountMinor,
                    status: ObligationStatusEnum::SETTLED,
                    settledAt: $settledAt,
                    paidMinor: $amountMinor,
                    payerId: (int) $debt->borrower_id,
                    paidAt: $settledAt,
                );
            }
        }
    }

    private function createObligationWithOptionalPayment(
        Debt $debt,
        int $creditorId,
        int $debtorId,
        int $amountMinor,
        ObligationStatusEnum $status,
        ?Carbon $settledAt,
        int $paidMinor,
        int $payerId,
        Carbon $paidAt,
    ): Obligation {
        /** @var Obligation $obligation */
        $obligation = Obligation::query()->create([
            'scope_type' => ($debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type),
            'scope_id' => (int) $debt->scope_id,
            'source_type' => ObligationSourceTypeEnum::DEBT,
            'source_id' => (int) $debt->id,
            'creditor_id' => $creditorId,
            'debtor_id' => $debtorId,
            'amount' => $amountMinor,
            'status' => $status,
            'settled_at' => $status === ObligationStatusEnum::SETTLED ? $settledAt : null,
        ]);

        if ($paidMinor <= 0) {
            return $obligation;
        }

        /** @var ObligationPayment $payment */
        $payment = ObligationPayment::query()->create([
            'scope_type' => ($debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type),
            'scope_id' => (int) $debt->scope_id,
            'payer_id' => $payerId,
            'amount' => $paidMinor,
            'paid_at' => $paidAt,
            'idempotency_key' => null,
        ]);

        ObligationPaymentAllocation::query()->create([
            'payment_id' => (int) $payment->id,
            'obligation_id' => (int) $obligation->id,
            'amount' => $paidMinor,
        ]);

        return $obligation;
    }

    /**
     * @param array<int, string> $participants user_id => decimal amount
     */
    private function sumParticipantsMinor(array $participants): int
    {
        $sum = 0;

        foreach ($participants as $amount) {
            $sum += $this->decimalToMinor($amount);
        }

        return $sum;
    }

    private function minorToDecimal(int $amountMinor): string
    {
        return number_format($amountMinor / 100, 2, '.', '');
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

    private function ensurePairId(int $userA, int $userB): int
    {
        $min = min($userA, $userB);
        $max = max($userA, $userB);

        /** @var Pair $pair */
        $pair = Pair::query()->firstOrCreate([
            'user_min_id' => $min,
            'user_max_id' => $max,
        ]);

        return (int) $pair->id;
    }
}
