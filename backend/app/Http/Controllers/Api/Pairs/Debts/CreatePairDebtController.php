<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Debts;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Debts\Actions\Pairs\CreatePairDebtAction;
use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Exceptions\DomainException;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class CreatePairDebtController extends Controller
{
    public function __construct(
        private readonly CreatePairDebtAction $action,
        private readonly FeatureFlagResolver $featureFlags,
    ) {}

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        if (is_string($request->input('currency_code'))) {
            $request->merge(['currency_code' => strtoupper((string) $request->input('currency_code'))]);
        }

        if (! $pair->hasUser($actorId)) {
            throw new DomainException(
                message: 'Not a pair member',
                status: 403,
                codeKey: 'pair.not_member'
            );
        }

        $creditorId = $actorId;
        $debtorId = $pair->otherUserId($actorId);
        $legalizationRequired = $this->featureFlags->enabled(
            'obligations.legalization.pair_required',
            filter_var(config('obligations.legalization.pair_required', false), FILTER_VALIDATE_BOOL),
        );

        $validated = $request->validate([
            'amount' => ['required', 'numeric', 'gt:0', 'regex:/^\d+(?:\.\d{1,2})?$/'],
            'mode' => ['required', 'integer', Rule::in([
                DebtModeEnum::COLLECT_ONLY->value,
                DebtModeEnum::REPAY_EXACT->value,
            ])],
            'title' => ['required', 'string', 'max:255'],
            'note' => ['nullable', 'string'],
            'period' => ['nullable', 'string', 'max:255'],
            'due_date' => ['nullable', 'date_format:Y-m-d'],
            'legalization_requested' => $legalizationRequired ? ['sometimes', 'accepted'] : ['sometimes', 'boolean'],
            'currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
        ]);

        $debt = $this->action->execute(
            pair: $pair,
            actorId: $actorId,
            creditorId: $creditorId,
            debtorId: $debtorId,
            amount: Money::normalizeDecimal($validated['amount']),
            title: $validated['title'],
            note: $validated['note'] ?? null,
            period: $validated['period'] ?? null,
            dueDate: $validated['due_date'] ?? null,
            legalizationRequested: $legalizationRequired || $request->boolean('legalization_requested'),
            currencyCode: CurrencyCodeEnum::from((string) ($validated['currency_code'] ?? CurrencyCodeEnum::UZS->value)),
            mode: DebtModeEnum::from($validated['mode'])
        );

        return response()->json([
            'data' => [
                'id' => (int) $debt->id,
                'scope_type' => (int) ($debt->scope_type instanceof \BackedEnum ? $debt->scope_type->value : (int) $debt->scope_type),
                'scope_id' => (int) $debt->scope_id,
                'creator_id' => (int) $debt->creator_id,
                'borrower_id' => (int) $debt->borrower_id,
                'title' => (string) $debt->title,
                'note' => $debt->note,
                'period' => $debt->period,
                'due_date' => $debt->due_date?->toDateString(),
                'legalization_requested' => (bool) $debt->legalization_requested,
                'mode' => (int) $debt->mode->value,
                'currency_code' => (string) $debt->currency_code->value,
                'split_type' => (int) $debt->split_type->value,
                'status' => (int) $debt->status->value,
                'finalized_amount' => $debt->finalized_amount,
                'finalized_at' => $debt->finalized_at?->toIso8601String(),
                'created_at' => $debt->created_at?->toIso8601String(),
            ],
        ], 201);
    }
}
