> **Provenance.** Produced 2026-07-27 by an 85-agent sweep (11 contract domains, each finding
> adversarially verified by an independent agent): 73 claimed, **71 confirmed, 2 refuted**.
> Backend truth = `~/Desktop/wepay@dev` `7d7e9f7`. The iOS side was read off the working tree at
> `sync/backend-contract-93c693a`, which a concurrent session has since committed verbatim as
> **`main` @ `fa50e9c`** — the findings below were spot-checked against that committed state.
>
> **Independently re-verified by hand (not taken on an agent's word):**
> - **B1** — `project.pbxproj:1365` is inside the `name = Release;` block and carries
>   `https://dev.qarz-qurs.uz/api`. Debug (`:1270`) has the same value. CONFIRMED.
> - **B5** — `UsersListController.php` validates `'search' => ['required', …]` with no unfiltered
>   branch; `APIEndpoints.swift:141` declares `case users` with **no associated values**, so it
>   cannot send one. CONFIRMED.
> - **B6** — `FinalizeExpenseAction.php:104` `$obligationsPayload = $obligationsResult` assigns the
>   whole wrapper, so `obligations` serializes as an **object**; `ExpenseBundle.swift:81` does a
>   *throwing* `[ObligationSnapshot]` decode. Bites only when `bundle_id === null`. CONFIRMED —
>   though the original explanation ("string-keyed rows") was wrong: `$obligations[] =` builds a
>   list; the object comes from assigning the wrapper.
>
> **Snapshot provenance (measured by blob-matching, correcting the "stale copy" framing):**
> `Qarz-Qurs/backend/` is not a copy of any real backend state. Its content is wepay `f58e907`
> (2026-05-04, ~12 weeks behind live) plus **109 files hand-edited and never upstreamed** —
> `routes/api.php` matches no commit in wepay history at all. It strips every Admin controller and
> *invents* mobile-only ones. Three of its five invented controllers shipped (phone OTP ×2, pair
> history); `ExportActivityCsvController` and `ListCashPaymentRequestsController` never did. Those
> two undelivered backend asks are the only information in its 560 files that exists nowhere else —
> capture them before the directory is deleted. (`2b51215` is the *Qarz-Qurs* commit that last
> touched it, not a wepay commit.)
>
> **Build/test state at `fa50e9c`:** `xcodebuild` exit 0 — build succeeds, **153 tests pass, 0 fail**.
> The test target did not compile at the start of this session (an orphaned test referenced the
> deleted `meCashPaymentRequests` endpoint, so *nothing* ran); that plus a stale capability
> assertion and three fictional error-code families were fixed and are in `fa50e9c`.
>
> **Not integration-proven.** No Docker/PHP on this machine; nothing has hit a running server.

# Qarz-Qurs — Backend ↔ iOS Sync Report

**iOS:** `/Users/jakhongirnematov/Desktop/Qarz-Qurs` @ `sync/backend-contract-93c693a` (working tree dirty, uncommitted)
**Backend (truth):** `/Users/jakhongirnematov/Desktop/wepay` @ `dev` `7d7e9f7` — 27 commits ahead of `main`/prod

---

## 1. Verdict

**No — the environment is not synced, and it is not close.** Two critical breaks (the group Add-Members picker 422s on every call; every non-bundled group expense finalize fails to decode a 200 the server already committed) plus thirteen high-severity mismatches survive adversarial review, including two money-integrity paths where the app records a payment 1/12700th the size the user intended, and one where a group cash handover permanently freezes the obligation with no user-, admin-, or scheduler-reachable way to clear it. Compounding all of it: the **Release** build configuration ships `INFOPLIST_KEY_API_BASE_URL = https://dev.qarz-qurs.uz/api`, so the App Store binary signs users into the dev deployment — and since prod is 27 commits behind `dev`, *no build has ever been exercised against the contract prod actually serves*. Every fix below was verified by reading both sides on disk; the stale vendored `backend/` snapshot inside the iOS repo was used only as evidence of what iOS was mistakenly built against.

---

## 2. Blocking mismatches

Ranked by real user impact.

### B1 — Release build points at the dev backend `[high]`
- **iOS:** `Qarz-Qurs.xcodeproj/project.pbxproj:1365` (Release block `EBCE520643B0FF4A38F703A4`) — `INFOPLIST_KEY_API_BASE_URL = "https://dev.qarz-qurs.uz/api";`. The same block sets `PUSH_APP_ENV = production`, `REALTIME_BROADCAST_AUTH_URL = "https://qarz-qurs.uz/api/broadcasting/auth"`, and `Qarz-Qurs.Release.entitlements` is `aps-environment = production`. `App/Info.plist:5-6` expands `$(INFOPLIST_KEY_API_BASE_URL)`, so the dev host reaches the shipped bundle despite `GENERATE_INFOPLIST_FILE = NO`.
- **Backend:** `.gitlab-ci.yml:65-100` — `deploy_dev` and `deploy_prod` are separate hosts, separate compose projects, separate Postgres instances (`5433` vs `5434`).
- **Failure:** TestFlight/App Store users authenticate against dev, get dev-minted Sanctum tokens, possibly a `fake` MyID driver, and write real debts into the dev database.
- **Fix `[iOS]`:** set the Release `INFOPLIST_KEY_API_BASE_URL` to the confirmed production origin — read it off `$PROD_HOST`/`$PROD_ENV_FILE`, do **not** assume `qarz-qurs.uz` from the broadcast URL, nothing in the live backend pins that literal. Then either wire `APIEndpoints.isProduction` (`Core/APIEndpoints.swift:39-41`, currently zero call sites) into a Release assertion or delete it.

### B2 — Bundle Pay sheet sends a nil pay currency; the server resolves it to UZS and FX-converts `[high]`
- **iOS:** `Features/Bundles/BundleDetailView.swift:104-105` passes `defaultPayCurrencyCode: viewModel.selectedBundle?.summary?.currencyCode` — a key that has **never existed** on any bundle response.
- **Backend:** `app/Domain/ExpenseBundles/Actions/ShowExpenseBundleAction.php:99-104` — `summary` is `{expenses_count, total_planned_amount, total_paid, totals_by_currency}`; the currency lives one level down at `:60-61`. `app/Domain/Payments/Actions/Core/PreparePayAmountAction.php:52-55` resolves a null pay currency to `config('currency.default_code')` = UZS, then `:78-80` `convertMinor($payAmountMinor, UZS, USD)`.
- **Failure:** a USD bundle's hero reads `$400.00`; the prefilled `40000` minor units are read as **400 UZS** and converted at 12700 → **1 minor unit = $0.01** allocated against a $400 obligation. Above zero, so the `payment.amount_too_small_after_conversion` guard never fires. `PayFlowSections.swift:547-554` also silently drops the overpayment cap because `"UZS" != "USD"`.
- **Fix `[iOS]`:** `BundleDetailSupport.swift` already derives the true code at `:126`/`:70` — expose it on `BundleDetailSnapshot` and pass it to **both** `defaultPayCurrencyCode:` and `defaultSourceCurrencyCode:`, matching `DebtDetailView.swift:87-88`.

### B3 — Amount field is labelled in the *source* currency; the server reads it as the *pay* currency `[high]`
- **iOS:** `Features/Payments/PayFlowSupport.swift:39-44` — `defaultDisplayCurrencyCode` falls back through `?? selectedSourceCurrencyCode`, which becomes the field suffix (`PayFlowInputCards.swift:159`) and the a11y label. The wire body (`PayFlowView.swift:283-287`) sends `payCurrencyCode: form.selectedPayCurrencyCode`, which is **nil** on "DEFAULT" (`PayFlowSupport.swift:163-165`) and is dropped by `encodeIfPresent`.
- **Backend:** `PreparePayAmountAction.php:37` declares `amount` as `?int $requestedPayAmountMinor` (pay currency); `:41` uses `source_currency_code` only as a filter. `PreviewPayController`/`ExecutePayController` validate `pay_currency_code` as `nullable` with no defaulting from the source code.
- **Failure:** Pay opened from a group/pair chat (`PairChatPresentations.swift:32-37`, `GroupDetailChatPresentations.swift:54` — the two call sites that pass no `defaultPayCurrencyCode`), pay picker on Default, source set to USD → field reads "USD", user types 100, server reads 100 UZS → $0.01.
- **Fix `[iOS]`:** drop the `?? selectedSourceCurrencyCode` rung so the field falls back to `resolvedDefaultPayCurrencyCode` (the same value the picker already shows as "Default (UZS)"), **and** send `payCurrencyCode: form.selectedPayCurrencyCode ?? resolvedDefaultPayCurrencyCode` explicitly. Either alone leaves label and unit disagreeing.

### B4 — Group cash payment requests can never be confirmed and never expire `[high]`
- **iOS:** `Features/Payments/PayViewModel.swift:149-159` — `POST /pay` is the only place pending requests are handed to the client, and they are broadcast into the **payer's** process only; `App/AppState.swift:107` holds them in memory with no persistence; `Features/Activity/ActivityViewSupport.swift:302` `static let current: ActivityCashRequestInboxAvailability = .localOnly`.
- **Backend:** `routes/api.php:334-339` registers only `confirm`/`cancel`/`dispute` — **no index, no show**. `GetPairHistoryAction.php:244-259` is the only read-back and is `->where('scope_type', ScopeTypeEnum::PAIR)`; there is no group history route. `ExecutePayCoreAction.php:298-310` never sets `expires_at`; `bootstrap/app.php` has no `withSchedule`, so `CashPaymentRequestStatusEnum::EXPIRED` is unreachable. `PaymentMethodEnum` has exactly one case, `CASH` — **100% of group pays** take this path.
- **Failure:** the receiver is never told the request id (the `cash_payment.requested` broadcast passes `entityId: null`), so they cannot confirm or dispute; the payer's copy dies on relaunch, so they cannot cancel. The row stays PENDING forever and `PreviewPayCoreAction.php:294-307` subtracts it permanently — while `/me/balances` still shows the debt fully outstanding, `ExecutePayCoreAction:126-132` throws 409 `payment.no_open_obligations`. The user is told "no open obligations" about a debt the app shows them as owing.
- **Fix `[backend]`:** add `GET /me/cash-payment-requests` (payer **or** receiver, filterable), set `expires_at` in `createCashRequests`, add a sweep command **and actually register it via `withSchedule`**, add `->where(expires_at > now() OR NULL)` to the pending-cash subquery as a belt-and-braces, and include real request ids in the broadcast payload. `[iOS]` then flip `ActivityCashRequestInboxAvailability.current` to `.serverListed`; interim, persist `adoptedCashPaymentRequests` so the payer keeps cancel across relaunch.

### B5 — `GET /users` is called with no `search`; the backend requires it `[critical]`
- **iOS:** `Core/APIEndpoints.swift:141` `case users` (no associated values), `:226` → `/users`, and the `queryItems` switch has no `.users` arm → falls to `default: return []` (`:356-357`). Real URL: `https://qarz-qurs.uz/api/users`. Callers: `Features/Groups/AddMembersView.swift:296-298` (`.task`), `Features/Pairs/PairUserInfoView.swift:257-260`.
- **Backend:** `app/Http/Controllers/Api/User/UsersListController.php:28-32` — `'search' => ['required','string','min:3','max:64']`, no default, no unfiltered branch. Route `routes/api.php:125`.
- **Failure:** every "Add members" open → 422 → `ErrorMessageResolver.swift:39` `guard let code` (422 carries no `code`) → generic sentence + a live Retry that can only earn the same 422. `usersViewModel.users` is the **only** source of addable people, so adding a member to a group is 100% dead against the live backend. `PairUserInfoView` degrades (loses the phone row, permanent error banner).
- **Root cause:** the stale vendored `backend/.../UsersListController.php` takes **no parameters at all** and returns mutual contacts — iOS is a faithful client of a controller that no longer exists.
- **Fix `[iOS]`:** `case users(search: String, page: Int? = nil, perPage: Int? = nil)` + a `queryItems` arm; drive it from `AddMembersView.searchText` debounced, skip the request under 3 chars, delete the client-side `filteredUsers` filter. `PairUserInfoView` must stop sweeping the directory — the counterparty is already in `pair?.users`.

### B6 — Group expense finalize returns `obligations` as an object; iOS decodes an array and throws `[critical]`
- **iOS:** `Features/Expenses/ExpensesViewModel.swift:69-72` decodes the reply as `ExpensePayloadResponse`; `Models/ExpenseBundle.swift:81` is a **throwing** `try container.decodeIfPresent([ObligationSnapshot].self, forKey: .obligations)` — every neighbouring field is lenient, this one is not.
- **Backend:** `FinalizeExpenseAction.php:80-86,133` assigns the whole wrapper returned by `CreateObligationsFromExpenseAction.php:287-295` (a string-keyed array → JSON **object**) to `'obligations'`. `FinalizeExpenseController.php:41` `response()->json(['data' => $result] + $result)` puts it at both `data.obligations` and top level, so the unwrapped fallback branch cannot escape it. `ShowExpenseCoreAction.php` sends a plain array under the same key.
- **Failure:** finalize on any group expense **not** in a bundle (the normal case). Server commits: shares persisted, status advanced, obligations materialized, push sent. Client throws `DecodingError.typeMismatch … Path: data.obligations` → `errorMessage = "decoding_error"`, no success haptic, no refresh. The user sees an error over a screen still reading "Draft", taps Finalize again, gets 409 `expense.not_draft`.
- **Fix `[backend]`:** `'obligations' => $obligationsPayload['obligations'] ?? []` and hoist `created_count` to a sibling key. **Also `[backend]`:** the rows are keyed `obligation_id` but `ObligationSnapshot` requires `id` — rename or alias, or the unwrap still throws as soon as the list is non-empty (it is normally empty at finalize, so an unwrap-only fix will look green and regress later). **`[iOS]`** make line 81 non-throwing regardless.

### B7 — Pending cash reservations are invisible to `/me/balances` `[high]`
- **iOS:** `Features/Payments/PayDomainSupport.swift:237` takes `item.remainingAmount` as the hard overpayment cap (`PayFlowSections.swift:547-553`), the "Left" figure (`PayFlowInputCards.swift:88-104`) and the quick-pay prefill (`MoneyChatPaymentTargetSupport.swift:55-68`).
- **Backend:** `ListCurrentUserBalanceItemsAction.php:132` — `GREATEST(o.amount - COALESCE(pay.paid_minor,0),0)`, allocations only. `PreviewPayCoreAction.php:294-307` additionally subtracts `SUM(cpra.amount)` over PENDING cash requests. Reservations are written at `POST /pay`; allocations only at confirm.
- **Failure:** 100 000 remaining, 60 000 already handed over pending → the sheet still says "100 000 left" and lets the payer type 100 000; the review card reports "Allocated 40 000 / Left 60 000" after they hand over 100 000 in cash. If the first request reserved the whole amount, the preview returns `total_allocated: 0` and `isNothingToPay` claims "already settled" for a debt Home lists as fully outstanding.
- **Fix `[backend]`:** emit a **new** `amounts.reserved` key (do not mutate `remaining` — the same action's totals rollup and `SyncUserBalanceTotalsAction` read it) from a `cash_payment_request_allocations` join on `cpr.status = PENDING`. `[iOS]` decode it and compute `max(remaining - reserved, 0)` in `PayTargetOptionsSupport.build`.

### B8 — `/me/balances` ignores `page`/`per_page`; hard-capped at 100, and the summary money is capped with it `[high]`
- **iOS:** `Core/APIEndpoints.swift:315-329` emits only `page`/`per_page`; **no caller ever sends `limit`**. Paged by `BalanceListViewModel` (`pageSize 20`), `ActivityViewModel`, `HomeViewModel`.
- **Backend:** `ListCurrentUserBalanceItemsController.php:25-33` validates `type, scope_type, scope_id, source_type, source_id, counterparty_user_id, limit` — `page`/`per_page` are dropped by `$validated` before reaching the action. `ListCurrentUserBalanceItemsAction.php:117-120` `limit(max(1, min(limit ?? 100, 200)))` with **no offset**; the response has no `pagination` block; `:236` `'items_count' => count($items)`.
- **Failure:** >100 open obligations → 100 rows returned, `items_count: 100`, `resolveHasMoreForBalances` computes `100 < 100 == false` → paging dead on page 1, rows 101+ permanently unreachable. Worse, `totals.totals_by_view_currency` (`:156-165`) is summed over the **same capped rows**, so the list's own money line under-reports (Home escapes only because it uses `global_totals_by_view_currency`). Universally, `per_page=20` is ignored so every screen pulls 100 hydrated rows.
- **Fix `[backend]`:** accept `page`/`per_page`, paginate, emit a real `pagination` block, set `items_count`/`total` from the paginator, **and compute the totals over the unpaginated query** or the summary regresses further. `[iOS]` stop feeding `items_count` into `totalItemCount`/`totalCount`.

### B9 — Equal split of a group debt divides in storage minor units, producing sub-unit amounts UZS rejects `[high]`
- **iOS:** `Features/Debts/CreateDebtSupport.swift:125-130` and `Features/Debts/DebtDomainSupport.swift:162,169,222-231` divide raw ×100 minor units; `MoneyCodec.decimalString` always emits two fraction digits (`Core/Extensions.swift:196-202`). `MoneyCodec.isZeroDecimal` is never consulted anywhere in the debt path.
- **Backend:** `CreateDebtRequest.php:99-118` runs `per_member_amount` and every `participants.*.planned_amount` through `Money::toMinor($v, $currency)`; `Money.php:134,154-171` throws 422 `amount.sub_unit_not_allowed`; `CurrencyCodeEnum::decimals()` = 0 for UZS.
- **Failure:** 100 000 soʻm across 3 lenders → `10_000_000 % 3 != 0` → posts CUSTOM `33333.34/33333.33/33333.33` → 422 "This currency doesn't use fractions. Enter a whole amount." for an amount the user typed as a whole number. Roughly two of every three totals fail with 3 lenders. Workaround exists (manual Custom split), which is the only reason this is not critical.
- **Fix `[iOS]`:** add `MoneyCodec.minorStep(for:)` mirroring `Money::minorStep()` (100 for UZS/ISK/JPY/KRW/VND, else 1); thread it into `DebtCreationSupport.distributeAmount`, the equal branches of `validateGroupInput`/`buildGroupRequest`, the `needsRemainderSplit` test, and the `amount_too_small_equal` floor. Also route `CreateDebtAmountHero` (`CreateDebtFormComponents.swift:96-158`, currently raw `.decimalPad`) through `MoneyInput.sanitize`.

### B10 — Draft group/pair debts render with no amount; iOS reads two keys no live endpoint sends `[high]`
- **iOS:** `Models/Obligation.swift:87-88,115-116,149-150` declare `perMemberAmount`/`targetAmount`; they are the only fallbacks in `DebtDetailSupport.swift:363-364` and `MoneyChatPaymentSupport.swift:21-31`, which otherwise `return 0`.
- **Backend:** `rg "target_amount" app/` never matches Debts (only consolidations/pair history); `per_member_amount` exists **only** as a request field. `ListGroupDebtsAction.php:44-66` returns `finalized_amount` (null until finalize) and no `participants`. The same hole exists on `ListPairDebtsAction`.
- **Failure:** a 500 000 soʻm draft renders as **"0 soʻm"** in the chat for every member — and for the creator too after relaunch, since `draftAmountFallbackByDebtId` is in-memory. Opening the detail shows the title and status with no figure at all, because `resolveAmountText` never looks at `participants[].planned_amount`, which Show *does* send.
- **Fix `[iOS]`:** delete the two dead properties; add `plannedTotalMinor` derived from `participants[].planned_amount` (returning **nil**, not 0, when absent); make `debtDisplayAmount` optional and render "—" instead of a fabricated zero. `[backend]` add a planned total to `ListGroupDebtsAction`/`ListPairDebtsAction` or list rows stay amount-less. Note `QarzQursTests/AppCapabilitiesTests.swift:913-930` certifies the fabricated `target_amount` shape and must be rewritten.

### B11 — `POST /groups/{group}/members` returns per-row `failed[]` in a 200; iOS discards it `[high]`
- **iOS:** `Features/Groups/GroupDetailViewModel.swift:50-66` uses `apiClient.requestVoid` (body discarded, `true` on any 2xx) → `AddMembersView.swift:239-241` fires `AppHaptics.success()` and dismisses. `Models/Group.swift:234-252` declares `AddedMembersResponse`/`FailedMember` — repo-wide grep finds **only** the declaration lines. `ErrorMessageResolver.swift:41-44` even documents the batch-`failed[].code` contract; `error_code_group_user_not_found` / `error_code_group_member_already_exists` ship in all three `.lproj` and are unreachable.
- **Backend:** `AddGroupMemberController.php:41-43` always 200; `AddGroupMemberAction.php:85-98,142-145` builds `['added' => …, 'failed' => [{user_id, message, code}]]`. Both codes are emitted **only** inside that 200 — never as a `DomainException`.
- **Failure:** select 3, one deleted and one duplicate → server returns 1 added, 2 failed → success haptic, sheet dismissed, owner believes 3 joined. Worst case `added: []` with all 3 failed still reports success. Compounded by B12.
- **Fix `[iOS]`:** decode `AddedMembersResponse`, return `.allAdded/.partial/.noneAdded`, render failures through `readableMessage(forServerCode:)`, keep the sheet open when `failed` is non-empty. Verify `added[]` decodes first — the backend emits `{user_id, role, status, joined_at}` with no `id`.

### B12 — `leaveGroup()`/`archiveGroup()` swallow the error entirely `[high]`
- **iOS:** `Features/Groups/GroupDetailViewModel.swift:68-94` — both catches are `catch { isLoading = false; return false }`, never touching `errorMessage`/`errorPayload`, unlike the sibling `addMembers` at `:60-65`. `GroupDetailChatView.swift:258-263` then reads `viewModel.errorMessage ?? fallback` — a field that was never written, and which `recordSectionFailure` (`:150-162`) may have left holding an unrelated sentence.
- **Backend:** `LeaveGroupAction.php` raises `group.member_not_found` (404), `group.member_not_active`, `group.owner_cannot_leave` (409), and via `FinancialExitGuardAction.php:22-35` **`group.leave_has_open_obligations`** (409, "Settle all open group obligations before leaving.") and `group.leave_has_pending_financial_approvals`. All rendered with their `code`. iOS ships localized copy for every one (`ErrorMessageResolver.swift:178-192`).
- **Failure:** a member with an unsettled 500 000 UZS obligation taps Leave and is told **"Something went wrong. Check your connection and try again."** They retry on a perfect connection forever. Or worse, they see a leftover "couldn't load debts" sentence attributed to the Leave.
- **Fix `[iOS]`:** two lines per function — mirror `addMembers` (`errorMessage = ErrorMessageResolver.readableMessage(for: error); errorPayload = APIErrorPayload.from(error)`) and clear both on entry. No backend change; the code is already on the wire.

### B13 — `acceptance_document` is served on DRAFT expenses; the Accept/Reject card always 409s `[high]`
- **iOS:** `Features/Expenses/ExpenseDetailView.swift:345-352` renders the card purely on document presence, with no `expense.status` check; the buttons are disabled only by `isLoading`.
- **Backend:** `ShowExpenseCoreAction.php:53-59` gates the document on the **participant** status alone (`PENDING`) — and `CreateExpenseCoreAction.php:172-174` marks every non-creator PENDING at DRAFT time. `DecideExpenseParticipantAction.php:72-78` then refuses: 409 `expense.not_finalized`.
- **Failure:** every pending participant of every draft expense sees a legally-framed "I reviewed the document and accept this obligation" CTA that can never succeed, for the whole draft lifetime, on group, pair and bundle entry points. `expense.created` is broadcast to the whole group **at DRAFT time**, so push routes users straight into it.
- **Fix `[backend]`:** add `! in_array($expense->status, [DRAFT, SETTLED, CLOSED])` to `ShowExpenseCoreAction.php:56-59`. `[iOS]` gate line 345 on `expense.status != .draft` independently — one view-level gate covers all three entry points. Same defect exists on debts (`ShowDebtAction.php:56-58` vs `DecideDebtParticipantAction.php:70-75`); fix both.

### B14 — Pair chat drops `direction`/`creditor_id`/`debtor_id`, so no debt row says who owes whom `[high]`
- **iOS:** `Models/Pair.swift:256-267` — `PairHistoryItem.CodingKeys` stops at `status_label`. `Features/Pairs/PairChatSections.swift:799-829` `directionText` has only borrow-request and cash branches and returns nil for debts; `amountSignPrefix` returns `""`; `sender` returns `.shared`.
- **Backend:** `GetPairHistoryAction.php:162-165` emits `creditor_id`, `debtor_id`, `creator_id` and `'direction' => DebtDirectionEnum::forViewer(...)` — added by commit `6ae9f3b` *specifically* so clients render the recorded direction. `GetPairHistoryAction.php:126` emits `creator_id` on expenses too.
- **Failure:** in a 1:1 debt ledger, every debt and expense card renders unattributed, unsigned, full-width — the single most important fact is absent. The pre-history legacy path *did* attribute them (`PairChatView.swift:289`), so switching to `GET /pairs/{pair}/history` is a regression against data the server already sends.
- **Fix `[iOS]`:** add `direction`, `creditorId`, `debtorId`, `creatorId` (tolerant decode; treat `debtor_id == 0` as absent; **do not** decode `borrower_id` — the backend labels it a deprecated alias of `creditor_id`). Extend `directionText` and `sender`. Drive direction from `direction`/`creditor_id`, **never** from `creator_id` (`AppCapabilitiesTests.swift:1300` encodes that rule).

### B15 — `POST /invites/accept` is an unimplemented stub; iOS reports "Invite accepted successfully" `[high]`
- **iOS:** `App/AppState.swift:353-370` returns `InviteAcceptOutcome(success: true, …)` for any 2xx; `Features/Profile/ContactsView.swift:367-401` fires a success haptic, shows `msg_invite_accepted` ("Invite accepted successfully."), closes the sheet and refetches contacts.
- **Backend:** `AcceptInviteAction.php:14-36` validates only `strlen(trim($token)) >= 16`, carries the comment block *"We do NOT create users / We do NOT mark invites as used / We only acknowledge the invite"*, and returns `['inviter_id' => null]`. The route sits **outside** `auth:sanctum` (`routes/api.php:114` vs `:117`), so the accepting user is unknown. There is no `contact_invites` migration, and `InviteContactAction.php:33-35` throws the generated token away.
- **Failure:** any 16+ character junk string — including the pasted invite URL — yields the green success banner. No contact link, no pair, no navigation (`ScopeContextResolver` finds no `pair_id`). The user believes they are connected and are not.
- **Fix `[backend]`:** persist `contact_invites`, move the route inside `auth:sanctum`, create reciprocal `ContactLink`s, return `inviter_id` + `pair_id`. `[iOS]` until then, treat a null `inviter_id` as not-accepted and show a "not available yet" notice — or hide the entry point entirely, since neither half of the flow can succeed.

---

## 3. Medium / low drift

| # | Area | Issue | Sev | Side |
|---|---|---|---|---|
| M1 | contacts | `POST /contacts/sync` is a destructive full-snapshot replace (`SyncContactsAction.php:30-33` `whereNotIn→delete`) but iOS truncates at 500 (`ContactPhoneNormalization.swift:4,89-90`) — the live validator has no cap; net loss renders as "up to date" (`ContactsViewModel.swift:134-135`) | med | both |
| M2 | contacts | `GET /contacts` never returns `display_name` (`ListContactsController.php:19-24`), so the name the app promises "your contacts see" is invisible; unverified contacts all render as the literal "Contact". Two render sites: `ContactsViewSupport.swift:8-15`, `Step4ContactsSyncView.swift:312-318` | med | both |
| M3 | contacts | Closed accounts keep their `ContactLink`; `User::anonymize()` sets `phone = "deleted_<id>_<uuid>"` and iOS prints/pastebaords it verbatim as the phone number. Live sync also lost the ACTIVE/VERIFIED filters the snapshot had | med | backend |
| M4 | contacts | `ContactsViewModel.inviteContact` hardcodes `error_invite_failed`, discarding `contact.user_already_registered` (409), which iOS already localizes at `ErrorMessageResolver.swift:197-198`. Accept path discards `invites.token_invalid` the same way (`InviteAcceptOutcome` carries no message) | med | iOS |
| M5 | me/balances | `items_count` is `count($items)` (post-limit page size) but drives the "N items" badge and `hasMore` | med | both |
| M6 | me/balances | Items carry no `created_at` (`ListCurrentUserBalanceItemsAction.php:197-224`), so `ObligationProjectionSupport` stamps `Date()` and the whole Activity feed collapses into one "Today" section — and the fabricated stamp lands in the CSV export | med | both |
| M7 | me/balances | `due_date` + the whole `overdue` bucket (`OverdueBucket::fromDueDate`) are sent on every item and decoded by neither `MeBalanceItem` nor any list row; `OverdueMetadata`/`ObligationOverduePresentation` already exist | low | iOS |
| M8 | groups | Re-adding a LEFT member: `AddMembersView.swift:35-44` deliberately offers them, `AddGroupMemberAction.php:64-69` has no status filter → `group.member_already_exists`, silently swallowed by B11 | med | iOS |
| M9 | groups | Add Members is offered to every member on 3 surfaces, but `AddGroupMemberController.php:25` authorizes with the **owner-only** `archive` ability; the 403 carries no `code` → "check your connection". `isOwner` is already in scope one Section below | med | both |
| M10 | groups/debts/expenses | `GET /groups/{group}/members` returns LEFT members; the expense participant picker, debt lender picker and `CreateExpenseView` filter only on "is not me" → 422 `expense.participants_invalid` / **403** `debt.participant_not_member` (unmapped → raw English) | med | iOS |
| M11 | groups | `GroupListResponse` (`Models/Group.swift:90-94`) expects top-level `current_page`/`total`; `PaginatorResponse` nests them under `pagination`, so `has_more_pages` is never read | low | iOS |
| M12 | groups | Group `created_at` parsed with a bare `ISO8601DateFormatter` that rejects Laravel's microseconds → hero permanently reads "Created Unknown". `DateParser` already exists. Same bug in `BundleDetailSupport.swift:204` | low | iOS |
| M13 | groups | Create Group has no 120-char cap on `title`; the 422 has no `code` → generic sentence | low | iOS |
| M14 | debts | Draft group debts show Accept/Reject to PENDING participants; `DecideDebtParticipantAction.php:70-75` 409s `debt.not_finalized`, and `DebtDetailView.swift:55` suppresses the status bar so the screen is a dead end | med | both |
| M15 | debts/expenses | Acceptance document is hardcoded English (`BuildObligationAcceptanceDocumentAction.php:146-179`) — consent sentence, legal note, `checkbox_label` rendered as the **primary CTA title**, and `summary` humanized from JSON keys ("Creditor Name: …"). Note: prose is inside `content_hash`, so naive localization causes spurious `document_hash_mismatch` 409s | med | both |
| M16 | expenses | The expense acceptance card drops `legal_note`; the sibling **debt** card renders it. Group expenses default to legal-evidence mode (`config/obligations.php:25` = true), so consent is recorded against undisclosed terms | med | iOS |
| M17 | expenses | `ExpenseDetailPaymentsSection` is titled "Payments (N)" but lists **obligations** and shows outstanding, not paid; the real per-payment endpoint is never called | med | iOS |
| M18 | expenses/debts/bundles | Six list routes (`/groups/{g}/expenses|debts|expense-bundles`, `/pairs/{p}/expenses|debts|borrow-requests`) accept no `page`/`per_page` and never paginate; iOS's `collectAllPages` heuristic fires one wasted full-payload round trip per list ≥40 items, and responses are unbounded | low | either |
| M19 | expenses | `legalization_requested` is emitted by 5 group-expense endpoints and modeled nowhere in Swift; iOS never sends it either. Do **not** add a create toggle — under the group default the rule is `['sometimes','accepted']`, so `false` 422s | low | iOS |
| M20 | bundles | `GET /expense-bundles/{b}/obligations` omits `amount_paid`/`remaining_amount` (every other obligation surface sends them) → a partially-paid row reads as fully outstanding and the Pay prefill is the gross amount (server clamps, so no over-charge) | med | backend |
| M21 | bundles | `GET /expense-bundles` (list) returns 8 scalars — no `expenses`, no `summary` — so every bundle bubble in group chat reads "0 items" and every finalizable draft says "Finalize all bundle expenses first". Adding `expenses_count` alone would then print "Planned 0 UZS" | med | backend |
| M22 | bundles | Nested expenses in `ShowExpenseBundleAction.php:50` don't select `note` (nor `due_date`, `legalization_requested`, `overdue`, `finalized_at`), so a description vanishes on the one screen that reviews the bundle | low | backend |
| M23 | pairs | Draft pair debts have `amount: null` (`GetPairHistoryAction.php:157` reads `finalized_amount`); the figure lives in `DebtParticipant.planned_amount` | med | backend |
| M24 | pairs | `obligation_consolidation` history rows emit `target_amount`/`target_currency_code`/`target_amount_minor`; `PairHistoryItem` decodes only `amount`/`currency_code` → the row that replaces every other debt shows no money | med | iOS |
| M25 | pairs / obligations | Obligation consolidation is unreachable: `resolvedCapabilities` hardcodes `obligationConsolidationEnabled: false` because `/enums` sends no top-level `features` node; the server flag `obligations.consolidation.enabled` is admin-togglable. Accept/reject **is** reachable; only preview/propose is dead | med | either |
| M26 | pairs | Expense/debt history rows drop `creator_id` (sent at `GetPairHistoryAction.php:126,161`), so every ledger card is unattributed — no avatar, no byline, no edge alignment | med | iOS |
| M27 | pairs | `legalization_requested` is neither sent on create nor decoded on read; when the dashboard flag forces legal-evidence mode, the creator (in the default `THEY_OWE_ME` direction) is never told — only the accepting party sees it via `legal_note` | med | iOS |
| M28 | pairs | `GET /pairs` omits the balance fields `GET /pairs/{pair}` returns → an N+1 hydration (`PairsViewModel.swift:260-304`) that **blocks first paint** and replaces the list row wholesale, discarding `other`; with `/me` unresolved, rows title with `userMin` — the reader's own name when they hold the lower id | med | both |
| M29 | pairs | `balances_currency_code` is never decoded; the FX-converted pair scalar is prefilled into the pay sheet with no currency and the hero falls back to a hardcoded `"UZS"` | low | iOS |
| M30 | obligations | `latest_disbursement.handed_over_at` / `started_at` / `completed_at` / `failed_at` / `failure_reason` are all undecoded; `BorrowRequestDisbursement` decodes `created_at`/`updated_at`, which the backend never sends. The 24h cash-receipt deadline is known only on the device that performed the handover — never on the borrower's, who is the only party who can stop the timeout | med | iOS |
| M31 | obligations | Consolidation status pill renders the backend's English `status_label`; `PairTimelineStatusCopy.consolidation(_:)` **already exists** at `PairChatSections.swift:467-476`, fully localized, and is simply never called from `PairChatPresentations.swift:668` | med | iOS |
| M32 | obligations | `CashPaymentRequest` decodes `tender_amount`/`tender_currency_code`/`reviewed_fx_rate` — columns that exist only in the stale snapshot. The live `POST /pay` **does** send top-level `pay_currency_code`/`fx_rate`/`*_pay_amount`, which `PayExecutionResult` does not decode | low | iOS |
| M33 | transport | Laravel's 422 envelope has no `code`, and `ErrorMessageResolver` localizes only off `code` → every validation failure reads "check your connection". `fieldErrors`/`fieldMessages` are parsed and have **zero** production consumers | med | both |
| M34 | transport | `AuthorizationException` → 403 with no `code` (`bootstrap/app.php:66-74`), so `group.not_member`, `group.owner_cannot_leave`, `group.already_archived`, `group.only_owner_allowed` are all shadowed by `GroupPolicy` and unreachable — while the pair equivalent works via `EnsurePairMember`. Also `PreviewGroupPayAction.php:31`/`ExecuteGroupPayAction.php:32` throw 403 with a null `codeKey` | med | backend |
| M35 | transport | `GET /users` returns its paginator under `meta` — the only route in the API that does; every other uses top-level `pagination`. `UserListResponse` has no pagination field at all | low | both |
| M36 | auth | 409 `identity.verification.already_completed` is unmapped in `AuthServerErrorCode`, so the MyID step-4 Retry CTA relaunches a spent verification forever (back chevron is the only exit; a fresh session does recover) | med | iOS |
| M37 | auth | Per-IP OTP 429 (`AppServiceProvider.php:54-59`) sends neither `retry_after` nor `Retry-After` — the zero-arg response closure discards Laravel's header bag — contradicting the project's own `12_MOBILE_INTEGRATION_HANDOFF.md:125-126`. iOS degrades to a plain Retry (tested behaviour) | low | backend |
| M38 | auth/me | `display_name` has no client-side 100-char cap in `ProfileSetupView` or `EditNameView`; the 422 is codeless → "profile didn't save", reason discarded. Same for group `title` (120) | low | iOS |
| M39 | debts | iOS silently rewrites an Equal split to Custom when the total doesn't divide (`CreateDebtSupport.swift:125-138`), so the record reports a split type the creator never chose (2-decimal currencies; UZS 422s first — see B9) | low | iOS |
| M40 | obligations | `content_hash` covers the `now()`-derived `overdue` block, so a screen held across server midnight 409s `document_hash_mismatch` with no refresh affordance. Also breaks lost-response retries via `RecordObligationAcceptanceSnapshotAction` | low | both |

---

## 4. Coverage

### Backend routes with no iOS caller

| Route | Status |
|---|---|
| `GET /groups/{group}/expenses/{expense}/payments` | Orphan. Real per-payment receipts (payer, amount, `paid_at`, allocations) unreachable; the screen labelled "Payments" shows obligations instead |
| `GET /pairs/{pair}/expenses/{expense}/payments` | Orphan (same feature, pair scope) |
| `POST /pairs/{pair}/pay` + `/pay/preview` | Orphan. iOS declares `.pairPayPreview`/`.pairPayExecute` with **zero call sites**; contract differs (`amount` unconditionally `required` vs `required_if:mode,target` on the unified route) |
| `POST /groups/{group}/pay` + `/pay/preview` | Orphan, same shape |
| `POST /auth/phone/otp`, `POST /auth/phone/verify` | Duplicate aliases of `/auth/request-otp` and `/auth/verify-otp` onto the same controllers. iOS uses only the latter pair; the aliases are referenced solely by `tests/Feature/Identity/MyIdOnboardingTest.php:683,687` |
| `POST /pairs/{pair}/obligation-consolidations` + `/preview` | Reachable server-side but unreachable client-side (M25). Accept/reject/list **are** wired |

### Missing endpoints (backend gap, not orphan)

- **No listing route for cash payment requests.** `routes/api.php:334-339` has only `confirm`/`cancel`/`dispute`. This is the root of **B4**.

### iOS endpoints that fail against the live backend

| iOS call | Result |
|---|---|
| `.users` → `GET /users` | **422 on every call** — no `search`. Effectively a 404 for the feature (B5) |
| `.meBalances` `page`/`per_page` | Silently dropped by the validator; hard 100-row cap (B8) |
| `.listExpenses/.listDebts/.listBundles/.listPairExpenses/.listPairDebts/.listBorrowRequests` `page`/`per_page` | Ignored; one wasted full-payload round trip (M18) |
| `.pairPayPreview/.pairPayExecute/.groupPayPreview/.groupPayExecute` | Dead enum cases; would 422 with the app's current `mode:"all"` body |

### iOS reads keys no live endpoint sends

`debt.target_amount`, `debt.per_member_amount` (B10) · `bundle.summary.currency_code` (B2) · `cash_payment_request.tender_amount` / `tender_currency_code` / `reviewed_fx_rate` (M32) · `latest_disbursement.created_at` / `updated_at` (M30) · `features.obligation_consolidation.enabled` (M25) · `GroupListResponse.current_page` / `total` (M11) · `PairHistoryItem.amount` on consolidation rows (M24). Prior art from the last sync: `review_token`, which made the entire pay flow dead.

---

## 5. The vendored `backend/` snapshot

`/Users/jakhongirnematov/Desktop/Qarz-Qurs/backend/` is a **tracked 560-file copy** of a backend that no longer exists. It differs from `wepay@dev` in **251 entries** with divergent lineage in both directions — files present there were deleted upstream, files added upstream are missing there.

It is not inert documentation. It is the direct cause of at least four verified defects in this report, and every one of them was written by someone reading it in good faith:

- **B5** — its `UsersListController` takes no parameters and returns mutual contacts. iOS is a faithful client of that controller; the live one requires `search`.
- **B15** — its `AcceptInviteController` returns `pair_id`, its `AcceptInviteAction` writes reciprocal `ContactLink`s, and it has a `2026_07_21_000010_create_contact_invites_table` migration. **None of that exists upstream.** `ScopeContextResolver` was built for that response.
- **M1** — its `SyncContactsController` has `'phones' => [..., 'max:500']`; the live one has no cap. `ContactPhoneNormalization.maximumSyncPhoneCount = 500` exists solely because of it.
- **M3** — its `SyncContactsAction` filters `status = ACTIVE` and `identification_status = VERIFIED`; the live one filters neither.
- **M32** — it has `2026_07_21_000012_add_reviewed_tender_to_cash_payment_requests` plus formatter keys and passing tests. The live `cash_payment_requests` table has no tender columns at all.

**What to do:** delete it from the iOS repo in a standalone commit. If a local contract reference is genuinely needed, replace it with either (a) a git submodule pinned to a *tagged* backend commit so drift is visible in `git status`, or (b) a generated OpenAPI/route-list artifact with the source SHA in its header. Leaving it in place guarantees the next audit re-derives the same wrong contract. Do not "update" it in place — a refreshed copy is a fresh trap the moment `dev` moves again, and `dev` is already 27 commits ahead of prod.

---

## 6. Remediation plan

Every step is marked `[iOS]` or `[backend]`. **Steps 1–14 and 20–24 require no live-server change** and can land, build and ship from the iOS repo alone.

### Phase 0 — Stop the bleeding (iOS only, ~1 day)

1. `[iOS]` **B1** — set Release `INFOPLIST_KEY_API_BASE_URL` to the confirmed production origin (read `$PROD_HOST` from `.gitlab-ci.yml` CI vars; do not guess). Add a Release-time assertion or delete the dead `isProduction`. *Nothing ships until this lands.*
2. `[iOS]` **B2** — expose `BundleDetailSnapshot.currencyCode` and pass it as `defaultPayCurrencyCode` **and** `defaultSourceCurrencyCode` from `BundleDetailView.swift:104-105`.
3. `[iOS]` **B3** — drop the `?? selectedSourceCurrencyCode` fallback in `PayFlowSupport.swift:39-44` **and** send the resolved default as `pay_currency_code`.
4. `[iOS]` **B5** — `case users(search:page:perPage:)` + `queryItems` arm; debounce off `AddMembersView.searchText`, gate at ≥3 chars, delete the client-side filter; cut `PairUserInfoView`'s directory sweep entirely.
5. `[iOS]` **B6 (client half)** — make `Models/ExpenseBundle.swift:81` non-throwing (array, else object-wrapper, else nil) and give `ObligationSnapshot.id` an `obligation_id` alias. This unblocks finalize without waiting for a deploy.
6. `[iOS]` **B12** — write `errorMessage`/`errorPayload` in `leaveGroup`/`archiveGroup` catches and clear them on entry.
7. `[iOS]` **B13** — gate the acceptance card on `expense.status != .draft` (`ExpenseDetailView.swift:345`) and on the debt equivalent (`DebtDetailSupport.swift:335`), plus a `.draft` informational line so the screen isn't blank.
8. `[iOS]` **B9** — add `MoneyCodec.minorStep(for:)` and thread it through `distributeAmount`, both equal branches, the `needsRemainderSplit` test and the equal-split floor; route the amount hero through `MoneyInput.sanitize`. Fixes **M39** for free.
9. `[iOS]` **B11** — decode `AddedMembersResponse`, return a partial-outcome type, render `failed[]` through `readableMessage(forServerCode:)`.
10. `[iOS]` **M8** — make `existingMemberIds` status-blind so departed members aren't offered.
11. `[iOS]` **B10 (client half)** — delete `targetAmount`/`perMemberAmount`, derive `plannedTotalMinor` from participants, make `debtDisplayAmount` optional, render "—" instead of `0`; rewrite `AppCapabilitiesTests.swift:913-930`.
12. `[iOS]` **B14 + M24 + M26** — extend `PairHistoryItem` with `direction`/`creditor_id`/`debtor_id`/`creator_id`/`target_amount*`/`target_currency_code`; wire `directionText`, `amountSignPrefix`, `sender`.
13. `[iOS]` **B15 (stopgap)** — treat null `inviter_id` as not-accepted; or hide the invite entry points until the backend ships.
14. `[iOS]` **M31, M16, M12, M4, M10, M9, M30** — one-line/one-block fixes each: call the existing `PairTimelineStatusCopy.consolidation`; render `legal_note` on the expense card; swap the bare `ISO8601DateFormatter` for `DateParser`; route invite catches through the resolver; filter LEFT members out of both money pickers; gate all three Add-Members entry points on `isOwner`; decode the disbursement's real date fields.

### Phase 1 — Backend contract fixes (must be deployed to `dev` *and* forward-ported to prod)

15. `[backend]` **B4** — `GET /me/cash-payment-requests`; set `expires_at`; add the sweep command **and register `withSchedule`**; filter expired rows out of the pending-cash subquery; put request ids in the `cash_payment.requested` broadcast.
16. `[backend]` **B8 + B7 + M5 + M6** — one file, `ListCurrentUserBalanceItemsAction`: accept `page`/`per_page`, paginate, emit `pagination` and a true `total`, add `amounts.reserved`, select and emit `o.created_at`, and compute `totals` over the **unpaginated** query.
17. `[backend]` **B6 (server half)** — `'obligations' => $obligationsPayload['obligations'] ?? []` and align the row key names with the GET show shape.
18. `[backend]` **B13 (server half)**, **B10 (list half)**, **M23** — status-gate the acceptance document in `ShowExpenseCoreAction`/`ShowDebtAction`; add a planned total to `ListGroupDebtsAction`/`ListPairDebtsAction` and fall back to the participant's `planned_amount` in `GetPairHistoryAction::debtItems()`.
19. `[backend]` **B15**, **M1–M3**, **M20–M22**, **M28**, **M33–M35**, **M37** — invites persistence + `auth:sanctum`; sync cap or merge semantics; `display_name` and an ACTIVE filter on `/contacts` (plus deleting inbound links in `DeleteAccountAction`); `amount_paid`/`remaining_amount` on bundle obligations; a full `summary` on the bundle list; `note` on nested bundle expenses; balances on `GET /pairs` computed set-wise; `'code' => 'validation_failed'` on 422 and `'forbidden'` on 403 (plus the two null-`codeKey` group-pay throws); `PaginatorResponse::format` on `/users`; the two-arg limiter response closure with `retry_after` + headers.

### Phase 2 — Cleanup (iOS only, safe)

20. `[iOS]` Delete the four dead pay enum cases (`groupPayPreview`, `groupPayExecute`, `pairPayPreview`, `pairPayExecute`) — clean 4-line removal, nothing references them.
21. `[iOS]` Decide **M25**: default `obligationConsolidationEnabled` to `true` and let the server's 404 `obligation_consolidation.disabled` be the gate (preferred — needs no coordinated release), **or** wait for a complete `features` node. Do **not** emit a partial top-level `features` node server-side: `AppCapabilities.init` reads `payments.direct_enabled` from inside it and would silently kill direct payments.
22. `[iOS]` **M18** — either drop the paging params on the six unpaginated routes and issue single requests, or leave them pending a backend paginator; do not half-fix.
23. `[iOS]` **M32, M38, M11, M13, M17, M19, M29, M7, M27** — remove the dead tender fields and decode the real top-level FX keys; add length caps matching `max:100`/`max:120`; decode `pagination` in `GroupListResponse`; rename the mislabelled "Payments" section; model `legalization_requested` (read-only, no create toggle); decode `balances_currency_code`; decode `due_date`/`overdue` and route them through the existing `ObligationOverduePresentation`.
24. `[iOS]` **Delete `Qarz-Qurs/backend/`** in a standalone commit; replace with a pinned submodule or a generated route-list artifact carrying the source SHA.

### Phase 3 — Prevent recurrence

25. `[backend]` **M15** and **M40** together: move the acceptance-document prose into translation files behind a real API locale middleware (none exists — `SetAdminLocale` is admin-routes-only and ignores `Accept-Language`), and **exclude the volatile `overdue` block and the localized prose from `canonicalize()`** so `content_hash` stays locale- and clock-independent. Add a frozen-clock test asserting the hash is stable across a day boundary.
26. `[backend]` Add contract tests for the paths that regressed silently and had **zero** coverage: the per-IP `auth.rate_limited` 429 shape, group 403 `code` assertions (the pair equivalent at `AuthorizationHardeningTest.php:216-218` already asserts it), and the finalize `obligations` shape.
27. `[both]` Reconcile `dev` → `main`/prod. Until those 27 commits land, every fix in Phase 1 is verified only against `dev`; a Release build corrected by step 1 will hit a prod contract nothing in this audit examined. Re-run this sweep against prod's HEAD before shipping.