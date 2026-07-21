<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\Expenses;

use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Enums\SplitTypeEnum;
use App\Domain\Shared\Support\Money;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;
use InvalidArgumentException;

class CreateExpenseRequest extends FormRequest
{
    protected function prepareForValidation(): void
    {
        $currencyCode = $this->input('currency_code');
        if (is_string($currencyCode)) {
            $this->merge([
                'currency_code' => strtoupper($currencyCode),
            ]);
        }

        $plannedAmount = $this->input('planned_amount');
        if ($plannedAmount !== null) {
            try {
                $this->merge([
                    'planned_amount' => Money::toMinor($plannedAmount),
                ]);
            } catch (InvalidArgumentException) {
                // Let validation rules handle invalid formats.
            }
        }

        $participants = $this->input('participants');
        if (! is_array($participants)) {
            return;
        }

        $normalized = [];
        foreach ($participants as $item) {
            if (! is_array($item) || ! array_key_exists('share_amount', $item)) {
                $normalized[] = $item;

                continue;
            }

            try {
                $item['share_amount'] = Money::toMinor($item['share_amount']);
            } catch (InvalidArgumentException) {
                // Keep as-is; validator will reject.
            }

            $normalized[] = $item;
        }

        $this->merge(['participants' => $normalized]);
    }

    public function authorize(): bool
    {
        // Authorization is handled at controller/action level (group membership)
        return true;
    }

    public function rules(): array
    {
        $base = [
            'title' => ['required', 'string', 'max:255'],
            'note' => ['nullable', 'string'],
            'period' => ['nullable', 'string', 'max:255'],
            'due_date' => ['nullable', 'date_format:Y-m-d'],
            'legalization_requested' => ['sometimes', 'accepted'],
            'currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
            'paid_by_user_id' => ['nullable', 'integer', 'exists:users,id'],

            'planned_amount' => ['required', 'integer', 'min:1'],
            'split_type' => ['required', 'integer', Rule::in(array_column(SplitTypeEnum::cases(), 'value'))],

            'participants' => ['required', 'array', 'min:1'],
            'bundle_id' => ['nullable', 'integer', 'exists:expense_bundles,id'],
        ];

        $splitType = (int) $this->input('split_type');

        if ($splitType === SplitTypeEnum::EQUAL->value) {
            return $base + [
                // participants = [1,2,3]
                'participants.*' => ['required', 'integer', 'distinct', 'exists:users,id'],
            ];
        }

        if ($splitType === SplitTypeEnum::CUSTOM->value) {
            return $base + [
                // participants = [{user_id, share_amount}, ...]
                'participants.*.user_id' => ['required', 'integer', 'distinct', 'exists:users,id'],
                'participants.*.share_amount' => ['required', 'integer', 'min:0'],
            ];
        }

        // Split type is already validated by Rule::in; return base rules as a safe fallback.
        return $base;
    }

    public function withValidator($validator): void
    {
        $validator->after(function ($validator): void {
            $splitType = (int) $this->input('split_type');
            if ($splitType !== SplitTypeEnum::CUSTOM->value) {
                return;
            }

            $participants = $this->input('participants');
            if (! is_array($participants)) {
                return;
            }

            $sum = 0;
            foreach ($participants as $participant) {
                if (is_array($participant) && array_key_exists('share_amount', $participant)) {
                    $sum += (int) $participant['share_amount'];
                }
            }

            $plannedAmount = (int) $this->input('planned_amount');
            if ($plannedAmount > 0 && $sum !== $plannedAmount) {
                $validator->errors()->add('participants', 'Custom shares must sum to planned_amount.');
            }
        });
    }
}
