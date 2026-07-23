# Qarz-Qurs — Full code audit

Date: 2026-07-23
Scope: iOS app (`App/`, `Core/`, `Features/`, `Models/`) + Laravel backend (`backend/`)
Method: 15-dimension multi-agent audit with adversarial verification of every finding, plus manual re-verification of findings whose verifier agent errored. iOS build confirmed green (Xcode 26.3, Debug/simulator). PHP not installed locally, so backend `phpunit` was not executed.

## Verdict

The codebase is well-engineered and clearly already hardened by prior remediation passes. The high-risk primitives are done right: **payment double-spend is genuinely prevented** by a real `UNIQUE(payer_id, idempotency_key)` constraint backing `insertOrIgnore` + `lockForUpdate` + review-token re-assertion inside a DB transaction; **OTP auth is solid** (hashed codes, per-challenge attempt lockout, resend cooldown, CSPRNG, non-prod-only fixed codes); **no secrets are committed** and `.env*` is correctly gitignored. Adversarial verification refuted 9 of 36 raw findings (including a claimed MyID biometric-match bypass and a claimed `Money::toMinor` corruption), which is a good signal the remaining findings are real.

Two findings rise above the rest and should be fixed before the next release: a **money-loss bug in obligation consolidation** and a **decode failure that makes the bundle-detail screen unloadable in common states**.

Totals: **2 high, 7 medium, 15 low, 3 info** (27 verified).

## iOS remediation status (2026-07-24)

All iOS-side findings are fixed on `main` (working tree), build green (Xcode 26.3), full test suite green including a new `QarzQursTests/AuditFixesTests.swift` (13 cases). Changes were adversarially re-reviewed (6 reviewers + verifiers): 0 surviving concerns.

| Finding | iOS fix | Location |
|---|---|---|
| H2 | `BundleSummary` decodes null totals via `decodeMinorUnitsIfPresent ?? 0` | `Models/ExpenseBundle.swift` |
| M4 | Session token bound to a random install-ID in Keychain **and** UserDefaults; reinstall (UserDefaults wiped) purges the token. Guards against locked-Keychain background launch; adopts legacy sessions so in-place updates don't log users out | `Core/TokenManager.swift` |
| M5 / M6 | Refresh guards `!isLoading && !isLoadingMore` so `resetPagination` can't race a page append | `ActivityViewModel`, `BalanceListViewModel` |
| M7 | Even-split fallback gated on `splitType == .equal`; custom splits without authoritative shares return nil instead of a fabricated even division (server preview remains authoritative) | `MoneyChatPaymentSupport.swift` |
| L9 | Deduped fetch path now applies the same `isCurrentSession` stale-session fence | `HomeViewModel`, `Pair/GroupSnapshotRepository` |
| L10 | `guard !isLoading` on detail-screen state-transition mutations | `DebtsViewModel`, `GroupDetailViewModel`, `PairDetailViewModel` |
| L11 | New `ExpenseParticipantStatus` enum (1/2/3, distinct from debt `ParticipantStatus`); `status` decoded leniently | `Models/ExpenseBundle.swift` |
| L14 | In-flight GET dedup uses a per-caller continuation registry: a cancelled caller detaches with `CancellationError` without cancelling the shared request | `Core/APIClient.swift` |
| I2 | `User` reconstructs identification from the flat `identification_status` shape returned by MyID completion; nested `/me` shape still wins | `Models/User.swift` |
| I3 | App-lock evaluation binds to `evaluatedPolicyDomainState`; a changed biometric enrollment sets `biometricStateChanged` | `Core/AppLockManager.swift` |

**Backend-only findings are intentionally not modified here** (separate repo/team). Outstanding for the backend owner: H1 (consolidation destroys REPAY_EXACT repay leg — money loss), M1 (`CurrencyConverter` overflow), M2 (missing `obligations` debtor/creditor index), M3 (`debts` decimal(12,2) width), L1–L8, L12, L13, L15, I1. H2, M7 and I2 also have an optional backend half (emit real bundle totals; include `participants.share_amount`/`obligations` in expense list payloads; return nested identification) — the iOS fixes above make the client correct regardless.

---

## HIGH

### H1 — Consolidating a REPAY_EXACT debt collection obligation destroys the repayment leg (money loss)
`backend/app/Domain/ObligationConsolidations/Actions/DecidePairObligationConsolidationProposalAction.php:187`

On accept, each source obligation is set to `CLOSED` instead of reaching `SETTLED`. For REPAY_EXACT debts the borrower's reverse repayment obligation is created **only** when the collection-phase obligation reaches `SETTLED` (`AllocateObligationPaymentCoreAction.php` → `maybeCreateRepayObligationForSettledDebtCollection`, gated on `SETTLED`). `CLOSED` is terminal and never becomes `SETTLED`, and the new consolidated obligation carries `source_type=CONSOLIDATION` (no repay hook). The consolidation reviewer is the borrower — i.e. the party who benefits from escaping repayment.

- **Scenario:** REPAY_EXACT pair debt: A must first give B 100 (collection obligation), then B repays A 100. A proposes consolidating the collection obligation; B accepts. The collection obligation is closed and the repay leg is never created — B never owes the 100 back. A loses 100.
- **Fix:** Exclude collection-phase REPAY_EXACT obligations from consolidation, or invoke the repay-obligation creation as part of accept when a closed source is a settled-equivalent REPAY_EXACT collection obligation.

### H2 — Empty or multi-currency expense bundle fails to decode → bundle detail screen unloadable
`Models/ExpenseBundle.swift:342-343` (client) + `backend/app/Domain/ExpenseBundles/Actions/ShowExpenseBundleAction.php:92-93` (server)

`BundleSummary.init` decodes `total_planned_amount`/`total_paid` with the non-optional `decodeMinorUnits(forKey:)` (`Core/Extensions.swift:283`), which **throws `typeMismatch` on a JSON `null`**. The backend emits both fields as `null` whenever a bundle has 0 expenses or spans ≥2 currencies (`$singleCurrencyTotals = count === 1 ? … : null`). Because `summary` is present-but-inner-null, the throw propagates and the **entire** `ExpenseBundle`/`BundleResponse` decode fails.

- **Scenario:** User creates a bundle and opens it before adding any expense (a draft with 0 expenses — also the entry point for adding items), or opens a mixed-currency bundle. The detail screen cannot load at all (generic decode error).
- **Fix (either side):** Backend — emit `Money::fromMinor(0)` instead of `null`. iOS — use `decodeMinorUnitsIfPresent(forKey:) ?? 0` (it already guards `decodeNil`).

---

## MEDIUM

### M1 — Integer overflow in `CurrencyConverter::convertMinor` breaks large cross-currency conversions
`backend/app/Domain/Shared/Support/CurrencyConverter.php:39`
`$amountMinor * $fromRateScaled` (rate scaled by 1e6) exceeds `PHP_INT_MAX` for large amounts and promotes to float; `roundDivHalfUp(int, int)` under `strict_types` then throws `TypeError` → HTTP 500 on every cross-currency preview/execute/consolidation for that obligation. **Fix:** compute the product and half-up division with `Brick\Math\BigInteger` (the pattern already used in `ExecutePayCoreAction::proportionalMinor`).

### M2 — Balance-recompute hot path full-scans `obligations`
`backend/database/migrations/2026_01_22_140843_create_obligations_table.php:39`
`obligations` has only scope-prefixed composite indexes; there is no index whose leftmost column is `debtor_id`/`creditor_id`. `SyncUserBalanceTotalsAction` runs a scope-agnostic `WHERE status=OPEN AND (debtor_id IN … OR creditor_id IN …)` inside every finalize/confirmation transaction, forcing an O(N) scan while holding locks. **Fix:** add standalone `obligations(debtor_id, status)` and `obligations(creditor_id, status)` indexes.

### M3 — `debts` money columns are `decimal(12,2)`; inconsistent + no max validation
`backend/database/migrations/2026_01_24_071445_create_debts_table.php:48`
`debts.finalized_amount` / `debt_participants.planned_amount` cap at ~10B, while `obligations`/`cash_payment_requests` use unbounded bigint minor-units and `borrow_requests` uses `decimal(14,2)`. `CreateDebtRequest` has no `max`. Under MySQL strict mode a large group debt (e.g. 20 members × 900M UZS) overflows the column and the finalize throws an unhandled 500 — the debt can never be finalized. **Fix:** standardize on bigint minor-units (or at least `decimal(14,2)`) and add an app-level max.

### M4 — Session token survives app uninstall → auto-authenticates previous user on reinstall
`App/AppState.swift:580` + `Core/TokenManager.swift:62`
iOS Keychain items persist across uninstall; the app never purges the token on a fresh install (no first-run marker). On reinstall, `resolveInitialSessionState()` reads the surviving Keychain token (`isLoggedIn == true`) while UserDefaults was wiped, and line 580 marks onboarding complete — dropping whoever reinstalls straight into the prior user's authenticated financial account. **Fix:** detect a fresh install via a UserDefaults marker (absent after reinstall) and `clearToken()` before session resolution; ideally also revoke the token server-side on logout.

### M5 — Pull-to-refresh during load-more corrupts Activity pagination (drops rows)
`Features/Activity/ActivityViewModel.swift:51`
`fetchObligations()` guards only `!isLoading`; `loadMore()` sets only `isLoadingMore`. A refresh can run `resetPagination()` while an in-flight `loadMore` holds pre-reset page numbers; the two async flows interleave at their `await` points and the stale page is appended onto the reset list, skipping a page of obligation rows. **Fix:** `guard !isLoading, !isLoadingMore` in `fetchObligations` (or route both through one re-entrancy gate).

### M6 — Same pagination race in `BalanceListViewModel`
`Features/Home/BalanceListViewModel.swift:52`
Identical defect as M5 in a second view model: `load(forceRefresh:)` guards only `isLoading` (line 52) while `loadMore()` sets only `isLoadingMore` (line 94) and holds `let page = nextPage` (line 98). A refresh resets pagination mid-flight and the resumed `loadMore` appends stale page-N rows and jumps `nextPage`, dropping a whole page. **Fix:** same one-line guard.

### M7 — Chat card shows an even 1/N split instead of the real custom share
`Features/Chats/MoneyChatPaymentSupport.swift:190,193`
The pair/group expense **list** payload (`ListPairExpensesController`) serializes scalar fields only — it omits `obligations` and `participants[].share_amount`. So in the chat feed `expenseNetAmount` can't use authoritative obligations, `explicitExpenseShareAmount` returns nil, and `pairExpenseShareAmount` falls to `displayAmount / participants.count` or `/ 2`. A custom-split pair expense (real shares 900/100) shows "you owe 500 / owed 500" and pre-fills the wrong pay amount. (Money movement is still server-bounded on execution, so this is a display/trust bug, not a loss.) **Fix:** include `participants[].share_amount` and/or `obligations` in the list payloads, or gate the even-split fallback on `splitType == .even`.

---

## LOW

- **L1 — REJECTED participant blocks terminal SETTLED.** `AllocateObligationPaymentCoreAction.php:480` — settle guards treat `REJECTED` like `PENDING`, so once every accepted participant fully pays but one participant rejected, the debt/expense stays `PARTIALLY_ACCEPTED` forever and the expense can never be `CLOSED`. Exclude `REJECTED` from the "unaccepted" predicate and re-run settlement on the reject path.
- **L2 — No cancel/expiry for a borrow request stuck PENDING/APPROVED.** `DecidePairBorrowRequestAction.php:51` — `CANCELLED` is never assigned from these states; the request lingers in the borrower's list forever. Add a borrower-initiated cancel and/or a stale-request expiry job.
- **L3 — MyID provider `session_id` binding is optional.** `CompleteMyIdVerificationAction.php:344` — `session_id` is compared with `required:false`; a missing provider `session_id` passes, weakening the 1:1 code↔session binding. Pass `required:true` and treat missing as mismatch.
- **L4 — `phone_confirmation_token` is not consumed on use.** `ResolveConfirmedPhoneAction.php:30` — token stays replayable for the ~10-min OTP window; can spin up multiple MyID sessions (bounded to the phone owner). Null out the hash / set `used_at` on first use.
- **L5 — Unbounded `note`/`description` inputs (no `max:`).** `CreateDebtRequest.php:36`, `CreateExpenseRequest.php:71`, `CreateGroupRequest.php:20`, several pair/group create controllers — 10 MB strings pass validation and are stored, broadcast, and CSV-exported. Add `max:2000` (mirroring `title`'s `max:255`).
- **L6 — Admin phone (PII) logged in plaintext.** `Admin/Api/FreshDatabaseController.php:38` — `Log::warning(…, ['admin_phone' => …])`; the log-viewer `redact()` doesn't mask phone numbers. Log only `admin_id`.
- **L7 — Production session cookie Secure/encrypt not enforced at runtime.** `config/session.php:172` — driven entirely by env; `.env.example` ships both `false` with only a comment, no runtime guard or `forceScheme('https')`. Assert both true in a provider `boot()` when `environment('production')`.
- **L8 — Raw MyID biometric/passport payloads retained indefinitely.** `CompleteMyIdVerificationAction.php:104` — every attempt persists the full provider payload (selfie + passport/PINFL), encrypted at rest but never pruned. Make `MyIdResponse` `Prunable` with a bounded window / null the payload after successful verification.
- **L9 — Deduplicated fetch bypasses the stale-session guard.** `Features/Home/HomeViewModel.swift:64` — the deduped `return await task.value` path skips the `isCurrentSession` fence the originator applies, so a consumer without its own guard can render the prior session's balances after a fast logout+login. Apply the guard on the deduped return path.
- **L10 — Detail-screen mutations lack a client re-entrancy guard.** `Features/Debts/DebtsViewModel.swift:176` (and `decideDebtParticipant`, `deleteDraftDebt`, `GroupDetailViewModel.leaveGroup/archiveGroup/addMembers`, `PairDetailViewModel.mutateBorrowRequest/decideConsolidation`) — no `guard !isLoading` before the first `await` and no idempotency key, so a double-tap fires two identical state-transition POSTs (backend state machine is expected to reject the second). Add `guard !isLoading`.
- **L11 — Expense participant acceptance `status` dropped by iOS model.** `Models/ExpenseBundle.swift:186` — `ExpenseParticipant` decodes only `user_id/full_name/share_amount`; the backend's `status` (PENDING/ACCEPTED/REJECTED) is discarded, so per-participant acceptance UI can't render. Add a `status` field backed by a **new** enum matching `ExpenseParticipantStatusEnum` (do NOT reuse the debt `ParticipantStatus` — its numbering differs).
- **L12 — Device-token registration reassigns an APNs token without ownership proof** *(reported medium; verifier corrected to low)*. `backend/app/Domain/Users/Actions/RegisterUserDeviceAction.php:23` — `firstOrNew(['device_token' => …])` then unconditionally sets `user_id` to the caller; whoever last POSTs a given token string owns its (globally-unique) row. Enables push hijack / DoS if a victim's token leaks. Require proof of possession before re-binding an existing token to a different user.
- **L13 — Idempotent replay of a fully-settling repayment returns 409 instead of the original result.** `backend/app/Domain/Debts/Actions/Core/AddDebtRepaymentCoreAction.php:121` (and `AddDebtContributionCoreAction.php:93`) — the OPEN/`remaining<=0` pre-checks run *before* the idempotency-aware allocator, so a legitimate retry (same `idempotency_key`) of a request that already fully settled returns `409 already_settled` rather than replaying the stored result. Consult the idempotency store first (mirror the unified `ExecutePay` `replayOrReject`).
- **L14 — In-flight GET de-dup ignores caller `Task` cancellation.** `Core/APIClient.swift:143` — the shared in-flight GET is an unstructured `Task`; cancelling the awaiting caller neither cancels it nor the URLSession request, and the caller's frame (capturing the ViewModel) stays alive until it completes. Race `task.value` against `withTaskCancellationHandler`, or `Task.checkCancellation()` around the await.
- **L15 (PLAUSIBLE) — Ledger FKs cascade on user delete while expenses restrict.** `create_obligations_table.php:26` — `obligations.creditor_id/debtor_id` (and `obligation_payments`, `user_balance_totals`) use `cascadeOnDelete`, but `expenses.*` use `restrictOnDelete`. Not reachable today (`DeleteAccountAction` only anonymizes and `FinancialExitGuardAction` blocks deletion with open balances), but a future hard-delete path would silently erase a counterparty's still-valid claim and leave stale cached balances. Make the ledger FKs `restrictOnDelete` for consistency.

---

## INFO

- **I1 — Nullable `idempotency_key` in the composite unique index.** `create_obligation_payments_table.php:31` — UNIQUE treats NULLs as distinct, so the index enforces nothing for NULL-keyed rows (`ConfirmCashPaymentRequestAction` inserts with `idempotency_key=null`). Safe today because the status-transition lock is the real guard; make the key NOT NULL or drop the misleading index and document that dedup is owned by the status machine.
- **I2 — MyID completion returns a flat `identification_status` the `User` decoder can't read.** `CompleteMyIdAuthController.php:72` — the completion endpoint returns a flat user shape while iOS `User` reads identification only from the nested `/me` shape; harmless today (only name fields are consumed) but a latent trap. Return the nested shape or add a top-level fallback CodingKey.
- **I3 — App-lock biometric evaluation not bound to `evaluatedPolicyDomainState`.** `Core/AppLockManager.swift:177` — a newly enrolled biometric (by someone who knows the passcode) unlocks in-app content; hardening gap, not a full bypass. Persist and compare `evaluatedPolicyDomainState`; force full re-auth on change.

---

## What is solid (verified, no action needed)

- **Payment idempotency / double-spend:** real `UNIQUE(payer_id, idempotency_key)` + `insertOrIgnore` + `lockForUpdate` + `PayReviewToken::assertCurrent` inside `DB::transaction` (`ExecutePayCoreAction`).
- **OTP auth:** hashed codes, per-challenge attempt lockout, resend cooldown, `random_int` CSPRNG, fixed codes gated to non-production (`VerifyPhoneOtpAction`, `RequestPhoneOtpAction`).
- **Secrets:** none committed; `.env*` gitignored; committed config contains only Laravel boilerplate comments.
- **Identity at rest:** MyID payloads use `encrypted` casts (the concern is retention, L8, not encryption).
- **iOS build:** `BUILD SUCCEEDED` (Debug/simulator, Xcode 26.3).
- **Refuted (correctly guarded), for the record:** claimed MyID biometric-match bypass (threshold is enforced by the provider), `Money::toMinor` corruption (`strict_types` promotes to float → TypeError, not silent wrap), and 7 others.

## Coverage & limitations

- Backend `phpunit` and GitLab CI (PHP 8.3/PostgreSQL) were **not** run here — PHP isn't installed on this machine. Run the suite before shipping the H1/M1/M3 backend fixes.
- iOS test coverage is thin (2 test files: `AppCapabilitiesTests`, `CashPaymentRecoveryTests`); consider a regression test for H2 (null-summary bundle decode) and M5/M6 (pagination race).
- This is a static + contract audit; no live device / staging run was performed.
