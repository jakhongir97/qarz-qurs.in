<?php

declare(strict_types=1);

namespace App\Domain\Expenses\Actions\Core;

use App\Domain\Expenses\Models\Expense;
use App\Domain\Obligations\Enums\ObligationSourceTypeEnum;
use App\Domain\Obligations\Models\Obligation;
use App\Domain\Obligations\Models\ObligationPayment;
use App\Domain\Obligations\Models\ObligationPaymentAllocation;
use App\Domain\Shared\Enums\ScopeTypeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;

final class ListExpensePaymentsCoreAction
{
    /**
     * @return array<int, array<string, mixed>>
     */
    public function execute(ScopeTypeEnum $scopeType, int $scopeId, Expense $expense): array
    {
        $expenseScopeType = $expense->scope_type instanceof \BackedEnum
            ? $expense->scope_type->value
            : (int) $expense->scope_type;

        if ($expenseScopeType !== $scopeType->value || (int) $expense->scope_id !== (int) $scopeId) {
            throw new DomainException(
                message: 'Expense does not belong to this scope.',
                status: 404,
                codeKey: 'expense.not_in_scope'
            );
        }

        $obligationIds = Obligation::query()
            ->where('scope_type', $scopeType->value)
            ->where('scope_id', (int) $scopeId)
            ->where('source_type', ObligationSourceTypeEnum::EXPENSE->value)
            ->where('source_id', (int) $expense->id)
            ->pluck('id')
            ->all();

        if ($obligationIds === []) {
            return [];
        }

        $allocations = ObligationPaymentAllocation::query()
            ->whereIn('obligation_id', $obligationIds)
            ->with(['payment', 'obligation'])
            ->get();

        $grouped = $allocations->groupBy('payment_id');

        return $grouped
            ->map(static function ($items): array {
                /** @var ObligationPayment $payment */
                $payment = $items->first()->payment;
                /** @var Obligation $firstObligation */
                $firstObligation = $items->first()->obligation;
                $paymentCurrencyCode = (string) $firstObligation->currency_code->value;

                return [
                    'id' => (int) $payment->id,
                    'payer_id' => (int) $payment->payer_id,
                    'currency_code' => $paymentCurrencyCode,
                    'amount' => Money::fromMinor((int) $payment->amount),
                    'paid_at' => $payment->paid_at?->toIso8601String(),
                    'allocations' => $items->map(static fn ($a) => [
                        'obligation_id' => (int) $a->obligation_id,
                        'debtor_id' => (int) $a->obligation->debtor_id,
                        'creditor_id' => (int) $a->obligation->creditor_id,
                        'currency_code' => (string) $a->obligation->currency_code->value,
                        'amount' => Money::fromMinor((int) $a->amount),
                    ])->values()->all(),
                ];
            })
            ->values()
            ->all();
    }
}
