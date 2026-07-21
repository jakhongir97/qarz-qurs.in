<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Payments;

use App\Domain\Payments\Actions\ExecutePayAction;
use App\Domain\Payments\Enums\PaymentMethodEnum;
use App\Domain\Payments\Support\PayResponseFormatter;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class ExecutePayController extends Controller
{
    public function __invoke(Request $request, ExecutePayAction $action): JsonResponse
    {
        $actorId = (int) $request->user()->id;

        if (is_string($request->input('pay_currency_code'))) {
            $request->merge([
                'pay_currency_code' => strtoupper((string) $request->input('pay_currency_code')),
            ]);
        }
        if (is_string($request->input('source_currency_code'))) {
            $request->merge([
                'source_currency_code' => strtoupper((string) $request->input('source_currency_code')),
            ]);
        }
        if (is_string($request->input('payment_method'))) {
            $request->merge([
                'payment_method' => strtolower(trim((string) $request->input('payment_method'))),
            ]);
        }

        $input = $request->validate([
            'scope_type' => ['required', 'in:group,pair'],
            'scope_id'   => ['required', 'integer', 'min:1'],

            'payment_method' => ['required', 'string', Rule::in(PaymentMethodEnum::values())],
            'mode'   => ['required', 'in:all,target'],
            'amount' => ['nullable', 'numeric', 'gt:0', 'regex:/^\d+(?:\.\d{1,2})?$/', 'required_if:mode,target'],
            'pay_currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
            'source_currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],

            'idempotency_key' => ['required', 'uuid'],
            'review_token' => ['required', 'string', 'max:8192'],
            'target'   => ['nullable', 'array', 'required_if:mode,target'],
            'target.source_type' => ['required_if:mode,target', 'integer'],
            'target.source_id'   => ['required_if:mode,target', 'integer'],
        ]);

        if (array_key_exists('amount', $input) && $input['amount'] !== null) {
            $input['amount'] = Money::toMinor($input['amount']);
        }

        $result = $action->execute(
            actorId: $actorId,
            input: $input,
        );

        return response()->json(['data' => PayResponseFormatter::format($result)]);
    }
}
