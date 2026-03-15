# Apple Pay End-to-End Checklist

This document is the implementation checklist for finishing native Apple Pay in Qarz-Qurs for expense and debt payments.

## Current App State

The iOS app already contains the native Apple Pay client flow:

- Merchant config is defined in `project.yml`.
- Apple Pay entitlements are present in both Debug and Release entitlements files.
- The review screen can branch into Apple Pay.
- The native Apple Pay sheet is presented through Stripe's Apple Pay integration.
- The app expects backend-created payment intents from `POST /payments/intents`.

Relevant files:

- `project.yml`
- `Qarz-Qurs.entitlements`
- `Qarz-Qurs.Release.entitlements`
- `App/Info.plist`
- `Features/Payments/ApplePaySupport.swift`
- `Features/Payments/PayViewModel.swift`
- `Models/ExternalPayments.swift`
- `docs/apple-pay-backend-laravel-contract.md`

## Business Rule

Commission is always zero.

That means:

- The amount shown in the review screen must equal the amount charged in Apple Pay.
- No platform fee line item should be added.
- No processor fee should be passed through to the user.
- Apple Pay total must equal the payable amount only.

## Required Apple Setup

1. Apple Developer account must be a paid team.
2. Merchant ID must exist:
   - `merchant.uz.qarz-qrus.in`
3. App ID must have Apple Pay enabled:
   - `uz.qarz-qrus.in`
4. The merchant must be attached to that App ID.
5. The provisioning profile must be regenerated after Apple Pay is enabled.
6. Xcode target must show the Apple Pay capability with the same merchant selected.

Expected entitlement:

```xml
<key>com.apple.developer.in-app-payments</key>
<array>
  <string>merchant.uz.qarz-qrus.in</string>
</array>
```

## Required Stripe Setup

1. Stripe account must be configured for Apple Pay.
2. Apple Pay certificate must be created through Stripe for the same merchant.
3. Test and live Stripe keys must both exist.
4. Backend must use the correct Stripe secret key for the current environment.
5. The backend response for Apple Pay intent creation must expose the Stripe publishable key used by the app.

## Backend Responsibilities

The backend is responsible for two separate concerns:

1. Creating a Stripe-backed payment intent for Apple Pay.
2. Settling the related app obligations after payment succeeds.

Apple Pay is not complete if Stripe succeeds but debt or expense balances remain unchanged.

## Canonical Request Contract

The iOS app sends Apple Pay through the standard payment-intent endpoint:

- `POST /payments/intents`

Canonical request body:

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

- `scope_type` and `scope_id` identify the current conversation scope.
- `target` is optional for all-mode payments and required for target-mode payments.
- `currency_code` is sent as a compatibility alias for `pay_currency_code`.
- Amount should represent the chargeable amount only.
- No fee or commission fields should be added.

## Canonical Response Contract

`POST /payments/intents` should return an `ExternalPaymentIntent` payload the app can decode.

Minimum successful response:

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
    "client_secret": "pi_123_secret_456",
    "publishable_key": "pk_test_123",
    "merchant_label": "Qarz Qurs",
    "country_code": "UZ"
  }
}
```

Required fields:

- `id`
- `method`
- `status`
- `amount`
- `client_secret`
- `publishable_key`

Recommended fields:

- `scope_type`
- `scope_id`
- `pay_currency_code`
- `source_currency_code`
- `merchant_label`
- `country_code`

The backend may include additional fields, but it must not add user-facing commission values while commission is defined as zero.

## Intent Status Contract

The app polls:

- `GET /payments/intents/{id}`

The status endpoint should return the same intent resource with an updated `status`.

Expected terminal states:

- `succeeded`
- `failed`
- `canceled`

The app treats successful completion as "payment completed and ready to settle in-app".

## Settlement Rule

After Stripe confirms payment, backend must:

1. Verify the Stripe PaymentIntent actually succeeded.
2. Persist the external payment record.
3. Create or finalize the internal app payment record.
4. Apply the payment to the correct debt, expense, or bundle obligations.
5. Update remaining balances.
6. Emit realtime and push updates so the payer and receivers see refreshed state.

Recommended source of truth:

- Stripe webhook processing plus backend reconciliation.

The status endpoint should only report `succeeded` after app-side settlement is complete, not merely after Stripe authorization.

## Apple Pay Summary Items

Because commission is zero, Apple Pay summary items should stay simple:

1. Payment target label
2. Merchant total

Example:

```text
Travel debt ............ $150.00
Qarz Qurs .............. $150.00
```

No extra line item should be inserted for:

- commission
- processing fee
- service fee
- convenience fee

## Real-Device Test Matrix

These flows must be tested on a physical iPhone with Wallet configured:

1. Pair debt payment
2. Pair expense settlement
3. Group debt payment
4. Group expense or bundle settlement

For each flow, verify:

1. Review screen amount matches the intended payable amount.
2. Apple Pay button appears when Apple Pay is available.
3. Apple Pay sheet total equals the review amount.
4. No fee or commission line is shown.
5. Face ID or Touch ID authorization succeeds.
6. Intent status becomes `succeeded`.
7. The payment sheet closes cleanly.
8. Remaining debt or expense amount updates correctly.
9. Realtime or push refreshes other participants.

## Failure Cases To Validate

1. User cancels Apple Pay sheet.
2. Stripe returns failure.
3. Backend cannot create intent.
4. Backend creates intent but settlement fails afterward.
5. Network interruption between authorization and status refresh.

Expected behavior:

- No double charge
- No duplicate internal payment
- Clear user-facing error
- Safe retry path

## Release Checklist

1. Test mode works on a real device.
2. Live merchant and live Stripe keys are configured.
3. Release provisioning profile includes Apple Pay entitlement.
4. TestFlight build shows Apple Pay and completes a real payment.
5. Settlement updates debts and expenses correctly in production.

## Useful References

- Apple capability setup: https://developer.apple.com/help/account/capabilities/configure-apple-pay/
- Apple app capability management: https://developer.apple.com/help/account/identifiers/enable-app-capabilities/
- Stripe iOS in-app payments: https://docs.stripe.com/payments/mobile/accept-payment
