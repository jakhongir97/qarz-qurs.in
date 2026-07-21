<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\Payments;

use App\Domain\Payments\Actions\EnsurePaymentFeatureEnabledAction;
use App\Domain\Payments\Actions\PreviewPayAction;
use App\Domain\Payments\Support\PayResponseFormatter;
use App\Domain\Shared\Enums\CurrencyCodeEnum;
use App\Domain\Shared\Support\Money;
use App\Http\Controllers\Controller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class PreviewPayController extends Controller
{
    public function __invoke(
        Request $request,
        PreviewPayAction $action,
        EnsurePaymentFeatureEnabledAction $featureGate,
    ): JsonResponse
    {
        $featureGate->ensureDirectPaymentsEnabled();

        $actorId = (int) $request->user()->id;

        /** @var array{
         *   scope_type: 'group'|'pair',
         *   scope_id: int,
         *   mode: 'all'|'target',
         *   amount?: string|null,
         *   pay_currency_code?: string|null,
         *   strategy?: int|string|null,
         *   target?: array|null
         * } $input
         */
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

        $input = $request->validate([
            'scope_type' => ['required', 'in:group,pair'],
            'scope_id'   => ['required', 'integer', 'min:1'],

            'mode'   => ['required', 'in:all,target'],
            'amount' => ['nullable', 'numeric', 'gt:0', 'regex:/^\d+(?:\.\d{1,2})?$/', 'required_if:mode,target'],
            'pay_currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],
            'source_currency_code' => ['nullable', 'string', Rule::in(CurrencyCodeEnum::values())],

            'strategy' => ['nullable'],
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
