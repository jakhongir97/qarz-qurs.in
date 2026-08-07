# Backend: everything on your side before build 49 ships — 2026-08-07

> **STATUS, end of day 2026-08-07: P0-1 and P0-2 are DEPLOYED and verified
> against production** — `/reports/reasons`, `/me/blocks` and
> `/me/cash-payment-requests` all answer 401 (routes live), and
> `/legal/required?context=auth` serves `2026-08-05` with the zero-tolerance
> clause. The P0 sections below stand as the record of what was asked and how
> it was verified. **The one item still open is P1: the review-scoped MyID
> bypass**, plus the standing list at the bottom.

Audience: the wepay backend developer. Companion to
`2026-08-06-backend-contract-delta.md`; this supersedes nothing — it collects
every backend-side item the 2026-08-07 pre-ship audit left standing, in
priority order, with the verification commands the submission gates will run.

The iOS side is done: build 49 carries all five guideline 1.2 precautions, the
cash-loan rewrite, and the audit fixes. Apple rejected build 47 on 2.3.6 + 1.2;
resubmitting against an undeployed production would re-fail 1.2 mechanically —
which is why the two P0 deploys below were the blockers.

---

## P0-1 — Deploy the moderation series to production

**Status on 2026-08-07, live probes against `https://qarz-qurs.uz/api`:**

| Path | Prod | Dev |
|---|---|---|
| `GET /reports/reasons` | **404** | 401 |
| `GET /me/blocks` | **404** | 401 |
| `POST /reports` | **404** | 401 |
| `GET /me` (control) | 401 | 401 |

404 with a 401 control on the same host means the routes are not in prod's
route table at all. They exist only in the `dev` moderation series:

- `e152ec2` — feat(moderation): content reports, user blocks and text screening
- `605c53c` — fix(moderation): close the filter's false positives and the block's leaks
- `6a8179d` — fix(moderation): anchor every match to a word boundary
- `94a45d0` — fix(api): ungate the 1.2 safety controls and terms acceptance

**Deploy `dev` at `94a45d0` (current head as of 2026-08-07 09:16) or later —
re-verify the head hash at deploy time; this branch has moved twice today.**
The last commit matters as much as the first three: it moves `/reports*`,
`/me/blocks*` and `POST /legal/acceptances` down to plain `auth:sanctum` and
fixes the `content_hidden` over-raise (see the resolved section below), and
the 401-probes cannot tell `f712d6b` from `94a45d0` — both answer 401 — so
the revision has to be right at deploy time, not discovered by the gate.
Anything at or before `7d7e9f7` — the revision the old submission checklist
pinned — ships a backend where every Report tap errors and every Block visibly
rolls back after its optimistic hide. Run migrations: the reports/blocks
tables are new.

**Verify after deploy (unauthenticated — 401 proves the route exists):**

```bash
curl -s -o /dev/null -w "%{http_code}\n" https://qarz-qurs.uz/api/reports/reasons   # must be 401, not 404
```

```bash
curl -s -o /dev/null -w "%{http_code}\n" https://qarz-qurs.uz/api/me/blocks   # must be 401, not 404
```

Then with any verified session token: `GET /reports/reasons` → 200 reason
list, `GET /me/blocks` → 200, one end-to-end `POST /reports`, one block +
unblock. Confirm the Slack alert fires on the report.

## P0-0 — MyID failed on production and signed the user out — RESOLVED 2026-08-07

**Status: fixed on both sides, verified working end to end on production.**
The backend corrected its MyID configuration and the client no longer converts
an upstream 401 into a logout (shipped in build 50). Kept here in full because
the failure mode is not obvious and will recur if the credentials rotate or the
provider token cache goes stale — the two backend hardening items (b) and (c)
below are still worth landing so the next occurrence self-heals instead of
signing everybody out.

**Symptom, reported from a Release build:** MyID worked against dev, but on
production the app threw the user back to the phone/OTP screen instead of
completing verification. Dev never showed it.

**Mechanism, traced end to end:**

1. Our server calls MyID. Every credential problem OUR SERVER has with MyID —
   wrong/unprovisioned `MYID_CLIENT_ID`/`MYID_CLIENT_SECRET`, or a stale cached
   provider token — is answered by MyID with **401** (confirmed by probing
   `api.myid.uz` directly: `{"detail":"Incorrect client_id or client_secret"}`).
2. `MyIdGateway` re-emits any sub-500 upstream status **verbatim**
   (`status: $response->status() >= 500 ? 502 : $response->status()`), so our
   API answers the app **401**.
3. The iOS client read a bare 401 as "this user's bearer is dead", cleared the
   Keychain and reset onboarding to the phone screen.

So the user was signed out because a third party rejected credentials **the user
does not own and cannot fix** — and the failing step displayed nothing at all.

**Three fixes; ship all three.**

**(a) Ops — the actual root cause.** Provision the production MyID credentials
issued for `api.myid.uz` (`MYID_CLIENT_ID`, `MYID_CLIENT_SECRET`,
`MYID_CLIENT_HASH_ID`, `MYID_CLIENT_HASH`) with `MYID_ENVIRONMENT=production`
and `MYID_DRIVER=myid`. Note the default when `MYID_DRIVER` is unset is `null`,
which throws 503 `identity.disabled` — and `fake` refuses to run in production
at all. Confirm which is live with:
```bash
php artisan tinker --execute="dump(config('services.myid.driver'), config('services.myid.environment'), config('services.myid.base_url'), substr((string)config('services.myid.client_id'),0,6));"
```

**(b) Backend — stop laundering the provider's auth failure as ours.** In
`MyIdGateway`, fold upstream 401/403 into 502. A 401 on this API must mean "the
caller's bearer is dead" and nothing else, or every client is forced to guess:
```php
status: $response->status() >= 500 || in_array($response->status(), [401, 403], true)
    ? 502 : $response->status(),
```

**(c) Backend — bust the cached provider token on a downstream 401.**
`MyIdGateway::accessToken` caches the provider token for `expires_in - 60` and
never invalidates it, so one stale token 401s **every user** for the whole TTL
with no self-recovery. Add `Cache::forget($cacheKey)` and retry once.

**Already shipped on our side (build 49):** the client no longer treats a 401
that carries a non-`unauthenticated` code as a session expiry — it surfaces the
server's code on the step that failed instead. That stops the wrongful logout
and makes the next occurrence diagnosable, but it does **not** make MyID work;
(a) is still required.

**The diagnostic that settles which trigger it is** — the rows are already on
disk, no reproduction needed:
```sql
SELECT id, response_type, endpoint, http_status, received_at, response_payload
FROM my_id_responses ORDER BY id DESC LIMIT 30;
```
`access_token_failed` + 401 on `/api/v1/auth/clients/access-token` → credentials
(a). `session_failed` / `verification_data_failed` + 401 → stale cached token (c).

## P0-2 — Sync the legal terms document on production

Production `GET /legal/required?context=auth` still serves version
**`2026-05-02`**, whose body contains no objectionable-content section at all.
Apple's precaution 1 requires terms with a zero-tolerance clause, and the app
always prefers the server document over its bundled copy when the endpoint
answers — so on the reviewer's network the clause-free 2026-05-02 text is
exactly what gets read and filmed, regardless of what the binary bundles.

Dev already serves **`2026-08-05`** with the "Objectionable content and abusive
behaviour" section. Deploy the current `config/legal.php` and run the legal
document sync so prod matches.

**Verify:**

```bash
curl -s "https://qarz-qurs.uz/api/legal/required?context=auth" | python3 -c "import json,sys; d=json.load(sys.stdin); docs=d['data']['required_documents']; print(docs[0]['version']); print('clause:', any('objection' in (str(x.get('body') or '') + ' ' + ' '.join(x.get('summary') or [])).lower() for x in docs))"
```

Expected: `2026-08-05` and `clause: True`.

---

## P1 — The reviewer's path to the 1.2 surfaces: one ask still open

`94a45d0` already did the route half of this, and did it right — thank you.
`/reports/reasons`, `POST /reports`, the three `/me/blocks` routes and
`POST /legal/acceptances` are now plain `auth:sanctum`, so once P0-1 deploys, a
phone-only session can report, block, accept terms, and respond to the pushes
it receives. That closes what earlier drafts tracked as three separate asks
(gated safety controls, gated terms acceptance, UGC pushes with no recourse).

**What remains open — decide before the review notes are written:** UGC
*reads* are still (correctly) behind `identity.verified`, and an Apple
reviewer cannot pass MyID — no Uzbek passport, no liveness. Without help, the
reviewer signs in phone-only, sees empty Chats/Home/Activity, and never
reaches a screen that *shows* the report/block controls working on content.
We need **a review-scoped identity bypass**: an allowlisted review account
whose MyID step auto-passes (mirror of the OTP allowlist you already run),
with credentials we can put in the App Review notes. The physical-device demo
video helps, but Apple explicitly asked to exercise the controls; a reviewer
locked out of every content surface is a rejection risk we should not carry.

---

## Resolved on `dev` by `94a45d0` — recorded so nobody re-asks

**`content_hidden` over-raise on consolidation rows.** The presenter now
raises the flag only when something was really masked, and publishes
`masked_fields` alongside it — the exact per-field shape we wanted. Note the
client KEEPS its own guard for consolidation rows (the row-level boolean still
covers both authors' fields, so a genuinely masked `rejection_reason` would
still flag a row whose `title` belongs to the reader); we may adopt
`masked_fields` client-side in a later build. Nothing further needed from you.

## P2 — FYI: unknown enum values no longer kill the client

Build 49 degrades unrecognized status/enum values to a neutral render (no
pill, no actions) instead of failing the row or the screen. The announced
`DISPUTED` participant state can therefore ship without stranding old builds.
This does not relax §19.1 — `/enums` remains the source of states and new
values should still land there first.

---

## Standing items, carried forward (unchanged from the 2026-08-06 delta)

Still open, none client-fixable:

1. **The obligation acceptance document is not localized** — every debt/expense
   is signed in English for every user. This is the open **legal call**: ship
   uz/ru documents server-side (removes the client's translated-prose
   workaround and the §19-rule-6 conflict entirely), or legal signs off that
   displayed prose may be a translation of the hashed text. Cash-loan documents
   are already server-localized — except **no `ru` cash-loan acceptance
   document exists** yet.
2. The overdue acceptance hash still rotates at UTC midnight (a document open
   across midnight fails `accepted_document_hash` on submit).
3. `GET /activity/export.csv` does not exist (client exports locally; the gate
   was removed from the submission checklist, so this is quality-of-life).
4. No cancel/void for an **active** debt; `CANCELLED(4)` is never set.
5. No creditor-side "record received" command.
6. `cash_payment_requests.expires_at` is never written and nothing sweeps it.
7. `GET /me/cash-payment-requests` — resolved in `dev` since `6b42a6e`
   (2026-07-29), and the client already ships the inbox as `.serverListed`
   against it. Carried here only so the P0-1 production deploy is known to
   include it: without that route live, a group-scope receiver cannot confirm
   cash at all.
8. **Handoff doc fix (one line):** §13.4 still says `POST /me/devices/register`
   is behind the MyID gate; §0.0 ask 6, §2.6 and §18 all say it is
   phone-authenticated. iOS follows the three concurring sections — correct
   §13.4 in the next doc revision.

---

## The morning-of-upload checklist (what iOS will run)

```bash
curl -s -o /dev/null -w "reports/reasons %{http_code}\n" https://qarz-qurs.uz/api/reports/reasons; curl -s -o /dev/null -w "me/blocks %{http_code}\n" https://qarz-qurs.uz/api/me/blocks; curl -s "https://qarz-qurs.uz/api/legal/required?context=auth" | head -c 400
```

Pass = two 401s and a `2026-08-05` document with the zero-tolerance clause.
Anything else and the upload waits. After that: one authenticated report, one
block/unblock, one cash handover confirm — on production, from a TestFlight
build, before the binary goes to review.
