# Backend handoff: missing cash-payment request list endpoint

- **Date:** 2026-07-28
- **Severity:** High — cash-payment confirmations can become unreachable
- **Status:** Confirmed in development and production
- **Affected iOS builds:** 1.0.0 (44) and 1.0.0 (45)

## Executive summary

The iOS Activity screen calls:

```http
GET /api/me/cash-payment-requests?page=1&per_page=100
```

Neither deployed backend registers this route. Both
`https://dev.qarz-qurs.uz` and `https://qarz-qurs.uz` return:

```http
HTTP/2 404
Content-Type: application/json

{"message":"Resource not found.","code":"resource_not_found"}
```

This is not an empty inbox, expired authentication, or a deleted payment
request. It is a route-level 404.

The main Activity ledger is healthy. Its authenticated
`GET /api/me/balances?type=pay|receive&limit=200` requests return `200`.
Only the pending cash-payment inbox request fails.

## Live evidence

Unauthenticated probes on 2026-07-28:

| Request | Development | Production | Meaning |
| --- | --- | --- | --- |
| `GET /api/me/cash-payment-requests?page=1&per_page=100` | `404 resource_not_found` | `404 resource_not_found` | Route is absent |
| `GET /api/me/balances?type=pay&limit=200` | `401 unauthenticated` | `401 unauthenticated` | Protected route exists |

An authenticated build 45 simulator run produced:

```text
GET https://dev.qarz-qurs.uz/api/me/balances?type=receive&limit=200 -> 200
GET https://dev.qarz-qurs.uz/api/me/balances?type=pay&limit=200     -> 200
GET https://dev.qarz-qurs.uz/api/me/cash-payment-requests
    ?page=1&per_page=100                                           -> 404
```

Runtime log:

`~/Library/Developer/XcodeBuildMCP/workspaces/Qarz-Qurs-fba7ebb19d8c/logs/uz.qarz-qrus.in_2026-07-28T18-23-08-039Z_helperpid52495_ownerpid49209_a870bf43.log`

## Why the app calls this endpoint

Cash settlement is asynchronous:

1. A payer records a cash handover through `POST /api/pay`.
2. The backend creates one or more `cash_payment_requests`.
3. The receiver must confirm or dispute each request.
4. The payer may need to cancel a pending request.

Today, `POST /api/pay` returns the newly created requests only to the payer's
current process. That in-memory copy is not a durable account inbox.

Without a server list endpoint:

- the receiver may never receive the request ID needed to confirm or dispute;
- the payer loses the ability to cancel after relaunching or changing devices;
- a pending request can continue reserving an obligation even though neither
  party can reach its actions;
- the Activity screen cannot recover pending requests after login or relaunch.

This endpoint is not needed for the ordinary outstanding-debt list.
`GET /me/balances` owns that list. It is needed specifically for the pending
cash-confirmation inbox.

## Root cause and history

The real backend repository is `wepay`.

As inspected on 2026-07-28:

- `origin/dev` at `036012c` has no cash-payment request list route;
- `origin/main` at `b02aee8` has no cash-payment request list route;
- both branches expose only:
  - `POST /cash-payment-requests/{id}/confirm`
  - `POST /cash-payment-requests/{id}/cancel`
  - `POST /cash-payment-requests/{id}/dispute`

The `Qarz-Qurs/backend/` directory does contain a proposed
`GET /me/cash-payment-requests` route, controller, action, and test. That
directory is a divergent, hand-edited backend snapshot—not deployed backend
truth. The proposal was never upstreamed to `wepay`.

Client history:

- commit `fa50e9c` correctly removed the request after checking the real backend;
- commit `a32edc8` re-enabled it using the embedded backend snapshot;
- build 45 inherited that regression.

The client call is in:

- `Features/Activity/ActivityView.swift:196-198`
- `Features/Activity/ActivityViewModel.swift:340-377`
- `Core/APIEndpoints.swift:145-147,353,462-466`

## Required backend contract

### Request

```http
GET /api/me/cash-payment-requests?page={page}&per_page={per_page}
Authorization: Bearer {token}
Accept: application/json
```

Parameters:

| Name | Required | Rules | Default |
| --- | --- | --- | --- |
| `page` | No | Integer, minimum `1` | `1` |
| `per_page` | No | Integer, `1...100` | `20` |

### Visibility and filtering

Return active pending requests where the authenticated user is either:

```text
payer_id = authenticated user
OR
receiver_id = authenticated user
```

Do not return another user's requests.

For the minimal endpoint fix, return every row whose status is `PENDING`:

```text
status = pending
```

Do not hide a `PENDING` row merely because `expires_at <= now()`. The real
backend currently:

- does not set `expires_at` when creating cash-payment requests;
- does not sweep elapsed requests to `EXPIRED`;
- reserves obligations using every `PENDING` request without checking expiry.

Filtering an elapsed-but-still-`PENDING` row out of this inbox would leave its
obligation reserved while removing the user's confirm/cancel/dispute path—the
same unreachable-request failure this endpoint is meant to solve.

If expiry is implemented in the same backend change, it must be complete:

1. set `expires_at` when creating a request;
2. exclude elapsed requests from reservation calculations;
3. schedule a sweep that transitions elapsed `PENDING` rows to `EXPIRED`;
4. only then filter the inbox to unexpired pending rows.

Order results deterministically:

```text
requested_at DESC, id DESC
```

### Response envelope

Use the existing `PaginatorResponse::format()` shape:

```json
{
  "data": [],
  "pagination": {
    "current_page": 1,
    "per_page": 20,
    "last_page": 1,
    "total": 0,
    "from": null,
    "to": null,
    "has_more_pages": false
  }
}
```

An authenticated user with no pending requests must receive `200` with an
empty `data` array. It must not receive `404`.

Format every row with the **real backend's current**
`CashPaymentRequestFormatter::format()`. The iOS model expects the current
`wepay` fields, including:

- `id`
- `scope_type`, `scope_id`
- `payer_id`, `receiver_id`
- `amount`, `requested_amount`, `shortfall_amount`
- `currency_code`
- `status`, `status_label`
- `idempotency_key`
- `confirmed_payment_id`, `failure_reason`
- lifecycle timestamps
- `allocations`

### Important implementation warning

Do not copy the embedded `Qarz-Qurs/backend/` formatter verbatim. It references
obsolete/nonexistent tender and FX columns:

- `tender_amount`
- `tender_currency_code`
- `reviewed_fx_rate`

The real backend uses `requested_amount` and `shortfall_amount`. Reuse its
current model and formatter.

No new table is required. The real backend already has
`cash_payment_requests` and `cash_payment_request_allocations`.

## Suggested backend implementation scope

1. Add `ListCashPaymentRequestsController`.
2. Add a query action that:
   - scopes by payer or receiver;
   - filters active pending requests;
   - eager-loads `allocations.obligation`;
   - orders by `requested_at` and `id`;
   - returns a length-aware paginator;
   - maps rows through the current `CashPaymentRequestFormatter`.
3. Register the authenticated route beside `GET /me/balances`:

```php
Route::get(
    '/me/cash-payment-requests',
    ListCashPaymentRequestsController::class
)->name('auth.me.cash-payment-requests');
```

4. Rebuild/clear Laravel route caches during deployment.

## Required tests

The backend change is complete when automated tests prove:

1. No token returns `401`.
2. No matching rows returns `200` with `data: []` and pagination.
3. A user sees active requests where they are the payer.
4. A user sees active requests where they are the receiver.
5. A user cannot see unrelated requests.
6. Confirmed, cancelled, disputed, and `status = EXPIRED` requests are excluded.
7. Until the complete expiry lifecycle exists, a row that is still `PENDING`
   remains visible even if its `expires_at` timestamp has elapsed.
8. Ordering is stable when timestamps match.
9. Pagination works and `per_page > 100` returns `422`.
10. Every returned row matches the current formatter contract.

Useful deployment checks:

```bash
php artisan route:list --path=me/cash-payment-requests
php artisan test --filter=ListCashPaymentRequestsTest
```

## Rollout and acceptance

1. Implement and test in the real `wepay` repository.
2. Deploy to development.
3. Confirm:
   - unauthenticated request returns `401`;
   - authenticated empty inbox returns `200`;
   - payer and receiver both see a created pending request;
   - build 45 Activity opens without the red banner.
4. Deploy the same change to production.
5. Repeat the production API checks before App Review.

Build 45 already understands this contract, so a compatible backend deployment
repairs the current binary without another App Store upload.

If the backend cannot ship first, iOS needs a new build that treats this
endpoint's route-level `404` as “capability unavailable” and falls back to its
limited local-only inbox. That removes the false banner but does not solve
cross-device or post-relaunch recovery.

## Secondary error-copy problem

The backend uses `resource_not_found` for an unknown route. iOS interprets that
code as a deleted or inaccessible item and displays:

> This item is no longer available. Refresh to see the latest.

That message is misleading for a missing API route. Fixing the endpoint resolves
this incident. Separately, the API/client contract should distinguish an
unknown route from a missing domain record so future integration mistakes do
not appear to users as deleted data.
