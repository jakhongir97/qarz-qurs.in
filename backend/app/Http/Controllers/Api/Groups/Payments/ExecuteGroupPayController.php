<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Groups\Payments;

use App\Domain\Groups\Models\Group;
use App\Domain\Payments\Actions\Groups\ExecuteGroupPayAction;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Payments\Support\PayResponseFormatter;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class ExecuteGroupPayController extends Controller
{
    public function __construct(
        private readonly ExecuteGroupPayAction $action,
    ) {}

    public function __invoke(Request $request, Group $group): JsonResponse
    {
        if (is_string($request->input('pay_currency_code'))) {
            $request->merge(['pay_currency_code' => strtoupper((string) $request->input('pay_currency_code'))]);
        }
        if (is_string($request->input('source_currency_code'))) {
            $request->merge(['source_currency_code' => strtoupper((string) $request->input('source_currency_code'))]);
        }
        if (is_string($request->input('payment_method'))) {
            $request->merge(['payment_method' => strtolower(trim((string) $request->input('payment_method')))]);
        }

        $validated = $request->validate([
            'payment_method' => ['required', 'string', Rule::in(PaymentMethodEnum::values())],
            'amount' => ['required', 'numeric', 'gt:0', 'regex:/^\d+(?:\.\d{1,2})?$/'],
            'mode' => ['required', Rule::in(['all', 'target'])],
            'pay_currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
            'source_currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],

            'target' => ['nullable', 'array'],
            'target.source_type' => ['required_if:mode,target', 'integer'],
            'target.source_id' => ['required_if:mode,target', 'integer', 'min:1'],

            'idempotency_key' => ['required', 'uuid'],
            'review_token' => ['required', 'string', 'max:8192'],
        ]);

        $validated['amount'] = Money::toMinor($validated['amount']);

        $result = $this->action->execute(
            group: $group,
            actorId: (int) $request->user()->id,
            input: $validated,
        );

        return response()->json(['data' => PayResponseFormatter::format($result)]);
    }
}
