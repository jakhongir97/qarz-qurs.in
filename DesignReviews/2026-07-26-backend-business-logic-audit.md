# Qarz-Qurs — Business, Backend & Functionality Audit + Parallel Remediation Roadmap

**Date:** 2026-07-26 · **Audited against:** working tree at HEAD `5a453b0` (not the persona snapshot) · **Method:** 6 parallel code-reading passes over the live source on-device (Laravel/PHP backend + SwiftUI iOS), every claim traced to `file:line`; the two headline money bugs re-verified by hand.
**Deliverable pair:** this report + `qarz-qurs-audit-dashboard.html`. **No code was changed.**

---

## 0. Read this first — the persona study is a stale snapshot

The uploaded `QarzQurs33PersonaReview.pdf` (dated 2026-07-25, "audit only — no code changed") is excellent and code-accurate *for the tree it ran against*. But a remediation wave landed **after** it (commits `725dfa4`, `57c07e4`, `5a453b0`, and the a11y sweeps). Auditing the **current** tree changes the picture materially:

- **8 of the 9 "confirmed code defects" (D1–D5, D7–D9) are already fixed.** Only **D6** partially survives (one VoiceOver surface).
- Several "Medium" persona themes are also closed: Accept-Language *is* now sent, money direction *does* use a colorblind-safe teal/amber pair, there *is* an in-app text-size control, Russian *is* at full user-facing parity, and the Balance List *is* now searchable + sortable.
- **What did NOT get fixed is the expensive part: the backend money logic.** The crown-jewel debt-direction defect is still live (and in one mode now *actively contradicts* its own corrected UI label), the REPAY_EXACT repay leg is silently destroyed on consolidation (real money loss), and there is no way to cancel or correct a wrong active debt.

So this audit deliberately re-baselines. Section 5 lists everything already fixed so nobody re-does it. Everything else is verified-present in the code today.

**One-line verdict:** *The iOS surface has been polished to a genuinely high standard; the unresolved risk has migrated almost entirely into the backend ledger engine and the product's data model. Fix the money core and the offline/identity model — the UI is largely ready.*

---

## 1. The product-shape thesis (still valid, and the real "why")

The persona study's central finding survives every code check and is worth restating because it should steer the roadmap: **Qarz-Qurs is engineered like a two-sided, KYC-verified, mutually-accepted financial contract system, but everyone arrives wanting a one-sided paper daftar** — "let me write down that Aziz owes me 200k, right now, on my phone."

Four structural decisions, all confirmed in code, enforce the contract model and block the daftar model:

1. **Every counterparty must be a registered, MyID-verified app user.** The schema has no name-only party: `debt_participants.user_id`, `pairs.user_min_id/user_max_id`, `expense_participants.user_id`, `group_members.user_id` are all `NOT NULL` foreign keys to `users`, with no `name`/placeholder column anywhere (`database/migrations/2026_01_24_071524_create_debt_participants_table.php:18`; `…_create_pairs_table.php:18-19`). You cannot record a debt against someone who has not installed, registered, verified, and paired.
2. **Identity is gated at the hardest possible point.** A Sanctum API token is minted *only* after a successful MyID passport + face-scan verification (`CompleteMyIdAuthController.php:68`, reachable only past the `SUCCEEDED` guard at `:47`). OTP verification issues no API token (`VerifyPhoneOtpAction.php:84-90`). There is no phone-only, deferred-KYC, or guest tier anywhere. For an app that (honestly) never moves money, this is the single biggest adoption wall — and it is Uzbek-resident-only (passport regex `^[A-Z]{2}[0-9]{7}$`, PINFL required; `CreateMyIdSessionController.php:36`) on a +998-only phone rail (`PhoneNormalizer.php:20-28`).
3. **Recording requires the counterparty's consent.** A debt is a draft → finalize → the participant must *accept* (with a document-hash handshake) before any obligation exists (`CreateObligationFromDebtAction.php:147-149`, `DecideDebtParticipantAction.php:99-107`). There is no unilateral "private note that is valid immediately." (Note: the persona claim that *expenses* commit instantly is **false** on this tree — pair expenses are also created `DRAFT` and gated on acceptance, `CreateExpenseCoreAction.php:175,193-195`.)
4. **The ledger is single-initiator (debtor-push).** Only the person who owes can record a repayment; the creditor who physically took cash in hand has no "record received" path (`PreviewPayCoreAction.php:269` filters obligations by `debtor_id = payer`; the cash-payment-request endpoints are confirm/cancel/dispute only). Collectors, lenders, and to'y/mahalla money-holders — the majority of real Uzbek debt-tracking — cannot express their core action.

None of these are bugs; they are coherent choices for a verified-contract product. But they are why the persona average is 2.3/5 with zero five-stars: the engineering is excellent and pointed at a narrower problem than the app presents. The roadmap in Section 6 treats "make the daftar model possible" (offline name-only parties + deferred identity + unilateral notes + creditor-side recording) as the highest-leverage product work, running in parallel with the money-correctness fixes.

---

## 2. Backend correctness — the money core (highest severity)

This is where the real, still-open risk lives. Findings are ordered by severity. Every one is CONFIRMED against the current tree unless marked.

### 2.1 — BLOCKER · Debt direction is inverted for `REPAY_EXACT` pair debts (and the corrected UI now states the opposite of the ledger)

**What the code does.** For a pair debt the controller hard-codes the creator as creditor: `CreatePairDebtController.php:42-43`

```php
$creditorId = $actorId;                     // creator
$debtorId   = $pair->otherUserId($actorId); // partner
```

`CreatePairDebtAction` then persists `Debt.borrower_id = creditorId = creator` (`borrowerId: $creditorId`) with the partner as the sole `DebtParticipant`. When the partner accepts, `CreateObligationFromDebtAction.php:60-63` resolves the obligation creditor:

```php
$creditorId = match ($debt->mode) {
    DebtModeEnum::COLLECT_ONLY => (int) $debt->creator_id,   // = creator
    DebtModeEnum::REPAY_EXACT  => (int) $debt->borrower_id,  // = creator (borrower_id was set to creator)
};
```

Because `creator_id == borrower_id` for every pair debt, **both modes materialize the identical obligation: `creditor = creator, debtor = partner` → "partner owes creator."**

**Why that's wrong.** The iOS direction picker (added post-persona) maps the two modes to opposite meanings (`CreatePairDebtView.swift:48-62`, with a code comment asserting "the label mirrors exactly what is persisted"):

| iOS mode | iOS label | What backend persists as the active obligation | Correct? |
|---|---|---|---|
| `COLLECT_ONLY` ("they owe me") | `%@ will owe you` | partner owes creator | ✅ consistent |
| `REPAY_EXACT` ("I owe them") | `You will owe %@` | **partner owes creator** | ❌ **inverted** |

For `REPAY_EXACT`, the two-phase model is supposed to later create the correct-direction *repay* leg ("creator owes partner") after the *collect* leg settles. But the collect leg ("partner owes creator") is the wrong direction for "I owe them," so the partner will (correctly) never pay it, so it never settles, so the repay leg **never comes into existence** (trigger at `AllocateObligationPaymentCoreAction.php:355` fires only on `SETTLED`). The ledger sits permanently inverted, and the partner is asked to *accept* that they owe money they are actually owed.

**Net effect.** The post-persona fix genuinely repaired the common "they owe me" case (COLLECT_ONLY is now correct and available — a real improvement). But the "I owe them" case is still recorded backwards, and the newly-corrected label now makes it *worse* than the old static bug: the screen explicitly promises "You will owe your partner 100 000" while the ledger records "partner owes you 100 000," with the app's own comment claiming they match.

**Root cause.** Direction is derived from settlement `mode` and a hard-wired `creditor = actor`, instead of being an explicit, first-class fact. `REPAY_EXACT`'s two-phase "collect a contribution now, repay it later" semantics — designed for a group fund — is being reused to mean the simple 1:1 "I owe you," which it cannot represent as a single active obligation.

**Fix.**
- **[API contract]** Add an explicit direction to `POST /api/pairs/{pair}/debts` — either `direction: "i_owe" | "they_owe_me"` or an explicit `creditor_id`/`debtor_id`. Decouple "who owes whom" from settlement `mode`.
- **[Backend]** For a pair 1:1 debt, set `creditor`/`debtor` directly from the chosen direction and materialize a **single** direct obligation. Reserve the `REPAY_EXACT` two-phase collect-then-repay model for the group fund-collection use case only (or drop it from pairs entirely). Keep `COLLECT_ONLY` as-is.
- **[iOS]** Send the explicit direction; the on-screen copy is already correct in words. Render both legs in Debt Detail if the two-phase model is retained for groups.
- **[Tests first]** Add a `REPAY_EXACT` pair "I owe them" test asserting the *active* obligation direction before touching the logic.

### 2.2 — BLOCKER · The `REPAY_EXACT` repay leg is silently destroyed by consolidation (real money loss)

This is the team's own `2026-07-23-full-code-audit.md` finding **H1**, still open, independently re-confirmed here.

- The dedicated `CreateRepayObligationsFromDebtAction.php` is **dead code** — a whole-repo grep finds zero callers (only the class's own definition line matches).
- The **live** repay leg is a private method, `maybeCreateRepayObligationForSettledDebtCollection` (`AllocateObligationPaymentCoreAction.php:375`), invoked from `afterObligationRecalculated` (`:355`) **only** when an obligation reaches `SETTLED` **and** `source_type == DEBT` (`:349-357`).
- Consolidation closes its source obligations by setting `status = CLOSED` **directly** (`DecidePairObligationConsolidationProposalAction.php:187`, `save()` at `:189`) — bypassing the allocator entirely — and stamps the replacement obligation `source_type = CONSOLIDATION` (`:196`). `afterObligationRecalculated` has **no `CONSOLIDATION` branch**.

**Failure scenario (confirmed).** Alice=borrower, Bob=member, `REPAY_EXACT` 100 000 UZS. Bob accepts → collect obligation O1 (Bob owes Alice). O1 is included in an accepted consolidation → O1 becomes `CLOSED`; replacement O2 (`source_type=CONSOLIDATION`). Bob pays O2 in full. O2 settles, but because its source is `CONSOLIDATION`, **no repay leg is created.** End state: Bob paid Alice 100 000, and there is **no obligation for Alice to repay Bob** — the `REPAY_EXACT` contract is silently voided and the money is unrecoverable through the app (the dedicated repay action is unrouted).

**Fix.**
- **[Backend]** Make repay-leg creation fire on the *effective settlement of a DEBT collect leg regardless of path* (consolidation included), or forbid consolidating an unsettled REPAY_EXACT collect leg. Promote the dead `CreateRepayObligationsFromDebtAction` to the single source of truth and call it from both the allocator and the consolidation path. **[Tests]** add a "consolidate a REPAY_EXACT collect leg, then settle" money test.

### 2.3 — HIGH · Auto-netting can manufacture phantom repay obligations (SUSPECTED)

The same repay trigger fires whenever a DEBT collect leg is settled *by the allocator* — including synthetic settlements from `NetPairSameCurrencyObligationsAction` (auto-netting defaults ON, `ApplyScopeAutoNettingAction.php:41-43`, invoked immediately after obligation creation, `CreateObligationFromDebtAction.php:238-243`). Netting a collect leg against an unrelated opposite obligation therefore fires the repay trigger and can manufacture a "borrower owes member" obligation for which no member→borrower cash ever moved. The trigger cannot distinguish a cash settlement from an accounting offset. **[Backend]** skip repay-leg creation when the settling allocation originates from netting; add a netting+REPAY_EXACT test.

### 2.4 — HIGH · No cancel / void / write-off path for an active debt

`DebtStatusEnum::CANCELLED` exists but is **never set** anywhere. Delete is `DRAFT`-only, creator-only, and blocked the moment any obligation exists (`DeleteDebtCoreAction.php:42,50,100`). There is no cancel route in `routes/api.php` (pair/group debt routes are store/index/show/destroy/finalize/participant-decision only). **Consequence:** a mistakenly created — or direction-inverted (2.1) — *active* debt can be neither deleted nor cancelled. The only "exit" is to pay a phantom obligation or edit the database. This also blocks the persona's 1:1 dispute/exit/write-off need. **[Backend]** add a cancel/void action (creator-initiated pre-payment, or bilateral once obligations exist) that reverses open obligations and resyncs balances. **[iOS]** surface it in Debt Detail. **[Backend]** additionally add a `DISPUTED` participant state distinct from the irreversible `REJECTED` (today `DecideDebtParticipantAction.php:41` allows only accept/reject).

### 2.5 — MEDIUM · Two money representations, joined by a float conversion

`debts.finalized_amount` and `debt_participants.planned_amount` are `DECIMAL(12,2)` (and `borrow_requests.amount` is `DECIMAL(14,2)`), while **everything downstream** — obligations, all payments/allocations, balances, consolidation, expenses — is integer minor units (`unsignedBigInteger`). The decimal→minor crossing at the debt boundary is done in **float**: `CreateObligationFromDebtAction.php:252-257` (`(int) round(((float)$amount) * 100)`, with the code's own comment "Using float is not ideal"), and the dead repay action repeats it. Meanwhile `FinalizeDebtCoreAction.php:90-106` uses a **safe string-based** `decimalToMinor`. So a debt's finalized amount and the obligations generated from it are computed by two different methods — a latent off-by-one for large UZS values. **[Backend]** store debt amounts as `bigint` minor units like the rest of the system and use one bcmath/string conversion everywhere. **[iOS]** send debt amounts as integer minor units (already how obligations/balances are sent).

### 2.6 — MEDIUM · No server-side amount ceiling → `Money::toMinor` overflow

No amount validation rule anywhere carries a `max` (debt create, pair debt, expense, pay — all `gt:0`/`min:0.01` only), and `Money::toMinor` (`Money.php:11-17`) does `((int)$whole * 100) + (int)$fraction` with no bounds guard. A sufficiently large `whole` overflows PHP's int, coerces through float, and yields a garbage amount. **[Backend]** add a domain cap (e.g. `max:99999999999.99`) to every amount rule + a bounds check in `Money::toMinor`. **[iOS]** mirror the cap client-side.

### 2.7 — MEDIUM · No server-side UZS zero-decimal enforcement (server trusts the client)

The backend accepts two decimals for *all* currencies (`regex:/^\d+(?:\.\d{1,2})?$/`) and `Money::toMinor` multiplies by 100 for every currency; `CurrencyCodeEnum` carries no minor-unit metadata. So `50000.55` UZS is accepted → `5000055` minor units, a sub-som value that can never be handed over in cash. It is invisible today only because the iOS client enforces zero-decimal correctly (`Extensions.swift:169`, `MoneyInput.sanitize`). Any non-iOS client, direct API call, or future client re-introduces un-settleable sub-som obligations. FX conversion has the same gap (rounds to tiyin, not som; `CurrencyConverter.php:39,74`). **[Backend]** add a currency exponent map mirroring the iOS zero-decimal set and reject/round fractional minor units for zero-decimal currencies. **[iOS]** already correct — keep as defense-in-depth.

### 2.8 — MEDIUM · `COLLECT_ONLY` vs `REPAY_EXACT` key the creditor off different columns

`CreateObligationFromDebtAction.php:60-63` derives the creditor from `creator_id` for COLLECT_ONLY but `borrower_id` for REPAY_EXACT. For a **group** COLLECT_ONLY debt where the client sets `borrower_id != creator`, the `borrower_id` is silently ignored and money is owed to the creator. **[Backend]** drive both modes off one field consistently, or validate `creator == borrower` for COLLECT_ONLY.

### 2.9 — MEDIUM · Substantial money-path code is unrouted (dead)

`AddDebtRepaymentCoreAction`, `Actions/Pairs/AddDebtRepaymentAction`, `Actions/Groups/AddDebtRepaymentAction`, `Actions/Pairs/AddContributionAction`, and `CreateRepayObligationsFromDebtAction` have **no controllers or routes**. The borrower can only repay via the generic pay endpoint, and the dedicated "repayment obligation not found" guard never runs. This is both a maintenance hazard and a sign the repay/contribution model was never fully wired. **[Backend]** either route these (they are needed for a proper borrower-repay and contribution UX) or delete them; don't leave live-looking money code unreachable.

### 2.10 — What is correct (do not touch)

The idempotency + review-token machinery is genuinely strong and should be preserved: UUID-keyed `payment_idempotencies` with `unique(payer_id, idempotency_key)`, `insertOrIgnore` + `lockForUpdate` claim, fingerprint recomputation and `hash_equals` replay, an encrypted review token binding `input_hash`+`state_hash`+TTL, and `assertCurrent` re-check under lock (`ExecutePayCoreAction.php:109-144`). Double-submit is unreachable; over-allocation under concurrency is prevented; multi-receiver remainder is conserved (last receiver absorbs the odd minor unit). Locking discipline across finalize/decide/allocate/consolidate uses `lockForUpdate` + parent-source ordering throughout.

---

## 3. Backend — security, data model & robustness

### 3.1 — HIGH (defense-in-depth) · Authorization is hand-rolled per-action; one latent IDOR generator

There is exactly one Policy (`GroupPolicy`) and **no `PairPolicy`**. The nested resource routes are deliberately **not** wrapped in `scopeBindings()` (`routes/api.php:255,176`), so `{debt}`, `{expense}`, `{proposal}` resolve globally by ID. Authorization is instead re-implemented by hand in ~60 actions. Good news: I swept every entity-addressed action and **every one carries the guard** (membership + entity-belongs-to-scope, e.g. `ShowDebtCoreAction.php:19`, `ConfirmCashPaymentRequestAction.php:29`), so **no exploitable IDOR was found today**. The risk is structural: any future action that forgets the two-line check is an instant cross-tenant read/write, and nothing (middleware, scoped bindings, policy) would catch it. **[Backend]** add `Route::scopeBindings()` to the pair/group debt groups, introduce a `PairPolicy` + a `pair.member` middleware, and add a regression test asserting cross-pair/cross-group IDs return 404/403. This is the top security priority precisely because it is currently *fine* — lock it in before it regresses.

### 3.2 — MEDIUM · Contact discovery uploads raw phone numbers; the privacy story is inconsistent

`SyncContactsController.php:17-30` accepts up to 500 **raw** phone strings — the full address book leaves the device in plaintext (TLS only). The *matching* is privacy-preserving (only matched user IDs are stored as `ContactLink`; unmatched numbers are discarded, no shadow graph). But `ContactInvite.invited_phone` is stored **plaintext** for 30 days, and `users.phone` is plaintext (needed for OTP/matching, not in the encrypted casts). Any "nothing leaves your phone" UI copy is false. **[iOS+Backend contract]** move to blinded matching — client sends `HMAC-SHA256(phone, server_pepper)` tokens, backend matches a `users.phone_hash` column (which already exists in spirit: `pinfl_hash` shows the pattern). **[Product/iOS]** if raw upload is retained, correct the copy to disclose it. **[Backend]** hash/tokenize `invited_phone` or shorten retention.

### 3.3 — MEDIUM · Data-model integrity gaps

- **Missing FK indexes on PostgreSQL.** `foreignId()->constrained()` creates the constraint but not an index; Postgres (unlike MySQL) does not auto-index FK columns. Unindexed: `debts.borrower_id`/`creator_id`, `debt_participants.user_id`, `group_members.user_id`, `groups.owner_id`, and the expense FKs. This slows every user-centric list and forces sequential scans + heavier locks on cascade deletes. **[Backend]** add the indexes (mirror the well-covered `obligations`/`cash_payment_requests` tables).
- **Inconsistent + dangerous on-delete.** `debts.creator_id`/`borrower_id` use `cascadeOnDelete` (hard-deleting a user would cascade-delete their debts → obligations → payments: financial-history loss), while expenses deliberately use `restrictOnDelete`. **[Backend]** make debt/obligation user FKs `restrictOnDelete` (or `nullOnDelete` with retention), consistent with the expense domain; rely on the existing soft-delete/anonymize flow for account removal.
- **`legalization_requested` default divergence** — `create_debts` sets `default(true)`, the backfill migration sets `default(false)` (`2026_07_21_000000:13`); fresh vs upgraded installs differ. **[Backend]** align on one default via a follow-up `->change()`.
- **`accepted_at` is not on `debts`/`debt_participants`/`obligations`** — acceptance time lives only in `obligation_acceptance_snapshots.accepted_at`, reachable by join. The persona's "accepted_at hidden" is really "denormalize it or expose the snapshot." **[iOS]** read it from the participant-decision payload and show it on records where proof matters.

### 3.4 — MEDIUM · No `Accept-Language` handling on the API (by design, but confirm the contract)

The API does not localize server messages; it returns stable machine `code` keys (e.g. `pair.not_member`, `payment.review_expired`) with English fallback `message`. Localization is delegated to iOS, which is a fine architecture — but it must be treated as a contract: **[Backend]** guarantee every error payload carries a stable `code`; **[iOS]** localize off the code (see 4.4). If server-rendered localized text is ever required (SMS, email, web), add an API locale middleware + `lang/{uz,ru,en}` catalogs.

### 3.5 — LOW / hardening

- **Sanctum token TTL = 30 days** (`sanctum.php:50`) — long for a finance app; consider shortening + refresh tokens.
- **Wildcard CORS default** (no `config/cors.php`) — acceptable for a bearer-token mobile API but should be made explicit and locked down.
- **`.env.example` ships `APP_ENV=local` + `APP_DEBUG=true`** — production must override; add a deploy check.
- **`User::$fillable` includes privileged fields** (`role`, `status`, `identification_status`, `pinfl`). No endpoint mass-assigns them today, but switch to `$guarded`/explicit fills.
- **Unbounded `note`/`description` strings and participant/`user_ids` arrays** — add `max` lengths and array caps (sync is already capped at 500 — good).
- **Positives:** no secrets committed (`.env` gitignored, `.env.example` empty), comprehensive rate-limiting (OTP request/verify, MyID, contacts-sync, invites), PII/token-aware logging (bodies never logged, token path-redacted), no SQL injection (all raw SQL uses bound params), OTP hashed + 5-attempt cap + cooldown.

### 3.6 — HIGH (process) · The exact money paths that broke are untested

32 test files / 185 methods, Feature-only, with strong idempotency/integrity/authorization coverage — but **no test exercises the `REPAY_EXACT` collect→settle→repay-leg lifecycle, the consolidation-of-a-collect-leg case, the netting+repay interaction, or the "I owe them" direction.** `PairDebtPeriodTest` asserts only `borrower_id == creator`; `DebtParticipantApprovalTest` asserts direction only for COLLECT_ONLY. Only `UserFactory` exists — no Debt/Obligation/Payment/Pair factories, so financial state is built ad-hoc. **This is why 2.1/2.2 shipped.** **[Backend]** add factories for the core financial models and feature tests for the full REPAY_EXACT two-phase lifecycle, direction, consolidation, and netting — *before* editing the logic they cover.

---

## 4. iOS — re-baselined against the current tree

The iOS codebase is disciplined: clean feature-folder MVVM, 14 view models, **zero** `as!`/`try!` and one DEBUG-only `fatalError`, careful in-flight GET de-duplication with session-identity fencing. The high-severity iOS work remaining is infrastructure, not screens.

### 4.1 — HIGH · No offline persistence; every screen is live-network

No Core Data / SwiftData / disk cache exists; `UserDefaults` holds preferences only; Home re-fetches balances on every load with in-memory-only de-dup (`HomeViewModel.swift:74-86`). Nothing survives an app kill, and on 2G each screen spins on the network. For a ledger people reach for in a shop or a field, "can't see yesterday's debt without signal" is a real failure. **[iOS]** add a read-through cache (SwiftData or Codable-to-Caches) for last-known balances + debt/chat pages, render stale-while-revalidate with a "last updated" affordance. **[Backend]** optional ETag/`If-None-Match` to make revalidation cheap.

### 4.2 — MEDIUM · No transport retry/backoff; untuned 60 s timeout

`APIClient` uses `URLSession.shared.data(for:)` with a default request (no `timeoutIntervalForRequest`, no `waitsForConnectivity`, no retry). A single transient failure on flaky mobile networks surfaces immediately as a hard error; a stalled call hangs ~60 s. **[iOS]** build requests through a `URLSessionConfiguration` with an explicit interactive timeout (~30 s) + `waitsForConnectivity`, and add bounded jittered backoff for idempotent GETs and idempotency-keyed POSTs.

### 4.3 — MEDIUM · D6 residual — Balance List VoiceOver reads big totals as separate numbers

The one surviving persona code defect. The Home hero was fixed (non-breaking separator via `voiceOverAmountString`), but the Balance List overview card still feeds an ASCII-space-grouped string straight into its `accessibilityLabel` (`BalanceOverviewCard.swift:26-27`, fed from `BalanceListSupport.summaryAmountLines`), so VoiceOver reads "12 000" as "12" then "000". **[iOS]** route that label through the same `voiceOverAmountString` helper (U+00A0).

### 4.4 — MEDIUM · Error resolver now swallows all unmapped server prose

`ErrorMessageResolver.readableServerMessage` maps known machine codes and returns a generic localized fallback for everything else (`ErrorMessageResolver.swift:90-96`). Good for localization (no foreign text leaks), but genuinely useful code-tagged states (amount caps, membership errors) get a blank "something went wrong." The team's own `final-verification-findings.md` flagged this and it shipped anyway. **[iOS]** keep the fallback but expand the known-code map so tagged, actionable server states get localized copy. **[Backend]** guarantee a stable `code` on every error (3.4).

### 4.5 — Pay-flow polish (MEDIUM/LOW, confirmed)

- The label `label_left` ("Left") is reused for two opposite quantities — the target's remaining balance (`PayFlowInputCards.swift:99`) and the unallocated overpayment (`PayFlowComponentSupport.swift:156`). **[iOS]** rename one (`label_unallocated`).
- Overpayment is clamped in the single-target field but the cap is `nil` for pay-all / cross-currency (`PayFlowSections.swift:469-476`) and the underlying `requestAmount` validation has no upper bound (`PayFlowSupport.swift:252,259`). **[iOS]** enforce the cap inside `requestAmount`, not just the field.
- `PayAllocation.remainingAfter` is decoded but never rendered — the review shows *allocated*, not what the user typed, and never "what remains after this payment." **[iOS]** surface both.

### 4.6 — LOW · Localization & search residuals

- Uzbek is **Latin-only**; no `uz-Cyrl` catalog — elderly Cyrillic readers are unserved (`LocalizationManager.swift:57`). Large translation effort, real accessibility gain.
- The amount-input **field labels** hardcode "(UZS)" in all three locales (`amount_uzs`, `planned_amount`, `label_amount_uzs`, `label_amount_optional`) while amounts render the localized "soʻm"/"сум" symbol — a small inconsistency. **[iOS]** drop the parenthetical or use the localized symbol.
- **Chats list is not `.searchable`** (Balance List now is). **[iOS]** add it, plus a "see all" past the Home caps (avatar strip 10, recent activity 6).

---

## 5. Already fixed since the persona snapshot — do NOT re-do these

Listed so the team doesn't burn the parallel effort re-solving solved problems.

| Persona claim | Current reality | Evidence |
|---|---|---|
| D1/D2/D3 — no direction toggle; static lying label | Mode-aware direction **picker** added; label branches on mode; `debt_direction_lend` now referenced | `CreatePairDebtView.swift:48-62,110`; `CreateDebtSections.swift:34-44` |
| D4 — UZS tiyin enterable / 100× money bug | `MoneyInput.sanitize` strips sub-unit digits for zero-decimal currencies; wired into expense + pay fields | `Extensions.swift:300-339` |
| D5/D7 — MyID inline-validation / OTP status not announced | `AppAccessibility.announce` on `onChange` of both | `AuthMyIDDetailsView.swift:173-175`; `AuthVerifyOTPView.swift:176-177` |
| D8 — retry button demoted by `.combine` | `.combine` now scoped to the inner balance VStack; retry Button is a sibling, stays focusable | `HomeViewSections.swift:88,108-117` |
| D9 — birth-date field missing hint | Field now has both label + hint; hint string exists | `AuthMyIDDetailsView.swift:411,415`; `Localizable.strings:1312` |
| #11 — no `Accept-Language` sent | Sent on every request, q-weighted to in-app language | `APIClient.swift:107,119-131` |
| #10 — money direction has no color; polarity color dead | Colorblind-safe teal/amber pair (blue-yellow axis) + sign + label; `HomeBalancePolarity.color` is consumed | `DesignSystem.swift:346-360`; `HomeViewSections.swift:592` |
| #10 — no in-app text size | 3-level `AppTextScale` that *raises* the Dynamic Type floor | `AppPreferences.swift:52-77` |
| #11 — Russian incomplete (~209 keys short) | The 209-key gap is **entirely** `#if DEBUG` catalog strings; user-facing RU parity is 100% | `DebugUIStateCatalog.swift` (DEBUG-only) |
| #12 — Balance List has no search/sort | Now `.searchable` + sort picker | `BalanceListView.swift:186,196` |

**Correction to the persona study to carry forward:** its claim that "pair expenses commit instantly with no acceptance" is **false** on this tree — pair expenses are created `DRAFT` and gated on participant acceptance, symmetric with debts (`CreateExpenseCoreAction.php:175,193-195`). Drop that item.

---

## 6. The parallel iOS + backend roadmap

Organized so the two teams work **simultaneously**. Each workstream names the **shared API contract** (the one thing both sides must agree on first), then the independent backend and iOS tracks that proceed in parallel once the contract is fixed. Sequencing across workstreams is by risk: money-correctness first, product-model second, hardening third.

The golden rule for parallelism here: **freeze the contract, then diverge.** Where a change touches both sides (direction, participants, receipts), write the request/response shape down first (even as a stub the backend returns) so iOS can build against it while the backend implements behind it.

### Phase 0 — Safety net (do before touching money logic) · backend-only, ~2–3 days
Add core financial factories (Debt/Obligation/Payment/Pair) and feature tests that pin **current** behavior for the REPAY_EXACT two-phase lifecycle, debt direction, consolidation-of-a-collect-leg, and netting (2.2, 2.3, 3.6). These tests will *fail* in the ways described — that is the point; they become the regression harness for Phase 1.

### Phase 1 — Money correctness (highest severity) · runs in parallel after the contract freeze

**WS-1 · Debt direction (2.1).**
- **Contract:** `POST /api/pairs/{pair}/debts` and the group equivalent gain an explicit `direction` (`i_owe` | `they_owe_me`) *or* explicit `creditor_id`/`debtor_id`, decoupled from `mode`.
- **[Backend]** set creditor/debtor from direction; for pair 1:1, materialize a single direct obligation in the chosen direction; reserve REPAY_EXACT two-phase for group fund-collection. **[iOS]** send `direction`; label copy already correct; render both legs in Debt Detail if two-phase is kept for groups.
- *Blocks nothing else; unblocks the entire "record what I owe" use case.*

**WS-2 · Repay-leg loss + netting mis-fire + cancel/void (2.2, 2.3, 2.4).** Backend-heavy, iOS surfaces the new action.
- **[Backend]** single source of truth for repay-leg creation fired on effective settlement via *any* path (consolidation included) and *only* by cash (not netting); add a cancel/void action + `DISPUTED` participant state. **Contract:** new `POST /debts/{debt}/cancel` (+ dispute), returns updated ledger. **[iOS]** "Cancel/void debt" and "Dispute as incorrect" in Debt Detail.

**WS-3 · Money-input & amount safety (2.5, 2.6, 2.7).** Both sides, mostly independent.
- **[Backend]** currency exponent map + zero-decimal enforcement; amount `max` + `Money::toMinor` overflow guard; migrate `debts`/`borrow_requests` amounts to bigint minor units with one bcmath conversion. **[iOS]** mirror the amount cap; enforce overpayment cap in *all* pay paths; fix the "Left" label collision; render `remainingAfter`. **Contract:** debt-create accepts integer minor units; document the max and the zero-decimal rule; error `code`s `amount.exceeds_max`, `amount.sub_unit_not_allowed`.

### Phase 2 — Make it a real daftar (the product-shape work) · parallel, highest product leverage

**WS-4 · Deferred identity + guest tier (§1.2).**
- **Contract:** issue a limited-capability token at OTP-verify; add a `verified` capability flag on `/me`; fence only genuinely KYC-required actions behind it.
- **[Backend]** token issuance path at OTP; capability gate; relax passport/phone rules for a non-resident/phone-only tier where money never moves. **[iOS]** guest/demo mode; disclose the MyID passport + face-scan requirement on the welcome screen; show the privacy policy before consent; escalate to MyID only when a feature needs it.

**WS-5 · Offline name-only participants + unilateral notes (§1.1, §1.3).** The single highest-leverage change to make the app a usable daftar.
- **Contract:** a debt/participant may reference `{user_id}` **or** `{placeholder_name, phone?}`; a placeholder can be *claimed* by a real user on signup (merge). A "private note" record is valid immediately, with counterparty acceptance an optional *upgrade*, not a precondition.
- **[Backend]** nullable `user_id` + `counterparty_name`/`placeholder_contact_id` on `debt_participants` (+ CHECK exactly-one-of); claim-on-signup merge; a unilateral-record path that skips the accept handshake. **[iOS]** record a debt against a plain name/contact with no account; "acceptance" becomes an optional trust upgrade badge.

**WS-6 · Creditor tooling + overdue + reminders (§1.4, 2.x payments).**
- **Contract:** cash-payment-request gains an `initiator` role (`payer` | `receiver`); overdue payload emitted on *all* debt/expense endpoints; new `debt.reminder` push type.
- **[Backend]** creditor-initiated "record received" endpoint mirroring the confirm/dispute state machine; emit `OverdueBucket` on group endpoints too; scheduled reminder command scanning open obligations by bucket. **[iOS]** "Record received" + "collect all" on the Receive tab; surface overdue flags (already decoded); opt-in debtor reminders.

### Phase 3 — Trust, resilience & hardening · parallel

**WS-7 · Offline-first & network resilience (4.1, 4.2)** — iOS-heavy: read-through cache, retry/backoff, timeout tuning; **[Backend]** optional ETag support.
**WS-8 · Security & data-model hardening (3.1–3.5)** — backend-heavy: PairPolicy + scopeBindings + IDOR regression test; hashed contact discovery; FK indexes; restrict-on-delete for debts; align legalization default; token TTL + CORS. **[iOS]** hashed contact upload + corrected privacy copy.
**WS-9 · Proof & receipts (persona #12/#15)** — **[Backend]** shareable per-record receipt (names, timestamp, accepted-by/at, MyID-verified name), per-person/period PDF export; **[iOS]** render/share them.

### Quick wins (any dev, <1 day each, fully parallel)
D6 residual VoiceOver label (4.3) · "Left" label rename (4.5) · soʻm/UZS field labels (4.6) · Chats `.searchable` (4.6) · expand error-code map (4.4) · delete or route the dead repay/contribution actions (2.9) · align `legalization_requested` default (3.3).

### Dependency map (what must precede what)
- **Phase 0 tests** precede all of Phase 1 (never refactor money logic without the harness).
- **WS-1 contract** should land before WS-5 (name-only participants inherit the direction field).
- **WS-4 (deferred identity)** and **WS-5 (name-only)** pair naturally and unlock the largest adoption gain; do them together.
- Everything in Phase 3 is independent and can start immediately in spare capacity (WS-8 FK indexes and the IDOR regression test have zero product risk).

---

## Appendix A — Severity-ranked findings ledger

| # | Severity | Area | Finding | Key evidence | Status |
|---|---|---|---|---|---|
| 2.1 | **Blocker** | Backend/money | `REPAY_EXACT` pair debt records the inverse direction; corrected UI now contradicts the ledger | `CreatePairDebtController.php:42-43`; `CreateObligationFromDebtAction.php:60-63`; `CreatePairDebtView.swift:48-62` | Confirmed |
| 2.2 | **Blocker** | Backend/money | Repay leg silently destroyed on consolidation → money loss (team H1) | `AllocateObligationPaymentCoreAction.php:349-357,375`; `DecidePairObligationConsolidationProposalAction.php:187,196` | Confirmed |
| 1.x | **Blocker** (product) | Data model | No offline/name-only participants — every party must be a registered, verified user | `…create_debt_participants_table.php:18`; `…create_pairs_table.php:18-19` | Confirmed |
| 1.x | **Blocker** (product) | Identity | Mandatory MyID passport + face scan gates all value; no phone-only/guest tier; UZ-only | `CompleteMyIdAuthController.php:47,68`; `CreateMyIdSessionController.php:36` | Confirmed |
| 2.3 | High | Backend/money | Auto-netting can manufacture phantom repay obligations | `AllocateObligationPaymentCoreAction.php:355`; `CreateObligationFromDebtAction.php:238-243` | Suspected |
| 2.4 | High | Backend | No cancel/void/write-off for an active debt; no `DISPUTED` state | `DeleteDebtCoreAction.php:42,50,100`; `DecideDebtParticipantAction.php:41` | Confirmed |
| 3.1 | High | Security | Hand-rolled per-action authz; no PairPolicy/scopeBindings — latent IDOR generator | `routes/api.php:255,176`; ~60 actions | Confirmed (no live hole) |
| 3.6 | High | Process | REPAY_EXACT lifecycle / direction / consolidation untested; no financial factories | `tests/Feature/**`; only `UserFactory` | Confirmed |
| 4.1 | High | iOS | No offline persistence; every screen live-network | `HomeViewModel.swift:74-86` | Confirmed |
| 1.x | High | Product | Creditor cannot record "money received"; no reminders; overdue never surfaced | `PreviewPayCoreAction.php:269`; `OverdueBucket.php`; `DebtDetailSupport.swift:153` | Confirmed |
| 2.5 | Medium | Backend/money | Two money representations joined by a float conversion | `CreateObligationFromDebtAction.php:252-257` vs `FinalizeDebtCoreAction.php:90-106` | Confirmed |
| 2.6 | Medium | Backend | No amount `max` → `Money::toMinor` overflow | `Money.php:11-17` | Confirmed |
| 2.7 | Medium | Backend/money | No server-side UZS zero-decimal enforcement (trusts client) | `Money.php:11`; validators | Confirmed |
| 2.8 | Medium | Backend | COLLECT_ONLY vs REPAY_EXACT key creditor off different columns | `CreateObligationFromDebtAction.php:60-63` | Confirmed |
| 2.9 | Medium | Backend | Repay/contribution actions are dead/unrouted | `CreateRepayObligationsFromDebtAction.php` (0 callers) | Confirmed |
| 3.2 | Medium | Privacy | Raw phone upload; plaintext `invited_phone`; misleading "nothing leaves your phone" | `SyncContactsController.php:17-30`; `InviteContactAction.php:27-32` | Confirmed |
| 3.3 | Medium | Data model | Missing FK indexes (Postgres); debt cascade-on-delete; `accepted_at` not denormalized | migrations | Confirmed |
| 4.2 | Medium | iOS | No retry/backoff; untuned 60 s timeout | `APIClient.swift:34` | Confirmed |
| 4.3 | Medium | iOS/a11y | D6 residual — Balance List VoiceOver reads totals as separate numbers | `BalanceOverviewCard.swift:26-27` | Confirmed |
| 4.4 | Medium | iOS | Error resolver swallows unmapped server prose | `ErrorMessageResolver.swift:90-96` | Confirmed |
| 4.5 | Medium | iOS | Overpayment cap missing for pay-all/cross-currency; "Left" label collision | `PayFlowSupport.swift:252,259`; `PayFlowSections.swift:469-476` | Confirmed |
| 3.5 | Low | Security | 30-day token TTL; wildcard CORS default; `.env.example` debug-on; fillable privileged fields | `sanctum.php:50`; config | Confirmed |
| 4.6 | Low | iOS/i18n | Uzbek Latin-only; soʻm/UZS label residual; Chats not searchable | `LocalizationManager.swift:57`; `Localizable.strings` | Confirmed |
| 2.x | Low | Product | No real money rail (Click/Payme/Uzum) — positioning decision, not a defect | — | Confirmed |

## Appendix B — Method & provenance

Six parallel read-only passes over the on-device source (backend debts/obligations, payments/idempotency, identity/security, data-model/tests; iOS defects/business-logic, iOS infra/prior-audits), each tracing claims to `file:line`. The two Blocker money bugs (2.1, 2.2) were then re-verified by hand against `CreatePairDebtController.php`, `CreatePairDebtAction.php`, `CreateObligationFromDebtAction.php`, `AllocateObligationPaymentCoreAction.php`, and `DecidePairObligationConsolidationProposalAction.php`. Prior team audits under `DesignReviews/` were read and reconciled; where this report and the persona study disagree, the current working tree wins.


