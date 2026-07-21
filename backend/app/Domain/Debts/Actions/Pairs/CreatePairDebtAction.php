<?php

declare(strict_types=1);

namespace App\Domain\Debts\Actions\Pairs;

use App\Domain\Debts\Actions\Core\CreateDebtCoreAction;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Debts\Enums\DebtParticipantStatusEnum;
use App\Domain\Debts\Models\Debt;
use App\Domain\Debts\Models\DebtParticipant;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Actions\BroadcastScopeUpdateAction;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use Illuminate\Support\Facades\DB;

final readonly class CreatePairDebtAction
{
    public function __construct(
        private CreateDebtCoreAction $core,
        private BroadcastScopeUpdateAction $broadcastScopeUpdate,
    ) {}

    /**
     * Create a draft pair debt (no obligation yet).
     */
    public function execute(
        Pair $pair,
        int $actorId,
        int $creditorId,
        int $debtorId,
        string $amount,
        string $title,
        ?string $note = null,
        ?string $period = null,
        ?string $dueDate = null,
        bool $legalizationRequested = false,
        CurrencyCodeEnum $currencyCode = CurrencyCodeEnum::UZS,
        ?DebtModeEnum $mode = DebtModeEnum::REPAY_EXACT
    ): Debt {
        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'You are not a member of this pair.',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        if (! $pair->hasUser($creditorId) || ! $pair->hasUser($debtorId)) {
            throw new DomainException(
                message: 'Creditor and debtor must belong to this pair.',
                status: 422,
                codeKey: 'pair.debt.invalid_users'
            );
        }

        if ($creditorId === $debtorId) {
            throw new DomainException(
                message: 'Creditor and debtor cannot be the same user.',
                status: 422,
                codeKey: 'pair.debt.same_user'
            );
        }

        $amountMinor = Money::toMinor($amount);

        if ($amountMinor <= 0) {
            throw new DomainException(
                message: 'Amount must be greater than zero.',
                status: 422,
                codeKey: 'pair.debt.invalid_amount'
            );
        }

        $debt = DB::transaction(function () use (
            $pair,
            $actorId,
            $title,
            $note,
            $period,
            $dueDate,
            $legalizationRequested,
            $mode,
            $currencyCode,
            $creditorId,
            $debtorId,
            $amount,
        ): Debt {
            $debt = $this->core->execute(
                scopeType: ScopeTypeEnum::PAIR,
                scopeId: (int) $pair->id,
                actorId: $actorId,
                title: $title,
                note: $note,
                period: $period,
                dueDate: $dueDate,
                legalizationRequested: $legalizationRequested,
                mode: $mode,
                currencyCode: $currencyCode,
                splitType: SplitTypeEnum::CUSTOM,
                borrowerId: $creditorId,
            );

            DebtParticipant::query()->create([
                'debt_id' => (int) $debt->id,
                'user_id' => (int) $debtorId,
                'planned_amount' => Money::normalizeDecimal($amount),
                'status' => DebtParticipantStatusEnum::PENDING,
            ]);

            return $debt;
        });

        $this->broadcastScopeUpdate->execute(
            scopeType: ScopeTypeEnum::PAIR,
            scopeId: (int) $pair->id,
            actorId: $actorId,
            type: 'debt.created',
            entityType: 'debt',
            entityId: (int) $debt->id,
            payload: [
                'status' => (int) $debt->status->value,
                'mode' => (int) $debt->mode->value,
                'currency_code' => (string) $debt->currency_code->value,
                'split_type' => (int) $debt->split_type->value,
                'legalization_requested' => (bool) $debt->legalization_requested,
            ],
        );

        return $debt;
    }
}
