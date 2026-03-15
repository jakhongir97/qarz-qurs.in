# Apple Pay Backend Laravel Contract

This document defines the backend contract required by the iOS app to finish Apple Pay end to end for debt and expense payments.

It is written for a Laravel backend.

## Goal

Support Apple Pay through the canonical payment-intent flow already used by the iOS app:

- `POST /api/payments/intents`
- `GET /api/payments/intents/{paymentId}`

The backend must not mark a payment as successful until the internal Qarz-Qurs settlement is complete.

## Business Rules

1. Commission is always zero.
2. Apple Pay total must equal the payable amount only.
3. The app can pay:
   - pair debts
   - pair expenses
   - group debts
   - group expenses
   - group bundles
4. Apple Pay must reuse the same scope and target semantics as the standard pay flow.

## Canonical Routes

```php
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/payments/intents', CreatePaymentIntentController::class);
    Route::get('/payments/intents/{paymentIntent}', ShowPaymentIntentController::class);
});

Route::post('/webhooks/stripe', StripeWebhookController::class);
```

## Request From iOS

The iOS app already sends this request shape.

Example:

```json
{
  "method": "apple_pay",
  "scope_type": "pair",
  "scope_id": 42,
  "amount": "150.00",
  "mode": "target",
  "target": {
    "source_type": "debt",
    "source_id": 28
  },
  "pay_currency_code": "USD",
  "source_currency_code": "USD",
  "settlement_strategy": "simplified",
  "currency_code": "USD"
}
```

Notes:

- `currency_code` is a compatibility alias; backend should prefer `pay_currency_code` if both are present.
- `target` is optional when `mode = all`.
- `target` is required when `mode = target`.

## Laravel Validation Contract

Suggested `CreatePaymentIntentRequest` rules:

```php
public function rules(): array
{
    return [
        'method' => ['required', 'string', Rule::in(['apple_pay', 'local_redirect'])],
        'scope_type' => ['required', 'string', Rule::in(['pair', 'group'])],
        'scope_id' => ['required', 'integer', 'min:1'],
        'amount' => ['required', 'numeric', 'gt:0'],
        'mode' => ['required', 'string', Rule::in(['all', 'target'])],
        'target' => ['nullable', 'array'],
        'target.source_type' => ['required_if:mode,target', 'string', Rule::in(['debt', 'expense', 'bundle'])],
        'target.source_id' => ['required_if:mode,target', 'integer', 'min:1'],
        'pay_currency_code' => ['nullable', 'string', 'size:3'],
        'source_currency_code' => ['nullable', 'string', 'size:3'],
        'currency_code' => ['nullable', 'string', 'size:3'],
        'settlement_strategy' => ['nullable', 'string', Rule::in(['simplified'])],
    ];
}
```

Normalization rules:

1. Resolve `pay_currency_code` from:
   - `pay_currency_code`
   - else `currency_code`
2. Normalize all currency codes to uppercase.
3. Convert decimal amount to minor units before passing into business logic or Stripe.

## Controller Responsibility

`CreatePaymentIntentController` should be thin.

Suggested controller flow:

```php
final class CreatePaymentIntentController
{
    public function __invoke(CreatePaymentIntentRequest $request, CreatePaymentIntentAction $action): JsonResponse
    {
        $intent = $action->handle(
            actor: $request->user(),
            payload: $request->validated(),
        );

        return response()->json([
            'data' => PaymentIntentResource::make($intent),
        ], 201);
    }
}
```

Do not perform settlement or Stripe details directly in the controller.

## Service / Action Responsibilities

Suggested orchestration class:

- `CreatePaymentIntentAction`

Suggested responsibilities:

1. Resolve scope from `scope_type` and `scope_id`.
2. Authorize the current user inside that scope.
3. Resolve payable target when `mode = target`.
4. Run the same allocation logic used by normal pay preview.
5. Compute the final payable amount.
6. Enforce zero commission.
7. Create a Stripe PaymentIntent for Apple Pay.
8. Persist an internal `payment_intents` row linked to the scope and target.
9. Return the internal payment intent model.

## Amount Calculation Rule

The amount charged to Stripe must equal the payable amount only.

Example:

```php
$payableMinor = $allocationResult->totalAllocatedPayAmountMinor();
$commissionMinor = 0;
$chargeMinor = $payableMinor + $commissionMinor;
```

Rules:

- reject zero or negative payable amounts
- reject amounts that exceed allocatable obligations
- reject mismatched target/scope combinations

## Stripe PaymentIntent Creation

Suggested Stripe fields:

```php
$stripeIntent = $stripe->paymentIntents->create([
    'amount' => $chargeMinor,
    'currency' => strtolower($payCurrencyCode),
    'automatic_payment_methods' => [
        'enabled' => true,
    ],
    'metadata' => [
        'app_payment_intent_id' => (string) $paymentIntent->id,
        'scope_type' => $scopeType,
        'scope_id' => (string) $scopeId,
        'mode' => $mode,
        'target_source_type' => $targetSourceType ?? '',
        'target_source_id' => $targetSourceId ? (string) $targetSourceId : '',
        'actor_user_id' => (string) $actor->id,
    ],
]);
```

Recommended:

- keep one internal row and one Stripe PaymentIntent reference
- store Stripe PaymentIntent id in `provider_intent_id`
- store current provider status separately

## Response Contract

The iOS app expects this resource shape.

Minimum response:

```json
{
  "data": {
    "id": "pay_apple_123",
    "method": "apple_pay",
    "status": "requires_confirmation",
    "scope_type": "pair",
    "scope_id": 42,
    "amount": "150.00",
    "pay_currency_code": "USD",
    "source_currency_code": "USD",
    "provider_intent_id": "pi_123",
    "client_secret": "pi_123_secret_456",
    "publishable_key": "pk_test_123",
    "merchant_label": "Qarz Qurs",
    "country_code": "UZ"
  }
}
```

Required fields for iOS:

- `id`
- `method`
- `status`
- `amount`
- `client_secret`
- `publishable_key`

Strongly recommended:

- `provider_intent_id`
- `scope_type`
- `scope_id`
- `pay_currency_code`
- `source_currency_code`
- `merchant_label`
- `country_code`

## Resource Mapping

Suggested Laravel resource:

```php
final class PaymentIntentResource extends JsonResource
{
    public function toArray($request): array
    {
        return [
            'id' => (string) $this->public_id,
            'method' => $this->method,
            'status' => $this->app_status,
            'scope_type' => $this->scope_type,
            'scope_id' => $this->scope_id,
            'amount' => minor_to_decimal($this->charge_amount_minor, $this->pay_currency_code),
            'pay_currency_code' => $this->pay_currency_code,
            'source_currency_code' => $this->source_currency_code,
            'provider_intent_id' => $this->provider_intent_id,
            'client_secret' => $this->provider_client_secret,
            'publishable_key' => config('services.stripe.publishable_key'),
            'merchant_label' => 'Qarz Qurs',
            'country_code' => 'UZ',
            'failure_message' => $this->failure_message,
        ];
    }
}
```

## Intent Status Route

`GET /api/payments/intents/{paymentId}` should return the same resource shape.

Suggested controller:

```php
final class ShowPaymentIntentController
{
    public function __invoke(Request $request, string $paymentIntentId, SyncPaymentIntentStatusAction $action): JsonResponse
    {
        $intent = $action->handle(
            actor: $request->user(),
            paymentIntentId: $paymentIntentId,
        );

        return response()->json([
            'data' => PaymentIntentResource::make($intent),
        ]);
    }
}
```

## Critical Status Rule

Do not return `succeeded` just because Stripe says the PaymentIntent is successful.

Return `succeeded` only after:

1. Stripe success is verified.
2. Internal app payment record is persisted.
3. Obligations are updated.
4. Remaining balances are recalculated.
5. Realtime and push side effects are dispatched.

Until then, use an intermediate non-terminal status such as:

- `processing`
- `settling`

The iOS app will keep polling until terminal state.

## Settlement Action

Suggested class:

- `SettleApplePayIntentAction`

Responsibilities:

1. Load internal payment intent row.
2. Verify provider status from Stripe.
3. If not paid, stop.
4. Apply the payment to the same obligation allocation engine used by the standard pay flow.
5. Persist internal payment executions.
6. Update obligation remaining balances and statuses.
7. Mark intent `succeeded`.
8. Emit realtime and push events.

This logic should be idempotent.

## Webhook Responsibility

Recommended Stripe webhook event:

- `payment_intent.succeeded`

Suggested webhook flow:

1. Verify Stripe signature.
2. Resolve internal payment intent by `provider_intent_id`.
3. If already settled, no-op.
4. Run `SettleApplePayIntentAction`.

Suggested failure handling:

- persist webhook payload and error state
- mark intent `failed` if settlement becomes impossible
- keep retryable errors retriable

## Suggested Internal Statuses

Suggested app-facing statuses:

- `requires_confirmation`
- `processing`
- `succeeded`
- `failed`
- `canceled`

Suggested internal provider statuses may be stored separately if needed.

## Error Contract

Suggested non-2xx examples:

Invalid payable request:

```json
{
  "message": "Nothing to pay.",
  "code": "nothing_to_pay"
}
```

Authorization failure:

```json
{
  "message": "You cannot pay this target.",
  "code": "forbidden_target"
}
```

Provider setup failure:

```json
{
  "message": "Apple Pay is temporarily unavailable.",
  "code": "apple_pay_unavailable"
}
```

The iOS app can work with plain message strings, but stable machine-readable `code` values are strongly recommended.

## Database Fields

Suggested `payment_intents` table fields:

- `id`
- `public_id`
- `user_id`
- `method`
- `scope_type`
- `scope_id`
- `mode`
- `target_source_type`
- `target_source_id`
- `pay_currency_code`
- `source_currency_code`
- `charge_amount_minor`
- `commission_amount_minor`
- `provider`
- `provider_intent_id`
- `provider_status`
- `app_status`
- `failure_message`
- `settled_at`
- `created_at`
- `updated_at`

Rule:

- `commission_amount_minor` must always be `0` for this product requirement.

## Real End-to-End Acceptance

Apple Pay is done only when this full sequence works:

1. iPhone opens Apple Pay sheet.
2. Stripe PaymentIntent is created by backend.
3. User authorizes payment.
4. Stripe reports success.
5. Backend settles the Qarz-Qurs obligations.
6. `GET /payments/intents/{id}` returns `succeeded`.
7. iOS dismisses the pay flow.
8. Pair/group balances refresh correctly.
9. Other participants receive realtime or push updates.

## Recommended Backend Tests

1. Request validation tests for `POST /payments/intents`.
2. Contract tests for response fields.
3. Apple Pay intent creation test with mocked Stripe client.
4. Intent status sync test.
5. Idempotent settlement test.
6. Webhook replay test.
7. Pair debt settlement test.
8. Group debt settlement test.
9. Pair expense settlement test.
10. Group expense or bundle settlement test.
