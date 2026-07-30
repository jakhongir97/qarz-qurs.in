# Qarz-Qurs — build 45 remediation brief

Paste everything below into a fresh Claude Code session opened on `~/Desktop/Qarz-Qurs`.

---

## Mission

Fix the 118 verified defects from the 2026-07-30 build-45 audit, in the order given, without
regressing the 211 green tests. The audit report is at
https://claude.ai/code/artifact/d8c32dc2-76dd-4817-a91f-cab72d5d7616 and the full finding ledger is
reproduced at the end of this brief. Do not re-run the audit — the findings are already
adversarially verified. Your job is remediation.

## The two repositories

| | Path | Role |
|---|---|---|
| iOS client | `~/Desktop/Qarz-Qurs` | Swift/SwiftUI, 179 files, ~71k LOC. Branch `main` at `4b4934e`, **9 commits ahead of origin — unpushed.** Version 1.0.0, build 45. |
| Real backend | `~/Desktop/wepay` | Laravel. Branch `dev` at `7d7e9f7` (2026-07-26). **This is the authoritative server contract.** |

## Hard rules — read these before touching anything

1. **`~/Desktop/Qarz-Qurs/backend/` is NOT a backend.** It is a hand-authored contract sketch, ~12
   weeks behind live, 109 files edited and never upstreamed, with a `routes/api.php` matching no real
   commit. It invents rules that do not exist (`review_token` on `POST /pay`, a 500-entry contacts
   cap, ~38 error codes, an `EnsureActiveGroup` middleware) **and it is missing real code** (it has no
   `is_netting` concept at all). Seven audit findings died because they cited it. **Never cite it as
   server behaviour. Always verify against `~/Desktop/wepay`.** If you find yourself reading a PHP
   file under `Qarz-Qurs/backend/`, stop and open the `wepay` equivalent instead.
2. **Do not push, and do not create PRs, without asking.** `main` is 9 commits ahead of `origin/main`
   and those 9 commits are the only copy of build 45's source. Getting them pushed safely is task 0.1.
3. **Commit style: no attribution.** No `Co-Authored-By`, no mention of Claude. One-line imperative
   subjects in the user's own voice; no body unless genuinely needed.
4. **A second Claude session has previously committed in this repo concurrently.** Run `git status`
   and `git log --oneline -3` before and after each commit. If the modified-file list grows between
   two consecutive `git status` calls, another session is live — stop and tell the user. Never
   `git add -A`; stage only your own hunks.
5. **Do not "fix" the localization key gap.** en 1,243 / ru 1,034 / uz 1,243 is correct: the 209-key ru
   shortfall is 100% `ui_state_*` debug-catalog keys. Shipping copy is at full three-language parity.
6. **Do not enable obligation consolidation.** It is disabled server-side, the client's hard-coded
   `false` is correct, and this was re-verified against the real backend.

## Build and test

```bash
cd ~/Desktop/Qarz-Qurs && xcodebuild test -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  -derivedDataPath /tmp/qq-dd -parallel-testing-enabled NO
```

Environment gotchas, all previously paid for:

- **Never pass `CODE_SIGNING_ALLOWED=NO`** — MyIdSDK is unsigned, the build exits 65 and **zero tests
  run** while still looking like a plain failure.
- **Capture `$?` before any pipe.** Piping `xcodebuild` into `tail`/`grep` yields the *pipe's* exit
  code, so a failed run reads as success.
- Serial mode prints `Test Case '-[…]' passed` (capital C); parallel prints `Test case '…' passed`. A
  grep tuned to one silently reports 0 for the other.
- If the run dies with `Failed to clone device … stuck in creation state`: `xcrun simctl delete
  unavailable`, `pkill -9 -f CoreSimulatorService`, re-run with `-parallel-testing-enabled NO`.
- New files need `xcodegen`? **No** — this project has a checked-in `.xcodeproj`, edit it directly or
  via Xcode. Do not introduce xcodegen.

Baseline to preserve: **exit 0, 211 tests, 0 failures.** Every phase below must end green.

---

## Phase 0 — before any code change

**0.1 Push the 9 unpushed commits** (ask first). Remote is `github.com/jakhongir97/qarz-qurs.in`.
Confirm `origin/main` matches before you start editing, so your work is separable from build 45's.

**0.2 Run one authenticated live round-trip per money endpoint against `https://qarz-qurs.uz/api`.**
This is the highest-value hour in the whole plan. 19 of the 118 findings are marked *plausible* only
because no live call has ever been made from this client. Specifically confirm:

- `GET /contacts` — does the payload contain `is_verified`? (decides `CON-03`, a P0)
- `GET /me/cash-payment-requests` — 404 or 200? (decides `REL-01`)
- `POST /groups/{id}/debts` — does it accept `creditor_id`?
- `POST /pay/preview` and `POST /pay` — full field-by-field response capture
- `GET /enums` — which feature flags are actually emitted
- Values of `OBLIGATIONS_PAIR_AUTO_NET_ENABLED` and `OBLIGATION_CONSOLIDATION_ENABLED` in production

Record every response body under `DesignReviews/2026-07-3x-live-roundtrip/`. If you cannot obtain a
token, say so explicitly and proceed on the audit's static rulings — but do not silently skip this.

---

## Phase 1 — client blockers (target: build 46)

Do these first; they are small, and two of them restore functions that are currently 100% dead.

**1.1 `CON-03` — restore the ability to create a 1:1 money chat.** `Features/ContactsViewModel.swift:48`
decodes `is_verified` with `?? false`, but the real backend emits no such key anywhere (`grep -rn
is_verified ~/Desktop/wepay/app ~/Desktop/wepay/routes` → nothing; `ListContactsController.php:19-24`
maps only `id`, `first_name`, `last_name`, `phone`). Every contact therefore decodes unverified,
`ContactsViewSections.swift:228` disables every row, and `createPair(with:)` — one call site, at
`ContactsView.swift:429` — is unreachable behind the guard at `:412`. Remove the gate, or default it
`true` for address-book links and let the server refuse. Add a test that a contacts payload *without*
`is_verified` still yields a tappable row.

**1.2 `DIR-1` — stop defaulting to `REPAY_EXACT`.** Both drafts default to `.repayExact`
(`Features/Debts/CreateDebtSupport.swift:5,235`), and `mode` is required server-side with no default,
so the client's undisclosed default is what persists — which is what arms the reverse-leg blocker.
Default both to `COLLECT_ONLY`, make `REPAY_EXACT` an explicit opt-in, and render the existing string
`debt_dir_repay_exact_stage_note` on the *creation* form (today it is only reachable from the detail
screen of an already-created debt). Also fix `REV-N1`: `CreatePairDebtView.swift:128` still hides the
mode picker inside a collapsed `DisclosureGroup` while the group form shows it top-level.

**1.3 `IDN-01` — stop swallowing the user's intent.** `7bdb7e7` replaced
`presentIdentityVerificationRequest(action)` with `awaitFreshIdentityResolution(action)`. The catch at
`App/AppState.swift:979` nils the pending action with no sheet, no error and no spinner, and the guard
at `:427` swallows every further tap for up to the 60s timeout. Fall back to the cached identity
decision; publish an `isResolvingIdentity` flag so the Profile row and action bars can show state.
Also handle `resolveActionAwaitingIdentityState`'s `case .unknown: break` at `:439-448`.

**1.4 `REL-01` — stop lying about the cash inbox.** Set
`Features/Activity/ActivityViewSupport.swift:355` to `.localOnly` (that branch already exists and is
localized in all three languages), suppress the `error_code_resource_gone` banner for a route-level
404 on `.meCashPaymentRequests`, and update the test at
`QarzQursTests/CashPaymentRecoveryTests.swift:208-210` which currently pins `.serverListed`. If
phase 0.2 shows the route now exists, do the opposite and delete the `.localOnly` branch.

**1.5 Release configuration.** Set `CODE_SIGN_ENTITLEMENTS = "Qarz-Qurs.Release.entitlements"` in the
app target's **Release** configuration in `Qarz-Qurs.xcodeproj/project.pbxproj`. That file already
exists with `aps-environment = production` and is currently referenced by no configuration, while both
configs point at the `development` one. Then verify on a real TestFlight install that a push arrives.

**1.6 `STATE-1` — stop the app lock unmounting the UI.** `App/QarzQursApp.swift:163` rebuilds the whole
authenticated tree on every background transition, so every app switch resets the tab and discards
typed drafts. Delete the `if !shouldProtectAuthenticatedContent` wrapper and rely on the
`.opacity` / `.allowsHitTesting` / `.accessibilityHidden` modifiers already present at `:175-177`.

**1.7 `A11Y-1` — make the chat pills tappable.** Add
`.contentShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))` after the
`MoneyChatActionPillBackground` modifier in `actionPill`
(`Features/Chats/MoneyConversationComposer.swift:188`). On iOS 26 `glassEffect` paints without
hit-testing, so roughly 85% of each 56pt Add/Pay pill is currently dead. Two sibling sites already do
this correctly (`AuthViews.swift:256`, `MoneyChatScreenScaffold.swift:172`) — match them.

**Gate:** build green, 211+ tests passing, and a manual pass on the simulator confirming a new 1:1
chat can be created, the Verify button responds on a throttled connection, and both chat pills accept
a tap at their edges.

---

## Phase 2 — backend blockers (`~/Desktop/wepay`)

These are money-correctness defects and cannot be fixed from the client. If you do not have write
access to `wepay`, produce a precise patch-level handoff doc per item instead, with file, line, and
the exact change — do not hand back prose.

**2.1 `DIR-REV` — the pair endpoint stores the lender in the borrower slot.** This is the single most
serious finding in the audit. `recipient_id` **is** the borrower (`DebtModeEnum.php:13-23`). The group
path honours that (`CreateDebtAction.php:39`). The pair path inverts it:
`CreatePairDebtController.php:65-72` maps the default `direction=they_owe_me` to
`[$creditorId,$debtorId] = [$actorId,$partnerId]`, then `CreatePairDebtAction.php:90` passes
`recipientId: $creditorId`. So on settlement `AllocateObligationPaymentCoreAction.php:439-500` (gated
`:453` mode + `:458` creditor==recipient) writes a reverse `OPEN` obligation **against the lender**,
and `maybeSettleDebtIfComplete` at `:555-565` refuses to close the debt. Your own
`docs/flow_images/04-cash-settlement.svg` says "Debt cleared, balance back to zero" — the code does
not do that. Fix the role mapping so `recipient_id` is the borrower in both directions, or refuse the
`REPAY_EXACT` + `they_owe_me` combination outright. Add a feature test for both pair directions:
create → accept → pay in full → assert the debt is SETTLED and **no** new obligation exists.

**2.2 `BUNDLE-N1` / `BUNDLE-N3` — bundle attach destroys accepted debts and voids handed-over cash.**
`AddExpenseBundleItemsAction.php:127` calls `supersedePerExpenseObligations` at **attach** time, `:238`
hard-deletes already-ACCEPTED obligations, and `:241` immediately restates balances. There is no soft
delete and no detach/un-finalize route (`routes/api.php:200-222`). Worse, the guard at `:216-231`
checks only `ObligationPaymentAllocation` — a **pending cash reservation is not an allocation**, and
`cash_payment_request_allocations` is declared `cascadeOnDelete`
(`2026_05_02_000003_create_cash_payment_requests_tables.php:47`). So attaching an expense deletes a
pending handover's reservation: the cash is in the receiver's hand and can never be recorded, and
finalize re-bills the payer. Supersede instead of hard-deleting, keep the acceptance snapshot, extend
the guard to pending cash reservations, and add a detach route.

**2.3 `CRIT-01` — the borrow-request handover is an absorbing dead end.** `DISPUTED` is never a
from-state anywhere in the `BorrowRequestStatusEnum` write set; `FAILED_RETRYABLE` and `CANCELLED` are
never written at all, yet the client renders strings for both. Once
`MarkBorrowRequestCashHandedOverAction.php:71-74` runs, the lender cannot retreat
(`CancelPairBorrowRequestDisbursementAction.php:68-74`). The only escape,
`borrow-requests:expire-stale-cash-handovers` (`routes/console.php:10`), is **never scheduled** —
there is no `withSchedule` in `bootstrap/app.php` and no `app/Console/Kernel.php` — while the client
displays a 24h deadline from its own config. Schedule the command, make `DISPUTED` recoverable, and
remove the two dead enum values from the client.

**2.4 `NEW-PAY-A` — pending cash requests never expire.** `expires_at` is never written and
`CashPaymentRequestStatusEnum::EXPIRED` is never assigned; the column is only read back by
`CashPaymentRequestFormatter.php:40`. Because netting and pay both reserve on `PENDING`, one abandoned
request reserves its obligation forever and every further `POST /pay` for it returns
`payment.no_open_obligations`. Write `expires_at`, sweep to `EXPIRED`, and schedule the sweep.

**2.5 `F-API-03` / `PAY-1` — ship `GET /me/cash-payment-requests`.** It is the only one of the client's
75 paths absent from the backend. Without it a **group-scope** receiver has no way at all to confirm
cash; a pair-scope receiver only works by accident, because the pair-history payload happens to carry
the row.

**2.6 `NET-4` — stop reporting netted amounts as paid.** `ListCurrentUserBalanceItemsAction.php:51-56`
sums `obligation_payment_allocations` with no `is_netting` predicate, so a partly-netted obligation
reports money as "paid" that never moved. Add the predicate and expose the flag so the client can name
an offset as an offset. (Note: the *money-minting* version of this charge is **refuted** — the real
backend already excludes netted amounts from the reverse claim at
`AllocateObligationPaymentCoreAction.php:513-527`. Do not "fix" that.)

**2.7 `NEW-MON-B` — the representability assertion never runs on expenses or payments.**
`Money::assertUnitIsRepresentable` is only reachable when a `CurrencyCodeEnum` is passed
(`Money.php:133-135`), and every expense/payment call site omits it — while debts and borrow requests
pass it. So UZS tiyin is accepted on expenses and rejected on debts, for the identical amount. Pass
the currency at every call site.

**2.8 `CRIT-03` — close the exit-guard hole.** Account deletion blocks on open obligations but not on a
`PENDING` cash request where the deleting user is the **receiver**, so a borrower can delete their way
out of confirming cash they have already received.

**2.9 `CRIT-02` — assert the push driver at boot.** The cash-confirmation flow depends entirely on a
push whose driver defaults to null. Fail loudly if it is unset.

**Gate:** a feature test per item, and a green `php artisan test`.

---

## Phase 3 — the P1 remainder, then P2, then P3

Work the ledger below in order. Group commits by subsystem, not by severity, so each commit is
reviewable: contacts, identity, pay, netting, bundles, money math, state/lifecycle, accessibility,
localization, tests, performance.

Two structural tasks belong here, and they protect everything above:

**3.1 Put the suite on CI.** There is no shared scheme, no test plan and no CI — the 211-green result
has only ever run on one Mac. Share the scheme, add a test plan, wire GitHub Actions.

**3.2 Close the test gaps that let the blockers through.** 8 of 15 view models are never instantiated,
including `PayViewModel` — the only type that issues `POST /pay`. Finalize has no test on any of its
three paths (the one test that names it passes `finalize: { true }`). Replace the `throw XCTSkip` at
`QarzQursTests/AppCapabilitiesTests.swift:2720` with a real failure; it currently converts the exact
regression two tests guard against into a silent SKIP while the run still exits 0. Add a
decode-fidelity test per money model that asserts against a **captured real response body** from phase
0.2 — that class of test is precisely what would have caught `CON-03`.

---

## Do not

- Do not re-audit. The findings are verified; 30 of 159 raised claims were already refuted.
- Do not cite `Qarz-Qurs/backend/` for anything.
- Do not widen scope into a redesign. Several earlier passes already worked 201 UI/UX findings.
- Do not mark an item done because it compiles. Each needs its stated failure scenario exercised.
- Do not claim a live-server behaviour you did not observe. If phase 0.2 did not happen, say so in the
  commit body and mark the item provisional.

## Report back with

1. What landed, per finding id, with commit hashes.
2. Which items you could not fix and precisely why.
3. The phase 0.2 round-trip results — they change the severity of several items.
4. Final `xcodebuild test` output: exit code and test count.

---

## The ledger — 118 verified defects

5 P0 · 24 P1 · 45 P2 · 44 P3. `CLIENT` = fix in `~/Desktop/Qarz-Qurs`; `BACKEND` = fix in
`~/Desktop/wepay`. `confirmed` = the consequence follows from code that was read; `plausible` = a
live-server, device or Apple decision settles it (see phase 0.2).

- **`BUNDLE-N1`** [P0] [BACKEND] [confirmed] — Attaching an expense to a bundle voids a pending cash handover, making received cash permanently unrecordable and re-billing the payer
  - `wepay/app/Domain/ExpenseBundles/Actions/AddExpenseBundleItemsAction.php:216`
  - Fix: Port the guard the spec already specifies: in AddExpenseBundleItemsAction::supersedePerExpenseObligations, before the delete at :238, refuse with 409 `expense_bundle.expense_has_active_cash_reservation` when any cash_payment_request_allocations row on those obligation ids belongs to a request in…
- **`CRIT-01`** [P0] [BACKEND] [confirmed] — The borrow-request cash handover is an absorbing dead end, and the deadline the app shows is one the server cannot enforce
  - `wepay/routes/console.php:10`
  - Fix: Schedule the reaper (or run it from cron) and surface its real state; make DISPUTED a recoverable from-state; remove the two dead enum values from the client; and stop displaying a deadline the server does not enforce.
- **`DIR-REV`** [P0] [BACKEND] [confirmed] — The pair endpoint stores the lender in the borrower slot, so repaying a REPAY_EXACT pair debt opens an equal debt against the person who lent the money
  - `wepay/app/Http/Controllers/Api/Pairs/Debts/CreatePairDebtController.php:65`
  - Fix: Fix the pair role mapping so recipient_id is the borrower in both directions, or refuse the REPAY_EXACT + they_owe_me combination outright. A disclosure string does not fix this — the recorded parties are wrong. Client-side, default both drafts to COLLECT_ONLY in the meantime.
- **`CON-03`** [P0] [CLIENT] [plausible] — `is_verified` defaults to false and hard-disables every Friends row; the real backend dev clone (2026-07-26) does not return the field, which would make starting any 1:1 money chat impossible app-wide (single call site) while blaming the friend
  - `Features/ContactsViewModel.swift:48`
  - Fix: Gate the release on one authenticated `GET /contacts` round-trip against qarz-qurs.uz and confirm `is_verified` is present. Until then do not let an absent field mean "unverified": treat missing as verified for address-book-sourced links (the spec guarantees it) or keep the row tappable and let the…
- **`DIR-1`** [P0] [CLIENT] [confirmed] — Both create-debt forms default DebtMode to REPAY_EXACT and neither caption discloses the reverse leg, so a plain loan/gift recorded on the default is set up to manufacture an equal reverse obligation against the lender once it is repaid
  - `Features/Debts/CreateDebtSupport.swift:235`
  - Fix: Default `CreateGroupDebtDraft.mode` and `CreatePairDebtDraft.mode` to `.collectOnly` (the mode that means "no repayment expected" and is correct for every ordinary loan/collection), and make REPAY_EXACT an opt-in that renders the round-trip sentence already in the catalogue…
- **`BUNDLE-DESTROY`** [P1] [BACKEND] [confirmed] — Bundle finalize is creator-only and mints obligations between counterparties who never consented, with no detach, delete or un-finalize route
  - `wepay/app/Domain/ExpenseBundles/Actions/FinalizeExpenseBundleAction.php:230`
  - Fix: Require every affected participant to accept the final schedule before it becomes binding; supersede rather than hard-delete, keeping the acceptance snapshot; and add a detach/un-finalize route so a mistake is recoverable.
- **`BUNDLE-N2`** [P1] [BACKEND] [confirmed] — A participant who accepts after bundle finalization is never charged, and the payer absorbs the share forever — the bundle can never be recomputed
  - `wepay/app/Domain/Obligations/Actions/CreateObligationsFromExpenseAction.php:196`
  - Fix: Either (a) block finalization while any participant of any bundled expense is PENDING — the rule the vendored spec already states as 409 expense_bundle.participants_pending — or (b) make DecideExpenseParticipantAction, when $locked->bundle_id points at an ACTIVE bundle, mint the incremental…
- **`BUNDLE-N3`** [P1] [BACKEND] [confirmed] — Adding expenses to a bundle deletes their accepted obligations immediately; a draft that is never finalized erases the debt from every balance with no way to restore it
  - `wepay/app/Domain/ExpenseBundles/Actions/AddExpenseBundleItemsAction.php:238`
  - Fix: Move supersedePerExpenseObligations out of the attach path and into FinalizeExpenseBundleAction, so per-expense obligations are superseded only at the moment the net set replaces them, inside the same transaction. If it must stay at attach time, add SoftDeletes to obligations plus a…
- **`CRIT-02`** [P1] [BACKEND] [confirmed] — Cash-settlement notifications ride a push driver that defaults to null, so the one message the confirm flow depends on may never be sent
  - `wepay/app/Domain/Notifications:0`
  - Fix: Assert the push driver at boot and fail loudly if unset; add the list route so the flow has a pull fallback that does not depend on delivery.
- **`CRIT-03`** [P1] [BACKEND] [confirmed] — The financial exit guard lets a borrower delete their way out of confirming cash they have already received
  - `wepay/app/Domain/Users/Actions/DeleteAccountAction.php:0`
  - Fix: Add pending cash-payment requests where the user is receiver to the exit guard, and resolve or reassign them before anonymising the account.
- **`NET-4`** [P1] [BACKEND] [confirmed] — Spec pair auto-netting writes real ObligationPayment rows attributed to the debtor, and the client (which has no set-off concept) renders them as "Paid" on a debt nobody paid
  - `wepay/app/Domain/Obligations/Actions/NetPairSameCurrencyObligationsAction.php:200`
  - Fix: Server: mark set-off allocations as a distinct kind (e.g. `source = 'netting'` on `obligation_payments`) or, better, model an explicit offset entry instead of a synthetic payment, and require both parties' consent as the consolidation flow already does. Client: once such a marker exists, render…
- **`NET-7`** [P1] [BACKEND] [confirmed] — Bundle finalize writes off a rejecting participant's share against the payer, and the client's bundle hero keeps printing the full planned total beside obligations that do not reconcile to it
  - `wepay/app/Domain/ExpenseBundles/Actions/FinalizeExpenseBundleAction.php:230`
  - Fix: Client-side, this is fixable presentation and it matters: show the reconciliation on the bundle hero (planned = your own share + obligations + written-off/rejected shares), list per-participant acceptance status for each bundled expense so the creator can see who rejected before he finalizes, and…
- **`NET-N1`** [P1] [BACKEND] [confirmed] — Auto-netting extinguishes a user's claim with zero record: no timeline row, no notification, no copy in any of the three languages
  - `wepay/app/Domain/Obligations/Actions/NetPairSameCurrencyObligationsAction.php:195`
  - Fix: Emit a first-class netting event: (1) call BroadcastScopeUpdateAction with type 'obligations.netted' from ApplyScopeAutoNettingAction when `netted_minor > 0`, carrying the per-currency totals it already returns; (2) add a `netting` row type to GetPairHistoryAction sourced from `obligation_payments…
- **`NEW-MON-A`** [P1] [BACKEND] [confirmed] — Group expense create advertises share_amount/planned_amount as `integer` but interprets any number as MAJOR units — a 100x overstatement that passes every sum check
  - `wepay/app/Http/Controllers/Api/Groups/Expenses/CreateExpenseController.php:160`
  - Fix: In /Users/jakhongirnematov/Desktop/wepay/app/Http/Controllers/Api/Groups/Expenses/CreateExpenseController.php replace the `integer` rules at :160 and :180 with the pair endpoint's explicit decimal contract — `['required','numeric','gt:0','regex:/^\d+(?:\.\d{1,2})?$/']` — validate FIRST, then…
- **`NEW-MON-B`** [P1] [BACKEND] [confirmed] — Every expense and payment endpoint calls Money::toMinor WITHOUT a currency, so assertUnitIsRepresentable never runs — UZS tiyin is accepted on expenses and payments while debts and borrow requests reject it
  - `wepay/app/Domain/Shared/Support/Money.php:133`
  - Fix: Thread the resolved CurrencyCodeEnum into every expense and payment toMinor call — the currency is already in scope at each site (CreatePairExpenseController.php:83, CreateExpenseController.php:102-105, and PreparePayAmountAction.php:52-55 for the pay rail). Then apply…
- **`NEW-PAY-A`** [P1] [BACKEND] [confirmed] — Pending cash handover never expires and permanently blocks re-payment of the reserved amount
  - `wepay/app/Domain/Payments/Models/CashPaymentRequest.php:38`
  - Fix: Server: populate expires_at when creating the request (ExecutePayCoreAction.php:297-309) and add a scheduled command that flips PENDING past expires_at to EXPIRED, releasing the reservation. Until then, at minimum give the 409 a distinct code (payment.amount_reserved_by_pending_cash) so the client…
- **`REV-N2`** [P1] [BACKEND] [confirmed] — The signed acceptance document never discloses the reverse leg in any language, and the client decodes debt.mode into the document model but never renders it
  - `wepay/app/Domain/Obligations/Actions/BuildObligationAcceptanceDocumentAction.php:144`
  - Fix: Add a mode-conditional sentence to the acceptance payload server-side (and a matching en/ru/uz key client-side) that states the reverse phase explicitly for mode=2, and surface `document.debt.mode` on the acceptance card so the decoded field is actually shown. Until the server changes, the client…
- **`A11Y-1`** [P1] [CLIENT] [confirmed] — iOS 26 glassEffect paints the chat Add/Pay pills but gives them no hit region — ~85% of each pill is dead
  - `Features/Chats/MoneyConversationComposer.swift:246`
  - Fix: Add `.contentShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))` after the `.modifier(MoneyChatActionPillBackground(...))` on line 188 (i.e. inside `actionPill`, after the background is applied), matching AuthViews.swift:257 and MoneyChatScreenScaffold.swift:173.
- **`DIR-3`** [P1] [CLIENT] [confirmed] — Group chat's `return -totalAmount` bypasses `allowNonParticipantFallback: false`, so every non-creditor member — non-participants and not-yet-accepted participants — is told they owe the FULL debt total and offered a Pay button prefilled with it
  - `Features/Chats/MoneyChatPaymentSupport.swift:170`
  - Fix: In `debtNetAmountWithoutObligations`, treat a nil `participants` the same as an unmatched participant: `guard let participants = debt.participants else { return allowNonParticipantFallback ? -totalAmount : nil }`. With `allowNonParticipantFallback: false` the group chat then shows no Pay button…
- **`IDN-01`** [P1] [CLIENT] [confirmed] — Every identity-gated action (Verify, Pay, Create debt/expense, Consolidate) silently no-ops when GET /me fails or is slow — no sheet, no error, no spinner; also hits VERIFIED users on any cold launch
  - `App/AppState.swift:979`
  - Fix: Do not let a failed identity re-check swallow the user's intent. In the `fetchMeNow` catch (AppState.swift:971-980) and in `resolveActionAwaitingIdentityState`'s `.unknown` arm (AppState.swift:446-447), fall back to the cached decision instead of dropping: if the last known `identityAccessState`…
- **`MON-1`** [P1] [CLIENT] [confirmed] — UZS group/pair equal split leaves a sub-soʻm residual that renders "0 soʻm" and cannot be paid through any per-obligation flow (only the scope-wide "Pay all" clears it)
  - `Features/Expenses/ExpenseDomainSupport.swift:226`
  - Fix: Mirror the debt path in the expense path: (a) in `ExpenseCreationSupport.validateInput`, refuse an `.equal` split whose total is not a multiple of `participants.count * MoneyCodec.minorStep(for: currencyCode)` (reuse the `equal_split_divide_evenly` copy), or convert equal to an explicit custom…
- **`MON-2`** [P1] [CLIENT] [confirmed] — Equal-split preview suppresses the quantisation leftover, so the stated per-person share can be 1 soʻm below the share the server actually creates and the parts do not sum to the bill
  - `Features/Expenses/CreateExpenseView.swift:103`
  - Fix: Compute the preview from the same quantised split that is actually submitted (after MON-1's fix the remainder is zero by construction and the preview becomes exact). Until then, either name the residue ("1 soʻm is not distributed") or add it to the first share so the displayed shares always sum to…
- **`PERF-1`** [P1] [CLIENT] [confirmed] — One failed /pairs/{id}/history refresh erases the entire on-screen pair money conversation
  - `Features/Pairs/PairDetailViewModel.swift:64`
  - Fix: Do not clear historyItems/historyPagination in the catch. Keep the loaded pages and only fall through to the legacy lists when historyItems is empty (i.e. the history endpoint has never succeeded); when it has, treat the failure as a stale-data condition and surface it as a banner over the retained…
- **`QQ-CONC-2`** [P1] [CLIENT] [confirmed] — Pair chat history: refreshPairHistorySnapshot does a read-modify-write of historyItems across an await and bypasses refreshGate, discarding a scrolled-in page while the cursor advances past it
  - `Features/Pairs/PairDetailViewModel.swift:291`
  - Fix: Two changes. (1) Snapshot-and-fence: capture `let requestRevision = historyRevision` at the top of refreshPairHistorySnapshot, bump historyRevision in loadMoreHistoryIfNeeded and in refreshPairHistorySnapshot itself, and re-read `historyItems` AFTER the last await — recomputing…
- **`REL-01`** [P1] [CLIENT] [confirmed] — Activity cash-confirmation inbox 404s on production every time the tab appears and reports it with the wrong copy ("no longer available"); the account-wide pending list and its badge never populate for a receiver
  - `Features/Activity/ActivityViewSupport.swift:355`
  - Fix: Do not ship build 45 against production until GET /api/me/cash-payment-requests exists. If the release must go out first, flip Features/Activity/ActivityViewSupport.swift:355 to `.localOnly` (the branch already exists, is localized in all three languages, and is covered by…
- **`REL-02`** [P1] [CLIENT] [plausible] — If the review account's /me carries requires_identification, MyID replaces the Chats tab, Home contacts and the Pay flow, leaving no core flow reachable — and the review credentials/MyID instructions are still unfilled placeholders
  - `Features/Chats/ChatsView.swift:87`
  - Fix: Before submitting: (a) provision a review-only identity path scoped to one allowlisted reviewer account that returns `identification.status = 2` without a real MyID session, and document it verbatim in the App Review notes; (b) fill the three `[REQUIRED]` values at Submission.md:181-183 and the…
- **`REV-N1`** [P1] [CLIENT] [confirmed] — Pair create-debt form still hides the mode picker inside collapsed More options — the group form was fixed, the pair form was not
  - `Features/Pairs/CreatePairDebtView.swift:128`
  - Fix: Move CreateDebtModePicker out of the DisclosureGroup in CreatePairDebtView.swift so it renders inline right after the direction Label (mirroring CreateDebtSections.swift:129-143), and carry the group form's comment across so the asymmetry cannot be reintroduced.
- **`SEC-01`** [P1] [CLIENT] [plausible] — Release config points at Qarz-Qurs.entitlements (aps-environment=development) while PUSH_APP_ENV=production; whether the shipped binary is actually mis-signed depends on Xcode's export-time APS substitution, which cannot be observed from the repo
  - `Qarz-Qurs.xcodeproj/project.pbxproj:1358`
  - Fix: Set `CODE_SIGN_ENTITLEMENTS = "Qarz-Qurs.Release.entitlements";` in the app target's Release configuration (project.pbxproj:1358) so the shipped binary carries aps-environment=production, keeping Qarz-Qurs.entitlements (development) on Debug only. Then re-archive; a build whose entitlement and…
- **`STATE-1`** [P1] [CLIENT] [confirmed] — App lock rebuilds the entire UI tree on every background transition — tab, navigation stack, sheets and unsaved drafts are destroyed
  - `App/QarzQursApp.swift:163`
  - Fix: Keep `rootContent` mounted unconditionally and rely on the `.opacity` / `.allowsHitTesting` / `.accessibilityHidden` modifiers already present at QarzQursApp.swift:175-177 (plus the existing `AppPrivacyShield` for the `.background` snapshot). Delete the `if !shouldProtectAuthenticatedContent`…
- **`NET-8`** [P2] [BACKEND] [confirmed] — A disputed cash payment stops reserving its obligation, so a disputed claim becomes eligible for auto-netting and for being bundled (which deletes it)
  - `wepay/app/Domain/Obligations/Actions/NetPairSameCurrencyObligationsAction.php:222`
  - Fix: Treat DISPUTED as blocking wherever PENDING blocks: include it in the reservation query used by the netting actions, and refuse bundle attachment for any expense whose obligations carry a disputed cash request (a distinct code, e.g. `expense_bundle.expense_has_disputed_payment`, mapped…
- **`NET-N3`** [P2] [BACKEND] [confirmed] — Netting runs inside the cash-confirm transaction with an unlocked planning read, so a concurrent allocation can roll back a cash confirmation the receiver already accepted
  - `wepay/app/Domain/Payments/Actions/ConfirmCashPaymentRequestAction.php:115`
  - Fix: Two independent fixes, both cheap: (1) move the `applyScopeAutoNetting` call in ConfirmCashPaymentRequestAction OUT of the transaction closure, matching CreateObligationFromDebtAction.php:264-268, so netting can never roll back a confirmed cash receipt; and (2) make netting non-fatal and…
- **`NET-N4`** [P2] [BACKEND] [confirmed] — Consolidation can be switched on server-side at runtime but /enums never emits the flag, so the client's hard-coded false makes the enablement unreachable forever
  - `wepay/app/Domain/Obligations/Actions/ApplyScopeAutoNettingAction.php:41`
  - Fix: Server: add the capability to the /enums payload next to the payments one — `'features' => ['obligation_consolidation' => ['enabled' => $this->consolidationFeatureGate->enabled()]]`, reusing EnsureObligationConsolidationEnabledAction::enabled() (it is already a public method for exactly this). The…
- **`NET-N5`** [P2] [BACKEND] [confirmed] — Nothing in the real backend ever writes expires_at or sets a cash request EXPIRED, so one abandoned PENDING request reserves its obligation forever and permanently blocks netting and consolidation for it
  - `wepay/app/Domain/Payments/Enums/CashPaymentRequestStatusEnum.php:17`
  - Fix: Server: set `expires_at = now()->addMinutes(config('payments.cash_requests.expires_minutes', 1440))` when a cash payment request is created, and add a scheduled command that transitions PENDING requests past `expires_at` to EXPIRED (the enum case and the admin dashboard counter already expect it).…
- **`NEW-PAY-B`** [P2] [BACKEND] [confirmed] — Equal-split remainder is distributed in tiyin, so zero-decimal currencies get unsettleable fractional shares
  - `wepay/app/Domain/Expenses/Actions/Core/CreateExpenseCoreAction.php:260`
  - Fix: Distribute the split remainder in Money::minorStep($currency) units instead of single minor units in both split actions, so a zero-decimal currency's shares differ by 1 whole soʻm and always re-sum to the total.
- **`A11Y-2`** [P2] [CLIENT] [plausible] — Money figures in the pair/group chat bubbles and thread hero truncate at accessibility Dynamic Type sizes (lineLimit(1) floor is too high)
  - `Features/Chats/MoneyConversationBubbleSections.swift:129`
  - Fix: Mirror BalanceListRowSections.swift:88-104: when `dynamicTypeSize.isAccessibilitySize`, put the amount on its own full-width line (drop the avatar column / raise the bubble cap) and allow `lineLimit(2)` with `.fixedSize(horizontal: false, vertical: true)` so the figure wraps rather than truncates;…
- **`A11Y-3`** [P2] [CLIENT] [plausible] — Chat bubble and chat-directory amounts have no VoiceOver spoken form — the ASCII-space grouping is read as several separate numbers
  - `Features/Chats/MoneyConversationBubbleSections.swift:134`
  - Fix: Add `.accessibilityLabel(spokenAmount)` to MoneyConversationBubbleSections.swift:129 (thread the minor-unit value + currency code through `MoneyChatItemPresentation` and format it with `MoneyCodec.voiceOverAmountString`), and use the same for `ChatsConversationRowItem.amountText` when composing…
- **`A11Y-4`** [P2] [CLIENT] [confirmed] — iPad: no readable-width cap on any of the four tab roots, and bubble width is measured from UIScreen instead of the window
  - `Features/Home/HomeView.swift:262`
  - Fix: Wrap each tab root's content column in `.frame(maxWidth: 560).frame(maxWidth: .infinity)` (the AuthScaffold.swift:28-30 pattern) or gate a two-column layout on `horizontalSizeClass == .regular`; replace `UIScreen.main.bounds.width` at MoneyConversationBubble.swift:244 and…
- **`CON-02`** [P2] [CLIENT] [confirmed] — Limited contacts access is never disclosed: a 3-of-800 selection is reported as a complete sync ("Your contacts are up to date"), and a later limited sync silently deletes previously linked friends server-side
  - `Features/ContactsViewModel.swift:371`
  - Fix: Keep a limited-access signal in the view model (the deleted `hasLimitedContactAccess` computed property) and (a) never report `.upToDate`/`.found` alone under `.limited` — report the selection-scoped truth, e.g. a new `ContactsSyncStatus` case naming how many contacts are shared; (b) always offer…
- **`CON-04`** [P2] [CLIENT] [confirmed] — The reminder card's "Sync contacts" CTA is a silent no-op while the initial fetch is in flight, and logs a false contacts_sync_failed
  - `Features/Profile/ContactsView.swift:161`
  - Fix: Disable the reminder card's CTA on `viewModel.isLoading` (as the Sync row already is), or make `syncDeviceContacts()` await/queue instead of silently returning false; and do not track `contacts_sync_failed` for the pre-flight bail, which is not a failure.
- **`DIR-2`** [P2] [CLIENT] [confirmed] — Pair create form keeps the DebtMode picker inside a collapsed "More options" while the group form now shows it top-level, so the two surfaces disclose the settlement rule unequally
  - `Features/Pairs/CreatePairDebtView.swift:128`
  - Fix: Move `CreateDebtModePicker` out of the `DisclosureGroup` in CreatePairDebtView (place it directly after the direction Label at :122, mirroring CreateDebtSections.swift:139) so the pair and group forms expose the same load-bearing choice. Separable from DIR-1: that one changes which value is…
- **`DIR-4`** [P2] [CLIENT] [confirmed] — The REPAY_EXACT reverse-leg payable has no stage check, so a creditor is offered a Pay button on their own still-open receivable (the bubble text stays correct; the tap can only 409)
  - `Features/Chats/MoneyChatPaymentTargetSupport.swift:119`
  - Fix: Require positive evidence that the reverse leg is live before offering it: only return the creditor-side amount when `debt.obligations` contains an OPEN row with `debtorId == currentUserId` (i.e. drop the branch entirely and let `/me/balances` targetOptions be the sole source, as the pair-history…
- **`F-API-02`** [P2] [CLIENT] [confirmed] — The /pay idempotency key dies with the pay sheet and the server's four `payment.idempotency_*` codes are unmapped: a timed-out cash settlement becomes permanently unrecordable, and reopening the sheet mints a duplicate pending handover that can never be confirmed
  - `Features/Payments/PayDomainSupport.swift:159`
  - Fix: Persist the execute idempotency key with its fingerprint outside the view model (UserDefaults/Keychain keyed by user id + fingerprint, cleared on a terminal server answer), so a reopened sheet or a relaunched app replays the same uuid and the server's replay path (`idempotent_replay`) returns the…
- **`F-API-06`** [P2] [CLIENT] [confirmed] — Both money repositories answer a failed fetch with unbounded-stale cache reported as success — so a pull-to-refresh with no network shows the pre-payment balance and no error
  - `Features/Home/HomeViewModel.swift:100`
  - Fix: Return the stale value as a distinguishable outcome (e.g. `.success(data, isStale: true, asOf: timestamp)` or a dedicated `.staleSuccess`), bound it to a maximum age well under the TTL's intent, and never serve it for an explicit `forceRefresh`. Render it as "as of HH:mm" plus the retry affordance…
- **`F-API-07`** [P2] [CLIENT] [plausible] — The exported CSV ledger silently drops every obligation past the /me/balances 200-row cap — no marker in the file, no truncation check in the export path — while the spec offers an unbounded server-side export the client never calls
  - `Features/Activity/ActivityViewModel.swift:577`
  - Fix: Refuse or annotate: if `isTruncated`, either fail the export with a specific sentence, or write a leading/trailing marker row naming the cap and the direction(s) affected, and record the same fact in the filename. Better, call the spec's `GET /activity/export.csv` through the already-present…
- **`NET-2`** [P2] [CLIENT] [confirmed] — A group/pair whose gross owes equals gross takes is labelled "Settled" (uz: "Toʻlangan" = Paid) and dropped from the Chats badge while both obligations are still open and unpaid
  - `Features/Chats/ChatsViewSupport.swift:329`
  - Fix: Never print the settled vocabulary from an arithmetic net. When `owes` and `takes` are both non-zero, show the mixed summary that already exists (:357-370 "You owe X • You get Y") and keep the conversation in `unsettledChatCount`; reserve "Settled" for the case where both gross sides are zero…
- **`NET-3`** [P2] [CLIENT] [confirmed] — If the bundle-obligations payload omits the paid columns, bundle detail prints the original amount as outstanding and hides the Paid stat, while the pay sheet prefills the pre-payment figure
  - `Features/Bundles/BundleDetailSupport.swift:340`
  - Fix: Do not fall back to the gross `amount` for anything presented as outstanding. Either extend the bundle-obligations contract with `amount_paid`/`remaining_amount` (the only real fix, and the same fields GET expense already computes at ShowExpenseCoreAction.php:41-50), or, until then, apply the same…
- **`NET-5`** [P2] [CLIENT] [confirmed] — A debtor who owes in two currencies in one bundle gets no Pay step and is told "Bundle is finalized. Keep tracking payments in chat."
  - `Features/Bundles/BundleDetailSupport.swift:336`
  - Fix: Make the mixed case explicit instead of collapsing it into the same nil as "nothing owed": have `resolveSuggestedPay` return the per-currency breakdown (or a `.multiCurrency` marker), then render a Pay step with no prefilled amount plus a line naming each currency owed. At minimum, replace the…
- **`NEW-MON-C`** [P2] [CLIENT] [confirmed] — The expense EQUAL path has no non-divisible-total guard, unlike the debt path which already reshapes to CUSTOM and warns the user
  - `Features/Expenses/ExpenseDomainSupport.swift:31`
  - Fix: Lift the debt pattern into the expense path: add an `equalSplitHasRemainder` computed property to the expense draft using `amountMinor % (participantCount * MoneyCodec.minorStep(for: currencyCode)) != 0`, surface the existing localized notice, and have…
- **`NEW-MON-D`** [P2] [CLIENT] [confirmed] — ExpenseDomainSupport.distributeAmount divides raw minor units with no minorStep, the exact bug already fixed in the debt path
  - `Features/Expenses/ExpenseDomainSupport.swift:226`
  - Fix: Change the signature at /Users/jakhongirnematov/Desktop/Qarz-Qurs/Features/Expenses/ExpenseDomainSupport.swift:223 to take a required `minorStep: Int`, divide and carry in steps exactly as DebtDomainSupport.swift:284-290 does, and pass `MoneyCodec.minorStep(for: input.currencyCode)` at the :165…
- **`NEW-MON-E`** [P2] [CLIENT] [confirmed] — Zero-decimal currency display uses NumberFormatter's default halfEven rounding, so a .50 tail is rounded UP and the app shows more owed than is owed
  - `Core/Extensions.swift:263`
  - Fix: Set `formatter.roundingMode = .down` in formattedCurrency at /Users/jakhongirnematov/Desktop/Qarz-Qurs/Core/Extensions.swift:264-270 so display can never overstate a debt and matches the previews' floor. Cheap and independent of the server fix — but it is a display patch only: the underlying 3.50…
- **`NF-EC-01`** [P2] [CLIENT] [confirmed] — The one unserved route's 404 is shown as "This item is no longer available. Refresh to see the latest." — a refresh that can never work
  - `Core/ErrorMessageResolver.swift:374`
  - Fix: Make the code-keyed branch defer to statusKey for the 404-family codes that presume a visible item. Concretely, in ErrorMessageResolver.readableMessage(for payload:) (Core/ErrorMessageResolver.swift:52-76), gate the mapped-code return on the code being consistent with the status — or narrow the…
- **`NF-EC-02`** [P2] [CLIENT] [confirmed] — Two real 403 codes on group-debt creation are unmapped — the only two, and they are the ones that fire when a member leaves mid-flow
  - `Core/ErrorMessageResolver.swift:581`
  - Fix: Add two arms to localizationKey(forServerCode:) in Core/ErrorMessageResolver.swift. `debt.creditor_not_member` and `debt.participant_not_member` both mean "someone you selected is no longer a member of this group" — map them to a new string (e.g. `error_code_debt_member_left_group` = "Someone you…
- **`PAY-2`** [P2] [CLIENT] [plausible] — Group-scope payer loses the Cancel path after relaunch and the locally-persisted pending handover is dropped at 24 h (disclosed in the group card copy, and pair scope keeps a server-backed cancel)
  - `App/AppState.swift:708`
  - Fix: Feed the inbox from the store (add a store→view-model read alongside `attachInboxStore`, or render the cancel/confirm rows from `appState.adoptedCashPaymentRequests` directly), and stop hard-deleting pending rows the server has not terminated: keep them and mark them stale ("we can no longer verify…
- **`PAY-3`** [P2] [CLIENT] [confirmed] — On a cross-currency handover the two parties are shown two different amounts, and the receiver is asked to swear they received cash in a currency that never changed hands
  - `Features/Payments/PayFlowComponentSupport.swift:140`
  - Fix: Client-side: state the tender explicitly on both sides of a cross-currency handover — the payer's sheet already holds `pay_currency_code`, `total_allocated_pay_amount` and `fx_rate` from the execute response, so pass them into the receipt rows; for the receiver's device the row must carry them,…
- **`PAY-5`** [P2] [CLIENT] [confirmed] — The FX quote the payer acts on is never locked or reconciled on the pay side, so a rate move between review and execute makes the payer hand over the stale figure with no notice
  - `Features/Payments/PayFlowSections.swift:342`
  - Fix: Extend `totalReconciliationText` to also compare `requestedPayAmount`/`totalAllocatedPayAmount` and `fxRate` between the reviewed preview and the execute response, and restate "You hand over …" from the EXECUTE response on the result card (it already carries `pay_currency_code`,…
- **`PAY-8`** [P2] [CLIENT] [confirmed] — A UZS cash-request amount carrying tiyin is displayed rounded to whole soʻm, so the receiver swears to a figure that is not the amount being applied
  - `Features/Payments/PayFlowComponentSupport.swift:148`
  - Fix: When a UZS-denominated money field carries a non-zero minor remainder, render it at full precision (or refuse to state it as the sworn amount) rather than silently rounding a figure someone is being asked to attest to.
- **`PERF-6`** [P2] [CLIENT] [confirmed] — Pull-to-refresh on Activity silently refreshes only half the screen while a load-more is in flight
  - `Features/Activity/ActivityViewModel.swift:101`
  - Fix: Queue the refresh instead of dropping it — the codebase already has the pattern twice: ChatsView.loadChats (ChatsView.swift:288-292, 303-343) coalesces a caller that arrives mid-pass, and RealtimeRefreshGate (RealtimeScopeObserver.swift:67-88) re-runs once when a request lands during a fetch. Route…
- **`PUSH-04`** [P2] [CLIENT] [confirmed] — Granting notification permission in iOS Settings never registers for APNs, while Profile flips back to showing push as ON
  - `Features/Profile/ProfileView.swift:183`
  - Fix: In `refreshAuthorizationStatusFromSystem`, when the status transitions into `.authorized`/`.provisional`/`.ephemeral` and `isPushPreferenceEnabled && tokenStore.isLoggedIn`, call `registerForRemoteNotifications()` (or just run `enablePushFlow(userInitiated: false)` on every foreground — it is…
- **`PUSH-05`** [P2] [CLIENT] [confirmed] — Every APNs registration and device-token sync failure is silent in Release, and the sync is never retried
  - `Core/PushNotificationManager.swift:202`
  - Fix: Retry the device-token sync: schedule a bounded backoff on failure and re-attempt on `UIApplication.didBecomeActiveNotification` whenever `syncedTokenKey != deviceTokenKey`. Also record the failure in observable state (e.g. a `lastTokenSyncFailed` flag) so the Profile row can stop claiming push is…
- **`PUSH-06`** [P2] [CLIENT] [confirmed] — Logout never clears delivered notifications, so a previous account's ledger alerts stay on the lock screen and tapping one deep-links the new session into a foreign scope (which then errors)
  - `Core/PushNotificationManager.swift:175`
  - Fix: On `handleSessionWillEnd`, call `UNUserNotificationCenter.current().removeAllDeliveredNotifications()` (and `removeAllPendingNotificationRequests()` for the locally re-composed ones). Clear `pendingChatNavigation` in `login()` as `beginOnboardingSession` already does, and have the server stamp a…
- **`QA-1`** [P2] [CLIENT] [confirmed] — PayViewModel — the only type that issues POST /pay — has zero behavioural tests and no view-level injection seam (but the broadcast it names is NOT the receiver's only channel)
  - `Features/Payments/PayViewModel.swift:166`
  - Fix: Add PayViewModel tests over an injected dataLoader (the pattern already in CashPaymentRecoveryTests.swift:445-452): assert `.cashPaymentRequestsCreated` is posted with a non-empty `[CashPaymentRequest]` under `CashPaymentRequestsCreatedKey.requests` when the response carries requests and NOT posted…
- **`QA-2`** [P2] [CLIENT] [confirmed] — The pay idempotency key is per-sheet and untested; its two purpose-built DEBUG inspection hooks have zero callers
  - `Features/Payments/PayDomainSupport.swift:159`
  - Fix: Move the store behind a persisted, fingerprint-keyed cache (AppState or UserDefaults) so it survives sheet dismissal, then use the existing debug hooks: assert the same fingerprint retried after a transport failure resolves to the SAME key, that a changed amount/currency/channel resolves to a…
- **`QA-3`** [P2] [CLIENT] [confirmed] — Counterparty-name resolution for cash confirms is never entered by any test: all 9 integration tests omit currentUserId and hit the nil early-return
  - `Features/Activity/ActivityViewModel.swift:434`
  - Fix: Make PairSnapshotRepository an injected dependency of ActivityViewModel (it already is for PairsViewModel — Features/Pairs/PairsViewModel.swift:88 `snapshotRepository: PairSnapshotRepository = .shared`). Then re-run the existing 9 cash-recovery tests with a real `currentUserId` and add assertions…
- **`QA-4`** [P2] [CLIENT] [confirmed] — Finalize — the operation that turns a draft into real obligations — has no test on any of its three paths; the one test that names finalize passes `finalize: { true }`
  - `QarzQursTests/AppCapabilitiesTests.swift:2845`
  - Fix: Three tests, one per finalizer, over an injected dataLoader (pattern at AuditFixesTests.swift:742-753): 200 → returns true, local model reflects the server body, refetch fired; 409 with a mapped code → returns false, `errorMessage` is the mapped copy (not `fallbackMessage`), local status unchanged;…
- **`QA-5`** [P2] [CLIENT] [confirmed] — A `throw XCTSkip` in a test helper converts the exact regression the test guards into a silent SKIP
  - `QarzQursTests/AppCapabilitiesTests.swift:2720`
  - Fix: Replace `throw XCTSkip(...)` with `XCTFail("Expected a server error payload") ` plus a throwing sentinel (or make the helper return `APIErrorPayload?` and `XCTUnwrap` at the call site). XCTSkip should never appear inside a helper whose failure mode is the thing under test.
- **`REL-03`** [P2] [CLIENT] [plausible] — App target calls ProcessInfo.systemUptime in shipping code while PrivacyInfo.xcprivacy declares only UserDefaults — SystemBootTime (35F9.x) declaration is missing and Submission.md records the omission as fact
  - `Features/Auth/AuthVerifyOTPView.swift:354`
  - Fix: Add to Resources/PrivacyInfo.xcprivacy a second NSPrivacyAccessedAPITypes entry: `NSPrivacyAccessedAPICategorySystemBootTime` with reason `35F9.1` (measure elapsed time between events inside the app — exactly what AuthVerifyOTPView.swift:746 does). Correct AppStore/Submission.md:231 to list both…
- **`REL-04`** [P2] [CLIENT] [plausible] — A server-refused account deletion dead-ends in an alert with no in-app support route anywhere in Profile
  - `Core/ErrorMessageResolver.swift:364`
  - Fix: Either (a) make deletion always initiate — closing the account and anonymising the profile while retaining the shared ledger rows the confirm copy already discloses (Localizable.strings:607 already says exactly this) — or (b) render each refusal with a concrete in-app path: the specific blocking…
- **`REL-05`** [P2] [CLIENT] [plausible] — Any signed-in user can search strangers and add them to a group with attacker-authored title/description with no accept step, and the app has no report or block affordance at all
  - `Core/APIEndpoints.swift:366`
  - Fix: Add, at minimum: a per-user block that hides that user's threads and rejects their member-adds server-side, and a report action on group/thread/expense text that files to a monitored mailbox; surface both from the thread and member rows. An accept step for group membership (mirroring…
- **`REL-06`** [P2] [CLIENT] [confirmed] — iPad is shipped in all four orientations with zero size-class or idiom adaptation, and the team's own submitted iPad-13 screenshot shows the stretched-iPhone result
  - `App/Info.plist:61`
  - Fix: Cheapest safe option for 1.0.0: set `TARGETED_DEVICE_FAMILY = 1` in both app-target configurations and drop the iPad screenshots and the Submission.md:10 iPad claim, shipping iPhone-only. If iPad must ship, cap the content column (a `maxWidth` inside `appScreenGutter`) and adopt a regular-width…
- **`REV-N3`** [P2] [CLIENT] [confirmed] — Group create form states 'X will owe you' as the whole contract, unqualified, while the default mode makes the net contract zero
  - `Features/Debts/CreateDebtView.swift:354`
  - Fix: Reuse DebtDetailSupport's own composition rule on both create forms: append `debt_dir_repay_exact_stage_note` to the direction Label (CreateDebtSections.swift:117-122) and to the pair form's directionText (CreatePairDebtView.swift:121-125) whenever draft.mode == .repayExact, so the promise and its…
- **`REV-N4`** [P2] [CLIENT] [confirmed] — COLLECT_ONLY caption calls a binding obligation a memo, steering users away from the only mode that correctly models an ordinary loan
  - `Resources/en.lproj/Localizable.strings:1154`
  - Fix: Rewrite both captions in en/ru/uz against DebtModeEnum: COLLECT_ONLY = 'They pay you this amount and the debt is closed. Nothing comes back the other way.' (it IS a real, payable obligation); REPAY_EXACT = 'They pay you this amount, and then you must return exactly the same amount to them before…
- **`STATE-2`** [P2] [CLIENT] [confirmed] — Opening a group chat fires one detail request per expense (unbounded fan-out, no cap), and the expense timeline is gated on all of them finishing
  - `Features/Groups/GroupDetailViewModel.swift:357`
  - Fix: Bound the task group to a small window (e.g. 4-6 in flight, draining with `for await` before adding the next), and/or cap `candidates` to the rows actually rendered on screen and hydrate lazily per visible row. Rendering the un-enriched summary immediately and enriching in the background would also…
- **`STATE-3`** [P2] [CLIENT] [confirmed] — Sign-out from Profile clears no local state until the network calls finish and gives no feedback — the signed-in ledger stays on screen
  - `App/AppState.swift:487`
  - Fix: Clear local session state first (token, `sessionState`, caches) and fire the two server calls as best-effort afterwards — the account is already gone from the user's perspective and both endpoints are idempotent. Independently, give `ProfileLogoutRow` the `isLoggingOut` spinner + `.disabled`…
- **`STATE-6`** [P2] [CLIENT] [confirmed] — Archived / muted pair ids are stored device-wide, survive sign-out, and can hide the next account's own conversation with no way to see it is hidden
  - `Features/Pairs/PairsViewModel.swift:19`
  - Fix: Namespace both keys by user id (as `adopted_cash_payment_requests_v1_<userId>` already is, AppState.swift:157/727-729) or clear them in `clearLocalSessionState()`. Independently, give the Chats list an "Archived" affordance so a hidden row is discoverable at all.
- **`NEW-PAY-C`** [P3] [BACKEND] [confirmed] — POST /pay and /pay/preview accept a tiyin-bearing amount for a zero-decimal pay currency
  - `wepay/app/Http/Controllers/Api/Payments/ExecutePayController.php:0`
  - Fix: Pass the resolved pay currency into Money::toMinor in both pay controllers, or re-validate the amount inside PreparePayAmountAction, so a zero-decimal currency rejects a fractional amount with the existing 422 amount.sub_unit_not_allowed the client already maps (ErrorMessageResolver.swift:476).
- **`NEW-PAY-D`** [P3] [BACKEND] [confirmed] — Idempotent replay re-quotes fx_rate and requested_pay_amount at today's rate, restating an old handover in new money
  - `wepay/app/Domain/Payments/Actions/Core/ExecutePayCoreAction.php:0`
  - Fix: Persist fx_rate (and ideally the pay-currency amount) on cash_payment_requests at creation and echo the STORED values on a replay, the same discipline replayCashRequestsResult already applies to requested_amount (ExecutePayCoreAction.php:250-277).
- **`NEW-PAY-E`** [P3] [BACKEND] [confirmed] — cash_payment.requested is pushed to every scope member, not the receiver, with amounts in the data payload
  - `wepay/app/Domain/Notifications/Actions/BuildScopePushMessageAction.php:67`
  - Fix: Add a 'cash_payment.requested' case to BuildScopePushMessageAction naming the payer and the amount, pass the created request id as entityId, and target the receiver specifically (or at least mark non-receivers as silent) rather than fanning the whole scope.
- **`NEW-PAY-F`** [P3] [BACKEND] [confirmed] — Pay-review allocation rows carry no source_title, so the payer sees repeated generic type words
  - `wepay/app/Domain/Payments/Actions/Core/PreviewPayCoreAction.php:0`
  - Fix: Eager-load the obligation's source and include source_title in the allocation row, matching what ListCurrentUserBalanceItemsController already returns.
- **`NF-EC-04`** [P3] [BACKEND] [confirmed] — The real server has no API localization at all: Accept-Language is read only for logging, and lang/ contains admin copy only
  - `wepay/lang:0`
  - Fix: No client change needed; the current design is correct. Record in the client contract doc that API localization does not exist server-side (only lang/*/admin.php, only on routes/admin.php), so the ban on rendering `message`/`status_label`/`failure_reason`/`legal_note` is permanent rather than…
- **`A11Y-5`** [P3] [CLIENT] [confirmed] — LaunchScreen.storyboard hardcodes a pure-black background — every cold launch flashes black before the warm off-white app background
  - `Resources/LaunchScreen.storyboard:27`
  - Fix: Point the storyboard's root `backgroundColor` at a colour set in Resources/Assets.xcassets that carries both a light (#F1F0ED) and dark (#151311) appearance — the same pair as `AppColors.backgroundUIColor` — instead of the literal `white="0.0"`; the hidden imageView can be deleted.
- **`A11Y-6`** [P3] [CLIENT] [confirmed] — Two Bundle loading skeletons pulse forever with Reduce Motion ignored, while their five sibling skeletons gate it
  - `Features/Bundles/BundleDetailSections.swift:129`
  - Fix: Copy DebtDetailSections.swift:113-120 into both structs: add `@Environment(\.accessibilityReduceMotion) private var reduceMotion`, change the animation to `reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true)` and the latch to `.onAppear { isDimmed = !reduceMotion }`.
- **`CON-05`** [P3] [CLIENT] [confirmed] — Onboarding badges every synced contact "On Qarz-Qurs" with a checkmark while Profile shows the same person as "Identity not verified" with a dead row; it also ignores display_name (latent — the endpoint does not send that field today)
  - `Features/Auth/Step4ContactsSyncView.swift:308`
  - Fix: Have `AuthSyncedContactLine` use `ContactPresentation(contact:)` instead of re-deriving the name, and give it the same `isVerified` branch as `ContactSettingsRow` so the "On app" checkmark is not promised to a contact the next screen refuses.
- **`CON-06`** [P3] [CLIENT] [confirmed] — .restricted contacts access shows the "allow it in iOS Settings" copy plus an Open Settings button, which the SDK documents the user cannot act on
  - `Features/ContactsViewModel.swift:376`
  - Fix: Split `.restricted` into its own `ContactSyncFailure` case with copy that names the restriction ("Contacts are blocked by Screen Time restrictions on this device") and with `shouldOfferSettings = false`, or point that case at the restrictions pane rather than the app's own Settings pane.
- **`DIR-5`** [P3] [CLIENT] [plausible] — No group form can record a debt the author owes (creditor is hardcoded to the current user), and the explanatory note frames a client-side limit as a property of the format — but the form does state the direction in words before submit, so nothing is recorded backwards
  - `Features/Debts/CreateDebtView.swift:354`
  - Fix: Either add a creditor picker to the group form (send the chosen member's id as `creditor_id`, keeping the creditor-not-in-participants rule the client already enforces at DebtDomainSupport.swift:64-67), or, if the restriction is a deliberate product decision, change `debt_group_direction_note` in…
- **`F-API-04`** [P3] [CLIENT] [plausible] — Latent: FlexibleListPayload's `?? []` last resort converts one undecodable row into a silent empty money list — no divergent server value exists at HEAD
  - `Models/APIResponse.swift:193`
  - Fix: Decode money rows element-wise and count the casualties: replace the `?? []` last resort with an `UnkeyedDecodingContainer` loop that skips undecodable elements, records how many were skipped, and exposes that count so the list can say "3 items could not be shown" instead of "none". If a shape is…
- **`F-API-05`** [P3] [CLIENT] [plausible] — 422 field errors are never rendered per-field (their PRESENCE is consumed, their contents are not), so a rejected participant/amount shows only a generic 'check what you entered'
  - `Core/APIClient.swift:787`
  - Fix: Render the field map where it exists: map the backend key prefixes the app actually posts (`amount`, `participants`, `participants.N.user_id`, `participants.N.share_amount`, `paid_by_user_id`, `due_date`, `title`) to the app's own localized copy and attach them to the corresponding field, and when…
- **`IDN-02`** [P3] [CLIENT] [plausible] — Legal-document body is rendered with Text(String), so any markdown the server sends (body_format is decoded and never read) appears as raw syntax on the consent screen
  - `Features/Auth/AuthMyIDDetailsView.swift:385`
  - Fix: Honour `LegalDocument.bodyFormat`. When it is `"markdown"`, render via `AttributedString(markdown: body, options: .init(interpretedSyntax: .full, failurePolicy: .returnPartiallyParsedIfPossible))` (with a plain-`Text` fallback on throw), and keep the raw path only for `body_format == "plain"`/nil.…
- **`IDN-03`** [P3] [CLIENT] [confirmed] — After a §2.5 terminal MyID refusal the still-enabled Back button returns to a pre-filled step 3 whose Continue mints a new MyID session, so the "trying again won't change this" screen is one tap from another face scan
  - `Features/Auth/AuthViewModel.swift:815`
  - Fix: Make the terminal state actually terminal: while `myIDTerminalFailure != nil`, pass `isBackEnabled: false` in VerifyOTPView's AuthScaffold (AuthVerifyOTPView.swift:119) and gate `startMyIDSession()` behind `guard myIDTerminalFailure == nil else { errorMessage =…
- **`IDN-04`** [P3] [CLIENT] [confirmed] — Onboarding step 5 (display name) has no back button and both exits require the network — "Skip for now" needs a successful GET /me it does not use, so an offline user cannot leave the screen
  - `Features/Auth/AuthViewModel.swift:1027`
  - Fix: Advance the step locally and treat the /me refresh as best-effort: call `appState.markOnboardingStep(6)` and `go(to: 6)` unconditionally in `skipProfileSetup`, then `try?` the `/me` request purely to refresh `currentUser`. Optionally also show the Back chevron on step 5 so the user can retreat to…
- **`LOC-01`** [P3] [CLIENT] [confirmed] — Three of six stringsdict call sites omit `locale:`, so Russian plural forms come from the process locale — wrong noun case on group counters, contacts-sync confirmation and the archive warning until the next cold launch
  - `Features/Groups/GroupDetailSupport.swift:229`
  - Fix: Pass the in-app locale at all three sites, exactly as BalanceListView.swift:47-49 already does: `String(format: key.localized, locale: LocalizationManager.shared.locale, count)`. Best done once inside `GroupCountCopy.text(_:_:)` so all five counters are covered, plus ContactsViewModel.swift:118 and…
- **`LOC-02`** [P3] [CLIENT] [confirmed] — Two FX-rate NumberFormatters are unpinned, so the rate row uses the device decimal mark while every amount beside it uses the in-app one
  - `Features/Payments/PayFlowComponentSupport.swift:431`
  - Fix: Set `formatter.locale = LocalizationManager.shared.locale` on both formatters (and make PayFlowComponentSupport's a computed property or key its cache by locale, since a `static let` created once cannot follow a later language change). Correct the docstring at PayFlowComponentSupport.swift:399-403,…
- **`LOC-03`** [P3] [CLIENT] [confirmed] — Welcome copy scopes the MyID gate to "recording or settling" while opening a chat and creating a group are also gated, so a user who skips lands on a walled Chats tab
  - `Resources/en.lproj/Localizable.strings:1106`
  - Fix: Rewrite `auth_welcome_requirements` in en/ru/uz to state the real gate ("MyID is needed before you can open chats, add people or record money — you can sign in first and verify when you're ready"), or relax the gates so browsing matches the promise. Whichever way, the sentence and…
- **`MON-6`** [P3] [CLIENT] [confirmed] — The balance-list card orders currencies USD-first, contradicting the app-wide UZS-first rule the Home hero one tap away uses
  - `Features/Home/BalanceListSupport.swift:92`
  - Fix: Replace the inline USD-first comparator with `CurrencyDisplaySupport.codeSort` so all money lists share one ordering.
- **`NF-DS-01`** [P3] [CLIENT] [confirmed] — Bundle LIST carries no totals and no expense rows at all, so every bundle row shows 0 expenses and no money
  - `Models/ExpenseBundle.swift:1`
  - Fix: Two options. Client-only: make the count optional through BundleDetailSnapshot (`expenseCount: Int?`) so a list row renders a placeholder rather than the false "0" — mirrors the `payCurrencyCode: String?` decision already made two fields away at BundleDetailSupport.swift:64. Better, server-side:…
- **`NF-DS-02`** [P3] [CLIENT] [confirmed] — GET bundle's `totals_by_currency` is the only place the real server states a mixed bundle's money, and the client never decodes it
  - `Models/ExpenseBundle.swift:1`
  - Fix: Add a `totalsByCurrency: [BundleCurrencyTotals]?` property to BundleSummary (Models/ExpenseBundle.swift:481-503) decoding the `totals_by_currency` array, and render it in BundleDetailSnapshot as a per-currency total stack in the mixed-currency branch (BundleDetailSupport.swift:112-118) instead of…
- **`NF-DS-03`** [P3] [CLIENT] [confirmed] — Contact.phone is hard-decoded but the users table allows NULL, and anonymized accounts still appear as contacts with a `deleted_<id>_<uuid>` phone
  - `Features/ContactsViewModel.swift:47`
  - Fix: Client: make `phone` optional (`let phone: String?` with decodeIfPresent) and have `formattedPhone` return nil rather than formatting garbage; and decode the list per-row leniently (a `FlexibleListPayload`-style lossy element decode) so one malformed contact costs one row, not the screen. Server:…
- **`NF-DS-04`** [P3] [CLIENT] [confirmed] — Pay-preview allocation rows are titleless: the client decodes `source_title`, the real backend never emits it on any pay path
  - `Models/PayExecutionModels.swift:30`
  - Fix: Server-side is the honest fix: add `'source_title'` to both allocation builders (PreviewPayCoreAction.php:179-187 and ExecutePayCoreAction.php:485-493), reusing the per-source-type title CASE already written in ListCurrentUserBalanceItemsAction.php:132-139. Until then, the client should not present…
- **`NF-DS-05`** [P3] [CLIENT] [confirmed] — `legalization_requested` is emitted on every debt payload and decoded only on expenses — the debt model drops it
  - `Models/Obligation.swift:1`
  - Fix: Add `let legalizationRequested: Bool?` to the `Debt` struct in Models/Obligation.swift with CodingKey `legalization_requested`, decoded through the same lenient flag helper Expense uses (`Self.decodeFlag(from:forKey:)`, ExpenseBundle.swift:83) so a string/int "true" still reads, and encode it with…
- **`NF-EC-03`** [P3] [CLIENT] [confirmed] — Nine client error-code mappings are dead — the real server emits none of them, including all five "shared API envelope" codes
  - `Core/ErrorMessageResolver.swift:581`
  - Fix: Delete the nine dead arms from Core/ErrorMessageResolver.swift (the five envelope arms at :227-236, `identity.verification_required` at :261-262, `user.delete_has_unresolved_borrow_activity` at :366-367, and the two `auth.otp_delivery_*` spellings at :249-251), and correct the file comment at…
- **`PAY-6`** [P3] [CLIENT] [plausible] — `executed` payment rows are decoded and never rendered and the CSV export carries no payment/handover column; a durable handover record survives in pair chat but not in group scope
  - `Models/PayExecutionModels.swift:167`
  - Fix: Render `execution.executed` on the result card (payment id, amount, paid-at, resulting remaining) and add a payments/handovers section to the CSV export sourced from the adopted cash-request set plus the executed rows, so a confirmed handover has an exportable line with its date, amount, currency,…
- **`PERF-3`** [P3] [CLIENT] [confirmed] — Home hero prints the server's capped page size as an exact obligation count, contradicting both screens one tap away
  - `Features/Home/HomeViewModel.swift:324`
  - Fix: Publish a truncation flag in HomeViewModel the way ActivityViewModel.isTruncated does (set when an incoming page count reaches APIEndpoints.meBalancesMaxLimit) and render the count in the '+' form, or drop the number to the unnumbered 'button_receive'/'button_pay' label when truncated — the…
- **`PERF-5`** [P3] [CLIENT] [confirmed] — BalanceListView re-runs the whole filter+sort once per rendered row, and once more per row purely to feed a function that is an empty no-op
  - `Features/Home/BalanceListView.swift:208`
  - Fix: Delete the .onAppear/Task block at :212-219 and the dead loadMoreIfNeeded (plus the isLoadingMore spinner at :230-243 that the view model documents as unreachable). Hoist displayedItems into a single `let items = displayedItems` above the LazyVStack and index off that, or move filtering/sorting…
- **`QA-11`** [P3] [CLIENT] [confirmed] — The privacy-policy URL is duplicated, and the tested copy is not the one App Review sees
  - `Features/Auth/AuthViews.swift:130`
  - Fix: Delete the inlined copy at AuthViews.swift:130 and reference `ProfileLegalSupport.privacyPolicyURL`, so the one test covers the one constant. If the inline is required for module reasons, assert both in the test.
- **`QA-6`** [P3] [CLIENT] [confirmed] — `testEveryEndpointHasTheBackendIdentityClassification` covers 84 of 85 routes and its count assertions cannot fail when a route is added
  - `QarzQursTests/BackendContractHardeningTests.swift:96`
  - Fix: Add `static let allCases: [Path]` (one representative per case, kept honest by an exhaustive switch that returns a marker) and iterate that instead of two hand-lists; assert `allCases.count == 85` in one place; drop the two self-counting assertions. Add `.meCashPaymentRequests()` to the…
- **`QA-8`** [P3] [CLIENT] [confirmed] — No shared scheme, no test plan and no CI: the 211-green result is a local artifact that has never gated an archive, and a Release-configuration run silently loses 4 tests
  - `QarzQursTests/AppCapabilitiesTests.swift:1374`
  - Fix: Commit a shared scheme plus a .xctestplan with randomized execution order and a pinned test language/region; add a CI job that runs `xcodebuild test` on the commit being archived. Move the two ProfileLegalSupport tests out of the DEBUG fence.
- **`QQ-CONC-3`** [P3] [CLIENT] [plausible] — AppState.refreshCurrentUser() can return the pre-existing user without refreshing at all, and onboarding routes on that value as if it were a fresh /me
  - `App/AppState.swift:617`
  - Fix: Make the contract match the name. Either have fetchMeNow return a Bool/Result saying whether it actually issued a request, and have refreshCurrentUser await the queued refetch (e.g. park a continuation that the defer at 933-939 resumes after the re-fetch completes) before returning; or make…
- **`QQ-CONC-4`** [P3] [CLIENT] [confirmed] — LocalizationManager.language (@Published, non-@MainActor ObservableObject) is read off the main actor on every single HTTP request
  - `Core/APIClient.swift:130`
  - Fix: Stop reading the mutable @Published from the transport. Either mark LocalizationManager @MainActor and have APIClient carry the language forward explicitly (capture it once at the call site, or store an immutable snapshot in a Sendable holder updated on the main actor), or keep the language in a…
- **`QQ-CONC-5`** [P3] [CLIENT] [plausible] — Two unsynchronized global mutable dictionaries (AppDateFormat.cache, GroupTitleCache.titlesById) are main-thread-only by convention with nothing enforcing it
  - `Core/Extensions.swift:758`
  - Fix: Give both the same treatment CurrencyPreferences already has, or mark them @MainActor. `@MainActor enum AppDateFormat` and `@MainActor enum GroupTitleCache` cost nothing (all callers are already main-actor) and convert a silent future crash into a compile error at the first off-main caller —…
- **`QQ-CONC-6`** [P3] [CLIENT] [confirmed] — All three snapshot actors leak the completed in-flight Task on the stale-session early return
  - `Features/Home/HomeViewModel.swift:90`
  - Fix: Move the cleanup above the fence in all three: `inFlight[key] = nil` immediately after `await task.value` returns, then apply the isCurrentSession guard. One line moved per file, and it makes the invariant "inFlight only ever holds running tasks" true unconditionally instead of…
- **`REL-04`** [P3] [CLIENT] [confirmed] — 209 debug-catalog-only localization keys (~34.5 KB) ship inside the Release Localizable.strings for en and uz; three of them are referenced by no code at all and one reads "Debug Tools"
  - `Resources/en.lproj/Localizable.strings:327`
  - Fix: Move the 209 debug keys into a separate `DebugUIState.strings` table loaded only from the catalog (which already funnels every lookup through `"key".localized`, so it needs a `tableName:` variant), or excluded from the Release Resources phase via EXCLUDED_SOURCE_FILE_NAMES. Delete the three…
- **`REL-06`** [P3] [CLIENT] [confirmed] — `Analytics` is a DEBUG-only print shim, so all 46 telemetry call sites are no-ops in Release and the externally-distributed build emits zero funnel data for auth, payment and identity
  - `Core/Extensions.swift:795`
  - Fix: Either wire `Analytics.track` to a real sink for Release (and then add the corresponding NSPrivacyCollectedDataTypePurposeAnalytics entries to PrivacyInfo.xcprivacy before shipping), or, if collecting nothing is a deliberate privacy stance for a debt ledger, mark it as such: rename the enum to…
- **`REL-07`** [P3] [CLIENT] [plausible] — PusherSwift/NWWebSocket/TweetNacl are linked into Release solely for a feature disabled in both configurations; the ITSAppUsesNonExemptEncryption concern does not follow
  - `Qarz-Qurs.xcodeproj/project.pbxproj:821`
  - Fix: Decide realtime's fate as part of REL-01. If it is being enabled, keep the dependencies and record in the release checklist that TweetNacl is present so the export-compliance answer is a considered one. If it is being deferred again, remove the `PusherSwift` entry from packageProductDependencies…
- **`REL-09`** [P3] [CLIENT] [confirmed] — Two submission gates are wrong: they block release on an /activity/export.csv endpoint the client deliberately never calls, and instruct deploying the vendored contract spec as the backend
  - `AppStore/Submission.md:240`
  - Fix: Split :245 into two gates and drop the export.csv half, citing ActivityViewSupport.swift:412-416. Reword :240 to name the real service and revision (the handoff doc's `wepay origin/main b02aee8`) and add an explicit warning that the vendored backend/ directory is a spec and must never be deployed.…
- **`SEC-03`** [P3] [CLIENT] [plausible] — Logout and account deletion clear the Keychain token but never purge URLCache.shared or the cookie jar; whether anything financial is actually left cached — or served to a second account — is unverified and unlikely given a Laravel API's default no-cache headers
  - `Core/APIClient.swift:35`
  - Fix: Give APIClient its own URLSession built from a URLSessionConfiguration with `urlCache = nil`, `requestCachePolicy = .reloadIgnoringLocalCacheData` and `httpShouldSetCookies = false` (nothing in the app relies on cookies — auth is a Bearer token, APIClient.swift:116). Additionally call…
- **`SEC-04`** [P3] [CLIENT] [confirmed] — Five unguarded print() calls write the server's raw error payload to the device log in Release, while every sibling call site in the same file is #if DEBUG-guarded
  - `Features/Pairs/PairDetailViewModel.swift:210`
  - Fix: Wrap PairDetailViewModel.swift:210, 220, 230, 251 and 262 in `#if DEBUG` / `#endif` to match lines 241-243 and the rest of the codebase.
- **`SEC-05`** [P3] [CLIENT] [plausible] — Activity CSV export leaves the full ledger in the app's tmp/ with no cleanup on logout or account deletion — sandbox-only residue, reachable only by forensic extraction
  - `Features/Activity/ActivityViewModel.swift:595`
  - Fix: Delete the temporary file once the share sheet completes (UIActivityViewController's completionWithItemsHandler), write it with `options: [.atomic, .completeFileProtection]`, and sweep `FileManager.default.temporaryDirectory` for `activity-export-*.csv` inside `clearLocalSessionState()`…
- **`STATE-5`** [P3] [CLIENT] [confirmed] — `login()` does not clear `pendingChatNavigation`, so a stale push tapped while signed out deep-links the NEXT account into the previous account's conversation
  - `App/AppState.swift:284`
  - Fix: Add `pendingChatNavigation = nil` and `activePushRoutingContext = nil` to `login()` alongside the other per-session resets, and guard `requestNavigation(to:)` with `guard sessionState.isLoggedIn else { return }` so a route can never be captured outside a session.
- **`STATE-8`** [P3] [CLIENT] [confirmed] — Chats tab strands on an indefinite spinner when the cold-launch `/me` fails: no error, no retry, and its pull-to-refresh is a no-op
  - `Features/Chats/ChatsView.swift:78`
  - Fix: Give the `.unknown` branch a retry that calls `appState.fetchMe(force: true)` (and make `refreshAllChats` do the same before its `.verified` guard), or add an app-level `/me` retry on scenePhase `.active` in `RootView`.