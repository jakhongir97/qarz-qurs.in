<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Pairs\Expenses;

use App\Domain\Admin\Actions\FeatureFlagResolver;
use App\Domain\Expenses\Actions\Pairs\CreatePairExpenseAction;
use App\Domain\Pairs\Models\Pair;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class CreatePairExpenseController extends Controller
{
    public function __construct(
        private readonly CreatePairExpenseAction $action,
        private readonly FeatureFlagResolver $featureFlags,
    ) {}

    public function __invoke(Request $request, Pair $pair): JsonResponse
    {
        $actorId = (int) $request->user()->getKey();

        if (is_string($request->input('currency_code'))) {
            $request->merge(['currency_code' => strtoupper((string) $request->input('currency_code'))]);
        }

        $legalizationRequired = $this->featureFlags->enabled(
            'obligations.legalization.pair_required',
            filter_var(config('obligations.legalization.pair_required', false), FILTER_VALIDATE_BOOL),
        );

        $validated = $request->validate([
            'title' => ['required', 'string', 'max:255'],
            'amount' => ['required', 'numeric', 'gt:0', 'regex:/^\d+(?:\.\d{1,2})?$/'],
            'note' => ['nullable', 'string'],
            'period' => ['nullable', 'string', 'max:255'],
            'due_date' => ['nullable', 'date_format:Y-m-d'],
            'legalization_requested' => $legalizationRequired ? ['sometimes', 'accepted'] : ['sometimes', 'boolean'],
            'currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
            'paid_by_user_id' => ['nullable', 'integer', 'exists:users,id'],
            'split_type' => [
                'nullable',
                'integer',
                Rule::in([
                    SplitTypeEnum::EQUAL->value,
                    SplitTypeEnum::CUSTOM->value,
                ]),
            ],
            'participants' => ['required_if:split_type,'.SplitTypeEnum::CUSTOM->value, 'array', 'size:2'],
            'participants.*.user_id' => ['required_if:split_type,'.SplitTypeEnum::CUSTOM->value, 'integer'],
            'participants.*.share_amount' => ['required_if:split_type,'.SplitTypeEnum::CUSTOM->value, 'numeric', 'min:0', 'regex:/^\d+(?:\.\d{1,2})?$/'],
        ]);

        $splitType = SplitTypeEnum::from((int) ($validated['split_type'] ?? SplitTypeEnum::EQUAL->value));
        $participants = null;

        if ($splitType === SplitTypeEnum::CUSTOM) {
            $participants = [];
            foreach ($validated['participants'] as $participant) {
                $participants[] = [
                    'user_id' => (int) $participant['user_id'],
                    'share_amount' => Money::toMinor($participant['share_amount']),
                ];
            }
        }

        $expense = $this->action->execute(
            pair: $pair,
            actorId: $actorId,
            title: (string) $validated['title'],
            amount: Money::toMinor($validated['amount']),
            note: $validated['note'] ?? null,
            period: $validated['period'] ?? null,
            dueDate: $validated['due_date'] ?? null,
            legalizationRequested: $legalizationRequired || $request->boolean('legalization_requested'),
            splitType: $splitType,
            currencyCode: CurrencyCodeEnum::from((string) ($validated['currency_code'] ?? CurrencyCodeEnum::UZS->value)),
            paidByUserId: isset($validated['paid_by_user_id']) ? (int) $validated['paid_by_user_id'] : null,
            customParticipants: $participants,
        );

        return response()->json([
            'data' => [
                'id' => (int) $expense->id,
                'scope_type' => (int) ($expense->scope_type instanceof \BackedEnum ? $expense->scope_type->value : (int) $expense->scope_type),
                'scope_id' => (int) $expense->scope_id,
                'creator_id' => (int) $expense->creator_id,
                'paid_by_user_id' => $expense->paid_by_user_id === null ? null : (int) $expense->paid_by_user_id,
                'title' => (string) $expense->title,
                'note' => $expense->note,
                'period' => $expense->period,
                'due_date' => $expense->due_date?->toDateString(),
                'legalization_requested' => (bool) $expense->legalization_requested,
                'currency_code' => (string) $expense->currency_code->value,
                'status' => (int) $expense->status->value,
                'split_type' => (int) $expense->split_type->value,
                'bundle_id' => $expense->bundle_id === null ? null : (int) $expense->bundle_id,
                'planned_amount' => Money::fromMinor((int) $expense->planned_amount),
                'total_paid' => Money::fromMinor((int) ($expense->total_paid ?? 0)),
                'finalized_at' => $expense->finalized_at?->toIso8601String(),
                'created_at' => $expense->created_at?->toIso8601String(),
            ],
        ], 201);
    }
}
