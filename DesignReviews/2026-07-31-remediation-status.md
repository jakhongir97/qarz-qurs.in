# Build-45 remediation — status and remaining work

Branch `main`, 34 commits ahead of the `4b4934e` that build 45 shipped from.
**Suite: `xcodebuild test` exit 0, 216 passed, 0 failed, 0 skipped** (baseline was 211).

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
untouched and deliberate. `PAY-8` remains open — see below.

---

## 3. Remaining work

### 3a. Verified, patchable, not yet applied

Each has been read and confirmed against current code; the reason each was held
back is stated.

- **`CON-02` [P2]** — limited contacts access is never disclosed; a 3-of-800
  selection reports as "Your contacts are up to date", and `SyncContactsAction.php:29-33`
  *deletes* every `ContactLink` absent from the posted batch, so a narrowed
  selection silently unlinks friends. Needs a new `ContactsSyncStatus` case, a
  `hasLimitedAccess` probe, and a caveat on the onboarding list. Held: medium
  blast radius across two screens; a reviewer flagged one candidate patch as
  containing a compile error, so this needs writing by hand.
- **`PERF-6` [P2]** — pull-to-refresh on Activity is dropped, not queued, while a
  load-more is in flight, so half the screen silently stays stale. The
  queue-and-drain idiom already exists at `PairsViewModel.swift:123-137`. Held:
  touches the tab's pagination state machine.
- **`IDN-02` [P3]** — legal documents are markdown (`config/legal.php:28`,
  `body_format => 'markdown'`) rendered with `Text(String)`, so `#` headings print
  verbatim on the consent screen. Three renderers share the defect. Note: a naive
  whole-document `AttributedString(markdown:)` collapses paragraph breaks and
  reads worse — parse per paragraph.
- **`PAY-8` [P2]** — UZS obligations really do carry tiyin
  (`FinalizeExpenseCoreAction.php:125-130` splits raw minor units with no
  rounding), and a 34-tiyin shortfall renders as "0 soʻm" — a warning that denies
  itself. This is a display-precision decision, not a mechanical patch.
- **`CON-05` [P3]** — downgrade to cleanup. With `CON-03` fixed, the
  user-visible contradiction cannot occur; what remains is that
  `Step4ContactsSyncView.swift:308` re-derives the name instead of using
  `ContactPresentation`.
- **`DIR-5` [P3]** — copy fix now (the note frames a client limit as a property
  of the format); creditor picker is a separate feature, and per §2 the backend
  supports it.

### 3b. Confirmed but not mechanically patchable

- **`F-API-02` [P2]** — the `/pay` idempotency key dies with the sheet, so a
  timed-out settlement is unrecordable and reopening mints a duplicate handover.
  Needs a deterministic persistable encoding of `ExecuteRequestFingerprint`
  (Swift `Hashable` is per-process seeded, so `hashValue` cannot be a key), a
  user-scoped defaults key purged on logout, a user id threaded into
  `PayViewModel.init` and its three call sites, and a clear-on-terminal-answer
  rule that does not exist today.
- **`PAY-2` [P2]** — a group-scope payer has no Cancel affordance at all
  (`GroupDetailCashHandoverStatusCard` renders no controls). The card already
  survives relaunch; it simply has no buttons. Smallest correct fix is to give it
  the pair card's `CashPaymentRequestActionSupport` wiring — a small feature.
- **`PAY-3` [P2]** — on a cross-currency handover the receiver is asked to attest
  to a figure in a currency that never changed hands. **Not fixable client-side:**
  `cash_payment_requests` carries no tender amount, currency or rate
  (`CashPaymentRequestFormatter.php:21-45`). Needs a wepay migration first.

### 3c. Not yet verified — the four workflow groups that stalled

These were never reached and are the top of the next pass:

- **Accessibility:** `A11Y-2`, `A11Y-3`, `A11Y-4`, `A11Y-5`
- **Bundles:** `NET-3`, `NET-5`, `NF-DS-01`, `NF-DS-02`
- **Push / perf / concurrency:** `PUSH-04`, `PUSH-05`, `PERF-3`, `PERF-5`,
  `QQ-CONC-3`, `QQ-CONC-4`, `QQ-CONC-5`
- **Tests / release:** `QA-1`, `QA-3`, `QA-4`, `QA-6`, `MON-2`, `DIR-4`,
  `REV-N4`, `SEC-03`, `SEC-05`

`QA-1` (PayViewModel has zero behavioural tests) and `QA-4` (finalize untested on
all three paths) are the two that most directly protect the money paths, and are
the brief's own §3.2.

### 3d. Owner action, not code

- **`REL-02` [P1]** — the three `[REQUIRED]` placeholders at
  `AppStore/Submission.md:181-183` (review phone number, OTP procedure, MyID
  review instructions) are still unfilled, and a review account whose `/me`
  carries `requires_identification` leaves no core flow reachable.
- **`REL-05` [P2]** — no block or report affordance anywhere in the app. A
  product feature.
- **`REL-04` [P2/P3]** — server-refused deletion dead-ends with no in-app support
  route; separately, 209 `ui_state_*` debug keys ship in the Release
  `Localizable.strings`.

### 3e. All backend work

Nine Phase 2 items plus the P2/P3 backend remainder are specified as applyable
patches with file, line and exact change in
`DesignReviews/2026-07-30-phase2-backend-patch-handoff.md`. **None has been
applied or tested** — this machine has no PHP, composer, vendor tree or database,
so `php artisan test` cannot run.

---

## 4. Phase 0.2 — live round-trip

**No live HTTP call was made**; no bearer token was available. Every ruling that
would have depended on one was instead verified statically against
`~/Desktop/wepay` @ `7d7e9f7`, and the record —including what remains provisional
without a live call — is at `DesignReviews/2026-07-30-live-roundtrip/README.md`.

The two findings the round-trip was most needed for were settled statically and
decisively: `is_verified` does not exist anywhere in the backend (`CON-03`), and
`GET /me/cash-payment-requests` is not routed (`REL-01`).
