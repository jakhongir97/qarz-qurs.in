# API Flows And Correct Order

All API calls use:
- Header: `Accept: application/json`
- Header: `Authorization: Bearer <token>` (except auth routes)

## 1) Auth
1. `POST /api/auth/request-otp` with `phone`.
2. `POST /api/auth/verify-otp` with `phone` and `code`; fixed local/dev codes must be explicitly configured and phone-allowlisted.
3. Save `data.phone_confirmation_token` from the OTP verification response.
4. `GET /api/legal/required?context=auth`
5. Show the Qarz-Qurs terms/oferta and collect acceptance.
6. `POST /api/auth/myid/session` with `pass_data`, `birth_date`, `phone_number`, `phone_confirmation_token`, and `accepted_legal_documents`.
7. `POST /api/auth/myid/verifications/{completion_capability}/complete`
8. Save `token` from the successful completion response
9. Use `user` from the completion response as the authenticated identity snapshot

Auth notes:
- MyID session creation requires a confirmed phone token from `/api/auth/verify-otp`.
- The legal endpoint is public so mobile can render the current terms before starting MyID.
- Session creation uses the MyID SDK "passport series and number" flow. Send `pass_data` as the combined passport series and number, for example `AD1234567`.
- `pass_data` must be exactly two uppercase Latin letters followed by seven digits. Do not send `passport_series` and `passport_number` as separate fields.
- Session creation returns a MyID mobile SDK `session_id`.
- Session creation stores legal acceptances in `legal_acceptances` and ties them to the verification attempt.
- Successful completion sends only the one-time SDK `code`; backend fetches the verified profile from MyID.
- The backend creates or reuses the confirmed-phone user before MyID and completes that user after MyID returns `pinfl`.
- Failed SDK completion or failed code exchange does not issue a token.
- If required terms change, `/api/me` returns `legal.acceptance_required=true` until the user accepts the current version with `POST /api/legal/acceptances`.

## 2) Metadata
- `GET /api/enums`
- Use enums from backend, do not hardcode client-side values

## 2.1) List endpoints (paginated)
- `GET /api/groups?per_page=20`
- `GET /api/pairs?per_page=20`
- Response shape:
- `data` (list items)
- `pagination.current_page`
- `pagination.per_page`
- `pagination.last_page`
- `pagination.total`
- `pagination.from`
- `pagination.to`
- `pagination.has_more_pages`

## 2.2) Pair chat/history screen
1. Choose the counterparty from the caller's matched address-book contacts with `GET /api/users`.
2. Resolve the direct pair with `POST /api/pairs/with/{user}`.
3. Open the chat/history screen with `GET /api/pairs/{pair}/history`.
4. Load older history with `GET /api/pairs/{pair}/history?cursor=<pagination.next_cursor>`.

Pair history notes:
- `GET /api/users` is intentionally not a global customer directory; it returns only contact links owned by the authenticated caller.
- `POST /api/pairs/with/{user}` only gets or creates the pair and returns the pair summary. Do not use it as the chat history payload.
- `GET /api/pairs/{pair}/history` returns `pair`, `due`, `data`, and `pagination`.
- `limit` is optional; backend defaults to `50` and accepts `1..100`.
- Treat `pagination.next_cursor` as opaque. Send it back as `cursor` exactly as received.
- `data[].type` can be `expense`, `debt`, `borrow_request`, `obligation_consolidation`, or `cash_payment_request`.
- Use `data[].detail_url` for full detail/action screens when it is not `null`.
- Do not call every pair list endpoint just to build the chat timeline; the history endpoint is the merged timeline API.
- If only the amount card needs refresh, use `GET /api/pairs/{pair}/due`.

## 2.3) Contact invitation
1. The authenticated inviter requests a link with `POST /api/contacts/invite` and the recipient phone.
2. Share the returned `invite_link`; the raw token is never stored by the backend.
3. After signing in with the invited phone, the recipient sends either the full link or token to authenticated `POST /api/invites/accept`.
4. The backend verifies phone ownership and expiry, marks the invite accepted, creates reciprocal contacts, and returns `pair_id` for navigation.

## 3) Debt flow
1. Create debt (`group` or `pair` scope)
2. Debt is `DRAFT`
3. Finalize debt -> approval state
4. Pending participant opens the show endpoint and reads `acceptance_document`
5. Participant accepts with checkbox + `accepted_obligation_document_hash`; only then obligations are created for that participant
6. Members pay via payment APIs
7. Auto settle rules:
- `COLLECT_ONLY`: settle when full collection reached
- `REPAY_EXACT`: settle after collection + reverse repayments done

Debt create metadata:
- `period` is optional (`string|null`, max 255)
- `due_date` is optional (`YYYY-MM-DD|null`)
- Group debt legal evidence mode is always enabled.
- Pair debt legal evidence mode is controlled by dashboard feature flag `obligations.legalization.pair_required`, with `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED` as the config default:
  - `true`: backend stores `legalization_requested=true`; explicit `false` is rejected.
  - `false`: `legalization_requested` is optional and defaults to `false` when omitted.
- Frontend default: omit `legalization_requested` unless the user explicitly requests legal evidence mode; send `true` for opt-in. Avoid sending `false` unless the client knows pair legalization is currently optional.
- Send `period` when the UI needs to label the debt term/period
- Omitted `period` is stored and returned as `null`
- Debt create/list/show/finalize responses include `period`, `due_date`, `legalization_requested`, and `overdue.bucket`
- Accept body: `{ "decision": "accept", "accepted_obligation_terms": true, "accepted_obligation_document_hash": "<acceptance_document.content_hash>" }`
- Reject body: `{ "decision": "reject" }`

## 4) Expense flow
1. Create expense -> `DRAFT`
2. Finalize expense -> approval state
3. Pending participant opens the show endpoint and reads `acceptance_document`
4. Participant accepts with checkbox + `accepted_obligation_document_hash`; only then obligations are created for that participant
5. Members pay
6. Expense auto `SETTLED` when all expense obligations settled

Expense create metadata:
- `period` is optional (`string|null`, max 255)
- `due_date` is optional (`YYYY-MM-DD|null`)
- Group expense legal evidence mode is always enabled.
- Pair expense legal evidence mode is controlled by dashboard feature flag `obligations.legalization.pair_required`, with `OBLIGATIONS_PAIR_LEGALIZATION_REQUIRED` as the config default:
  - `true`: backend stores `legalization_requested=true`; explicit `false` is rejected.
  - `false`: `legalization_requested` is optional and defaults to `false` when omitted.
- Frontend default: omit `legalization_requested` unless the user explicitly requests legal evidence mode; send `true` for opt-in. Avoid sending `false` unless the client knows pair legalization is currently optional.
- Send `period` when the UI needs to label the expense term/period
- Omitted `period` is stored and returned as `null`
- `paid_by_user_id` is optional and defaults to creator
- `creator_id` is who entered the expense; `paid_by_user_id` is who paid upfront and receives reimbursement
- Expense create/list/show/finalize/close responses include `period`, `due_date`, `legalization_requested`, and `overdue.bucket`

## 5) Bundle flow (group)
1. Create bundle
2. Create expenses under bundle
3. Finalize each expense
4. Finalize bundle (creates final obligations)
5. Pay obligations
6. Bundle auto `SETTLED` when all bundle obligations settled

## 6) Pair obligation consolidation
- Feature flag: `obligations.consolidation.enabled` in `feature_flags`, falling back to `OBLIGATION_CONSOLIDATION_ENABLED=false`.
- Pair-only for this phase. Group consolidation is not exposed.
- Debtor previews: `POST /api/pairs/{pair}/obligation-consolidations/preview`
- Debtor creates proposal: `POST /api/pairs/{pair}/obligation-consolidations`
- Creditor reviews: `GET /api/pairs/{pair}/obligation-consolidations/{proposal}`
- Creditor accepts/rejects: `POST /api/pairs/{pair}/obligation-consolidations/{proposal}/decision`
- If `obligation_ids` is omitted, preview/create uses all open obligations where current user owes the pair counterparty.
- Accept requires `{ "decision": "accept", "accepted_consolidation_terms": true, "accepted_consolidation_document_hash": "<acceptance_document.content_hash>" }`.
- Reject body: `{ "decision": "reject", "rejection_reason": "optional text" }`.
- On accept, original obligations are `CLOSED`, not paid. A new `CONSOLIDATION` obligation is created in the target currency.
- Source periods are stored per item. The new obligation gets a display period label: same period, month range, or `Multiple periods`.

## 7) Payments flow (unified)
- Preview: `POST /api/pay/preview`
- Preview returns a short-lived `review_token`; execute must send that token with the exact reviewed input.
- Execute: `POST /api/pay` with `payment_method: "cash"` and `review_token`.
- Changed balances, reservations, scope, amount, currency, mode, or target return HTTP 409 and require a new preview.
- Current execute payments create pending cash receiver-confirmation requests. Qarz-Qurs does not initiate bank/card/P2P money movement.
- Each cash request retains the reviewed `tender_amount`, `tender_currency_code`, and `reviewed_fx_rate` alongside its source obligation amount/currency.
- Receiver confirms: `POST /api/cash-payment-requests/{cashPaymentRequest}/confirm`
- Payer cancels: `POST /api/cash-payment-requests/{cashPaymentRequest}/cancel`
- Receiver disputes: `POST /api/cash-payment-requests/{cashPaymentRequest}/dispute`
- The obligation ledger is updated only after receiver confirmation.

Prefer unified endpoints for app implementation.

## 8) Pair/group scoped payment endpoints
- Group: `/api/groups/{group}/pay/preview`, `/api/groups/{group}/pay`
- Pair: `/api/pairs/{pair}/pay/preview`, `/api/pairs/{pair}/pay`
- Scoped execute calls also require `payment_method: "cash"` and their scoped preview's `review_token`.

## 9) Balance endpoints
- `GET /api/me`
- `GET /api/me/balances?type=pay|receive`
- `/api/me` returns:
  - `identification.status`
  - `identification.provider`
  - `identification.pinfl`
  - `identification.date_of_birth`
  - `identification.requires_identification`
  - `balance.selected_currency_code`
  - `balance.totals_by_view_currency` (`pay`, `receive`, `balance`) in view currencies (`UZS`, `USD`)
  - `balance.balances_by_currency` with non-mixed per-currency values (`pay`, `receive`, `balance`)
- `/api/me/balances` returns:
  - `data.totals.selected_currency_code`
  - `data.totals.totals_by_view_currency` and `data.totals.balances_by_currency` scoped by current `type` (+ filters)
  - `data.totals.global_totals_by_view_currency` and `data.totals.global_balances_by_currency` for overall snapshot

## 10) Admin dashboard
- Login page: `GET /admin/login`
- Language can be selected with `?locale=en|ru|uz`; the choice is stored in the admin web session.
- Web shell: `GET /admin`
- Dashboard APIs used by the web shell are under `/admin/api/*` and require the admin web session plus Spatie permissions.
- No `/api/admin/*` routes are currently registered.
- Bootstrap an admin after the user exists: `php artisan admin:grant {phone} super_admin`
- Set the dashboard password: `php artisan admin:password {phone}`
- Monitoring endpoints:
  - `GET /admin/api/dashboard/summary`
  - `GET /admin/api/users`
  - `GET /admin/api/users/{user}`
  - `GET /admin/api/feature-flags`
  - `PUT /admin/api/feature-flags/{key}`
  - `GET /admin/api/logs/files`
  - `GET /admin/api/logs/files/{file}`
  - `GET /admin/api/audit-logs`
- User status changes use `PUT /admin/api/users/{user}/status`; account deletion still uses the existing safe delete flow.

## Request body rules
- Money input must be decimal string with 2 decimals (`"12.00"`, `"12.55"`)
- Currency codes are uppercase 3-letter codes
