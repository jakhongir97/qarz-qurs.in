<?php

declare(strict_types=1);

namespace App\Http\Requests\Api\ExpenseBundles;

use Illuminate\Foundation\Http\FormRequest;

final class AddExpenseBundleItemsRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /** @return array<string, mixed> */
    public function rules(): array
    {
        return [
            'expense_ids' => ['required', 'array', 'min:1'],
            'expense_ids.*' => ['integer', 'distinct', 'min:1'],
        ];
    }
}
