# Mobile Integration Handoff

This is the primary handoff doc for the mobile developer.

Use this together with:
- `postman/Qarz-Qurs_All_Flows.postman_collection.json`
- `docs/startup-project-kit/05_API_FLOWS_AND_ORDER.md`
- `docs/borrow-request-flow.md`

## What Mobile Should Assume

- Public auth is MyID-based.
- Phone OTP confirmation is required before MyID. Fixed dev/non-production codes must be explicitly configured and phone-allowlisted.
- Borrow request flow is implemented only for `cash` disbursement right now.
- All money fields sent by mobile must be decimal strings like `"125.50"`.
- All enum values should come from `GET /api/enums`.

## Read Order For iOS Developer

1. This file
2. `postman/Qarz-Qurs_All_Flows.postman_collection.json`
3. `docs/startup-project-kit/05_API_FLOWS_AND_ORDER.md`
4. `docs/startup-project-kit/07_NOTIFICATIONS_REALTIME_PUSH.md`
5. `docs/startup-project-kit/06_CURRENCY_AND_PAIR_NETTING.md`

## Auth And Onboarding

### Goal

The first successful MyID completion both:
- identifies the user
- creates or links the backend user
- returns the bearer token

### API Order

1. `POST /api/auth/request-otp` with phone number.
2. `POST /api/auth/verify-otp` with phone number and OTP code; fixed local/dev codes must be explicitly configured and phone-allowlisted.
3. Save `data.phone_confirmation_token`.
4. `GET /api/legal/required?context=auth`
5. Show the Qarz-Qurs terms/oferta screen in the app.
6. `POST /api/auth/myid/session` with `pass_data`, birth date, phone number, `phone_confirmation_token`, and the accepted legal document code/version/hash.
7. Run native MyID SDK in the app using `data.sdk.session_id`
8. `POST /api/auth/myid/verifications/{completion_capability}/complete`
9. Save returned `token`
10. Call `GET /api/me`
11. Register APNS token with `POST /api/me/devices/register`

### Request 1

`POST /api/auth/request-otp`

Request body:

```json
{
  "phone": "998901234567"
}
```

Response shape:

```json
{
  "data": {
    "phone": "998901234567",
    "expires_at": "2026-05-07T10:10:00+05:00"
  }
}
```

### Request 2

`POST /api/auth/verify-otp`

Request body:

```json
{
  "phone": "998901234567",
  "code": "111111"
}
```

The example code only works when explicitly configured for an allowlisted local/dev phone. Production OTP delivery must provide the real code.

Response shape:

```json
{
  "data": {
    "phone": "998901234567",
    "phone_confirmed": true,
    "phone_confirmation_token": "64-character-token",
    "expires_at": "2026-05-07T10:10:00+05:00"
  }
}
```

Use `phone_confirmation_token` in the MyID session request.

### Request 3

`GET /api/legal/required?context=auth`

Response shape:

```json
{
  "data": {
    "context": "auth",
    "acceptance_required": true,
    "required_documents": [
      {
        "code": "qarz_qurs_terms",
        "type": "public_offer",
        "version": "2026-05-02",
        "title": "Qarz-Qurs Public Offer and Personal Data Consent",
        "acceptance_text": "By continuing, I confirm that I have read and agree to the Qarz-Qurs Public Offer and Personal Data Consent.",
        "summary": [
          "I agree to the Qarz-Qurs public offer and app terms.",
          "I agree that Qarz-Qurs may process my personal data, identity details, photos, and liveness data to verify identity and keep the service secure.",
          "I agree that verified information may be used for account access, transfers, payment confirmations, debts, expenses, borrow requests, support, fraud prevention, and compliance."
        ],
        "body_format": "markdown",
        "body": "...full terms...",
        "content_hash": "sha256-hex",
        "requires_reacceptance": true,
        "effective_at": null,
        "published_at": "2026-05-02T10:00:00+05:00"
      }
    ]
  }
}
```

### Request 4

`POST /api/auth/myid/session`

Request body:

```json
{
  "pass_data": "AD1234567",
  "birth_date": "1990-01-01",
  "phone_number": "998901234567",
  "phone_confirmation_token": "64-character-token-from-verify-otp",
  "accepted_legal_documents": [
    {
      "code": "qarz_qurs_terms",
      "version": "2026-05-02",
      "content_hash": "sha256-hex"
    }
  ]
}
```

For this flow, mobile must send `pass_data` and `birth_date`. `pass_data` is the combined passport series and number. It must be exactly 9 characters: two uppercase Latin letters followed by seven digits.

```json
{
  "pass_data": "AD1234567"
}
```

Optional request fields:

```json
{
  "device_id": "ios-device-id",
  "app_version": "1.0.0",
  "locale": "uz",
  "is_resident": true,
  "threshold": 0.95
}
```

`is_resident` is optional and defaults to `true` if mobile omits it.
`phone_number` and `phone_confirmation_token` are required. If phone confirmation is missing, expired, or mismatched, session creation returns `422` with `code=auth.phone_confirmation_required`.
Do not send `pinfl`, `passport_series`, or `passport_number` to this endpoint. The current app flow uses only combined `pass_data`.

The frontend checkbox text can use `acceptance_text`. The link should open the `body` content from the required document. If the accepted code/version/hash is missing or stale, session creation returns `422`.

Response shape:

```json
{
  "data": {
    "verification_id": "64-character-one-time-opaque-capability",
    "provider": "myid",
    "status": 1,
    "requested_at": "2026-04-22T10:00:00+05:00",
    "legal": {
      "accepted_documents": [
        {
          "code": "qarz_qurs_terms",
          "version": "2026-05-02",
          "title": "Qarz-Qurs Public Offer and Personal Data Consent",
          "content_hash": "sha256-hex",
          "accepted_at": "2026-04-22T10:00:00+05:00",
          "context": "auth"
        }
      ]
    },
    "sdk": {
      "provider": "myid",
      "session_id": "string",
      "client_hash_id": "string",
      "client_hash": "string",
      "environment": "production",
      "flow": "mobile_sdk",
      "expires_in_seconds": 600
    }
  }
}
```

Pass `session_id`, `client_hash_id`, `client_hash`, and `environment` to the MyID SDK. The iOS client rejects every environment except `production`. Do not send `client_secret`, access tokens, or profile data through the mobile app.
Keep `verification_id` only in transient onboarding state. It is a short-lived completion capability, not a database ID; do not persist or log it.

### Request 5

`POST /api/auth/myid/verifications/{completion_capability}/complete`

Minimum successful request:

```json
{
  "code": "one-time-code-from-myid-sdk"
}
```

The backend exchanges this one-time `code` with MyID and reads the verified profile from MyID directly.

Successful response:

```json
{
  "token": "plain-text-token",
  "user": {
    "id": 1,
    "phone": "998909999999",
    "role": "user",
    "status": 1,
    "identification_status": 2,
    "requires_identification": false
  },
  "verification": {
    "provider": "myid",
    "status": 2,
    "result_code": "SUCCESS",
    "comparison_value": "0.9950",
    "completed_at": "2026-04-22T10:01:00+05:00",
    "consent_at": "2026-04-22T10:00:00+05:00",
    "legal": {
      "accepted_documents": [
        {
          "code": "qarz_qurs_terms",
          "version": "2026-05-02",
          "content_hash": "sha256-hex",
          "accepted_at": "2026-04-22T10:00:00+05:00",
          "context": "auth"
        }
      ]
    }
  }
}
```

If the SDK fails or the backend cannot exchange the code, no token is returned. Mobile should keep the user unauthenticated and show retry UI.
Session creation and completion can return `429` with `code=request.rate_limited`. Respect the `Retry-After` header and avoid automatic retry loops; the error intentionally does not reveal which limit was reached.

### Important MyID Rules

- For the current app flow, create MyID sessions with `pass_data` and birth date. Do not start an empty MyID session.
- Confirm phone before creating a MyID session. The same phone must be sent as `phone_number`.
- MyID must return `pinfl` in the restricted profile, either as root `profile.pinfl`, `profile.common_data.pinfl`, or `profile.doc_data.pinfl`, for successful completion.
- The backend creates or reuses the confirmed-phone user before MyID, then completes that user with the verified MyID profile.
- Do not assume the backend stores client photo.
- Store only the bearer token in mobile auth state.

## App Bootstrap After Login

After saving the token, call:

1. `GET /api/me`
2. `GET /api/enums`
3. optional `GET /api/users` for the caller's matched contacts only
4. `POST /api/me/devices/register`

`GET /api/me` is the main bootstrap response for current user and balances.

Important `/api/me` fields:
- `id`
- `first_name`
- `last_name`
- `middle_name`
- `phone`
- `identification.status`
- `identification.provider`
- `identification.pinfl`
- `identification.date_of_birth`
- `identification.requires_identification`
- `legal.acceptance_required`
- `legal.required_documents`

If `legal.acceptance_required=true`, show a blocking terms screen and submit:

`POST /api/legal/acceptances`

```json
{
  "accepted_legal_documents": [
    {
      "code": "qarz_qurs_terms",
      "version": "2026-05-02",
      "content_hash": "sha256-hex"
    }
  ]
}
```

After a successful response, call `GET /api/me` again and continue only when `legal.acceptance_required=false`.
- `balance.selected_currency_code`
- `balance.totals_by_view_currency`
- `balance.balances_by_currency`

## Screen To API Mapping

### 1. Login / Onboarding Screen

Use:
- `POST /api/auth/request-otp`
- `POST /api/auth/verify-otp`
- `POST /api/auth/myid/session`
- `POST /api/auth/myid/verifications/{completion_capability}/complete`

Success result:
- enter app
- call `/api/me`

Failure result:
- show retry
- do not create local authenticated session

### 2. Home / Dashboard

Use:
- `GET /api/me`
- `GET /api/me/balances?type=pay`
- `GET /api/me/balances?type=receive`

Use `/api/me` for summary cards.
Use `/api/me/balances` for drill-down list screens.

### 3. Matched Contacts / Start Pair

Use:
- `GET /api/users`
- `POST /api/pairs/with/{user}`
- `GET /api/pairs/{pair}/history`

`GET /api/users` is not a global user search. It returns only users already matched through the authenticated caller's contact sync, preventing customer-directory and phone-number enumeration.

For explicit invitations, use authenticated `POST /api/contacts/invite`, share `invite_link`, then submit either that full link or its token to authenticated `POST /api/invites/accept`. A successful response contains `pair_id` and can navigate directly to the pair. The signed-in phone must match the invited phone.

`POST /api/pairs/with/{user}` returns:
- `pair`

That payload should drive navigation into the pair screen. It is only a pair resolver/creator, not the chat history payload.

After navigation, call `GET /api/pairs/{pair}/history` to load the merged pair timeline.

### 4. Pair Screen

Use:
- `GET /api/pairs/{pair}/history`
- `GET /api/pairs/{pair}/history?cursor=<pagination.next_cursor>` for older items
- `GET /api/pairs/{pair}/due` when only the totals card needs refresh
- item `detail_url` values for full detail/action screens

Important `pair` summary fields:
- `current_user_owes_sum`
- `current_user_takes_sum`
- `current_user_owes_by_currency`
- `current_user_takes_by_currency`
- `users`

Pair history response shape:

```json
{
  "pair": {},
  "due": {},
  "data": [
    {
      "type": "debt",
      "id": 123,
      "pair_id": 45,
      "event_at": "2026-05-08T10:00:00+05:00",
      "detail_url": "/api/pairs/45/debts/123",
      "title": "Taxi",
      "amount": "50000.00",
      "currency_code": "UZS",
      "status": 2,
      "status_label": "Accepted"
    }
  ],
  "pagination": {
    "limit": 50,
    "next_cursor": null,
    "has_more": false,
    "total": 1
  }
}
```

`data[].type` can be `expense`, `debt`, `borrow_request`, `obligation_consolidation`, or `cash_payment_request`. `limit` is optional; backend defaults to `50` and accepts `1..100`. Treat `pagination.next_cursor` as opaque and send it back exactly as received. Use `detail_url` when the user opens a card and the app needs the full resource, acceptance document, or action-specific fields. Do not call all debt, expense, borrow request, consolidation, and payment list endpoints just to render the chat timeline.

Debt create/read notes:
- Pair debt create: `POST /api/pairs/{pair}/debts`
- Group debt create: `POST /api/groups/{group}/debts`
- Optional debt field: `period` (`string|null`, max 255)
- Optional debt field: `due_date` (`YYYY-MM-DD|null`)
- Group debt legal evidence mode is always enabled.
- Pair debt legal evidence mode depends on dashboard feature flag `obligations.legalization.pair_required`, with backend config `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED` as the default:
  - When `true`, mobile can omit `legalization_requested`; backend stores `true`. Sending `false` is rejected.
  - When `false`, mobile may send `legalization_requested: true` to request legal evidence mode; omitting it or sending `false` stores `false`.
- Mobile default: omit `legalization_requested` unless the user explicitly requests legal evidence mode; send `true` for opt-in. Do not send `false` unless the app knows pair legalization is currently optional.
- Use `period` for a user-facing debt term/period label, for example `"3 months"`.
- If mobile omits `period`, API responses return `period: null`.
- Debt create/list/show/finalize responses include `period`, `due_date`, `legalization_requested`, and `overdue.bucket`.

Expense create/read notes:
- Pair expense create: `POST /api/pairs/{pair}/expenses`
- Group expense create: `POST /api/groups/{group}/expenses`
- Optional expense field: `period` (`string|null`, max 255)
- Optional expense field: `due_date` (`YYYY-MM-DD|null`)
- Group expense legal evidence mode is always enabled.
- Pair expense legal evidence mode depends on dashboard feature flag `obligations.legalization.pair_required`, with backend config `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED` as the default:
  - When `true`, mobile can omit `legalization_requested`; backend stores `true`. Sending `false` is rejected.
  - When `false`, mobile may send `legalization_requested: true` to request legal evidence mode; omitting it or sending `false` stores `false`.
- Mobile default: omit `legalization_requested` unless the user explicitly requests legal evidence mode; send `true` for opt-in. Do not send `false` unless the app knows pair legalization is currently optional.
- Use `period` for a user-facing expense term/period label, for example `"April 2026"`.
- If mobile omits `period`, API responses return `period: null`.
- Optional `paid_by_user_id` defaults to the creator. Send it when the person entering the expense is not the person who paid upfront.
- Use `creator_id` as audit/entry author and `paid_by_user_id` as reimbursement creditor.
- Expense create/list/show/finalize/close responses include `period`, `due_date`, `legalization_requested`, and `overdue.bucket`.

Debt/expense acceptance document:
- Before enabling Accept, call the debt/expense show endpoint.
- If the current user has a pending decision, response includes `acceptance_document`.
- Show a preview/link using `acceptance_document.summary`, `amount`, `currency_code`, `due_date`, `acceptance_text`, and `legal_note`.
- Require checkbox text from `acceptance_document.checkbox_label`.
- Accept request:

```json
{
  "decision": "accept",
  "accepted_obligation_terms": true,
  "accepted_obligation_document_hash": "value from acceptance_document.content_hash"
}
```

- Reject request:

```json
{
  "decision": "reject"
}
```

If the hash is missing or stale, backend rejects the accept request. Successful accept stores `obligation_acceptance_snapshots` with the exact accepted document payload/hash.

Pair obligation consolidation:
- Current phase is pair-only and hidden unless dashboard feature flag `obligations.consolidation.enabled` is enabled, with `OBLIGATION_CONSOLIDATION_ENABLED` as the backend config fallback.
- Use it when the current user owes the pair counterparty and wants to combine selected/all open obligations into one target currency.
- Preview:

`POST /api/pairs/{pair}/obligation-consolidations/preview`

```json
{
  "target_currency_code": "UZS",
  "obligation_ids": [123, 124],
  "due_date": "2026-06-30"
}
```

- `obligation_ids` is optional. If omitted, backend uses all open obligations where current user owes the pair counterparty.
- Create proposal:

`POST /api/pairs/{pair}/obligation-consolidations`

Use the same body as preview.

- Creditor decision:

`POST /api/pairs/{pair}/obligation-consolidations/{proposal}/decision`

Accept:

```json
{
  "decision": "accept",
  "accepted_consolidation_terms": true,
  "accepted_consolidation_document_hash": "value from acceptance_document.content_hash"
}
```

Reject:

```json
{
  "decision": "reject",
  "rejection_reason": "Keep them separate"
}
```

On accept, original obligations are closed as replaced by consolidation, not recorded as paid. Backend creates one new `CONSOLIDATION` obligation with source breakdown, FX rates, original periods, original due dates, and target total.

### 5. Create Borrow Request

Borrower creates request:

`POST /api/pairs/{pair}/borrow-requests`

Request body:

```json
{
  "title": "Need short-term help",
  "amount": "125.50",
  "note": "Will return next week",
  "currency_code": "UZS"
}
```

Response envelope:
- `data`

Important fields:
- `id`
- `status`
- `amount`
- `currency_code`
- `borrower`
- `lender`
- `latest_disbursement`
- `obligation`

### 6. Borrow Request Details Screen

Use:
- `GET /api/pairs/{pair}/borrow-requests`
- `GET /api/pairs/{pair}/borrow-requests/{borrowRequest}`

List endpoint returns lightweight items.
Show endpoint returns details including:
- `latest_disbursement`
- `obligation`

### 7. Lender Decision Screen

Use:

`POST /api/pairs/{pair}/borrow-requests/{borrowRequest}/decision`

Request:

```json
{
  "decision": "accept"
}
```

or

```json
{
  "decision": "reject"
}
```

UI rule:
- borrower should not see accept/reject actions
- lender should

### 8. Disbursement Method Screen

Use:

`POST /api/pairs/{pair}/borrow-requests/{borrowRequest}/disbursements`

Request:

```json
{
  "method": 1
}
```

Current methods:
- `1 = cash`
- `2 = online_transfer`

Current backend status:
- `cash` works
- `online_transfer` currently returns business error: not available yet

### 9. Cash Handover Screen

Lender confirms handover:

`POST /api/pairs/{pair}/borrow-requests/{borrowRequest}/cash/handover`

Lender cancels a cash disbursement before handover:

`POST /api/pairs/{pair}/borrow-requests/{borrowRequest}/disbursements/cancel`

Borrower confirms receipt:

`POST /api/pairs/{pair}/borrow-requests/{borrowRequest}/cash/receipt`

Borrower disputes receipt after lender marks cash handed over:

`POST /api/pairs/{pair}/borrow-requests/{borrowRequest}/cash/dispute`

Only after receipt confirmation:
- request becomes `FUNDED`
- obligation is created
- obligation direction is `borrower owes lender`

Timeout handling:
- Backend command: `php artisan borrow-requests:expire-stale-cash-handovers`
- Default timeout: `BORROW_REQUEST_CASH_HANDOVER_TIMEOUT_HOURS=24`
- Timeout moves stale unconfirmed cash handovers to `DISPUTED`; it does not create an obligation.

### 10. Repayment Screen

Use existing payment flow:
- `POST /api/pay/preview`
- `POST /api/pay` with `payment_method: "cash"`

Or scoped versions:
- `POST /api/pairs/{pair}/pay/preview`
- `POST /api/pairs/{pair}/pay` with `payment_method: "cash"`

Current payment execution creates pending cash receiver-confirmation request(s). The response includes `cash_payment_requests[]`.

Every preview response includes `review_token` and `review_expires_at`. Keep the token only with that immutable reviewed snapshot and send it as `review_token` on execute. HTTP 409 codes `payment.review_expired`, `payment.review_mismatch`, `payment.review_stale`, and `payment.review_invalid` mean the app must discard the review and preview again. Cash request records include reviewed tender evidence (`tender_amount`, `tender_currency_code`, `reviewed_fx_rate`) in addition to the source obligation `amount` and `currency_code`.

Every execute request must send a freshly generated UUID in `idempotency_key`. Persist that UUID until the request has a definitive response and reuse it only for an identical retry. A changed amount, currency, mode, target, or scope with the same key returns HTTP 409 (`payment.idempotency_conflict`). A successful retry returns the original response snapshot with `idempotent_replay: true`; render that snapshot as the result of the original submission.

Cash request actions:
- Receiver confirms: `POST /api/cash-payment-requests/{cashPaymentRequest}/confirm`
- Payer cancels before confirmation: `POST /api/cash-payment-requests/{cashPaymentRequest}/cancel`
- Receiver disputes: `POST /api/cash-payment-requests/{cashPaymentRequest}/dispute`

The obligation ledger is updated only after receiver confirmation. Qarz-Qurs does not initiate bank/card/P2P money movement.

Pending cash requests expire after the configured lifetime (default 24 hours). Once expired, they no longer reduce payable availability and receiver confirmation returns a conflict. Backend operations must run Laravel's scheduler; `php artisan cash-payments:expire-stale` is the manual recovery command.

### 11. Push Registration

After successful auth:

`POST /api/me/devices/register`

Request:

```json
{
  "device_token": "apns-token",
  "platform": "ios",
  "app_env": "production"
}
```

On logout:

- call `POST /api/me/devices/unregister`
- call `POST /api/logout`

## Borrow Request Status Mapping

Current request statuses:
- `1 = PENDING`
- `2 = REJECTED`
- `3 = APPROVED_AWAITING_DISBURSEMENT`
- `4 = DISBURSEMENT_IN_PROGRESS`
- `5 = FAILED_RETRYABLE`
- `6 = FUNDED`
- `7 = SETTLED`
- `8 = CANCELLED`
- `9 = DISPUTED`

Current disbursement statuses:
- `1 = STARTED`
- `2 = CASH_HANDED_OVER`
- `3 = SUCCEEDED`
- `4 = FAILED`
- `5 = CANCELLED`
- `6 = DISPUTED`

Recommended UI meaning:
- `PENDING`: waiting for lender decision
- `APPROVED_AWAITING_DISBURSEMENT`: lender accepted, choose transfer method
- `DISBURSEMENT_IN_PROGRESS`: handover/transfer in progress
- `DISPUTED`: cash handover was disputed or timed out; no repayment obligation is active
- `FUNDED`: money delivered, repayment obligation now active
- `SETTLED`: repayment completed

## Communication Contract Rules

- Public auth endpoints return no bearer token until MyID completion succeeds.
- Most authenticated endpoints use either `data` or `pair` as top-level envelope.
- After mutating actions, backend usually returns the updated resource directly.
- For borrow requests, prefer using the returned `data` to update UI immediately.
- If a mutation affects the open chat screen, refresh `GET /api/pairs/{pair}/history`; use `GET /api/pairs/{pair}` only for summary-only pair screens.

## Realtime And Push

Realtime channel:
- private channel `App.Models.User.{id}`

Event name:
- `scope.updated`

Event payload:

```json
{
  "type": "borrow_request.disbursement_started",
  "scope_type": "pair",
  "scope_type_value": 2,
  "scope_id": 10,
  "actor_id": 5,
  "entity_type": "borrow_request",
  "entity_id": 22,
  "payload": {
    "status": 4,
    "method": 1
  },
  "at": "2026-04-22T10:15:00+05:00"
}
```

Mobile rule:
- use realtime and push as refresh triggers
- fetch latest server state after receiving an event
- do not rely only on local optimistic state for critical money flows

## Error Handling Rules For Mobile

- `401`: token missing/expired, logout and re-auth
- `403`: user not allowed for this action
- `409`: valid request but wrong state, show business error and refresh latest state
- `422`: validation error, show field-level or action-level error
- `503`: integration unavailable, usually MyID config missing or disabled

Important current business errors:
- unsupported borrow-request disbursement methods are rejected
- only lender can start disbursement
- only valid next actor can continue current step

## Current Backend Gaps

- Borrow requests intentionally support cash disbursement only
- MyID inside borrow-request acceptance flow is not wired yet as a second step-up check
- Mobile should use login MyID flow for identity today, and plain backend business flow for borrow request actions

## Recommended iOS Implementation Order

1. MyID login
2. `/api/me` bootstrap
3. pair list and pair history/chat
4. borrow request create/list/show
5. lender accept/reject
6. cash disbursement flow
7. balances and repayment
8. device registration
9. realtime updates

## If The iOS Developer Uses Codex

Tell Codex to read these files first:
- `docs/startup-project-kit/12_MOBILE_INTEGRATION_HANDOFF.md`
- `postman/Qarz-Qurs_All_Flows.postman_collection.json`
- `docs/startup-project-kit/05_API_FLOWS_AND_ORDER.md`
- `docs/borrow-request-flow.md`

Suggested prompt:

```text
Read these files first and treat them as the source of truth for mobile integration:
1. docs/startup-project-kit/12_MOBILE_INTEGRATION_HANDOFF.md
2. postman/Qarz-Qurs_All_Flows.postman_collection.json
3. docs/startup-project-kit/05_API_FLOWS_AND_ORDER.md
4. docs/borrow-request-flow.md

I am implementing the iOS client for this backend.
Help me build the flow screen by screen.
Always match the current backend routes and response shapes exactly.
If something is ambiguous, point to the exact file and endpoint.
```
