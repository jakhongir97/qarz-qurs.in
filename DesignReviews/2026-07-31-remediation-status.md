# Build-45 remediation — status and remaining work

Branch `main`, 60 commits ahead of the `4b4934e` that build 45 shipped from.
**Suite: `xcodebuild test` exit 0, 228 passed, 0 failed, 0 skipped** (baseline was 211).

**Every iOS finding in the ledger is now either fixed, refuted with evidence, or
listed in §3d as needing a decision that is not a code change.** The `wepay`
working tree is untouched — all backend work remains specified in
`2026-07-30-phase2-backend-patch-handoff.md`.

Run it with the shared scheme and test plan now committed:

```bash
xcodebuild test -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs -testPlan Qarz-Qurs -destination 'platform=iOS Simulator,name=iPhone 17 Pro' -derivedDataPath /tmp/qq-dd -parallel-testing-enabled NO
```

---

## 1. Landed, by finding

| id | sev | commit |
|---|---|---|
| `CON-03` | P0 | `e6de123` |
| `DIR-1`, `REV-N1`, `DIR-2`, `REV-N3` | P0/P1/P2 | `2b371ab` |
| `IDN-01` | P1 | `f53c837` |
| `REL-01` | P1 | `2efb68a` |
| `STATE-1` | P1 | `275fbe7` |
| `A11Y-1` | P1 | `d44448c` |
| `SEC-01` | P1 | `9375801` |
| `DIR-3` | P1 | `9949479` |
| `MON-1`, `NEW-MON-C`, `NEW-MON-D`, `NEW-MON-E` | P1/P2 | `9c42b23` |
| `PERF-1`, `QQ-CONC-2`, `SEC-04` | P1/P3 | `2cce767` |
| `QQ-CONC-6` | P3 | `bac4faa` |
| `STATE-5` | P3 | `0bc4584` |
| `CON-06`, `LOC-01` (contacts half) | P3 | `cdbbf16` |
| `LOC-01` (group counters) | P3 | `da15b45` |
| `LOC-02` | P3 | `ae027a6` |
| `NF-EC-02` | P2 | `0facae6` |
| `A11Y-6`, `MON-6` | P3 | `818304f` |
| `PUSH-06` | P2 | `a10ded2` |
| `QA-11` | P3 | `e1a272b` |
| `QA-5` | P2 | `09bb1f9` |
| `QA-8` (scheme, test plan, CI) | P3 | `b057969` |
| `NET-2` | P2 | `f50ecfd` |
| `REL-03`, `REL-09` | P2/P3 | `21f286d` |
| `REL-06` | P2 | `f4fa7ff` |
| `REL-07` | P3 | `105a9f2` |
| `STATE-2`, `STATE-3`, `STATE-6`, `STATE-8` | P2/P3 | `ad45e12` |
| `CON-04` | P2 | `af1a26f` |
| `IDN-03`, `IDN-04` | P3 | `b938523` |
| `LOC-03` | P3 | `e6d4a83` |
| `F-API-04` | P3 | `093591c` |
| `F-API-07` | P2 | `7c41e83` |
| `PAY-5`, `QA-2` | P2 | `6ecc08e` |
| `F-API-06` | P2 | `bbeafa5` |
| `CON-02`, `CON-05` | P2/P3 | `6da30dd` |
| `DIR-5` (copy) | P3 | `199ac66` |
| `PERF-6` | P2 | `74eb9ed` |
| `IDN-02` | P3 | `4814ec0` |
| `PAY-8` | P2 | `bc3321c` |
| `F-API-02` | P2 | `a886741` |
| `PAY-2` | P2 | `9a88881` |
| `A11Y-2`, `A11Y-4` | P2 | `09fd779` |
| `PERF-3`, `PERF-5` | P3 | `e5c54e3` |
| `NET-5`, `NF-DS-01` | P2/P3 | `9209353` |
| `NF-DS-05` | P3 | `ed99d44` |
| `QQ-CONC-4`, `SEC-03` | P3 | `7a84582` |
| `PUSH-04` | P2 | `58a2762` |
| `QA-3`, `QA-6` | P2/P3 | `23c3a2e` |
| `REV-N4` | P2 | `0e89a1e` |
| `A11Y-3`, `QQ-CONC-5` | P2/P3 | `245a761` |
| `DIR-4` | P2 | `393e34b` |
| `NF-DS-02` | P3 | `61ab5e3` |
| `NF-DS-03` | P3 | `33112b3` |
| `PUSH-05` | P2 | `6b7817e` |
| `SEC-05`, `QQ-CONC-3` | P3 | `59f6c44` |
| `QA-1`, `QA-4` | P2 | `c97f262` |
| `A11Y-5` | P3 | `653b868` |
| `F-API-05` | P3 | `2eea3ba` |
| All Phase 2 backend items | P0–P2 | `752f8dc` (handoff doc) |

Two product decisions were taken by the owner during this pass: **ship 1.0.0
iPhone-only** (`REL-06`) and **unlink PusherSwift while realtime is off**
(`REL-07`).

---

## 2. Findings that do not reproduce

Each was checked by reading the cited code; the contradicting evidence is
recorded here and in `2026-07-30-phase2-backend-patch-handoff.md`.

**`DIR-REV` [P0] — refuted as stated.** The brief says the pair endpoint stores
the lender in the borrower slot while the group path does not. Both paths put the
*creditor* in `recipient_id` (`CreateDebtAction.php:39`,
`CreatePairDebtAction.php:90`), and that is the documented contract:
`CreateObligationFromDebtAction.php:59-61` — "`recipient_id` is the single
counterparty of every participant: the user who receives money in the collect
phase. COLLECT_ONLY stops there; REPAY_EXACT later reverses into recipient →
participant." `PairDebtDirectionTest.php:81-84` is an existing green test pinning
it. **Inverting the mapping would corrupt every existing COLLECT_ONLY debt.** The
harmful part was `DIR-1` — REPAY_EXACT as a silent default — fixed in `2b371ab`.

**`CRIT-03` [P1] — refuted.** `FinancialExitGuardAction.php:162-166` already
covers the receiver: `->where('payer_id', $userId)->orWhere('receiver_id', $userId)`.
One narrower gap is real: the guard matches `PENDING` only, so a `DISPUTED`
request does not block deletion. One-line fix in the handoff doc, §H.

**`NF-EC-01` [P2] — refuted.** An unserved route returns a Laravel 404 with no
`code`, so `readableMessage` already falls to `statusKey(404)`, whose comment
(`ErrorMessageResolver.swift:140-143`) documents this exact case and returns the
generic sentence, not "no longer available". `error_code_resource_gone` is only
reachable when application code deliberately raises it.

**`PAY-6` [P3] — half vacuous.** `executed` is not information withheld from the
user; it is a dead model field. `ExecutePayCoreAction.php:391` hardcodes
`'executed' => []` and is the only producer. Candidate for deletion, not for
rendering.

**`DIR-5` [P3] — the finding's own note is wrong.** wepay's group endpoint *does*
accept a usable `creditor_id`: `CreateDebtRequest.php:50` validates it and
`CreateDebtAction.php:39-40` uses it, asserting only group membership. The client
hardcodes the creator (`CreateDebtView.swift:350-357`). So a creditor picker is
possible — the backend is not the obstacle.

**`PAY-8` correction.** Today's `roundingMode = .down` change (part of
`NEW-MON-E`, commit `9c42b23`) did **not** fix `PAY-8`; it changed the direction of
the error from overstating to understating. What hides the tiyin is
`maximumFractionDigits = 0` for UZS (`Core/Extensions.swift:263-275`), which is
untouched and deliberate. `PAY-8` was then fixed properly in `bc3321c`:
`MoneyCodec.exactCurrencyString` states a remainder-bearing amount in full on
receipts, sworn confirmations and shortfall notices, while list rows keep one
convention.

---

## 3. Remaining work

### 3a. Fixed in the second pass

Everything §3a and §3b previously listed as held back has landed, each verified
against the code and covered by the green suite:

`CON-02` limited-contacts disclosure · `CON-05` name derivation · `PERF-6`
refresh queueing · `IDN-02` markdown legal bodies · `PAY-8` attested-figure
precision · `DIR-5` group-form copy · `F-API-02` persisted pay idempotency key ·
`PAY-2` group-scope cancel affordance · `A11Y-2`/`A11Y-3`/`A11Y-4`/`A11Y-5`
accessibility · `NET-3`/`NET-5`/`NF-DS-01`/`NF-DS-02` bundles ·
`PUSH-04`/`PUSH-05` push · `PERF-3`/`PERF-5` performance ·
`QQ-CONC-3`/`QQ-CONC-4`/`QQ-CONC-5` concurrency ·
`QA-1`/`QA-3`/`QA-4`/`QA-6` tests · `DIR-4` reverse-leg stage check · `REV-N4`
mode captions · `SEC-03`/`SEC-05` security · `NF-DS-03`/`NF-DS-05` data shape ·
`F-API-05` per-field 422 messages.

### 3b. Additional findings that do not reproduce

**`MON-2` [P1] — refuted, already fixed.** The equal-split preview is now exact
by construction: `ExpenseCreationSupport.validateInput` refuses an indivisible
equal split and `distributeAmount` divides in `minorStep` units (`9c42b23`), so
there is no quantisation leftover left to suppress.

**`NF-DS-04` [P3] — client half already correct.** `PayFlowTargetSupport.targetDescription`
falls back to `allocation.sourceType.title` rather than presenting a titleless
row as if it had a title. The repeated generic words are the honest rendering of
a payload with no `source_title`; the real fix is server-side and is §I/NF-DS-04
of the handoff doc.

**`NF-EC-03` [P3] — dead, and deliberately left in place.** All nine codes were
individually greped against `wepay` and are genuinely absent (methodology
sanity-checked against `auth.rate_limited` and `resource_not_found`, which do
hit). They are nevertheless kept: they are inert `case` arms whose returned keys
are byte-identical to what `statusKey(forStatus:)` already answers, so deleting
them changes no rendered sentence, while it would rewrite
`BackendContractHardeningTests.swift:106-141` and its hard-coded count and orphan
several localization keys. Recorded rather than churned.

### 3c. Confirmed, needs a backend change first

**`PAY-3` [P2]** — on a cross-currency handover the receiver is asked to attest
to a figure in a currency that never changed hands. Not fixable client-side:
`cash_payment_requests` carries no tender amount, currency or rate
(`CashPaymentRequestFormatter.php:21-45`), and the receiver has no other source
for them. Needs a `wepay` migration first; specified in the handoff doc.

### 3d. Owner action, not code

- **`REL-02` [P1]** — the three `[REQUIRED]` placeholders at
  `AppStore/Submission.md:181-183` (review phone number, OTP procedure, MyID
  review instructions) are still unfilled, and a review account whose `/me`
  carries `requires_identification` leaves no core flow reachable.
- **`REL-05` [P2]** — no block or report affordance anywhere in the app. A
  product feature, not a defect fix.
- **`REL-04` [P2]** — a server-refused account deletion dead-ends in an alert
  with no in-app support route. Needs a decision on whether deletion always
  initiates (anonymising while retaining the shared ledger rows the confirm copy
  already discloses) or each refusal gets a concrete path.
- **`REL-04` [P3]** — 209 `ui_state_*` debug keys (~34.5 KB) ship inside the
  Release `Localizable.strings`. Moving them to a separate table is mechanical
  but touches every lookup in the debug catalogue; worth doing deliberately.
- **iPad screenshots** — now that the build is iPhone-only (`f4fa7ff`), drop the
  iPad screenshots and the iPad claim from the App Store listing.

### 3e. All backend work

Nine Phase 2 items plus the P2/P3 backend remainder are specified as applyable
patches with file, line and exact change in
`DesignReviews/2026-07-30-phase2-backend-patch-handoff.md`. **None has been
applied or tested** — this machine has no PHP, composer, vendor tree or
database, so `php artisan test` cannot run. The `wepay` working tree is clean.

## 4. Phase 0.2 — live round-trip

**No live HTTP call was made**; no bearer token was available. Every ruling that
would have depended on one was instead verified statically against
`~/Desktop/wepay` @ `7d7e9f7`, and the record —including what remains provisional
without a live call — is at `DesignReviews/2026-07-30-live-roundtrip/README.md`.

The two findings the round-trip was most needed for were settled statically and
decisively: `is_verified` does not exist anywhere in the backend (`CON-03`), and
`GET /me/cash-payment-requests` is not routed (`REL-01`).
