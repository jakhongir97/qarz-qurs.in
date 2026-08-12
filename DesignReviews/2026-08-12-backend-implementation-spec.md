# Qarz-Qurs backend implementation spec — road to ≥4.0

_2026-08-12 · target tree: wepay `origin/dev` @ `f7f1a1e` · companion doc: [iOS implementation spec](2026-08-12-ios-implementation-spec.md) · source study: [road to 5★](2026-08-12-road-to-5-stars.md)_

## §0 Authority, scope, goal

- **This document is the single authority for every wire contract it defines.** The iOS spec mirrors
  field tables for convenience; on any discrepancy, THIS document wins, and the discrepancy is a bug
  in the iOS doc to be fixed there — not negotiated in code. No section of this doc restates a rule
  another section owns; every rule has exactly one home, cross-referenced by §number. (The 2026-08-11
  handoff contradicted itself in four places because stale sections were never rewritten. This doc's
  rule: **when you change a contract, delete the old text — never append a correction.**)
- **Scope** = the full backend half of the road-to-5★ plan: milestones M0–M4 below (Phase 0, Phase 1,
  the Phase 1.5 sweeteners, Phase 2 minus the Android client). Android itself is a business decision
  and NOT in scope; §15 contains the two cheap preparations that unblock it later.
- **Goal**: with both specs implemented end-to-end, the 222-persona panel projects **≈4.0 panel mean
  and ≈4.5–4.7 visible listing** (P2 trajectory 3.99 + sweetener conversions). The measured claims per
  work package cite the study.
- **The standing gate (never waived): no client build is submitted to App Store review before the
  backend it was built against is verified live on prod by the §2.2 probe script.** This trap has
  fired twice (build 40 auth, build 50 pay wire).

## §1 Conventions (owned here, referenced everywhere)

1. **Auth tiers.** Two sanctum abilities exist: `phoneOnly` (minted at
   `VerifyPhoneOtpController.php:38`) and `identityVerified` (minted at
   `CompleteMyIdAuthController.php:108`). Reads are mounted OUTSIDE the `identity.verified` group
   (`routes/api.php:202-288`); writes inside it (`:291`, enforced by
   `EnsureIdentityVerified.php:26-33` → 403 `identity.verification_required`). Every NEW route in
   this doc states its tier explicitly. `/users` search and `/contacts*` stay `identityVerified`
   (anti-enumeration rationale at `routes/api.php:211-215`; mounted inside the gate at `:297-304`)
   — nothing in this doc changes that.
2. **Idempotency.** `Idempotency-Key` is a HEADER on the cash-loan commands and on every NEW route
   this doc adds. **`POST /pay` is the standing exception and stays as shipped:** it takes
   `idempotency_key` in the BODY (uuid, `PayRequest.php:78`), per-user global — one key names one
   logical request for that user regardless of filters — and replays the stored result without
   comparing payloads (`ExecutePayCoreAction.php:48-55`). Migrating /pay is out of scope. All NEW
   mutating POST routes in this doc (§3, §4, §6, §7, §9 — §5.2's `/remind` is deliberately
   excluded: throttled 1/24h and replay-safe by construction) MUST accept the `Idempotency-Key`
   header with the CASH-LOAN discipline, which requires storing a payload fingerprint per keyed
   mutation: same key + same payload → replay the original response; same key + different payload →
   409 with a per-domain code (`ledger.idempotency_key_reused`, `receipt.idempotency_key_reused`,
   `message.idempotency_key_reused`).
3. **Locale.** `X-Locale` accepts `uz | ru | en` today; §12 adds `uz-Cyrl`. Rule inherited from the
   ru→en trap: **the server NEVER silently folds a locale for a document a user signs** — if a
   localized acceptance/agreement variant does not exist, serve the declared fallback AND include
   `display_locale` in the payload (the field that already exists for exactly this across acceptance
   docs, cash-loan docs, `AgreementHtmlRenderer.php:126` and expense-review redeem — do NOT mint a
   second field) so the client can display the mismatch honestly.
4. **Error envelope.** All new errors use the existing dot-namespaced code style
   (`ledger.*`, `receipt.*`, `message.*`, `attachment.*`, `group.*`). Never reuse an existing code
   for a new meaning. New codes introduced by this doc are listed in the section that owns them.
5. **Enums.** New status enums are integers with explicitly reserved meanings, documented here, and
   MUST be treated as forward-compatible by clients (unknown → decode to nil, never throw). Never
   renumber; never reuse a retired value.
6. **Pagination.** Every NEW list route ships keyset pagination from day one: `?limit=` (≤100,
   default 50) + `?before_id=`, ordered `id DESC`, response carries `"has_more": bool` and
   `"total_count": int` where the count is cheap. No offset pagination anywhere. (The 200-row
   silent cap on `/me/balances` is the counter-example this rule exists to prevent; §14 fixes it.)
7. **Pushes.** All new push types ride the existing pipeline (`BroadcastScopeUpdateAction` →
   `SendScopePushNotificationJob`). §5.3 makes ALL pushes localized; every new push type defined in
   this doc MUST launch localized from day one (uz/ru/en; uz-Cyrl after §12).
8. **Money.** Every NEW contract this doc defines carries integer minor units (`amount_minor`),
   currency ISO-4217. **Standing exceptions that stay as shipped:** `POST /pay` takes `amount` as a
   major-unit decimal string (`PayRequest.php:56`, converted via `Money::toMinor` at `:122`) and
   existing responses render major-unit decimal strings via `Money::fromMinor` ("50000.00") — never
   copy those rules into new routes, and never "fix" them in old ones under this spec. Any figure in
   a signed/attested document uses exact minor-unit rendering (the client's
   `MoneyCodec.exactCurrencyString` contract) — no rounding for display.
9. **Migrations** are additive-only in M0–M3 (new tables, new nullable columns). Nothing in this doc
   drops or renames an existing column.

---

## §2 M0 — Ship gate (week 1)

### §2.1 Deploy `origin/dev` to production  _(P0.1 — the −0.37★ item)_

Deploy head ≥ `f7f1a1e` (re-verify head at deploy time). The load-bearing spans past the verified
`94a45d0` prod deploy: `140c216`+`b55bb7f`+`f7aa8ec`+`6ec1bc4` (pay rewrite), `c9ce590`+`cc0915b`+
`c30318c` (`GET /agreements`), `1928d44` (uz/ru/en acceptance documents), `35e6663`+`1852746`
(forgive), `608174d` (debt close), `872ae29`+`c0e3ee5`+`841c4ed` (expense reviews), `555f63d`
(MyID-optional reads).

Run, in order:
1. `php artisan migrate` — exactly 4 new migrations:
   `2026_08_10_000100_align_debt_participant_status_with_expenses`,
   `2026_08_10_000200_create_expense_reviews_table`,
   `2026_08_11_000100_add_creation_document_to_expenses`,
   `2026_08_11_000200_create_document_links_table`. (The two edited `2026_01_24` migrations are
   comment-only; they MUST NOT be re-run.)
2. `php artisan config:cache` (new `config/expenses.php`).
3. Restart the scheduler worker (new `expenses:purge-expired-expense-reviews`: command defined at
   `routes/console.php:35-46`, its HOURLY schedule at `:56-58` — the deploy step depends on both).

### §2.2 The probe script — a permanent submission gate

Unauthenticated curls against `https://qarz-qurs.uz`; expected transitions (today → after deploy):

| Probe | Today | Required |
|---|---|---|
| `GET /api/agreements` | 404 | **401** |
| `POST /api/obligations/1/forgive` | 404 | **401** |
| `POST /api/pairs/1/debts/1/close` | 404 | **401** |
| `POST /api/groups/1/debts/1/close` | 404 | **401** |
| `POST /api/pairs/1/expenses/review` | 405 | **401** |
| `POST /api/groups/1/expenses/review` | 405 | **401** |
| `POST /api/pairs/1/pay` (deleted route) | 401 | **404** |
| `POST /api/pairs/1/pay/preview` | 401 | **404** |
| `POST /api/groups/1/pay` | 401 | **404** |
| `POST /api/groups/1/pay/preview` | 401 | **404** |
| Controls: `POST /api/pay`, `POST /api/pay/preview`, `GET /api/me`, `GET /api/me/balances` | 401 | 401 |

The four **negative** probes are the fingerprint that proves the pay rewrite deployed — `POST /pay`
answers 401 both before and after and proves nothing. Two things probes cannot prove, verified once
per release from a TestFlight build on prod: one authenticated `POST /pay` (body contract), and one
phone-only token getting **200, not 403**, on `GET /me/balances` (read-ungate).

### §2.3 `created_at` on balances  _(P0.2 / ACT-1 — 16 personas' binding wall, two runs unchanged)_

`app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php`: add `o.created_at` to the
`selectRaw` (~:123-164) and
`'created_at' => CarbonImmutable::parse((string) $row->created_at)->utc()->toIso8601String()` to the
item array (~:227-254). **Not a bare string cast** — `$row` is a raw stdClass from
`selectRaw()->get()`, so the cast yields `"2026-08-12 10:00:00"` (no zone, space separator), which
strict ISO-8601 decoders reject and silently reproduces the exact "Nomaʼlum sana" bug this item
fixes. (`due_date` at `:231` survives the bare cast only because it is date-only.) ISO-8601 UTC,
non-nullable. Acceptance: no Activity row can render "Nomaʼlum sana" for lack of a date.

### §2.4 Support page in Cyrillic Uzbek  _(P0.6)_

Add `lang/uz-Cyrl/support.php` (reviewed transliteration of `lang/uz/support.php`), extend the
locale allowlist in `ShowSupportPageController.php` (~:24 `abort_unless`), add the link to the
layout's locale switcher (`resources/views/legal/layout.blade.php:37`). No iOS change.

---

## §3 M1 — Personal ledger (placeholder counterparty)  _(P1.1 — the plan's largest single lift)_

**Why:** 77 personas' binding wall (`FIT-01`/`DEBT-1`); Aziza's stated five-star price is verbatim
"let me write a name and an amount with no MyID". Cut 1 (record/list/settle/void) delivers that
sentence alone; Cut 2 (claim) is staged separately and MUST NOT block Cut 1.

**Policy sign-off required before coding starts:** these routes mount OUTSIDE `identity.verified`,
reversing the stated KYC boundary at `routes/api.php:207-213`. Defense: a one-sided note creates no
obligation for anyone else — it is the user's private notebook. Product + legal sign the sentence
"an unclaimed ledger entry is not an obligation and creates no liability for the named party."

### §3.1 Schema — `personal_ledger_entries`

| column | type | rules |
|---|---|---|
| `id` | bigint pk | |
| `owner_id` | fk users, indexed | the notebook's owner; only visibility principal in Cut 1 |
| `counterparty_name` | string(120) | required, non-empty trimmed |
| `counterparty_phone` | string(20) nullable | E.164 normalized at write (§11 normalizer); NOT validated against users |
| `direction` | tinyint | 1 = THEY_OWE_ME, 2 = I_OWE_THEM |
| `amount_minor` | bigint > 0 | |
| `currency` | char(3) | same allowlist as debts |
| `settled_minor` | bigint ≥ 0, default 0 | ≤ `amount_minor` |
| `due_date` | date nullable | |
| `note` | string(500) nullable | |
| `status` | tinyint | 1 UNCONFIRMED · 2 CLAIM_PENDING · 3 CONVERTED · 4 SETTLED · 5 VOID |
| `converted_obligation_ref` | string nullable | set only by §3.4 conversion |
| `created_at` / `updated_at` | | |

Status semantics: 1 is the living entry. 4 is terminal-by-payment (`settled_minor == amount_minor`).
5 is terminal-by-cancellation. 2 and 3 belong to Cut 2 and MUST NOT be emitted before it ships.

### §3.2 Routes — Cut 1 (all `auth:sanctum` phone-only tier, mounted OUTSIDE `identity.verified`)

| Route | Contract |
|---|---|
| `POST /me/ledger-entries` | body: `counterparty_name`, `counterparty_phone?`, `direction`, `amount_minor`, `currency`, `due_date?`, `note?`. `Idempotency-Key` per §1.2. → 201 full entry |
| `GET /me/ledger-entries` | `?status=` (csv of ints) `?limit=&before_id=` per §1.6. → `{items, has_more, total_count}` |
| `GET /me/ledger-entries/{id}` | → entry |
| `PATCH /me/ledger-entries/{id}` | any §3.1 writable field; allowed only in status 1; else 409 `ledger.not_editable` |
| `POST /me/ledger-entries/{id}/settle` | body: `amount_minor?` (default: remaining). Increments `settled_minor`; full → status 4. Over-settle → 422 `ledger.settle_exceeds_amount`. Idempotency-Key required |
| `POST /me/ledger-entries/{id}/void` | status 1 → 5; else 409 `ledger.not_voidable` |

Authorization: `owner_id == actor` on every route, else 404 (not 403 — entries are private).
New error codes: `ledger.not_editable`, `ledger.not_voidable`, `ledger.settle_exceeds_amount`,
`ledger.entry_terminal`.

**Explicitly NOT in Cut 1:** no push to anyone, no visibility to the named party, no matching. The
named party's phone never learns the entry exists.

### §3.3 Cut 2 — claim flow (feature-flagged `ledger_claims`, default OFF)

- On registration (OTP verify), match `users.phone` against `counterparty_phone` of status-1 entries.
  A match is a **hint, not an identity** (numbers are re-issued in UZ). Matched entries become
  status 2 CLAIM_PENDING and the OWNER is notified (push type `ledger_match`, §1.7). The claimant
  sees pending claims via `GET /me/ledger-claims` — **only after MyID verification** (claims lead to
  legal obligations; tier `identityVerified`).
- `POST /me/ledger-claims/{id}/accept` → drives the EXISTING pair-debt create + acceptance-document
  flow (`routes/api.php:398` family) with the ledger entry's terms; on completion entry → status 3,
  `converted_obligation_ref` set. `POST /me/ledger-claims/{id}/decline` → entry back to status 1,
  owner notified (push `ledger_claim_declined`), that user never matched again for that entry.
- **Never auto-convert. Claiming is opt-in for the claimant; the owner's assertion is never shown as
  an obligation.** The claim card MUST route through the existing report/block endpoints (already
  least-gated) — a fresh registrant seeing "you owe me 500k" is a harassment surface, and Report is
  the answer the UGC review demands.
- Name-only entries (no phone) are never auto-matched; manual link ships only with conversion UI.

### §3.4 Interactions

Ledger entries appear in NO existing aggregate: not `/me/balances`, not pair history, not agreements.
(The iOS spec §4 merges them client-side into Home/Activity displays with an "unconfirmed" marker.)
Rationale: `/me/balances` rows are two-sided obligations; mixing one-sided notes into a signed-money
endpoint poisons its meaning.

**Acceptance (Cut 1):** a phone-only user (no MyID, no passport form — the iOS §2.1 skip; client in
iOS §4) can create, list,
partially settle, fully settle, void, and edit entries; a second user never sees anything; all six
routes idempotent-replay correctly; keyset pagination stable under concurrent inserts.

---

## §4 M2 — Received-cash receipts (creditor records repayment)  _(P1.2 / FLOW-01's missing half — 30 personas)_

**Why:** every collector — shopkeeper, landlord, treasurer — is the party being PAID, and today only
the payer can start settlement (`BuildPaySelectionAction.php:19-24,32-59` constructs
`PaySelection(payerId: $actorId)`).

### §4.1 Model — `cash_receipt_requests` (mirror of `CashPaymentRequest` with flipped roles)

`receiver_id` (= actor/creditor), `payer_id` (= debtor), `amount_minor`, `currency`, allocation to
obligations (same allocation mechanics as `ExecutePayCoreAction.php:228-241` builds), `status`
tinyint: 1 PENDING · 2 CONFIRMED · 3 DISPUTED · 4 AUTO_FINALIZED, `expires_at` = created + 72h.
**These status integers deliberately do NOT match `CashPaymentRequestStatusEnum` (there, 3=CANCELLED,
4=DISPUTED, 5=EXPIRED) — this is a new enum; never copy values across the two models.** There is
intentionally no recorder-side cancel: the payer's dispute is the only exit from PENDING before
expiry.

### §4.2 Routes (tier `identityVerified` — this touches real obligations)

| Route | Contract |
|---|---|
| `POST /receipts` | body: `counterparty_user_id` (required) + the optional five filters as in `/pay`'s body, plus `amount_minor` (integer minor units). **Deliberate divergence from `/pay`: `/receipts` takes `amount_minor`, NOT `/pay`'s major-unit decimal `amount` — do not copy `PayRequest`'s amount rules (§1.8).** Creates PENDING receipt, **applies the allocation to visible balances immediately** with `"pending_receipt": true` marker on affected rows. `Idempotency-Key` header per §1.2 (payload-fingerprinted), per-user-global |
| `POST /receipts/preview` | same body as `POST /receipts`, no side effects — the allocation preview |
| `GET /me/receipts` | both roles, keyset per §1.6 |
| `POST /receipts/{id}/confirm` | payer only → status 2, marker cleared |
| `POST /receipts/{id}/dispute` | payer only, body `note?` → status 3; allocation ROLLED BACK; both parties notified; the receipt stays visible in both timelines as disputed |

Expiry worker (scheduler, hourly): PENDING past `expires_at` → **4 AUTO_FINALIZED, allocation
stands.** Rationale, stated for the record: a recorded receipt only REDUCES the payer's debt — it
acts against the recorder's own interest, so silence is safe to finalize. (This is the exact inverse
of payer-initiated `/pay`, where silence must NOT finalize and doesn't.) Pushes: `receipt_recorded`
(to payer, with Confirm/Dispute actions), `receipt_disputed`, `receipt_finalized`.

New error codes: `receipt.not_payer`, `receipt.already_resolved`, `receipt.nothing_to_allocate`.

**Acceptance:** shopkeeper records 300 000 received from a customer with two open debts → oldest-due
allocation applied instantly, customer's phone shows Confirm/Dispute, silence for 72h finalizes,
dispute rolls back to the exact prior balance. Group-scope receipts follow the same rules via the
group filter.

---

## §5 M2 — Due-date reminders + localized pushes

### §5.1 Scheduled reminders  _(P1.6 / DUE-1 — 19 personas)_

New scheduled command `debts:send-due-reminders`, daily 09:00 `Asia/Tashkent`: for every open
obligation with `due_date` = today → push `due_today` to BOTH parties; `due_date` + 3 days and still
open → push `due_overdue` to both. One push per obligation per trigger, deduped. **Verify the
scheduler actually ticks on prod** (the §2.1 restart is the dependency).

### §5.2 "Remind them" button

`POST /debts/{debt}/remind` (tier `identityVerified`; creditor only): sends `manual_reminder` push to
the debtor. Rate limit: 1 per debt per 24h → 429 `reminder.too_soon` with `retry_at`. Works on pair
and group debts; scope resolved like existing debt show routes.

### §5.3 Localized pushes  _(PUSH-LANG sweetener — holds two otherwise-5★ personas at 4)_

Store `last_locale` on users, updated from `X-Locale` on every authenticated request (cheap
write-behind). `SendScopePushNotificationJob` renders title/body from lang files in the RECIPIENT's
`last_locale` (fallback uz). This covers ALL push types, existing and new. Also close
`PUSH-GENERIC`'s tail: cash-loan and cash-confirmation events get concrete strings ("Anvar 300 000
soʻm oldi deb yozdi"), never "update in your account".

---

## §6 M3 — Attachments  _(P1.5 / NO-PHOTO — 16 personas binding, 33 hit)_

New `attachments` table: `id`, `owner_id`, `attachable_type` (enum: `debt`, `expense`,
`ledger_entry`, `receipt`), `attachable_id`, `path`, `mime`, `bytes`, `created_at`.

| Route | Contract |
|---|---|
| `POST /attachments` | multipart: `file` + `attachable_type` + `attachable_id`. jpeg/png/heic (heic transcoded to jpeg server-side); ≤ 5 MB → 413 `attachment.too_large`; ≤ 3 per record → 422 `attachment.limit_reached`. Uploader must be a party to the record (owner for ledger entries). Accepts `Idempotency-Key` per §1.2 |
| `GET /attachments?attachable_type=&attachable_id=` | list for one record: `{items: [{id, mime, bytes, owner_id, created_at}]}` — ids and metadata only, never content. Same party-scoping as GET by id. **This route is load-bearing:** without it the counterparty granted `GET /attachments/{id}` below has no way to LEARN an id (a bare count cannot drive any UI), so the ship-checked iOS client discovers through exactly this query. Shipping §6 without it strands every uploaded photo invisible |
| `GET /attachments/{id}` | 302 to a short-lived signed URL; both parties of the record may fetch. Tier: phone-only, party-scoped |
| `DELETE /attachments/{id}` | uploader only, and only while the parent record is open/editable. Same tier rule as POST |

**Tier mounting (a body-dependent tier cannot be expressed as route-group mounting):** mount all
three `/attachments` routes OUTSIDE `identity.verified`; the controller enforces the write-tier
check in-action for `attachable_type != ledger_entry` using the same
`IdentitySessionAccess::allowsVerifiedAccess` predicate as `EnsureIdentityVerified` → 403
`identity.verification_required`. `ledger_entry` attachments are phone-only end to end.

Storage: `Storage::disk('s3'|'local')` behind config; EXIF GPS stripped on ingest. Attachment
EXISTENCE (count) appears in record payloads; ids+metadata via the list route; content only via
signed URL. Attachments are NOT part
of any hashed acceptance document (the hash predates them; do not retro-invalidate signatures).

---

## §7 M3 — Pair messages  _(P1.8 / CHAT-1 — 34 personas hit; cut first if schedule slips)_

New `pair_messages` table: `id`, `pair_id`, `sender_id`, `body` string(1000), `created_at`.

| Route | Contract |
|---|---|
| `POST /pairs/{pair}/messages` | body: `body` (trimmed non-empty ≤1000). Sender must be an active pair member. Tier `identityVerified`. Idempotency-Key per §1.2 |
| `GET /pairs/{pair}/messages` | keyset per §1.6 |

Moderation is NOT optional (App Store 1.2 history): messages are reportable
(`ReportableType.message`), masked by the SAME decode-time masking pass as other UGC
(`masked_fields` mechanics — one registry, never a second pass), and a block between the parties
disables the composer server-side → **422 `moderation.user_blocked`** (the existing
`EnsureNotBlockedAction.php:72-75` contract — same code, same status; do not mint a 403 variant). Broadcast: existing scope push
(`message_received`, localized per §5.3). 1:1 ONLY — no group messages in this spec.

---

## §8 M2 — Idempotency on plain creates  _(P1.3 backend half)_

Extend `Idempotency-Key` acceptance (per §1.2 semantics) to: `POST` pair/group debt create, expense
create, and the §3/§4 routes (already required there). This is the precondition for the iOS offline
write-queue (iOS §7); the read-cache half needs nothing from the backend.

---

## §9 M3 — Sweeteners (the 4★→5★ converters)

| Item | Contract |
|---|---|
| **§9.1 Void a live debt** _(EDIT-1 — 12 personas; one persona's entire churn)_ | `POST /debts/{debt}/void-request` (either party) → push `debt_void_requested` to the counterparty; `POST .../void-confirm` / `void-decline` (counterparty only) → push `debt_void_resolved` to the requester. **Wire representation:** pair/group debt show payloads gain nullable `void_request: {id, requested_by, status, created_at}`; its status enum (per §1.5): 1 PENDING · 2 DECLINED · 3 CONFIRMED. Errors: 409 `debt.void_already_requested` (open request exists), 409 `debt.not_voidable` (terminal/draft — drafts keep the existing unilateral delete). Both-party consent voids the obligation (new terminal status in the existing debt state machine — next free integer, documented in the enum table on release; never renumber). Amount/terms correction = void + duplicate-with-prefill re-create (client-side — iOS §11.1, built on the iOS §3 duplicate mechanism); no in-place mutation of signed obligations, ever — the hash discipline forbids it |
| **§9.2 Settled archive** _(ACT-2)_ | `GET /me/balances?state=settled` — same row shape + `settled_at`, keyset per §14 (same endpoint, same ≤200 cap; §1.6's ≤100 default applies only to NEW routes), separate from the open-items default so the open list's semantics do not change |
| **§9.3 Group rename + member removal** _(GRP-1 — 9 personas)_ | `PATCH /groups/{group}` `{name}` (owner/admin; the new name enters the same REACTIVE moderation surface as the created name — reportable via `ReportableTypeEnum::GROUP`, masked by the block-masking presenter; there is no proactive filter to re-run). `DELETE /groups/{group}/members/{user}` (owner/admin): allowed only when the member has zero open obligations in the group, else 409 `group.member_has_obligations`. Existing 409 `group.member_not_active` (leave) and 403 `group.not_member` are unrelated and unchanged — do not merge codes |
| **§9.4 Creditor-reshuffle defect** _(NEW-CREDITOR-RESHUFFLE)_ | Naming a ticked participant as creditor silently drops their tick and re-splits the total over the rest (share jumps with no explanation). Decide and document the rule: **naming a creditor removes them from the debtor split and the form must SAY so** — server: validate that `creditor_id ∉ participants[]` with 422 `debt.creditor_in_participants` (explicit, never silent); the visible fix is client (iOS §11.3) |

---

## §10 M4 — Web-accept  _(P2.1 — halves the iOS-only wall for two-sided flows; lights up the printed verification code)_

**What exists:** every agreement mints a public 10-char Crockford token
(`ResolveDocumentLinkAction.php:32-58`), `BuildAgreementAction.php:220-232` already returns
`verification.{code,url}` = `{app.url}/v/{token}`, and `AgreementHtmlRenderer` renders standalone
HTML (`DownloadAgreementController.php:57`). **No route serves `/v/{token}` — not even on dev.**

### §10.1 Public verification page (read)

`GET /v/{token}` (web route, no auth, rate-limited + robots-noindex): renders the agreement HTML with
a validity banner (signed/revoked), in the locale from the link's `?l=` or `Accept-Language` within
the §1.3 set. Invalid/revoked token → a neutral "no such document" page (no enumeration oracle;
constant-time lookup on the indexed token).

### §10.2 Browser accept/confirm (the KYC-exception slice — product/legal sign-off required)

Single-purpose grant flow for the ONE record the link names:
- `POST /v/{token}/otp` `{phone}` — phone must match the record's named counterparty phone; sends
  Eskiz OTP (same gateway, same +998 rule until §11); rate-limited hard.
- `POST /v/{token}/confirm` `{code}` — on success mints NO reusable token; executes exactly one
  pre-bound action (accept the named debt / confirm the named receipt) and returns the receipt page.
Scope: pair debts and §4 receipts only. Everything else still requires the app. Every web accept is
recorded in the acceptance snapshot with `channel: web_otp` so the agreement document says honestly
how each side signed (the NO-ECP honesty rule).

---

## §11 M4 — Foreign counterparty numbers  _(P2.3 / ONB-10 — 17 personas)_

Split normalization into two named paths:
- **Auth stays +998-only** (`PhoneNormalizer` current behavior; Eskiz is a UZ gateway).
- **Counterparty paths go E.164 pass-through**: `InviteContactController.php:17` regex,
  `InviteContactAction.php:40-53`, and `SyncContactsAction.php:43-62` — which today **silently
  drops** every non-998 contact — accept any valid E.164. New shared `CounterpartyPhoneNormalizer`;
  the silent drop becomes a kept row. §3 ledger `counterparty_phone` uses this from day one.
  §10.2's OTP for foreign numbers needs an international SMS route — if Eskiz cannot deliver
  internationally, mark the record "view-only link" honestly rather than failing the OTP silently.

## §12 M4 — `uz-Cyrl` locale  _(P2.4 backend half)_

Add `uz-Cyrl` to: the `X-Locale` allowlist, lang files (reviewed transliteration of `uz`),
support/terms/privacy pages (§2.4 pattern), push rendering (§5.3), and the acceptance-document
renderer. Until the uz-Cyrl acceptance document exists, serve `uz` WITH `display_locale: "uz"`
per §1.3 — never a silent fold. **Prerequisite:** `normalizeLocale()`'s `substr(0,2)` fold must be
widened before `uz-Cyrl` can even be distinguished from `uz` — today it folds any unknown locale
straight to `uz`. Karakalpak (`kaa`) follows the same mechanics when translation
exists; it is content-gated, not code-gated, after this section.

## §13 M4 — Witness slice  _(P2.5 — the Baqara 282 ask)_

Debt create (pair + group) accepts optional `witnesses: [{name: string(120), phone?: E.164}]`,
max 2, **stored on the source record (`debts` table, additive nullable JSON column — obligation rows
do not exist at create time; they are minted at finalize/participant-decision via
`FinalizeDebtCoreAction.php:81` / `DecideDebtParticipantAction.php:153` and inherit via
source_type/source_id, no obligations column needed)**, flowed into the acceptance-document build so
they render in the acceptance document AND the agreement/HTML/PDF under a "Guvohlar / Свидетели /
Witnesses" section — therefore inside the hashed content: present at CREATE time, immutable after
signing, like every other hashed field.
Witnesses receive nothing (no SMS, no account) — they are attestation lines, not parties. Legal
entity and staff roles are OUT of this spec (separate XL projects).

## §14 M4 — Balances keyset  _(P2.6 / CAP-200)_

`ListCurrentUserBalanceItemsController.php:32` + `ListCurrentUserBalanceItemsAction.php:119-122`:
keep `limit` ≤ 200, add `before_id` keyset (the query is already `orderByDesc('o.id')` — the cursor
is natural), add `has_more` and a true `total_count`. **Keep emitting `items_count` unchanged as a
deprecated alias** until no shipped build reads it — build-50 clients decode it
(`Models/MeBalanceTotals.swift:7,12`) for the truncation banner, and dropping it silently kills
their warning. Backwards-compatible: absent `before_id` behaves exactly as today.

## §15 Deferred — Android preparations (NOT in scope, do not schedule)

Recorded so nobody rediscovers them: `RegisterDeviceController.php:19` hard-rejects
`platform != ios`; push dispatch is APNs-only. When the business decision lands: widen the platform
enum, add an FCM sender behind the same job, and resolve MyID's Android SDK question FIRST.

---

## §16 Rollout order, gates, definition of done

**Order:** §2 (gate for build 50) → §3 Cut 1 + §5 + §8 → §4 → §6 + §7 + §9 → §10–§14. §3.3 Cut 2
(the `ledger_claims` flag) flips ON with M4, after §10's web pages exist and the claim-card
moderation QA lane passes — neither earlier nor silently.
Each milestone deploys behind its probe additions; every new route gets a probe line (unauth status)
appended to §2.2's script in the repo.

**Definition of done (backend):**
1. §2.2 probe script green on prod, including the four negative fingerprints.
2. A phone-only token can: read everything mounted ≤ `:288`, run §3 Cut 1 end-to-end, and receives
   403 `identity.verification_required` (never 500, never 404) on every `identityVerified` write.
3. §4: record → instant allocation → confirm/dispute/72h-finalize all covered by feature tests,
   including dispute rollback to exact prior balances.
4. Every new push type renders in uz, ru, en (and uz-Cyrl after §12) — zero English-only pushes
   remain anywhere (§5.3).
5. Every new list route paginates by keyset and never truncates silently (§1.6).
6. No existing test red: the full suite + the §2.2 controls stay green through every milestone.

**What this buys (study numbers):** §2 alone = panel 2.36; + §3–§8 = 3.62; + §9–§14 ≈ 3.9–4.1 panel
(P2 trajectory 3.99 with Android excluded, sweeteners converting the 4★ band upward), listing
≈4.5+ with the iOS §1.2 review prompt. The remaining ceiling is Android (§15) and the §9-adjacent
product objects (kassa/FIT-02) — out of scope here by design.
