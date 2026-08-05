# Backend asks — iOS, 2026-08-05

Against `dev` @ `f12525a`. The iOS client is now fully integrated against this
contract; everything below is either a decision only you can make, or a
server-side fix the client is currently working around.

Ordered by what it costs to leave alone. Line numbers are from the commit above.

---

## 1. A Russian speaker signs an agreement they may not be able to read

**This is the only item here that is a legal question rather than an engineering one.**

`BuildCashLoanAcceptanceDocumentAction.php:333-372` ships two presentations, `en`
and `uz`. `normalizeLocale` (`:466-471`) folds everything else to `uz` without
saying so, so `X-Locale: ru` returns an Uzbek document — and `content_hash` is
computed over that text, so the signature the user gives is a signature on it.

Roughly half this market reads Russian first.

**What the app does now:** sends `X-Locale: en` for Russian users, matching the
fallback order the transport already uses elsewhere, and shows a line on the
signing sheet saying the agreement is available only in Uzbek and English and is
being shown in English. That is the least-bad client-side option; it is not a fix.

**Ask:** ship a `ru` presentation, or tell us `en` is the intended fallback and
we will keep the current behaviour. If a `ru` variant ships, no client change is
needed — the app already sends the locale and echoes back whatever hash comes
with the document it displayed.

---

## 2. The acceptance hash rotates at midnight for anything overdue

`BuildObligationAcceptanceDocumentAction.php:169` puts the `overdue` block inside
the hashed payload, and `OverdueBucket.php:40` derives `days_overdue` from
`now()`. So for any past-due obligation the digest changes at server UTC midnight
— 05:00 Asia/Tashkent — and a client holding yesterday's document reliably gets
`409 obligation_acceptance.document_hash_mismatch` the next morning.

**What the app does now:** on that code, refetches the detail and lets the user
tap again. It works, but it means a user who opened a screen the previous evening
gets one silent failure before it does.

**Ask:** can the volatile `overdue` block move outside the canonicalized payload?
It is presentation, not terms — nothing in it changes what is being agreed to.

---

## 3. The OTP limiter drops `Retry-After` (one line)

`AppServiceProvider.php:66-71` — the `auth-otp` limiter's response closure takes
no parameters, so Laravel's `$headers` is discarded and the body carries no
`retry_after`. `bootstrap/app.php:130-134` does this correctly for the general
limiter, which is why every other 429 in the app counts down properly.

Effect: on a shared carrier NAT the client cannot show a countdown, so both OTP
buttons stay live and inviting for up to a minute of guaranteed refusals.

```php
static fn (Request $request, array $headers) => response()->json([
    'message' => '…', 'code' => 'auth.rate_limited',
], 429)->withHeaders($headers)
```

**What the app does now:** falls back to an assumed 60s cooldown when a 429
arrives with no hint. That guess is wrong whenever the real window differs.

---

## 4. `/enums` publishes no `features` node

`OBLIGATION_CONSOLIDATION_ENABLED` is admin-togglable at runtime
(`config/admin.php:81-84`), but `GetEnumsAction.php:37-93` reflects nothing about
it. The only capability on the wire is `payments.features.direct_enabled`.

So when an operator turns consolidation on, the client cannot find out.

**What the app does now:** infers it from whether
`GET /pairs/{id}/obligation-consolidations` answers 200 or 404
`obligation_consolidation.disabled` — a call it already makes on every refresh.
That works, but it means the entry point is hidden until the first refresh
completes, and it reads a feature flag out of an error code.

**Ask:** add it beside `payments.features.direct_enabled`. Any future flag will
have the same problem.

---

## 5. `cash_payment_requests.expires_at` is never written

Nothing populates it and no scheduler sweeps it —
`ListUserCashPaymentRequestsAction.php:14-19` says so in prose. A PENDING request
is therefore actionable forever and keeps its obligation reserved
(`PreviewPayCoreAction.php:322-328`).

**What the app did:** guessed a 24-hour window client-side, which deleted live
rows — a receiver who did not open the app for a day lost the only confirm path
while the money stayed reserved. **That guess is now removed**; the client treats
a PENDING row as valid indefinitely and honours `expires_at` only if it is ever
populated.

**Ask:** confirm indefinite is intended, or ship an expiry and a sweep. Either is
fine; the client handles both. What it cannot do is guess.

---

## 6. `/me/devices/register` behind `identity.verified`

`routes/api.php:154-157`. Push registration therefore cannot happen until MyID
completes, and any earlier attempt 403s.

**What the app does now:** waits for onboarding to finish before configuring push
at all. This also fixed a real problem on our side — the iOS permission prompt
was appearing over a restored MyID screen with no rationale, and iOS asks once
per install, so a reflexive "Don't Allow" killed push permanently.

**Ask (low priority):** would `identity.session` or plain `auth:sanctum` be
acceptable? A device token is not a money fact, and registering earlier would let
us ask for permission at a better moment. We are not blocked either way.

---

## 7. Two smaller ones

**`idempotent_replay` placement is asymmetric.** Top-level sibling of `data` on
the eight cash-loan commands, inside `data` on `/pay`
(`ExecutePayController.php:67`). We handle both; flagging in case one is a slip.

**APNs sets `content-available: 1` on alert pushes** (`ApnsPushGateway.php:65-72`),
so a foregrounded app receives every event twice — once via `willPresent`, once
via `didReceiveRemoteNotification` — with byte-identical `data`. We now dedup the
two channels separately. Is the background-fetch wake intentional alongside
`apns-push-type: alert`?

---

## 8. One question we cannot answer from the code

`identity.verification.session_binding_missing`
(`CompleteMyIdVerificationAction.php:505-511`) and
`identity.profile.existing_pinfl_missing` (`:542-551`) are both unreachable for
rows this backend creates — the guards that would produce them run after the
checks that prevent them.

**Do pre-binding or null-PINFL rows exist in production from an earlier schema?**
We have shipped copy for both on the assumption they do. If they do not, the copy
is harmless but the codes can be dropped.

---

## Doc corrections

Not blocking, but the handoff and the code disagree in five places. The PHP is
right in all five:

| Doc | Says | Actually |
|---|---|---|
| `04_ENV_REFERENCE.md:34` | `SMS_DRIVER` defaults to `null` | `config/services.php:38-43` defaults it to `eskiz` |
| Handoff §2.5 | Failed MyID completion returns 200 with only `verification` | Unreachable — `FAILED`/`CANCELLED` are never assigned anywhere in `app/`; every failure exits by throwing |
| Handoff §1.1 | `X-Device-ID` / `X-App-Version` are recorded into acceptance evidence | Only the cash-loan controllers read those headers; the participant-decision and legal-acceptance controllers read the body only, with no header fallback |
| Handoff §11.4 | `cash_loan.review_not_found` is a 403/409/422 | It is a **404** (`CreatePairCashLoanRecordAction.php:111`) |
| Handoff §11.7 | Groups the identity 409s as uniformly "new session" | `session_not_closed` means wait and re-run the SDK; treating it like the others throws away a live session |
