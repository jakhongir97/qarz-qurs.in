<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\Debts;

use App\Domain\Debts\Enums\DebtModeEnum;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

final class CreateDebtRequest extends FormRequest
{
    protected function prepareForValidation(): void
    {
        $currencyCode = $this->input('currency_code');
        if (is_string($currencyCode)) {
            $this->merge([
                'currency_code' => strtoupper($currencyCode),
            ]);
        }
    }

    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        $splitType = (int) $this->input('split_type');

        $base = [
            'title' => ['required', 'string', 'max:255'],
            'note' => ['nullable', 'string'],
            'period' => ['nullable', 'string', 'max:255'],
            'due_date' => ['nullable', 'date_format:Y-m-d'],
            'legalization_requested' => ['sometimes', 'accepted'],
            'borrower_id' => ['required', 'integer', 'exists:users,id'],
            'mode' => ['required', 'integer', Rule::in([
                DebtModeEnum::COLLECT_ONLY->value,
                DebtModeEnum::REPAY_EXACT->value,
            ])],
            'currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
            'split_type' => ['required', 'integer', Rule::in([SplitTypeEnum::EQUAL->value, SplitTypeEnum::CUSTOM->value])],
            'participants' => ['required', 'array', 'min:1'],
        ];

        // EQUAL shape:
        // {
        //   "split_type": 1,
        //   "per_member_amount": "25.00",
        //   "participants": [2,3,4]
        // }
        if ($splitType === SplitTypeEnum::EQUAL->value) {
            return $base + [
                'per_member_amount' => ['required', 'numeric', 'min:0.01'],
                'participants.*' => ['bail', 'required', 'integer', 'distinct', 'exists:users,id'],

                // explicitly forbid CUSTOM keys
                'participants.*.user_id' => ['prohibited'],
                'participants.*.planned_amount' => ['prohibited'],
            ];
        }

        // CUSTOM shape:
        // {
        //   "split_type": 2,
        //   "participants": [
        //     {"user_id": 2, "planned_amount": "25.00"}
        //   ]
        // }
        return $base + [
            'per_member_amount' => ['prohibited'],

            // Each participant must be an object/array
            'participants.*' => ['required', 'array'],
            'participants.*.user_id' => ['bail', 'required', 'integer', 'distinct', 'exists:users,id'],
            'participants.*.planned_amount' => ['bail', 'required', 'numeric', 'min:0.01'],
        ];
    }

}
