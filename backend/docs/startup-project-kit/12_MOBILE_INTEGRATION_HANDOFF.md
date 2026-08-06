# Mobile Integration Handoff (iOS)

**Backend:** `dev` @ `c78933b` · **Written against the code as of 2026-08-06**,
including the App Store Review 1.2 content-safety work (§0.3, §13.7, §13.8) and
the contract fixes answering the 2026-08-05 backend-asks note (§0.0).

This replaces every earlier version of this file and every earlier handoff note.
Where this document and any older doc, Postman export or Slack message disagree,
**this one is correct**.

Read these even if you have integrated before:

- **§0.0** — the answers to your 2026-08-05 backend-asks note. Three of the
  eight are fixed and let you delete a workaround; the rest are answered so you
  can stop guessing. It also corrects two things that note assumed.
- **§0.1–0.5** — everything that changed since the 2026-07-27 handoff (`07549e8`).
- **§11 Cash loans** — this flow was **rewritten from scratch**. Nothing about the
  old borrow-request/disbursement endpoints survives. If you shipped against them,
  every call in that screen is now a 404 or a 422.
- **§13.8.1** — the four surfaces where blocked-user masking does **not** yet
  reach, including one that leaks the blocked user's name. Read it before you
  build the block UI: the conclusion is that you must keep a blocked-id set on
  the client and mask defensively, not trust `content_hidden` alone.

---

## Table of contents

| § | Topic |
|---|---|
| 0 | What changed since your last build |
| 1 | Conventions: base URL, headers, money, envelopes, errors |
| 2 | Auth and onboarding — the full flow |
| 3 | The two-tier permission model (phone token vs. verified token) |
| 4 | `GET /me` |
| 5 | Screen → API map |
| 6 | Pairs and the merged history timeline |
| 7 | Debts |
| 8 | Expenses and bundles |
| 9 | Groups |
| 10 | Payments — two-phase cash |
| 11 | **Cash loans (rewritten)** |
| 12 | Obligation consolidation |
| 13 | Contacts, invites, devices, legal, **reporting, blocking**, support & privacy |
| 14 | Realtime and push |
| 15 | Enums |
| 16 | Error-code catalogue |
| 17 | Testing against a local/dev backend |
| 18 | Known gaps |
| 19 | Contract rules |

---

## 0. What changed since your last build

### 0.0 New — answers to your 2026-08-05 backend-asks note

All additive. Nothing here breaks a client that ignores it, but each one lets
you delete a workaround.

| # | Ask | Answer | What you can now delete |
|---|---|---|---|
| **3** | `auth-otp` limiter dropped `Retry-After` | **Fixed.** Both that limiter and `moderation-reports` now return `Retry-After` and a `retry_after` body field. | The assumed 60-second cooldown. Read the value. |
| **4** | `/enums` published no `features` node | **Fixed.** New top-level `features` node — §15.1. | Inferring consolidation from a 404. |
| **6** | `/me/devices/register` behind `identity.verified` | **Fixed**, and further than asked: it is now plain phone-authenticated, not `identity.session`. `identity.session` would not have helped — it still requires a MyID-minted token. | Deferring push setup to the end of onboarding — §2.6. |
| **2** | Acceptance hash rotates at UTC midnight for overdue items | **Not yet fixed.** Keep the refetch-and-retry on `409 obligation_acceptance.document_hash_mismatch`. | — |
| **1** | No `ru` acceptance document | **Open — product decision.** Keep sending `X-Locale: en` for Russian users and keep the disclosure line. | — |
| **5** | `cash_payment_requests.expires_at` never written | **Confirmed: indefinite is the current behaviour.** Nothing writes it and nothing sweeps it. Your fix — treat PENDING as valid until acted on, honour `expires_at` only if populated — is correct. Keep it. | — |
| **7a** | `idempotent_replay` placement asymmetric | **Confirmed, not changed.** Top-level on the cash-loan commands, inside `data` on `/pay`. Keep handling both. | — |
| **8** | Are `session_binding_missing` / `existing_pinfl_missing` reachable? | **Partly.** Two of the three throw sites are unreachable defensive guards. The reachable one is in the MyID gateway and fires on a **malformed upstream response**, not a token-binding problem. Keep the copy but treat it as an upstream fault — "try again", not "start a new session". | — |

**MyID completion was failing with `400 identity.myid.request_failed` on dev** — every attempt, within 9–15 seconds of the session being created, so not expiry. Cause: completion called `GET /api/v1/sdk/sessions/{id}` before exchanging the code, but MyID documents that endpoint as **session recovery** — for when the code is lost in transit — not as a step in the flow. Completion now goes straight from the SDK code to `GET /api/v1/sdk/data?code=`, which is the documented path.

Two error codes disappear as a result — see §2.5. The binding that call provided has not been lost: `subject_mismatch` still rejects a code minted by another user's session, by comparing the passport MyID returns against the one the session was opened for.

**Two corrections to what that note assumed:**

- The `moderation.objectionable_content` code is **only ever a field error**.
  There is no response whose top-level `code` is that string — the envelope is
  always `422 validation_error` with `errors.<field>[0]`. Do not branch on the
  top-level code.
- The terms document's `code` is **`qarz_qurs_terms`** and its type is
  `public_offer` — not `terms_of_use` / `terms`. Key off what `/legal/required`
  returns, never off the names in the remediation spec.

### 0.1 Breaking — cash loans (the big one)

The entire borrow-request / disbursement flow was replaced in commit `f851728`
and hardened in `0dd936c`. Full detail in **§11**; here is what breaks.

| # | Change | What breaks |
|---|---|---|
| **C1** | **These endpoints no longer exist.** `POST /pairs/{pair}/borrow-requests/{id}/decision`, `.../disbursements`, `.../disbursements/{id}/cancel`, `.../disbursements/{id}/confirm`, `.../disbursements/{id}/dispute`, `POST .../mark-cash-handed-over` | 404. Replace per §11. |
| **C2** | **`Idempotency-Key` header is now REQUIRED on every cash-loan command** and must be a UUID. | Missing/invalid → `422 validation_error` with `errors._idempotency_key`. |
| **C3** | **`POST /pairs/{pair}/borrow-requests` changed shape.** `currency_code` is now **required and must be `UZS`**; a `repayment` object is required; `due_date`, `interest`, `interest_rate`, `apr`, `fee`, `penalty` at top level are **prohibited** (sending them is a 422). | Request body rewrite. |
| **C4** | **Lender acceptance is now a signed document.** `POST /loan-requests/{id}/handover` requires `accepted_terms: true` **and** `accepted_document_hash` (sha256 of the exact document the server rendered for you). | You must GET the request, render `action_document`, and echo its `content_hash`. |
| **C5** | **Borrower receipt is a signed document too.** `POST /cash-handovers/{id}/confirm-receipt` requires the same two fields. | Same pattern. |
| **C6** | **`dispute` and `withdraw` now require a `reason_code`** from a fixed list. Free-text `reason` is only allowed (and required) when `reason_code = other`. | Add a reason picker. |
| **C7** | **New lender-initiated flow: two calls, not one.** `POST /pairs/{pair}/cash-loan-records/review` → `POST /pairs/{pair}/cash-loan-records`. The review token lives **15 minutes**. | New screen flow. |
| **C8** | **`X-Locale` must be consistent.** The acceptance document is rendered in exactly one language and its `content_hash` covers that language. If the `X-Locale` on the POST differs from the one on the GET that produced the hash, you get `409 cash_loan.document_hash_mismatch`. Only `uz` and `en` are recognised; anything else silently becomes `uz`. | Pin one locale per acceptance round-trip. |
| **C9** | Cash-loan responses now carry `idempotent_replay: bool` at the top level, and creates return **`201`** on first write, **`200`** on replay. | Do not treat 200 on create as an error. |

### 0.2 Breaking — auth and session (commits `b98c278`, `0dd936c`)

| # | Change | What breaks |
|---|---|---|
| **A1** | **Tokens now carry abilities.** OTP mints a `phone-authenticated` token. MyID completion mints a **new** `phone-authenticated + identity-verified` token and **deletes the OTP token**. Sanctum's legacy `*` ability is explicitly rejected. | If you keep using the pre-MyID token after completing MyID you get `401`. Swap it immediately. |
| **A2** | **MyID completion is bound to the exact token that opened the session.** The verification stores the token id. Completing with a different token 404s (deliberately indistinguishable from an unknown verification id), or 409s `identity.verification.session_binding_missing`. | Never re-login mid-MyID. If the token changes, start a new MyID session. |
| **A3** | **Passport expiry drives re-verification.** `identification.passport_expires_on` is now populated from MyID. Once it is in the past, `requires_identification` flips back to `true` and every gated endpoint returns `403 identity.verification_required` — even with a valid token. | Warn before the date; handle the flip. |
| **A4** | **`GET /me` on a phone-only session is redacted**, and `balance` is now **`null`** (not an object). All identity fields are `null`. | Guard your decoder. |
| **A5** | **OTP is per-phone throttled and attempt-capped**, plus a per-IP cap of 20/min on the OTP routes. | Handle 4 distinct throttle codes — see §2.1/§2.2. |
| **A6** | **Token lifetime is 1 year**, floored — a shorter `SANCTUM_TOKEN_TTL_MINUTES` is raised to 525600. | No change needed; do not build a short-refresh loop. |

### 0.3 New — content safety (App Store Review 1.2)

Build 47 was rejected under guideline 1.2. The backend half is deployed; §13.7
and §13.8 are the endpoints you need to wire.

> **Read §13.8.1 before you build the block UI.** Masking a blocked user's text
> is complete on the main obligation surfaces but has four known holes, one of
> which leaks the blocked user's *name*. The conclusion is that the client must
> hold its own blocked-id set and mask defensively at the presentation layer —
> which is what the remediation spec asks for anyway, and what makes suppression
> instant rather than waiting on a refetch.

| # | What | Endpoint |
|---|---|---|
| S1 | **Report content** | `POST /reports` · `GET /reports/reasons` |
| S2 | **Block / unblock a user** | `POST /me/blocks` · `GET /me/blocks` · `DELETE /me/blocks/{user}` |
| S3 | **Zero-tolerance EULA** | already in `GET /legal/required?context=auth`; the terms version is now **`2026-08-05`** |
| S4 | **Public EULA URL** | `https://qarz-qurs.uz/terms/{en\|ru\|uz}` — for the App Store listing's EULA field |
| S5 | **Server-side profanity filter** | every free-text field **except cash-payment-request `reason`** (§13.8.1); rejected with `errors.<field>[0] = "moderation.objectionable_content"` |

**Two behaviours that will change what you already ship:**

- **The terms version bumped**, so every existing user gets
  `legal.acceptance_required: true` on their next `/me`. Your existing
  re-acceptance gate handles this — just do not assume it will be rare.
- **`note` is now capped at 2000 characters** on every create endpoint. It was
  previously unbounded.

### 0.4 Additive (safe, but you probably want them)

- `GET /me/cash-payment-requests` — the pending cash-confirmation inbox. **Implemented.**
- `GET /loan-requests/{id}/agreements` — signed bilateral cash-loan evidence.
- Every error response now carries a stable machine `code` (commit `9a35155`).
- Every response carries an `X-Correlation-ID` header — log it, quote it in bug reports.
- Support & privacy pages are localized `en` / `ru` / `uz` and serve JSON.
- Borrow-request payloads now advertise `available_actions[]` and `action_document`
  — the server tells you which buttons to show. **Use them instead of deriving state.**
- Realtime broadcasts are queued and never block a money write; broadcasts to
  non-ACTIVE users are skipped.

### 0.5 Still true from the previous handoff

- `verify-otp` signs you in; MyID is the permission to act, not the door.
- UZS carries no tiyin — `"50000.55"` → `422 amount.sub_unit_not_allowed`.
- Amount ceiling `9999999999.99` → `422 amount.exceeds_max`.
- `legalization_requested` is ignored on input; every record is legal.
- `GET /users` requires `search`.
- Pair debts take an explicit `direction`.
- `POST /pay` does not move money.

---

## 1. Conventions

**Base URL:** `{APP_URL}/api` — production `https://qarz-qurs.uz/api`.
The privacy and support pages are the only endpoints **without** the `/api` prefix.

### 1.1 Headers

| Header | When | Notes |
|---|---|---|
| `Accept: application/json` | always | Also what makes `/privacy` and `/support` return JSON instead of HTML. |
| `Content-Type: application/json` | on writes | |
| `Authorization: Bearer <token>` | everything except `/auth/request-otp`, `/auth/verify-otp`, `/legal/required`, `/invites/accept` | `/legal/required` is *token-aware*: send it if you have one. |
| `Idempotency-Key: <uuid>` | **required** on every cash-loan command (§11) | UUID v4. Lower-cased server-side. |
| `X-Locale: uz\|en` | required in practice for §11 | Defaults to `uz`. Anything not `uz`/`en` normalises to `uz`. |
| `X-Device-ID`, `X-App-Version` | optional | **Read as headers only by the three cash-loan commands** (`cash-loan-records`, `handover`, `confirm-receipt`), which record them into acceptance evidence. Everywhere else — MyID session start, `POST /legal/acceptances`, and all four debt/expense participant decisions — the headers are **ignored** and only the body fields `device_id` / `app_version` are read. **Send both**, on every request that has evidence value. |
| `X-Platform`, `X-App-Build`, `X-OS-Version` | optional | Logged only. |

Every response carries `X-Correlation-ID`. Persist it with your crash/analytics
events — backend logs are keyed on it.

### 1.2 Money

- **Always a decimal string with exactly 2 places**, in both directions:
  `"50000.00"`, `"12.55"`. Never a float, never an integer, never `"50000"`.
- **UZS must be whole som.** `"50000.00"` ✅ · `"50000.55"` ❌ → `422 amount.sub_unit_not_allowed`.
  Same for JPY, KRW, VND, ISK. USD/EUR accept 2 decimals.
- Ceiling: `9999999999.99` → `422 amount.exceeds_max`.
- Currency codes are uppercase ISO-4217; the server upper-cases what you send.
  Authoritative list: `GET /enums` → `shared.currency_code` (75 codes).
- Some payloads also expose `*_minor` integers (minor units, **always ×100 even
  for UZS** — that is the storage convention, not the display convention).

### 1.3 Envelopes

Most endpoints wrap in `data`. The exceptions you must special-case:

| Endpoint | Shape |
|---|---|
| `POST /auth/verify-otp` | `token`, `user` at top level |
| `POST /auth/myid/verifications/{id}/complete` | `token`, `user`, `verification` at top level |
| `GET /pairs/{pair}/history` | `pair`, `due`, `data`, `pagination` at top level |
| `GET /pairs/{pair}` · `POST /pairs/with/{user}` | `pair` at top level |
| `GET /contacts` | `data`, `total` |
| `GET /users` | `data`, `total`, `meta` |
| `GET /pairs` · `GET /me/cash-payment-requests` | `data`, `pagination` (length-aware paginator) |
| `GET /groups/{group}/expenses/{expense}` | `data` **plus** the same keys duplicated at top level (deprecated alias — migrate to `data`) |
| All cash-loan commands (§11) | `data`, `idempotent_replay` |
| `DELETE /me` | `204`, no body |

Length-aware pagination block:

```json
{ "pagination": { "current_page": 1, "per_page": 20, "last_page": 3,
                  "total": 47, "from": 1, "to": 20, "has_more_pages": true } }
```

Cursor pagination (`/pairs/{pair}/history` only):

```json
{ "pagination": { "limit": 50, "next_cursor": "MDAwMD…", "has_more": true, "total": 128 } }
```

`next_cursor` is opaque — send it back verbatim as `?cursor=`.

### 1.4 Errors

Every error carries a stable machine `code`. **Localize off `code`, never off
`message`** — `message` is English and may change without notice.

```json
{ "message": "Human readable English.", "code": "pair.not_member" }
```

Validation errors add `errors`:

```json
{ "message": "Validation error.", "code": "validation_error",
  "errors": { "amount": ["…"] } }
```

Throttle errors add `retry_after` (seconds) and a `Retry-After` header.

Generic codes, used when no domain code applies:
`validation_error` · `unauthenticated` · `forbidden` · `resource_not_found` ·
`http_error` · `server_error`.

| Status | Meaning | Client action |
|---|---|---|
| 401 `unauthenticated` | Token missing/expired/revoked | Drop the token, restart auth |
| 403 | Not allowed, or MyID required | Show error; do **not** retry |
| 404 | Not found, or not in this scope | Refresh the list |
| 409 | Valid request, wrong state | Refetch and re-render the current state |
| 422 | Validation or business rule | Show field/action error |
| 429 | Rate limited (`retry_after`) | Count down, then allow retry |
| 502 | Upstream (MyID) misbehaved | Offer retry / support |
| 503 | Integration disabled | Retry screen |

Full catalogue in **§16**.

### 1.5 Enums

Never hardcode. `GET /enums` is authoritative. §15 is a snapshot for reference only.

---

## 2. Auth and onboarding — the full flow

**Phone proves control of the number. MyID unlocks the right to act.**

```
POST /auth/request-otp
      │  (SMS)
POST /auth/verify-otp ──────────► PHONE TOKEN  (ability: phone-authenticated)
      │                             can: GET /me, GET /enums, POST /logout,
      │                                  DELETE /me, start + complete MyID
      │
GET  /legal/required?context=auth   (render terms; keep code+version+content_hash)
      │
POST /auth/myid/session  ────────► verification_id + sdk{…}
      │
   [native MyID SDK] ────────────► one-time code
      │
POST /auth/myid/verifications/{verification_id}/complete
      │
      └──────────────────────────► VERIFIED TOKEN (phone-authenticated + identity-verified)
                                    the PHONE TOKEN is deleted server-side
      │
GET  /me → GET /enums → POST /me/devices/register → app
```

### 2.1 `POST /auth/request-otp`

Alias: `POST /auth/phone/otp` (identical).

```json
{ "phone": "998901234567" }
```

→ **201**

```json
{ "data": { "phone": "998901234567", "expires_at": "2026-08-05T10:12:00+00:00" } }
```

The phone is normalized server-side (`998XXXXXXXXX`, `+998…` and bare 9-digit
forms all work). Invalid → `422 auth.phone_invalid`.

Code TTL: **10 minutes** (`AUTH_OTP_TTL_MINUTES`).

**Four distinct throttles — handle all of them:**

| Code | Status | Meaning | UI |
|---|---|---|---|
| `auth.otp_resend_cooldown` | 429 | Another code was sent < 60 s ago | Count down `retry_after` |
| `auth.otp_resend_limit` | 429 | > 5 codes for this number in the last hour | Count down `retry_after` (up to 3600) |
| `auth.rate_limited` | 429 | Per-IP backstop, 20 requests/min on the OTP routes | Count down `retry_after` |
| `auth.otp_delivery_failed` / `auth.otp_delivery_unconfigured` / `auth.sms_not_configured` / `auth.sms_driver_unsafe` | 4xx/5xx | SMS provider refused or is misconfigured | "Couldn't send the code" + retry |

> The SMS send happens **inside** the same transaction that creates the challenge.
> If the provider refuses, the challenge is rolled back — so a failed send does
> **not** put the user in cooldown. A retry is legitimate here.

Never auto-retry on a 429. Always render the countdown.

**Every 429 in the API now carries `Retry-After` and a `retry_after` body
field**, including `auth.rate_limited` and `moderation.report_rate_limited`.
Both of those limiters previously dropped the header, which is why the client
had to assume a 60-second cooldown. Stop guessing — read the value.

### 2.2 `POST /auth/verify-otp`

Alias: `POST /auth/phone/verify`.

```json
{ "phone": "998901234567", "code": "111111" }
```

`otp` is accepted as a synonym for `code`. Exactly 6 characters, one of the two
is required.

→ **200**, top level (no `data`):

```json
{
  "token": "<bearer token>",
  "user": {
    "id": 1, "phone": "998901234567", "role": "user", "status": 1,
    "identification_status": 1, "requires_identification": true
  }
}
```

- The user row is **created on first successful verify** — there is no separate
  registration call.
- `requires_identification` is **always `true`** at this step, even for a
  returning, already-KYC'd account. It reflects *this session*, not the account.
- A `BLOCKED` or `DELETED` account → `403 auth.user_inactive`. A `SUSPENDED`
  account **can** sign in (so it can retrieve its signed cash-loan evidence) but
  is denied everything else.

**Wrong codes are capped at 5.** On the 5th failure the challenge is burned —
even the correct code stops working:

```json
{ "message": "Too many invalid OTP attempts. Request a new code.",
  "code": "auth.otp_attempts_exceeded", "retry_after": 42 }
```

Handle this **differently from a plain wrong code** (`422 auth.otp_invalid`):
the user must request a brand-new OTP, and `retry_after` is how long until they
may.

### 2.3 `GET /legal/required?context=auth` (public, token-aware)

`context` is `auth` (default) or `app`.

Returns `data.acceptance_required` and `data.required_documents[]`, each with
`code`, `version`, `content_hash`, `title`, `body` (markdown), `acceptance_text`.

Render `acceptance_text` next to the checkbox, open `body` behind the link, and
**keep all three of `code`, `version`, `content_hash`** — you echo them back.

> Send the bearer token if you have one. With a token, a user who already
> accepted gets `acceptance_required: false`. Without a token it always reports
> `true`, which used to trap clients in a loop.

### 2.4 `POST /auth/myid/session` — **requires the phone token**

```json
{
  "pass_data": "AD1234567",
  "birth_date": "1990-01-01",
  "accepted_legal_documents": [
    { "code": "qarz_qurs_terms", "version": "2026-05-02", "content_hash": "<sha256>" }
  ]
}
```

Optional: `device_id`, `app_version`, `locale`, `is_resident` (default `true`),
`threshold` (0.60–0.99).

- The phone comes from the signed-in account — **do not send it**.
- `pass_data` is **exactly** two uppercase Latin letters + seven digits.
- `passport_series`, `passport_number` and `pinfl` are **prohibited** → 422.

→ **201**

```json
{ "data": {
    "correlation_id": "…", "verification_id": "<uuid>", "provider": "myid",
    "status": 1, "requested_at": "…",
    "legal": { "accepted_documents": [ … ] },
    "sdk": { "provider": "myid", "flow": "mobile_sdk", "session_id": "…",
             "client_hash_id": "…", "client_hash": "…",
             "environment": "debug", "expires_in_seconds": 600 } } }
```

Feed `session_id`, `client_hash_id`, `client_hash`, `environment` into the MyID SDK.

The session is bound to the **exact token** you called with. If the SDK fails you
may simply start another session with the same token; if the token changes for
any reason, discard `verification_id` and start over.

`503 identity.disabled` means the integration is off in that environment.

### 2.5 `POST /auth/myid/verifications/{verification_id}/complete` — **requires the same phone token**

```json
{ "code": "<one-time code from the MyID SDK>" }
```

→ **200**, top level:

```json
{
  "token": "<NEW bearer token>",
  "user": { "id": 1, "phone": "…", "role": "user", "status": 1,
            "identification_status": 2, "requires_identification": false },
  "verification": {
    "id": "<uuid>", "provider": "myid", "status": 2, "result_code": "SUCCESS",
    "comparison_value": "0.9950", "completed_at": "…", "consent_at": "…",
    "legal": { "accepted_documents": [ … ] } }
}
```

**The token in this response replaces the one you signed in with.** The old
token is deleted server-side the moment this succeeds. Swap it atomically; a
request in flight on the old token will 401.

Only *this* login's token is revoked — the user's other devices keep working.

**There is no 200-with-only-`verification` failure shape.** Earlier versions of
this document described one; it does not exist and never did. Every failure
path exits by throwing, so a failed completion is always a **non-2xx** carrying
a `code` from the table below. The `FAILED` and `CANCELLED` verification
statuses are declared in the enum but are never assigned anywhere in `app/`, so
they never appear on the wire either. Do not write a success-shaped branch for
this — if you get a 2xx from this endpoint, the user is verified.

After a failure the user stays phone-authenticated and may retry with a **new**
MyID session.

Failure codes to handle:

| Code | Status | Meaning | Action |
|---|---|---|---|
| `identity.verification.already_completed` | 409 | This verification is finished | Refetch `/me` |
| `identity.verification.code_already_used` | 409 | SDK code already exchanged | New session |
| `identity.verification.subject_mismatch` | 409 | Result belongs to a different document — **this is now the guard that catches a code from someone else's session** | New session |
| `identity.verification.session_mismatch` | 409 | Wrong login/session | New session with the current token |
| ~~`identity.verification.session_not_closed`~~ | — | **No longer emitted.** It came from MyID's session-recovery endpoint, which completion no longer calls. Drop any handling. | — |
| `identity.verification.session_not_found` | 409 | Session expired at the provider | New session |
| `identity.verification.session_binding_missing` | 409 | Verification has no token binding | New session |
| `identity.profile.pinfl_conflict` | 409 | This phone belongs to an account already verified as a **different person** (recycled number) | **Do not retry** → support |
| `identity.profile.pinfl_already_linked` | 409 | This passport is on another account | Support |
| `identity.profile.existing_pinfl_missing` | 409 | Legacy verified account with no trusted PINFL | Support |
| `identity.profile.pinfl_required` | 422 | Provider returned no PINFL | Retry / support |
| `identity.myid.inconsistent_profile` | 502 | MyID returned conflicting identity fields | Retry / support |
| `identity.myid.invalid_pinfl` / `invalid_document` / `subject_missing` / `job_missing` / `invalid_*_response` | 502 | Upstream returned garbage | Retry / support |
| ~~`identity.myid.session_job_missing`~~ | — | **No longer emitted** — same reason as `session_not_closed`. | — |
| `identity.myid.connection_failed` / `request_failed` / `not_configured` | 502/503 | Upstream unreachable or unconfigured | Retry screen |
| `auth.user_inactive` | 403 | Account blocked/deleted | Sign out |

### 2.6 Immediately after you hold the verified token

1. `GET /me`
2. `GET /enums`

**`POST /me/devices/register` no longer belongs here.** It is now plain
phone-authenticated — the MyID gate came off — so you can register a device (and
therefore raise the iOS push-permission prompt) as soon as `verify-otp` returns
a token, at whatever moment in onboarding makes sense to the user. A device
token is not a money fact and nothing downstream of it reads identity.

This existed because the old gate forced push setup to the end of onboarding,
which put the system permission prompt over a restored MyID screen with no
rationale — and iOS asks once per install, so a reflexive "Don't Allow" there
killed push for the life of the install. Pick a better moment.

If `/me` returns `legal.acceptance_required: true`, block on a terms screen and
`POST /legal/acceptances` with the same `{code, version, content_hash}` shape,
then refetch `/me`.

### 2.7 Logout

`POST /me/devices/unregister` (with the APNs token), then `POST /logout`.
Logout deletes **only the current token**; other devices stay signed in.

### 2.8 Account deletion

`DELETE /me` → **204**. Available to a **phone-only** session too — leaving must
never be harder than joining. It is refused while money is outstanding:

- `409 user.delete_has_open_obligations`
- `409 user.delete_has_pending_financial_approvals`

---

## 3. The two-tier permission model

| State | Token ability | Can do |
|---|---|---|
| **Phone authenticated** | `phone-authenticated` | `GET /me` (redacted), `GET /enums`, `POST /logout`, `DELETE /me`, start & complete MyID |
| **Identity verified** | `phone-authenticated` + `identity-verified` | Everything |

`GET /me` → `identification.requires_identification` tells you which one you are
in. **Gate the UI on that field. Do not discover the gate by trial.**

Anything gated returns:

```json
{ "message": "Verify your identity with MyID for this session before using this feature.",
  "code": "identity.verification_required" }
```

→ HTTP **403**.

This gate is evaluated on **every request** and requires *all* of:

1. the token carries the `identity-verified` ability, **and**
2. the account is `ACTIVE`, **and**
3. `identification_status == VERIFIED`, **and**
4. `passport_expires_on` is not in the past.

So the gate can close mid-session — on the passport expiry date, or if an admin
suspends the account. Treat a 403 `identity.verification_required` on a
previously working screen as "re-run MyID", not as a bug.

**One narrower gate exists:** `GET /loan-requests/{id}/agreements` requires only
condition 1 (a MyID-minted token). That is deliberate — a participant must be
able to read immutable signed evidence even after a later KYC reset or
suspension. Everything else stays closed for those accounts.

**The counterparty must be verified too.** You cannot record anything against a
phone-only account, because that account cannot accept. `GET /contacts` returns
`is_verified` per row — badge the unverified ones so the user does not tap into
a dead end.

---

## 4. `GET /me`

**Verified session:**

```json
{
  "id": 44,
  "phone": "998971000001",
  "first_name": "TEST",
  "last_name": "USER0640",
  "middle_name": "FAKE",
  "display_name": null,
  "role": "user",
  "status": 1,
  "identification": {
    "status": 2,
    "provider": "myid",
    "pinfl": "35801180720640",
    "date_of_birth": "1990-01-01",
    "gender": "1",
    "identified_at": "2026-07-27T…",
    "passport_expires_on": "2030-05-04",
    "requires_identification": false
  },
  "legal": {
    "acceptance_required": false,
    "required_documents": [],
    "current_required_documents": [ /* full docs incl. body + content_hash */ ]
  },
  "balance": {
    "selected_currency_code": "UZS",
    "totals_by_view_currency": { "UZS": {"pay":"…","receive":"…","balance":"…"}, "USD": {…} },
    "balances_by_currency": [ {"currency_code":"UZS","pay":"…","receive":"…","balance":"…"}, … ]
  }
}
```

**Phone-only session — everything personal is `null` and `balance` is `null`:**

```json
{
  "id": 44, "phone": "998971000001",
  "first_name": null, "last_name": null, "middle_name": null, "display_name": null,
  "role": "user", "status": 1,
  "identification": { "status": 1, "provider": null, "pinfl": null,
                      "date_of_birth": null, "gender": null, "identified_at": null,
                      "passport_expires_on": null, "requires_identification": true },
  "legal": { … },
  "balance": null
}
```

Notes:

- `display_name` is what contacts see. `first_name`/`last_name` are the **MyID
  legal name** and are immutable once verified. Render `display_name` when set,
  otherwise the legal name.
- `gender` is a provider string code (`"1"` / `"2"`), not a boolean.
- `passport_expires_on` may be `null` — that means "no known expiry", **not**
  expired. Warn the user *before* the date, not on it.
- `balances_by_currency` always contains at least UZS and USD rows, then any
  other currency the user has activity in, sorted UZS → USD → alphabetical.
  It is **never** cross-converted. `totals_by_view_currency` **is**.
- `balance = receive − pay`. Positive → the user is owed.

---

## 5. Screen → API map

### 5.1 Home
`GET /me` · `GET /me/balances?type=pay` · `GET /me/balances?type=receive` ·
`GET /pairs` · `GET /me/cash-payment-requests`

### 5.2 Balance list
`GET /me/balances?type=pay|receive`

Optional filters: `scope_type` (1 group, 2 pair), `scope_id`, `source_type`,
`source_id`, `counterparty_user_id`, `limit` (1–200).

Returns `data.type`, `data.items_count`, `data.items[]`, and `data.totals` with
`selected_currency_code`, `totals_by_view_currency`, `balances_by_currency`,
`global_totals_by_view_currency`, `global_balances_by_currency`.

`totals_by_view_currency` / `balances_by_currency` reflect the **filtered** set;
the `global_*` pair always reflects the whole account, so you can show "of which"
without a second call.

Each `items[]` row:

```json
{
  "obligation_id": 27, "type": "pay",
  "title": "Rent top-up",
  "amount": "500000.00", "currency_code": "UZS",
  "due_date": "2026-09-30",
  "overdue": { …§7.4… },
  "scope":  { "type": 2, "id": 9,  "title": "Aziza Karimova" },
  "source": { "type": 4, "id": 31, "title": "Rent top-up" },
  "counterparty": { "user_id": 45, "full_name": "Aziza Karimova" },
  "amounts": { "total": "500000.00", "paid": "0.00", "remaining": "500000.00" }
}
```

- `scope.type` and `source.type` are **integers** (`scope_type` / `source_type`
  enums), not strings.
- `scope.title` for a pair is the **counterparty's name**; for a group it is the
  group title.
- `counterparty.full_name` falls back to `"User #45"` when the name is empty.
- `amount` is the **remaining** amount (same as `amounts.remaining`).
- `type` on the row echoes the requested `pay` / `receive`.

### 5.3 Contacts / start a pair
`POST /contacts/sync` · `GET /contacts` · `POST /contacts/invite` ·
`POST /pairs/with/{user}`

`POST /pairs/with/{user}` returns `{ "pair": {…} }` only. It is a **resolver**,
not the chat payload — navigate, then load history.

### 5.4 Pair chat
`GET /pairs/{pair}/history` — the merged timeline. **Do not** call every list
endpoint and merge client-side.

### 5.5 Profile setup (onboarding "how contacts see you")
`PUT /me/name`

```json
{ "first_name": "Aziza", "last_name": "Karimova" }
```

This step runs **after** MyID, so the legal name is locked. The backend applies
first+last to `display_name` instead of rejecting:

```json
{ "data": { "id": 43, "first_name": "TEST", "last_name": "USER2557",
            "display_name": "Aziza Karimova", "phone": "…", "role": "user", "status": 1 } }
```

**Preferred going forward: send `display_name` explicitly.**
Sending `first_name`/`last_name` **together with** `display_name` still returns
`409 identity.name_locked` — that reads as an explicit attempt to change the
legal name. Sending `display_name: null` or `""` clears it.

### 5.6 Cash-confirmation inbox / Activity
`GET /me/cash-payment-requests?page=1&per_page=20`

Every **PENDING** request where the user is payer **or** receiver, newest first,
in the standard length-aware paginator envelope with `CashPaymentRequestFormatter`
rows (§10.3). Elapsed-but-PENDING rows stay visible — nothing sweeps expiry yet,
and hiding one would remove the only confirm/cancel/dispute path.

---

## 6. Pairs and the merged history timeline

### 6.1 `GET /pairs` (paginated, `per_page` 1–100, default 20)

### 6.2 `GET /pairs/{pair}` → `{ "pair": { … } }`

```json
{ "pair": {
    "id": 9,
    "balances_currency_code": "UZS",
    "current_user_owes_sum": "50000.00",
    "current_user_takes_sum": "0.00",
    "current_user_owes_by_currency": { "UZS": "50000.00" },
    "current_user_takes_by_currency": {},
    "users": [ {"id": 44, "full_name": "…"}, {"id": 45, "full_name": "…"} ],
    "created_at": "…", "updated_at": "…" } }
```

`*_sum` are cross-converted into `balances_currency_code`. `*_by_currency` are not.

### 6.3 `GET /pairs/{pair}/due` → `{ "data": { pair_id, actor_id, other_user_id,
currency_code, total_due, total_due_by_currency } }`

`total_due` is what **the caller owes** in this pair.

### 6.4 `GET /pairs/{pair}/history?limit=50&cursor=…`

**Top level, not wrapped:**

```json
{
  "pair": { …§6.2… },
  "due":  { …§6.3… },
  "data": [
    { "type": "cash_payment_request", "id": 16, "pair_id": 9,
      "event_at": "2026-08-04T…", "detail_url": null,
      "amount": "50000.00", "status": 1,
      "status_label": "Pending receiver confirmation", "…": "…" }
  ],
  "pagination": { "limit": 50, "next_cursor": null, "has_more": false, "total": 2 }
}
```

- `data[].type` ∈ `expense` · `debt` · `borrow_request` · `obligation_consolidation` · `cash_payment_request`
- Rows are the **full** entity payload for that type, plus `type`, `pair_id`,
  `event_at`, `detail_url`.
- `borrow_request` rows are the *summary* shape (no `cash_handover`,
  `available_actions`, `obligation`) — open `detail_url` for those.
- `event_at` is `updated_at ?? created_at`, so rows re-sort when they change.
- `detail_url` is `null` for `cash_payment_request` (no detail endpoint).
- `limit` 1–100, default 50. `next_cursor` is opaque — send it back verbatim.
- `total` is the total across all pages, not the page size.

---

## 7. Debts

### 7.1 Direction — read this before building the form

`POST /pairs/{pair}/debts` takes an optional `direction`, **relative to the caller**:

| `direction` | Meaning | Who must accept |
|---|---|---|
| `they_owe_me` (default) | Partner is the debtor | Partner |
| `i_owe_them` | **You** are the debtor | **You** |

Direction is independent of `mode`. Do not derive one from the other.
Invalid value → 422.

**Request:**

```json
{ "title": "Doc sample", "amount": "50000.00", "mode": 1,
  "direction": "they_owe_me", "currency_code": "UZS",
  "note": null, "period": null, "due_date": "2026-09-01" }
```

`mode` is required: `1` COLLECT_ONLY, `2` REPAY_EXACT.
`currency_code` optional (defaults UZS). `period` free text ≤255.
`due_date` `YYYY-MM-DD`, optional.

**Response — 201:**

```json
{ "data": { "id": 18, "scope_type": 2, "scope_id": 9,
    "creator_id": 44, "borrower_id": 44,
    "creditor_id": 44, "debtor_id": 45, "direction": "they_owe_me",
    "title": "Doc sample", "note": null, "period": null,
    "due_date": "2026-09-01", "legalization_requested": true,
    "mode": 1, "currency_code": "UZS", "split_type": 2, "status": 1,
    "finalized_amount": null, "finalized_at": null, "created_at": "…" } }
```

- **`creditor_id` / `debtor_id` are absolute.** `direction` is **viewer-relative** —
  the same debt reads `they_owe_me` for one user and `i_owe_them` for the other.
  **Render from `direction`; never from `creator_id`.**
- **`borrower_id` is deprecated.** It never meant a borrower; it equals
  `creditor_id`. Stop reading it.
- `legalization_requested` is ignored on input and always `true` on output.

**Group debts** use `creditor_id` (the user the participants owe) plus
`split_type` and `participants` instead of `direction`. The legacy field name
`borrower_id` is still accepted as an alias for `creditor_id`.
`split_type: 1` EQUAL needs `per_member_amount` + `participants: [ids]`;
`split_type: 2` CUSTOM needs `participants: [{user_id, planned_amount}]`.
Mixing the two shapes is a 422 (`prohibited` rules).

### 7.2 Lifecycle

```
create → DRAFT(1)
  → POST …/finalize        → APPROVAL_PENDING(6)
  → each participant POSTs …/participant-decision
  → PARTIALLY_ACCEPTED(5) / ACTIVE(2) / REJECTED(7)
  → payments (§10)         → SETTLED(3)
```

**Obligations are created per participant, on accept — not on finalize.**
A rejected participant no longer freezes the record.

`DELETE /pairs/{pair}/debts/{debt}` only works on an un-finalized draft you
created and that has no obligations (`debt.not_draft`,
`debt.only_creator_allowed`, `debt.delete_has_obligations`).

### 7.3 The acceptance document — mandatory before Accept

`GET /pairs/{pair}/debts/{debt}` (or the group equivalent). If the **current
user** has a `PENDING` participant row, the response carries
`data.acceptance_document`:

```
acceptance_text · checkbox_label · legal_note
amount · amount_minor · currency_code · due_date · overdue
creditor_id · debtor_id · content_hash · version
summary { title, note, period, creditor_name, debtor_name }
```

Accept:

```json
{ "decision": "accept",
  "accepted_obligation_terms": true,
  "accepted_obligation_document_hash": "<acceptance_document.content_hash>" }
```

Reject:

```json
{ "decision": "reject" }
```

Optional on both: `device_id`, `app_version`, `locale` (recorded into the
evidence snapshot).

A stale hash → `409 obligation_acceptance.document_hash_mismatch` — refetch and
retry. **Always send the hash from the response you actually displayed to the
user**, never a cached one: the accepted payload is hashed into a permanent
legal snapshot.

Other codes: `obligation_acceptance.document_already_accepted`,
`debt.participant_decision_closed`, `debt.participant_decision_locked`,
`debt.participant_not_found`.

### 7.4 Overdue

Every debt/expense (and every history row) carries:

```json
{ "overdue": { "due_date": "2026-09-01", "days_overdue": 0, "bucket": "current",
               "label": "Current", "formal_notice_available": false,
               "evidence_package_recommended": false } }
```

Buckets: `settled` · `current` · `1_30` · `31_60` · `61_90` · `90_plus` ·
`unpaid_no_due_date`. `formal_notice_available` flips at 31 days,
`evidence_package_recommended` at 90. **This is already in every payload and is
currently surfaced nowhere in the app.**

---

## 8. Expenses and bundles

Same lifecycle and acceptance-document pattern as debts. **Pair expenses are
also draft + acceptance-gated** — an older doc claimed they commit instantly;
that is wrong.

`paid_by_user_id` is optional and defaults to the creator. `creator_id` = who
entered it; `paid_by_user_id` = who paid up front and gets reimbursed.
`total_paid` reflects money **actually paid** (it used to report the full planned
amount the instant you finalized).

**The two create payloads are NOT the same. Do not share a model between them.**

`POST /pairs/{pair}/expenses`

```json
{ "title": "Taxi", "amount": "60000.00", "currency_code": "UZS",
  "split_type": 2,
  "participants": [ { "user_id": 44, "share_amount": "30000.00" },
                    { "user_id": 45, "share_amount": "30000.00" } ],
  "note": null, "period": null, "due_date": null, "paid_by_user_id": 44 }
```

- Field is **`amount`**. `split_type` is **optional**, defaults to `1` EQUAL.
- `participants` is required **only** for `split_type: 2`, and must contain
  **exactly 2** entries, each with `share_amount`.

`POST /groups/{group}/expenses`

```json
{ "title": "Dinner", "planned_amount": "240000.00", "currency_code": "UZS",
  "split_type": 2,
  "participants": [ { "user_id": 44, "share_amount": "120000.00" },
                    { "user_id": 45, "share_amount": "120000.00" } ],
  "paid_by_user_id": 44, "bundle_id": null }
```

- Field is **`planned_amount`**, not `amount`.
- `split_type` is **required**. `participants` is **always required** (min 1):
  `[1,2,3]` for EQUAL, `[{user_id, share_amount}]` for CUSTOM.
- **Custom shares must sum exactly to `planned_amount`** — otherwise a validation
  error on `participants`.
- Optional `bundle_id` attaches the expense to an existing bundle at creation.

Both endpoints take **decimal strings** for money, as everywhere else.
- `POST …/finalize` → APPROVAL_PENDING, then `POST …/participant-decision`
  (identical body to §7.3).
- `POST …/close` manually closes an expense → status `4` CLOSED.
- `GET …/expenses/{expense}/payments` lists payments against it.

> `GET /groups/{group}/expenses/{expense}` and the group finalize response return
> a `data` envelope **and** duplicate the same keys at top level as a deprecated
> alias. Read `data`.

### 8.1 Bundles (group only)

```
POST /groups/{group}/expense-bundles          → DRAFT(1)
POST /groups/{group}/expense-bundles/{b}/items
POST /groups/{group}/expense-bundles/{b}/finalize → ACTIVE(2) → SETTLED(3)
GET  /groups/{group}/expense-bundles/{b}/obligations
```

Bundled expenses are **no longer charged twice** — the bundle supersedes the
member expenses' own obligations.

| Code | Status | Meaning |
|---|---|---|
| `expense_bundle.expense_already_bundled` | 409 | An expense belongs to at most one bundle |
| `expense_bundle.expense_obligations_already_paid` | 409 | Its obligations already have payments, so the bundle cannot supersede them |
| `expense_bundle.expense_not_finalized` | 409 | Only finalized expenses can be bundled |
| `expense_bundle.not_editable` | 409 | Bundle is past DRAFT |
| `expense_bundle.only_creator_can_finalize` | 403 | |
| `expense_bundle.scope_not_supported` | 422 | Pairs have no bundles |

---

## 9. Groups

```
POST   /groups                     { title, description? }   → 201
GET    /groups
GET    /groups/{group}
POST   /groups/{group}/members     { user_ids: [int, …] }    ← OWNER only, ACTIVE group only
GET    /groups/{group}/members
POST   /groups/{group}/leave
POST   /groups/{group}/archive                               ← OWNER only, ACTIVE group only
```

**Adding members is owner-only** and requires the group to still be `ACTIVE` — it
shares the same policy as archive. An admin or member gets `403 forbidden`.
`user_ids` must be distinct.

Leaving is refused with open money:
`group.leave_has_open_obligations`, `group.leave_has_pending_financial_approvals`,
`group.owner_cannot_leave`.

There are **no group invites** in the MVP — the owner/admin adds members by user id.

---

## 10. Payments — two-phase cash

**Qarz-Qurs never moves money.** `POST /pay` does **not** touch the ledger. It
creates pending cash requests. **Only the receiver confirming writes the ledger.**

Label the button accordingly ("Request confirmation", not "Pay").

If `PAYMENTS_DIRECT_ENABLED` is off, both preview and execute return
`payments.direct.disabled`. `GET /enums` → `payments.features.direct_enabled`
tells you up front — hide the button rather than failing on tap.

### 10.1 Preview

`POST /pairs/{pair}/pay/preview` (or `/groups/{group}/pay/preview`)

```json
{ "amount": "50000.00", "mode": "all" }
```

`mode`: `"all"` or `"target"` (then also send
`target.source_type` + `target.source_id`).
Optional: `pay_currency_code`, `source_currency_code` (filter).

```json
{ "data": {
  "allocations": [ { "obligation_id": 26, "source_type": 1, "source_id": 20,
      "creditor_id": 48, "currency_code": "UZS",
      "remaining_before": "50000.00", "allocate_amount": "50000.00",
      "remaining_after": "0.00" } ],
  "total_allocated": "50000.00",
  "amount_left": "0.00",
  "requested_amount": "50000.00",
  "requested_pay_amount": "50000.00",
  "total_allocated_pay_amount": "50000.00",
  "amount_left_pay_amount": "0.00",
  "source_currency_code": "UZS",
  "source_currency_code_filter": null,
  "pay_currency_code": "UZS",
  "fx_rate": null } }
```

- `fx_rate` is non-null only when pay currency ≠ obligation currency.
- **`amount_left` is the part of what the user typed that could not be allocated**
  (i.e. overpayment) — *not* the remaining balance of the debt. Do not label both
  "Left".
- **Cash loans must be repaid in their original currency.** A cross-currency
  attempt → `422 cash_loan.cross_currency_payment_not_allowed`.
- Too small after conversion → `422 payment.amount_too_small_after_conversion`.

**The unified `POST /pay/preview` and `POST /pay` additionally require
`scope_type` (`"group"`/`"pair"`) and `scope_id`. Prefer the scoped endpoints.**

### 10.2 Execute

`POST /pairs/{pair}/pay`

```json
{ "payment_method": "cash", "amount": "50000.00", "mode": "all",
  "idempotency_key": "<uuid>" }
```

`idempotency_key` is optional here but **must be a UUID** if sent
(`payment.idempotency_key_invalid` / 422). Always send one.
`payment_method` currently accepts only `"cash"`.

`data` carries:

```
success · status · message · payment_method · settlement_type
ledger_status · money_movement_status · qarz_qurs_initiated_money_movement
requested_amount · total_allocated · amount_left
source_currency_code · allocations · executed · cash_payment_requests[]
idempotent_replay (only present when true)
```

For a fresh cash request: `status: "pending_receiver_confirmation"`,
`settlement_type: "manual_cash"`, `ledger_status: "pending_receiver_confirmation"`,
`money_movement_status: "not_initiated_by_qarz_qurs"`,
`qarz_qurs_initiated_money_movement: false`, `executed: []`.

`status` may also be `confirmed` · `cancelled` · `disputed` · `expired` · `mixed`
(when replaying, or when the requests resolved between calls).

### 10.3 The cash payment request

One is created **per receiver**:

```json
{
  "id": 16, "scope_type": 2, "scope_id": 12,
  "payer_id": 51, "receiver_id": 50,
  "amount": "50000.00",
  "requested_amount": "50000.00",
  "shortfall_amount": "0.00",
  "currency_code": "UZS",
  "status": 1, "status_label": "Pending receiver confirmation",
  "idempotency_key": null, "confirmed_payment_id": null, "failure_reason": null,
  "requested_at": "…", "confirmed_at": null, "cancelled_at": null,
  "disputed_at": null, "expires_at": null,
  "allocations": [ { "obligation_id": 27, "source_type": 1, "source_id": 21,
      "creditor_id": 50, "debtor_id": 51, "amount": "50000.00",
      "currency_code": "UZS" } ]
}
```

### 10.4 Resolve

| Call | Who | Effect |
|---|---|---|
| `POST /cash-payment-requests/{id}/confirm` | **receiver only** | **Writes the ledger** |
| `POST /cash-payment-requests/{id}/cancel` | **payer only** | No ledger write |
| `POST /cash-payment-requests/{id}/dispute` | **receiver only** | No ledger write |

All three take no body and return `{ "data": { …the request… } }`.
Wrong actor → 403 (`cash_payment.confirm.forbidden`, `.cancel.forbidden`,
`.dispute.forbidden`). Wrong state → 409 (`…invalid_state`).

> **`shortfall_amount`.** If the obligation shrank while the request was pending
> (netting, consolidation, another payment), **confirm still succeeds** and
> reports the part that could not be applied. `confirmed_payment_id` can be
> `null` when nothing could be applied at all
> (`cash_payment.confirm.no_allocations`). **Surface a non-zero shortfall to the
> receiver** — otherwise they think they were paid in full.

---

## 11. Cash loans — **rewritten, read in full**

Interest-free, principal-only, **UZS only**, cash handed over **outside the app**.
The app records two statements — the lender's and the borrower's — and only
creates a debt when both exist.

**The obligation (`borrower owes lender`) is created by exactly one event: the
borrower confirming receipt.** Not on request, not on acceptance, not on
handover, not on silence, not on expiry.

### 11.1 The two entry paths

```
A) BORROWER ASKS
   borrower  POST /pairs/{pair}/borrow-requests            → PENDING(1)
   lender    GET  the request → renders `action_document`
   lender    POST /loan-requests/{id}/handover             → AWAITING_BORROWER_RECEIPT(4)
                (accepts terms AND declares the cash was handed over, atomically)
   borrower  GET  the request → renders `action_document`
   borrower  POST /cash-handovers/{h}/confirm-receipt      → FUNDED(6) + obligation
   repayment via §10 in UZS                                → SETTLED(7)

B) LENDER RECORDS A LOAN ALREADY GIVEN
   lender    POST /pairs/{pair}/cash-loan-records/review   → review_token (15 min)
   lender    POST /pairs/{pair}/cash-loan-records          → AWAITING_BORROWER_RECEIPT(4)
   borrower  POST /cash-handovers/{h}/confirm-receipt      → FUNDED(6) + obligation
```

### 11.2 Non-negotiable request rules

**Every command below requires `Idempotency-Key: <uuid>`.** The review call
(11.4) is the only exception. Missing or non-UUID → `422 validation_error` with
`errors._idempotency_key`. Reusing a key for a *different* payload →
`409 cash_loan.idempotency_key_reused`. Reusing it for the *same* payload
replays the original result with `idempotent_replay: true` and HTTP 200.

**Send `X-Locale: uz` or `X-Locale: en`** on both the GET that renders the
document and the POST that accepts it. The hash covers exactly one language.

**Never derive available actions yourself.** Every detail response carries
`available_actions[]` and, when an acceptance is due, `action_document`.

### 11.3 `POST /pairs/{pair}/borrow-requests` — borrower asks

```json
{
  "title": "Rent top-up",
  "amount": "500000.00",
  "currency_code": "UZS",
  "note": "optional",
  "repayment": { "type": "fixed_date", "due_date": "2026-09-30" }
}
```

- `currency_code` **required**, must be `UZS`.
- `repayment.type` ∈ `on_demand` | `fixed_date`.
- `repayment.due_date` is **required** for `fixed_date`, **prohibited** for
  `on_demand`, `YYYY-MM-DD`, `>= today`.
- Top-level `due_date`, `interest`, `interest_rate`, `apr`, `fee`, `penalty` are
  **prohibited** → 422.

→ **201** (200 on replay): `{ "data": {…§11.8…}, "idempotent_replay": false }`

### 11.4 `POST /pairs/{pair}/cash-loan-records/review` — lender pre-contract

**No `Idempotency-Key` needed.** This creates nothing durable but a 15-minute
review token.

```json
{
  "principal_amount": "500000.00",
  "currency_code": "UZS",
  "cash_handed_over_on": "2026-08-04",
  "repayment": { "type": "on_demand" },
  "title": "Cash loan",
  "note": "optional"
}
```

- `cash_handed_over_on` must be `<= today`.
- `repayment.due_date` (when `fixed_date`) must be `>= cash_handed_over_on`.
- Interest/fee/penalty fields prohibited.

→ **201**

```json
{ "data": {
  "review_token": "<uuid>",
  "review_expires_at": "2026-08-05T10:15:00+00:00",
  "normalized_terms": {
    "principal_amount": "500000.00", "currency_code": "UZS",
    "cash_handed_over_on": "2026-08-04",
    "repayment": { "type": "on_demand", "due_date": null } },
  "acceptance_document": { …§11.9… }
} }
```

**Render `acceptance_document` verbatim** and keep its `content_hash`.

### 11.5 `POST /pairs/{pair}/cash-loan-records` — lender commits

```json
{
  "review_token": "<uuid from 11.4>",
  "accepted_terms": true,
  "accepted_document_hash": "<acceptance_document.content_hash>"
}
```

`accepted_document_hash` must be 64 lowercase hex chars. Optional:
`device_id`, `app_version`, `locale` (headers preferred).

→ **201** (200 on replay), status becomes `AWAITING_BORROWER_RECEIPT(4)` with a
`cash_handover` in `CASH_HANDED_OVER(2)`.

| Code | Status | Meaning |
|---|---|---|
| `cash_loan.review_not_found` | 404 | Bad token, or not yours |
| `cash_loan.review_expired` | 409 | Older than 15 min → redo 11.4 |
| `cash_loan.review_already_used` | 409 | Token consumed |
| `cash_loan.document_hash_mismatch` | 409 | Wrong hash / wrong locale → redo 11.4 |
| `cash_loan.borrower_ineligible` | 409 | Counterparty not ACTIVE + VERIFIED |
| `identity.verification_required` | 403 | **You** are not verified |

### 11.6 `POST /loan-requests/{borrowRequest}/handover` — lender accepts + declares cash

**Lender only. PENDING requests only.** This is one atomic command: accepting the
exact server document *and* declaring the cash was handed over.

```json
{ "accepted_terms": true,
  "accepted_document_hash": "<action_document.content_hash>" }
```

→ **200**, status `AWAITING_BORROWER_RECEIPT(4)`.

The receipt window opens now: `cash_handover.receipt_confirmation_expires_at`
= handover + `BORROW_REQUEST_CASH_HANDOVER_TIMEOUT_HOURS` (**default 72 h**).

### 11.7 The three commands on a `cash_handover`

| Endpoint | Actor | Body | Result |
|---|---|---|---|
| `POST /cash-handovers/{h}/confirm-receipt` | **borrower** | `accepted_terms`, `accepted_document_hash` | `FUNDED(6)` + **obligation created** |
| `POST /cash-handovers/{h}/dispute` | **borrower** | `reason_code`, `reason?` | `DISPUTED(9)` / handover `DISPUTED(6)` |
| `POST /cash-handovers/{h}/withdraw` | **lender** | `reason_code`, `reason?` | `WITHDRAWN_BY_LENDER(11)` / handover `(8)` |

`dispute.reason_code` ∈ `cash_not_received` · `amount_wrong` · `other`
`withdraw.reason_code` ∈ `recorded_in_error` · `cash_not_handed_over` ·
`wrong_terms` · `duplicate_record` · `other`

`reason` (≤1000 chars) is **required when `reason_code = other`**, otherwise optional.

And on the request itself:

| Endpoint | Actor | Body | Precondition | Result |
|---|---|---|---|---|
| `POST /loan-requests/{id}/decline` | **lender** | `reason?` (≤1000) | `status = PENDING(1)` **and** `kind = borrow_request` | `DECLINED(2)` |
| `POST /loan-requests/{id}/cancel` | **borrower who is also the creator** | `reason?` (≤1000) | `status = PENDING(1)` **and** `kind = borrow_request` | `CANCELLED(8)` |

A `cash_loan_record` (lender-initiated, §11.5) has no decline/cancel — it is
already past PENDING. Its only exits are borrower confirm, borrower dispute, or
lender withdraw.

**A dispute is not the end.** `DISPUTED` and `EXPIRED_UNCONFIRMED` are both still
"unresolved": the borrower can *still* confirm receipt, and the lender can *still*
withdraw. Keep both buttons live in those states — and the server tells you so via
`available_actions`.

**Expiry is not a dispute.** A scheduled job runs every 15 minutes and moves
unconfirmed handovers past the deadline to `EXPIRED_UNCONFIRMED(10)`. **No
obligation is created.** The record stays confirmable and disputable. A late
confirm still works and is flagged `late_confirmation: true` in the broadcast
payload and the audit trail.

### 11.8 Borrow-request payload (detail shape)

```json
{
  "id": 31, "pair_id": 9,
  "creator_id": 44, "borrower_id": 44, "lender_id": 45,
  "title": "Rent top-up", "note": null,
  "amount": "500000.00", "currency_code": "UZS",

  "status": 4,
  "state": "awaiting_borrower_receipt",
  "kind": "borrow_request",
  "initiation_type": 1,
  "loan_terms_type": 1,

  "repayment": { "type": "fixed_date", "due_date": "2026-09-30" },
  "terms": { "principal_only": true, "interest_free": true, "fees": false,
             "penalties": false, "late_increase_allowed": false },

  "accepted_at": "…", "declined_at": null, "funded_at": null, "settled_at": null,
  "created_at": "…", "updated_at": "…",

  "borrower": { "id": 44, "full_name": "…" },
  "lender":   { "id": 45, "full_name": "…" },

  "cash_handover": {
    "id": 12, "status": 2, "failure_reason": null,
    "handed_over_at": "2026-08-04T…",
    "declared_handover_on": "2026-08-04",
    "receipt_confirmation_expires_at": "2026-08-07T…",
    "completed_at": null, "failed_at": null, "withdrawn_at": null
  },

  "available_actions": [
    { "code": "confirm_cash_receipt", "method": "POST",
      "href": "/api/cash-handovers/12/confirm-receipt" },
    { "code": "dispute_cash_receipt", "method": "POST",
      "href": "/api/cash-handovers/12/dispute" }
  ],
  "action_document": { …§11.9… },
  "agreement_evidence_href": "/api/loan-requests/31/agreements",

  "obligation": {
    "id": 40, "creditor_id": 45, "debtor_id": 44,
    "amount": "500000.00", "amount_paid": "0.00", "remaining_amount": "500000.00",
    "status": 1, "settled_at": null
  }
}
```

Field notes:

- `state` is a **string** meant for the UI. Values: `requested` · `declined` ·
  `awaiting_borrower_receipt` · `receipt_confirmation_expired` · `active` ·
  `settled` · `cancelled` · `disputed` · `expired_unconfirmed` ·
  `withdrawn_by_lender`. Note `receipt_confirmation_expired` is a *derived*
  state — it appears while the record is still formally
  `AWAITING_BORROWER_RECEIPT` but the deadline has passed and the sweep has not
  run yet. Prefer `state` over `status` for copy; use `status` for logic.
- `kind` ∈ `borrow_request` (borrower asked) | `cash_loan_record` (lender recorded).
- `cash_handover` is a **single object or `null`** — never a list.
- `available_actions` and `action_document` are **viewer-relative** and only
  present on detail responses (`includeDetails`), not on history rows.
- `agreement_evidence_href` is `null` until there is signed evidence to read.
- `obligation` is `null` until the borrower confirms receipt.

### 11.9 The acceptance document

```json
{
  "document_type": "cash_loan_borrower_receipt_confirmation",
  "version": "2026-07-30",
  "source_type": 4, "source_id": 31,
  "scope_type": 2, "scope_id": 9,
  "participant_user_id": 44, "accepted_role": "borrower",
  "display_locale": "uz",

  "agreement_hash": "<sha256 of the binding terms>",
  "lender_document_hash": "<sha256>",

  "loan_terms": {
    "lender":   { "user_id": 45, "verified_name": "…" },
    "borrower": { "user_id": 44, "verified_name": "…" },
    "principal": { "amount": "500000.00", "amount_minor": 50000000,
                   "currency_code": "UZS", "currency_decimals": 0,
                   "storage_scale": 2, "whole_som_only": true },
    "repayment": { "type": "fixed_date", "due_date": "2026-09-30" },
    "economic_terms": { "principal_only": true, "interest_free": true,
                        "interest_rate": "0", "fees": "0", "penalties": "0",
                        "late_increase_allowed": false, "indexation_allowed": false }
  },

  "memo": { "title": "Rent top-up", "note": null,
            "binding": false, "may_modify_economic_terms": false },

  "cash_handover": { "id": 12, "method": "cash",
                     "declared_handover_on": "2026-08-04",
                     "reported_at": "…", "reported_by_user_id": 45,
                     "platform_transferred_funds": false,
                     "platform_verified_handover": false },

  "activation_rule": "Confirming receipt creates one principal-only obligation for the exact stated amount.",

  "title": "Naqd pulni olish va qarzni tasdiqlash",
  "acceptance_text": "…",
  "checkbox_label": "…",
  "legal_note": "…",
  "content_hash": "<sha256 — this is what you POST back>"
}
```

`document_type` is one of:
`borrow_request_lender_handover_declaration` ·
`cash_loan_lender_handover_declaration` ·
`cash_loan_borrower_receipt_confirmation`.

**Rules you must not break:**

1. Render `title`, `acceptance_text`, `checkbox_label`, `legal_note` **verbatim**.
   Do not translate them yourself — the server already localized them and the
   hash covers that text.
2. `memo.title` / `memo.note` are **non-binding** free text. Show them as such;
   never present them as terms.
3. POST back **`content_hash`** — not `agreement_hash`, not a hash you compute.
4. Keep `X-Locale` identical between the render and the POST.

### 11.10 `GET /loan-requests/{borrowRequest}/agreements`

Signed evidence, for both parties, in a narrower gate (`identity.session`) that
survives a later KYC reset or suspension.

Available once the request is `AWAITING_BORROWER_RECEIPT`, `FUNDED`, `SETTLED`,
`DISPUTED`, `EXPIRED_UNCONFIRMED` or `WITHDRAWN_BY_LENDER`. Before that:
`409 cash_loan.agreements_not_available`.

```json
{ "data": {
  "borrow_request_id": 31, "status": 6,
  "agreements": [
    { "role": "lender", "participant_user_id": 45, "version": "2026-07-30",
      "document_hash": "…", "document_payload": { … }, "accepted_at": "…",
      "locale": "uz" },
    { "role": "borrower", "participant_user_id": 44, "…": "…" }
  ] } }
```

Only the lender agreement is present until the borrower confirms; then both.
The server re-verifies both hashes on read — a mismatch is
`cash_loan.agreements_integrity_failed`, not a silent truncation.

Non-participants get **404**, not 403.

### 11.11 Cash-loan error codes

| Code | Status | Meaning |
|---|---|---|
| `cash_loan.handover_forbidden` | 403 | You are not the lender |
| `cash_loan.receipt_forbidden` | 403 | You are not the borrower |
| `cash_loan.dispute_forbidden` / `withdrawal_forbidden` / `decline_forbidden` / `cancel_forbidden` | 403 | Wrong actor |
| `cash_loan.invalid_state` | 409 | Not in a state that allows this |
| `cash_loan.already_resolved` | 409 | Already confirmed/resolved under another key |
| `cash_loan.handover_already_recorded` | 409 | Second handover attempt |
| `cash_loan.idempotency_key_reused` | 409 | Same key, different payload |
| `cash_loan.document_hash_mismatch` | 409 | Stale/wrong-locale hash → refetch |
| `cash_loan.document_integrity_failed` | 409 | Stored document failed its own hash check |
| `cash_loan.agreement_terms_changed` | 409 | Lender and borrower documents disagree |
| `cash_loan.lender_acceptance_missing` | 409 | No lender declaration on file |
| `cash_loan.party_ineligible` / `lender_ineligible` / `borrower_ineligible` | 409 | A party is not ACTIVE + VERIFIED |
| `cash_loan.repayment_terms_expired` | 409 | Terms no longer valid |
| `cash_loan.obligation_conflict` | 409 | An obligation already exists |
| `cash_loan.currency_unsupported` | 422 | Not UZS |
| `cash_loan.principal_invalid` / `borrow_request.amount_invalid` | 422 | Bad amount |
| `cash_loan.due_date_required` / `due_date_not_allowed` / `due_date_past` / `due_date_before_handover` | 422 | Repayment-term rules |
| `cash_loan.handover_date_future` | 422 | `cash_handed_over_on` in the future |
| `cash_loan.dispute_reason_required` | 422 | `reason_code = other` without `reason` |
| `cash_loan.review_not_found` / `review_expired` / `review_already_used` / `reviewed_document_missing` | 404/409 | Review token lifecycle |
| `cash_loan.agreements_not_available` / `agreements_incomplete` / `agreements_integrity_failed` | 409 | Evidence endpoint |
| `cash_loan.cross_currency_payment_not_allowed` | 422 | Repay in the original currency |
| `pair.borrow_request_not_found` | 404 | Request belongs to another pair |

---

## 12. Obligation consolidation

**Disabled by default** (`OBLIGATION_CONSOLIDATION_ENABLED=false`). When off,
every endpoint here returns `obligation_consolidation.disabled`. Check before
showing the entry point.

```
GET  /pairs/{pair}/obligation-consolidations
POST /pairs/{pair}/obligation-consolidations/preview   { target_currency_code, obligation_ids?, title?, due_date? }
POST /pairs/{pair}/obligation-consolidations           (same body) → 201, PENDING
GET  /pairs/{pair}/obligation-consolidations/{proposal}
POST /pairs/{pair}/obligation-consolidations/{proposal}/decision
```

Decision body (mirrors §7.3, different field names):

```json
{ "decision": "accept",
  "accepted_consolidation_terms": true,
  "accepted_consolidation_document_hash": "<content_hash>" }
```

or `{ "decision": "reject", "rejection_reason": "optional ≤1000" }`.

Only the **reviewer** may decide (`obligation_consolidation.only_reviewer_can_decide`).
Notable refusals: `principal_only_cash_loan_not_supported`,
`repay_exact_not_supported`, `pending_cash_payment_exists`, `pending_exists`,
`source_changed`, `no_open_obligations`.

---

## 13. Contacts, invites, devices, legal, support & privacy

### 13.1 Contacts

```
POST /contacts/sync     { "phones": ["998901234567", …] }   → { "status": "ok" }
GET  /contacts                                              → { "data": [...], "total": n }
POST /contacts/invite   { "phone": "998901234567" }         → { "invite_link": "…" }
```

`GET /contacts` rows: `id`, `first_name`, `last_name`, `display_name`, `phone`,
**`is_verified`**. Only a verified contact can be a counterparty.

`POST /contacts/invite` accepts `998XXXXXXXXX`, `+998XXXXXXXXX` or a bare
9-digit number. Already-registered → `contact.user_already_registered`.

### 13.2 Invite acceptance (public)

`POST /invites/accept` `{ "token": "…" }` → `{ "status": "ok", "inviter_id": n }`.
Bad token → `invites.token_invalid`.

### 13.3 User search

`GET /users?search=…&page=&per_page=` — `search` is **required**, min 3 chars.
A numeric search needs **≥ 7 digits** (anti-enumeration); a text search matches
`first_name` / `last_name` / `display_name` **prefixes** only.
Returns `data`, `total`, `meta`. Contacts are the primary discovery path; this
is the fallback.

### 13.4 Devices (APNs)

```
POST /me/devices/register    { "device_token": "…", "platform": "ios", "app_env": "production" }
POST /me/devices/unregister  { "device_token": "…" }
```

`device_token` 16–255 chars. `platform` currently only `ios`.
`app_env` ∈ `production` | `sandbox` (default `production`).
Register **after** MyID — this endpoint is behind the gate.

### 13.5 Legal acceptance

`POST /legal/acceptances`

```json
{ "context": "app",
  "accepted_legal_documents": [
    { "code": "qarz_qurs_terms", "version": "2026-05-02", "content_hash": "<sha256>" } ],
  "device_id": "…", "app_version": "…", "locale": "uz" }
```

→ **201** `{ "data": { "accepted_documents": [...], "legal": {...} } }`

Failures: `legal.document_version_stale`, `legal.document_hash_mismatch`,
`legal.document_version_content_changed`, `legal.current_version_required`,
`legal.active_terms_required`. All of them mean **refetch and re-render** — never
retry with the cached document.

### 13.6 Privacy & support pages (public, **no `/api` prefix**)

```
GET https://qarz-qurs.uz/privacy/{locale?}
GET https://qarz-qurs.uz/support/{locale?}
```

`locale` ∈ `en` | `ru` | `uz`; omitted = `en`; anything else = **404**.

In a browser both render the HTML pages the app stores require. With
`Accept: application/json`:

- **privacy** → `data.locale`, `data.title`, `data.updated_at`,
  `data.contact_email`, `data.sections[]` (each `heading`, `paragraphs[]`, `items[]`)
- **support** → `data.locale`, `data.title`, `data.intro`, `data.contact_email`,
  `data.reply_note`, `data.faq[]` (`question`/`answer`), `data.privacy_note`,
  `data.privacy_url`

---

### 13.7 Reporting content (App Store Review 1.2)

`GET /reports/reasons` — populate the picker from this, never hardcode:

```json
{ "data": {
  "reasons": [ { "value": "spam", "key": "SPAM", "label": "Spam or unwanted content" }, … ],
  "reportable_types": [ { "value": "debt", "key": "DEBT", "label": "Debt" }, … ],
  "details_required_for": ["other"],
  "review_sla_hours": 24 } }
```

`POST /reports`

```json
{ "reportable_type": "debt", "reportable_id": 18,
  "reason": "harassment", "details": null, "context": "pair" }
```

- `reportable_type` ∈ `debt` · `expense` · `expense_bundle` · `borrow_request` · `group` · `user`
- `reason` ∈ `spam` · `harassment` · `hate_speech` · `sexual_content` · `violence` · `fraud` · `other`
- **`details` is required when `reason = other`** (≤2000 chars).
- `context` ∈ `pair` · `group` · `profile`, default `pair`.

→ **201** `{ "data": { "id", "status", "status_label", "reason",
"reportable_type", "reportable_id", "created_at", "review_sla_hours": 24 } }`

**Surface `review_sla_hours` in the confirmation.** It is the same 24 hours the
terms promise — the two must not disagree.

| Code | Status | Meaning |
|---|---|---|
| `resource_not_found` | 404 | Not found **or** you cannot see it — deliberately indistinguishable, so the endpoint cannot be used to enumerate other people's records |
| `moderation.report_already_submitted` | 409 | You already reported this item. Show "already reported", not an error |
| `moderation.report_rate_limited` | 429 | 10/hour per user, 10/min per IP |

The server snapshots the offending text at report time, so a later edit or block
does not blind the moderator.

### 13.8 Blocking users (App Store Review 1.2)

```
GET    /me/blocks
POST   /me/blocks           { "user_id": 45, "reason": "harassment" }
DELETE /me/blocks/{user}
```

`POST` → **201**:

```json
{ "data": {
  "user_id": 45, "reason": "harassment", "blocked_at": "…",
  "effects": { "hides_authored_text": true, "hides_conversation": true,
               "prevents_new_obligations": true, "changes_balances": false } } }
```

**Render the confirmation dialog from `effects`.** The last one is the promise
that matters: blocking someone you owe money to does not erase the debt.

**What a block actually does, server-side:**

| Surface | Behaviour |
|---|---|
| **Every endpoint that renders an obligation** — `/pairs/{pair}/history`, pair and group debt list + show, pair and group expense list + show, expense bundles list + show, consolidations list + show, and **`GET /me/balances`** | Text authored by the blocked user (`title`, `note`) becomes the sentinel `"[content_hidden_blocked]"` and the payload gains **`content_hidden: true`**. Amounts, dates, statuses, currencies and balances are untouched. |
| `GET /me/balances` specifically | `title`, `source.title` and `counterparty.full_name` are all masked. The **totals do not change** — they are computed before masking. |
| `GET /pairs` | The row gains **`is_blocked: true`** and `other.full_name` becomes the sentinel. **The row is NOT removed** — otherwise an outstanding obligation would be unreachable and unsettleable. Move it into a collapsed "Blocked" section. |
| `GET /contacts` | Blocked contacts are **dropped** from the list. |
| `GET /users` | Blocked users are **not findable**. |
| `POST /pairs/with/{user}` and every create endpoint | `422 moderation.user_blocked` — including consolidation create **and preview**, and group debt / expense create. |
| Deciding an existing consolidation proposal | **Still works.** Refusing it would strand a live proposal with no way to clear it. The reviewer's `rejection_reason` is masked on read instead. |
| Payments on existing obligations | **Still work.** A block never blocks settlement. |

**Masking is per-author, not per-row.** A row can carry text from both parties —
a consolidation's `title` is the requester's and its `rejection_reason` is the
reviewer's — and each field is masked against whoever wrote it. So
`content_hidden: true` means *something* on this row is hidden, not that
everything is. `acceptance_text`, `checkbox_label` and `legal_note` are
server-generated boilerplate and are never masked.

- **Render `content_hidden` when you see it**; treat `"[content_hidden_blocked]"`
  as a fallback sentinel for clients that do not know the flag. Localize it —
  do not print the literal string.

#### 13.8.1 Where masking does NOT yet reach — read before you build the block UI

An adversarial audit of the masking work confirmed four surfaces that still
return a blocked user's text verbatim. **They are being fixed, but assume they
are live until this list is empty.** Two of them are what an App Review tester
following a block script would most plausibly hit.

| Surface | What leaks | What you should do |
|---|---|---|
| `GET /pairs/{pair}/borrow-requests` and `.../borrow-requests/{id}` | `title`, `note` **and the blocked user's name** — completely unmasked, no `content_hidden` flag at all | Mask client-side from your local blocked-id set. This is the worst of the four: it leaks the name, not just the text. |
| Cash-payment-request `reason` (dispute/cancel), which surfaces in the pair timeline | Free text, **neither profanity-screened nor block-masked** | Screen it in your composer before submit, and mask it on render. It is the only free-text field in the app with no server-side screening. |
| `period` on every debt/expense list and show endpoint | User-authored free text, masked **only** on `/pairs/{pair}/history` | Mask alongside `title`/`note`. |
| Consolidation `items[].title` and `acceptance_document.source_items[].title` | Source titles authored by the blocked user | Mask on render. |

`acceptance_document.summary` is a deliberate exception rather than a bug: its
`content_hash` is computed over that exact text, so masking it server-side would
invalidate every signature the client echoes back. **Never render
`acceptance_document.summary` directly.** Use the masked fields from the
enclosing payload for display, and treat the document blob purely as something
you hash and return.

The practical consequence: **keep the blocked-id set on the client and mask
defensively at the presentation layer**, rather than trusting `content_hidden`
alone. Doing that in `MoneyChatPresentationSupport.itemPresentation` covers every
bubble, summary sheet and share receipt from one place, and it stays correct as
the server-side gaps close.

#### 13.8.2 If you build the client-side profanity pre-check

The remediation spec calls this optional-but-recommended, and it is worth doing
so the user sees the error before a round trip. If you mirror the server
wordlist, mirror the **matching rules** too — they were rewritten after an audit
found the first version rejecting ordinary Uzbek:

- **Every match is anchored to a word boundary.** Never search the
  space-stripped string. `kishi` ("person") is the unit an Uzbek bill is split
  by and `-si` is a productive possessive, so `Taksi kishi boshiga` — "taxi, per
  person" — spells an obscenity once the space is removed. An unanchored search
  rejects it.
- **Stems match as a prefix of a token**, not as a substring anywhere.
- **Numbers are never screened.** The leet map rewrites digits to letters to
  catch `s3x`, which turns the bare amount `3847` into a Russian obscenity.
- **The Uzbek turned comma (`oʻ`, `gʻ`) is folded away**, so any term whose only
  distinguishing mark is that comma is unusable: `o'lasan` ("you will die")
  collapses onto `olasan` ("you take"), which is one of the commonest verb forms
  in a debt app. Such threats are matched as multi-word phrases instead.

A false positive here is worse than a miss: a missed slur is caught by the
report queue, a rejected note is a user who cannot record real money. **When in
doubt, let it through and let the server decide** — and never block submission
on the client check alone.
- **Blocking is symmetric.** Either side's block suppresses both directions and
  stops new records both ways.
- `POST` is idempotent — blocking twice returns 201 and creates one row.
- `DELETE /me/blocks/{user}` on someone you never blocked → `404 moderation.block_not_found`.
- Blocking yourself → `422 moderation.block_self`.
- **Unblock must exist in the UI.** Put a "Blocked users" row in Profile backed
  by `GET /me/blocks`.

## 14. Realtime and push

### 14.1 Realtime

Private channel `App.Models.User.{id}`, event **`scope.updated`**.
Channel authorization goes through `/api/broadcasting/auth` and is behind the
**verified** gate — a phone-only session cannot subscribe.

```json
{ "type": "cash_payment.requested",
  "scope_type": "pair", "scope_type_value": 2, "scope_id": 10,
  "actor_id": 5,
  "entity_type": "cash_payment_request", "entity_id": 22,
  "payload": { … },
  "at": "2026-08-05T09:00:00+00:00" }
```

Broadcasts are **queued and fire after the DB transaction commits**, so a realtime
outage can never block or fail a money write — but it does mean the event can
arrive slightly after your own HTTP response. Broadcasts to non-ACTIVE recipients
are skipped entirely.

### 14.2 Event types

```
group.member_added
debt.created              debt.finalized              debt.deleted
expense.created           expense.finalized           expense.deleted
expense_bundle.created    expense_bundle.items_added  expense_bundle.finalized
borrow_request.created    borrow_request.accepted     borrow_request.declined
borrow_request.cancelled  borrow_request.funded
borrow_request.cash_handed_over
borrow_request.cash_receipt_disputed
borrow_request.cash_receipt_expired_unconfirmed
borrow_request.cash_handover_withdrawn
cash_loan_record.created
cash_payment.requested    cash_payment.confirmed
cash_payment.cancelled    cash_payment.disputed
payment.executed
```

### 14.3 Push

APNs payload mirrors the realtime event under `data`, with a generic `title`
(`"Qarz Qurs"`) and a short `body`. **All cash-loan events deliberately use the
neutral body "You have a private account update."** — amounts and counterparties
never appear on a lock screen. Do not "improve" this by rendering `payload` into
a local notification.

Push is only dispatched when `PUSH_DRIVER != null` and never to the actor who
caused the event.

### 14.4 The rule

**Treat every event and push as a refresh trigger only.** Always refetch server
state. Never rely on local optimistic state for money, and never render an
amount straight out of a broadcast payload.

---

## 15. Enums (reference — `GET /enums` is authoritative)

### 15.1 The `features` node

`GET /enums` now carries a **top-level `features` node** with every capability
that an operator can toggle at runtime. Read it on every launch and hide the
entry points it turns off.

```json
{
  "features": {
    "payments": { "direct_enabled": true },
    "obligation_consolidation": { "enabled": false }
  }
}
```

These are admin-flippable, so you cannot decide them at build time. Before this
node existed the only consolidation signal on the wire was whether
`GET /pairs/{id}/obligation-consolidations` answered `200` or `404
obligation_consolidation.disabled` — a capability read out of an error code, and
only after the first refresh had completed. **Stop inferring it from the 404.**

`payments.features.direct_enabled` still exists at its old path and still
carries the same value. It is a deprecated alias; migrate to
`features.payments.direct_enabled`. Any capability added later will appear
under `features` and nowhere else.

### 15.2 Values

```
borrow_requests.status          1=PENDING 2=DECLINED 4=AWAITING_BORROWER_RECEIPT
                                6=FUNDED 7=SETTLED 8=CANCELLED 9=DISPUTED
                                10=EXPIRED_UNCONFIRMED 11=WITHDRAWN_BY_LENDER
borrow_requests.cash_handover_status
                                2=CASH_HANDED_OVER 3=RECEIPT_CONFIRMED 6=DISPUTED
                                7=EXPIRED_UNCONFIRMED 8=WITHDRAWN_BY_LENDER

debts.mode                      1=COLLECT_ONLY 2=REPAY_EXACT
debts.status                    1=DRAFT 2=ACTIVE 3=SETTLED 4=CANCELLED
                                5=PARTIALLY_ACCEPTED 6=APPROVAL_PENDING 7=REJECTED
debts.participant_status        1=PENDING 2=FULFILLED 3=ACCEPTED 4=REJECTED

expenses.status                 1=DRAFT 2=ACTIVE 3=SETTLED 4=CLOSED
                                5=PARTIALLY_ACCEPTED 6=APPROVAL_PENDING 7=REJECTED
expenses.participant_status     1=PENDING 2=ACCEPTED 3=REJECTED
expense_bundles.status          1=DRAFT 2=ACTIVE 3=SETTLED

shared.split_type               1=EQUAL 2=CUSTOM
shared.obligations.source_type  1=DEBT 2=EXPENSE 3=EXPENSE_BUNDLE
                                4=BORROW_REQUEST 5=CONSOLIDATION
shared.obligations.status       1=OPEN 2=SETTLED 3=CLOSED
shared.obligation_consolidations.status
                                1=PENDING 2=ACCEPTED 3=REJECTED 4=CANCELLED 5=EXPIRED

payments.mode                   all | target
payments.method                 cash
payments.cash_request_status    1=PENDING 2=CONFIRMED 3=CANCELLED 4=DISPUTED 5=EXPIRED
payments.features.direct_enabled  bool   ← deprecated alias; see `features` below

features.payments.direct_enabled              bool
features.obligation_consolidation.enabled     bool

groups.status                   1=ACTIVE 2=ARCHIVED
groups.member_role              1=OWNER 2=ADMIN 3=MEMBER
groups.member_status            1=INVITED 2=ACTIVE 3=LEFT 4=REMOVED

users.status                    1=ACTIVE 2=BLOCKED 3=SUSPENDED 4=DELETED
users.identification_status     1=UNVERIFIED 2=VERIFIED

scope_type                      1=GROUP 2=PAIR
```

Not in `GET /enums` but present in payloads:

```
debts.direction                 they_owe_me | i_owe_them            (viewer-relative)
borrow_requests.kind            borrow_request | cash_loan_record
borrow_requests.initiation_type 1=BORROWER_REQUEST 2=LENDER_RECORDED_CASH
borrow_requests.loan_terms_type 1=INTEREST_FREE_PRINCIPAL_ONLY
borrow_requests.repayment.type  on_demand | fixed_date
identity verification status    1=PENDING 2=SUCCEEDED 3=FAILED 4=CANCELLED
overdue.bucket                  settled | current | 1_30 | 31_60 | 61_90
                                | 90_plus | unpaid_no_due_date
```

Moderation enums come from `GET /reports/reasons`, not `GET /enums`:

```
reports.reason          spam | harassment | hate_speech | sexual_content
                        | violence | fraud | other
reports.reportable_type debt | expense | expense_bundle | borrow_request
                        | group | user
reports.context         pair | group | profile
```

`shared.currency_code` carries 75 codes. **Zero-decimal:** UZS, JPY, KRW, VND, ISK.

---

## 16. Error-code catalogue

Localize off these. Grouped by prefix; statuses are the common case.

**Generic** — `validation_error`(422) · `unauthenticated`(401) · `forbidden`(403) ·
`resource_not_found`(404) · `http_error` · `server_error`(500)

**auth** — `phone_invalid`(422) · `otp_invalid`(422) · `otp_attempts_exceeded`(429) ·
`otp_resend_cooldown`(429) · `otp_resend_limit`(429) · `rate_limited`(429) ·
`user_inactive`(403) · `otp_delivery_failed` · `otp_delivery_unconfigured` ·
`sms_not_configured` · `sms_driver_unsafe`

**identity** — `verification_required`(403) · `name_locked`(409) · `disabled`(503) ·
`verification.already_completed` · `.code_already_used` · `.subject_mismatch` ·
`.session_mismatch` · `.session_not_found` ·
`.session_binding_missing` (all 409) ·
`profile.pinfl_conflict` · `.pinfl_already_linked` · `.existing_pinfl_missing` (409) ·
`profile.pinfl_required`(422) ·
`myid.inconsistent_profile` · `.invalid_pinfl` · `.invalid_document` ·
`.subject_missing` · `.job_missing` ·
`.invalid_data_response` · `.invalid_json_response` · `.invalid_session_response` ·
`.invalid_token_response` · `.connection_failed` · `.request_failed` (502) ·
`myid.not_configured`(503) · `fake.forbidden_in_production` · `fake.invalid_pinfl`

**amount / currency** — `amount.sub_unit_not_allowed`(422) · `amount.exceeds_max`(422) ·
`currency.amount_negative` · `currency.rate_invalid` · `currency.rate_not_available`

**pair** — `not_member`(403) · `access_denied`(403) · `debt_not_found`(404) ·
`expense_not_found`(404) · `borrow_request_not_found`(404) ·
`debt.invalid_amount` · `debt.invalid_users` · `debt.same_user` ·
`debt_already_finalized` · `expense.custom_*` · `expense.paid_by_not_member`

**debt** — `not_draft` · `not_finalized` · `invalid_state` · `only_creator_allowed` ·
`delete_has_obligations` · `obligations_locked_by_payments` ·
`participants_required` · `participants_duplicate` · `participants_include_creditor` ·
`creditor_in_participants` · `participant_not_found` · `participant_decision_closed` ·
`participant_decision_locked` · `participant_decision_invalid` ·
`participant_amount_invalid` · `participant_planned_amount_invalid` ·
`per_member_amount_invalid` · `split_type_invalid` · `finalized_amount_required` ·
`not_in_group` · `not_in_scope`

**expense** — `not_draft` · `not_finalized` · `not_settled` · `only_creator_allowed` ·
`delete_has_obligations` · `obligations_locked_by_payments` ·
`custom_share_required` · `custom_share_negative` · `custom_shares_incomplete` ·
`custom_shares_sum_mismatch` · `custom_shares_sum_mismatch_planned` ·
`paid_by_user_invalid` · `paid_by_required_for_custom_split` ·
`planned_amount_required` · `planned_amount_invalid` · `share_amount_invalid` ·
`shares_not_finalized` · `participants_*` · `participant_*` ·
`invalid_scope_type` · `not_in_group` · `not_in_scope`

**expense_bundle** — `expense_already_bundled` · `expense_obligations_already_paid` ·
`expense_not_finalized` · `expense_missing_share_amount` ·
`expense_missing_payment_data` · `expenses_not_found` · `no_expenses` ·
`no_expense_ids` · `not_editable` · `not_found` · `not_in_group` ·
`obligations_already_paid` · `only_creator_can_finalize` · `scope_not_supported`

**group** — `not_member` · `only_owner_allowed` · `owner_required` ·
`owner_cannot_leave` · `member_not_found` · `member_not_active` ·
`already_archived` · `title_required` · `user_ids_required` ·
`leave_has_open_obligations` · `leave_has_pending_financial_approvals`

**payment / obligation** — `payments.direct.disabled` ·
`payment.amount_invalid` · `payment.amount_too_small_after_conversion` ·
`payment.currency_not_supported` · `payment.multi_currency_not_supported` ·
`payment.method_required` · `payment.method_unsupported` ·
`payment.idempotency_key_invalid` · `payment.no_open_obligations` ·
`payment.nothing_to_pay` ·
`obligation.already_settled` · `obligation.not_payable` · `obligation.not_in_scope` ·
`obligation.idempotency_key_reused` · `obligation.payment_amount_invalid` ·
`obligation.payment_exceeds_remaining` · `obligation.payment_allocation_exceeds_payment` ·
`obligation.payment_not_in_scope`

**cash_payment** — `confirm.forbidden` · `confirm.invalid_state` ·
`confirm.no_allocations` · `cancel.forbidden` · `cancel.invalid_state` ·
`dispute.forbidden` · `dispute.invalid_state`

**obligation_acceptance** — `document_hash_required` · `document_hash_missing` ·
`document_hash_mismatch` · `document_already_accepted` · `source_missing`

**cash_loan** — see §11.11 (39 codes)

**obligation_consolidation** — `disabled` · `not_found` · `not_in_pair` ·
`not_pending` · `only_reviewer_can_decide` · `decision_invalid` ·
`document_hash_required` · `document_hash_mismatch` · `pending_exists` ·
`pending_cash_payment_exists` · `no_open_obligations` · `obligations_required` ·
`obligations_invalid` · `items_missing` · `amount_invalid` ·
`currency_not_supported` · `source_changed` · `source_missing` ·
`source_not_eligible` · `principal_only_cash_loan_not_supported` ·
`repay_exact_not_supported`

**moderation** — `objectionable_content`(422, arrives as a **field** error inside
`errors.<field>[0]`, not as the top-level code) · `user_blocked`(422) ·
`block_self`(422) · `block_not_found`(404) · `report_already_submitted`(409) ·
`report_rate_limited`(429)

**legal** — `acceptance_required` · `active_terms_required` · `context_invalid` ·
`current_version_required` · `document_config_invalid` · `document_hash_failed` ·
`document_hash_mismatch` · `document_version_content_changed` · `document_version_stale`

**contact / invites / user** — `contact.phone_invalid` ·
`contact.user_already_registered` · `invites.token_invalid` ·
`user.delete_has_open_obligations` · `user.delete_has_pending_financial_approvals`

---

## 17. Testing against a local/dev backend

MyID cannot run in the simulator, so the backend ships a fake driver.

Ask backend to set, in the server `.env`:

```
MYID_DRIVER=fake
AUTH_OTP_TEST_PHONES=998900000001,<your test number>
SMS_DRIVER=log          # or eskiz for a real SMS
```

Then the normal flow works end to end:

1. `POST /auth/request-otp` with an allow-listed number → **no SMS is sent**.
2. `POST /auth/verify-otp` with `111111`.
3. `POST /auth/myid/session` with any valid-shaped `pass_data` (e.g. `AD1234567`).
4. `POST …/complete` with **any string** as `code` — each distinct code yields a
   distinct verified identity, so you can mint as many test users as you need.
   Prefix it `pinfl:12345678901234` to pin an exact PINFL.

The fake driver returns `passport_expires_on: 2035-01-01` by default and
**refuses to run in production**.

Numbers **not** on the allow-list get a real SMS in dev and staging.

Postman collections: `postman/Qarz-Qurs_All_Flows.postman_collection.json` and
`postman/Qarz-Qurs_MyID_Debug.postman_collection.json`.
Flow diagrams: `docs/flow_images/` — one SVG per scenario plus
`full-journey.svg`. They encode the rule the whole API is built on: **the person
who starts a money fact never finishes it.**

---

## 18. Known gaps

| Endpoint / feature | Status |
|---|---|
| `GET /me/cash-payment-requests` | ✅ Implemented |
| `GET /activity/export.csv` | ❌ Still missing — the export button cannot work |
| Report / block (App Review 1.2) | ✅ Implemented — §13.7, §13.8 |
| **Blocked-text masking — four known leaks** | ❌ See §13.8.1. Until those rows clear, **do not assume a payload that lacks `content_hidden` is clean.** |
| Retry hints on 429 (`auth.rate_limited`, `moderation.report_rate_limited`) | ✅ Fixed — §1.4 |
| Runtime feature flags on `/enums` | ✅ Fixed — §15.1 |
| `POST /me/devices/register` behind the MyID gate | ✅ Fixed — now phone-authenticated, §2.6 |
| Overdue acceptance hash rotating at UTC midnight | ❌ Still rotates. Keep refetch-and-retry on `409 obligation_acceptance.document_hash_mismatch`. |
| `ru` cash-loan acceptance document | ❌ `uz` and `en` only; anything else silently normalises to `uz`. Send `X-Locale: en` for Russian users and disclose it. |
| Localized **obligation** acceptance document | ❌ Not localized at all — every debt/expense is signed in English, for every user. |
| Cancel/void an **active** debt | ❌ `CANCELLED(4)` exists in the enum but is never set. Delete only works on an un-finalized draft you created. |
| A `DISPUTED` participant state on debts/expenses | ❌ Not modelled |
| Creditor-side "record received" | ❌ Only the debtor can initiate a payment |
| Name-only / offline participants | ❌ Every counterparty must be a registered, MyID-verified user |
| Deferred-identity / guest tier | ❌ Not planned for MVP |
| Cash-payment-request expiry sweep | ❌ `expires_at` is never set and nothing sweeps it. PENDING rows stay PENDING. |
| Non-UZS cash loans | ❌ UZS only, by design |
| Interest / fees / penalties on loans | ❌ Prohibited by design; the fields are rejected |

---

## 19. Contract rules

1. **Never hardcode enum values.** Read `GET /enums`.
2. **Localize off `code`, never off `message`.**
3. **Money is always a decimal string with 2 places.** UZS is whole som.
4. **Render debt direction from `direction`**, never from `creator_id`.
5. **Send the acceptance hash from the response you actually displayed** — never
   a cached one, and never one rendered under a different `X-Locale`.
6. **Render acceptance document text verbatim.** Do not translate it yourself.
7. **`POST /pay` is not a payment.** It requests a confirmation. Label the button so.
8. **Every cash-loan command needs a fresh `Idempotency-Key` UUID** — and a retry
   of the *same* logical action must reuse the *same* key.
9. **Drive cash-loan UI from `available_actions` / `action_document` / `state`**,
   not from your own state machine.
10. **Swap the token the instant MyID completes.** The old one is already dead.
11. **Refetch after every realtime event and every push.** Never render money
    from a broadcast payload.
12. **Gate the UI on `identification.requires_identification`**, and handle it
    flipping back to `true` mid-session (passport expiry, suspension).
13. **Never print `"[content_hidden_blocked]"`.** Render `content_hidden` /
    `is_blocked` through a localized string.
14. **A block hides words, never money.** Keep blocked pair rows reachable so
    outstanding obligations can still be settled.
