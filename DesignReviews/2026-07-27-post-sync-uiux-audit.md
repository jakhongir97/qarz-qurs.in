# Post-backend-sync UI/UX audit — 2026-07-27

Ran against `main` at `c08691e` (build 1.0.0 (39)), immediately after the client was synced to backend
`dev@93c693a`. The sync changed the data flowing into the UI; this audit asks what the UI now says
about that data, and whether it is true.

**Method.** 14 dimensions audited in parallel by agents reading the real SwiftUI, each finding then put
to two independent adversarial verifiers with opposing lenses — *code truth* (does the cited code say
what the finding claims?) and *user reality* (would a real user actually experience this?). A finding
survived only if it was not refuted by both. Verifiers also corrected severity and, where the proposed
fix was unsound, corrected the fix.

**Result: 201 findings survived, 8 refuted.**

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 34 |
| Medium | 89 |
| Low | 78 |

There are no criticals: nothing loses money or corrupts data. The high tier is dominated by the app
telling the user something untrue — fabricated timestamps, a network error blamed for a permission
refusal, a direction line that reverses halfway through a debt's life, totals that silently truncate.

## Findings per dimension

| Dimension | Findings |
|---|---|
| profile-contacts | 21 |
| groups | 18 |
| pair-chat | 17 |
| expenses-bundles | 16 |
| auth-onboarding | 16 |
| money-chat-shared | 14 |
| accessibility | 14 |
| design-consistency | 14 |
| activity-feed | 13 |
| debt-direction | 13 |
| error-surfacing | 13 |
| home-balances | 12 |
| pay-flow | 11 |
| localization-integrity | 9 |

## The five root causes behind most of the high tier

1. **The generic error fallback blames the network.** `unknown_error_message` is
   *"Something went wrong. Check your connection and try again."* Every code-less 4xx lands there —
   all the `code`-less 422s and group 403s the backend audit already documented. The user's connection
   is fine; their input, permission, or state is the problem. One string, felt across the whole app.
2. **`ObligationProjectionSupport` fabricates `created_at`.** `/me/balances` never sends it, so every
   Home "Recent activity" row and every Activity day-header is stamped with the *fetch* time. The
   ledger presents invented timestamps as proof-grade.
3. **`direction` is treated as the whole truth on REPAY_EXACT debts.** It describes only the collect
   phase, so it is right for half a debt's life and backwards for the other half. The current
   mitigation — suppressing the line — blanks the single most important fact on the app's primary
   surface, and because REPAY_EXACT is the *default* mode it blanks it on essentially every debt.
4. **State inferred from prose instead of from `code`.** The pay flow decides "nothing left to pay" by
   substring-matching English inside an already-localized sentence, so the same backend state renders
   as a silent dead button in English and a red error banner in Russian and Uzbek.
5. **Failures hidden once a screen has any content.** Group chat, the bundle obligations fetch, and
   the half-loaded Home ledger all keep showing stale figures with no banner and no retry — the
   difference between "you owe 250 000" and "you owed 250 000 an hour ago".

## Full ledger

### HIGH (34)

#### [pay-flow] Preview answering "nothing to pay" produces a completely silent dead button in English, and a red error banner in ru/uz — the same state, two different screens

`Features/Payments/PayFlowSupport.swift:143`

**Impact.** The payer taps "Review Payment" on a debt the Home screen shows them as owing (the exact B4/B7 case: pending cash reservations already cover it). The server answers 422 payment.nothing_to_pay. In English the error banner is suppressed and the calm "Already Paid" card cannot render because the flow is still on the details stage — so the screen does absolutely nothing. The button is not greyed, no message appears, nothing moves; only an error haptic fires. The payer taps again, and again. In Russian and Uzbek the same response instead shows a red error banner, because the substring match is against English prose. One backend state, two entirely different UIs, decided by the user's language.

**Why wrong.** `isNothingToPay` branches UI state off the ALREADY-LOCALIZED sentence returned by `ErrorMessageResolver.readableMessage(for:)`. For `payment.nothing_to_pay` that sentence is en "There is nothing left to pay here." (matches), ru "Здесь больше нечего оплачивать." (no match), uz "Bu yerda toʻlanadigan hech narsa qolmadi." (no match). This is the same prose-matching the repo's own §1 rule forbids (ErrorMessageResolver.swift:36-40: "localize off `code`, never off `message`"). Worse, when it DOES match, `PayFlowFeedbackSupport.visibleErrorMessage` (PayFlowSupport.swift:155-158) returns nil while `form.stage` is still `.details` — and `PayFlowNothingToPayCard` is only rendered inside `PayFlowReviewStageContent` (PayFlowSections.swift:659-661), which the review stage alone reaches. So suppressing the banner suppresses the ONLY feedback that exists.

**Fix.** Stop inferring the state from prose. Store the typed payload: add `@Published var errorPayload: APIErrorPayload?` to PayViewModel (set alongside `errorMessage` in the `catch` blocks at PayViewModel.swift:114 and :177), and change `isNothingToPay(preview:errorMessage:)` to `isNothingToPay(preview:errorCode:)` matching `code == "payment.nothing_to_pay" || code == "payment.no_open_obligations"` — the two spellings already listed in ErrorMessageResolver.swift:359-361. Then make the suppression honest: when the preview FAILS with that code the flow never reaches the review stage, so either (a) let the banner show (drop the suppression for the failure path entirely and keep it only for the succeeded-preview-with-zero-allocations path), or (b) render `PayFlowNothingToPayCard` in the details stage too. Option (a) is the smaller edit and is strictly better than today's silence.

> **Verifier correction:** Sound as written. Prefer option (a) (drop the suppression on the failure path). Note the suppression must be KEPT for the succeeded-preview-with-zero-allocations path, otherwise the calm "Already Paid" card and a red error banner would both render on the review stage — that path is reachable, since PreviewPairPayAction.php never throws on total_allocated == 0 (unlike the group action).

> **Verifier correction:** Sound, with one addition. Option (a) alone is not enough for the English path: with the banner restored the payer still sees only the sentence while the primary button stays enabled and titled "Review Payment". Also extend bottomBarPresentation's `.details` branch (PayFlowComponentSupport.swift:361-370) to honour isNothingToPayState the way the `.review` branch already does, so the button greys with a reason instead of re-arming. The code-based rewrite of isNothingToPay is correct and matches the codes the server actually throws (payment.nothing_to_pay at PreviewGroupPayAction.php:71, payment.no_open_obligations at ExecutePayCoreAction.php:130).

#### [groups] Group chat hides every load/refresh failure once the timeline has any content — stale money reads as current

`Features/Groups/GroupDetailChatSections.swift:187`

**Impact.** A member opens a group they have looked at before. The expenses/debts/bundles fetch fails (offline, 500, 403 after being removed, a 429 window). Because the previously loaded bubbles are still on screen, `chatItems` is not empty, so no banner, no retry, and no indication whatsoever is shown — the group silently presents yesterday's balances and yesterday's Pay buttons as if they were current. On a debt ledger that is the difference between "you owe 250 000" and "you owed 250 000 an hour ago". The sibling profile screen (GroupDetailContent) always shows the banner, so the two group screens disagree about whether the same failure happened.

**Why wrong.** `loadErrorMessage` is only consulted inside the `chatItems.isEmpty` branch. `GroupDetailViewModel.recordSectionFailure` deliberately keeps the first real failure in `errorMessage` (and skips cancellations) precisely so it can be shown — the view then throws it away in the one case that matters most. Additionally the error path that IS rendered offers an unconditional Retry: `errorPayload` is never passed down from GroupDetailChatView.swift:154, so a 403 (`.notAllowed`) and a live 429 window both get a Retry button that the app's own `APIErrorRecovery` grammar forbids (Core/APIClient.swift:806-814).

**Fix.** In `GroupDetailChatTimelineContent.body`, hoist the failure out of the empty branch: render `AppErrorBanner(message: loadErrorMessage, onRetry: onRetry, serverError: loadErrorPayload)` above the `LazyVStack` whenever `loadErrorMessage` is non-empty, keeping `MoneyChatEmptyState` for the empty+error case. Add a `var loadErrorPayload: APIErrorPayload? = nil` parameter to the struct and pass `viewModel.errorPayload` from GroupDetailChatView.swift:154 (the view model already publishes it), so the 403/429 recovery grammar applies here as it does on the profile screen. No new files, no new strings.

> **Verifier correction:** Fix is sound as written. One refinement: `AppErrorBanner` above the LazyVStack should be visually subordinate (it is a staleness notice, not the screen's whole answer), and passing `viewModel.errorPayload` is required for the non-empty branch too, otherwise the hoisted banner reintroduces the same unconditional Retry on a 403.

#### [groups] A group cash handover exists nowhere on the group screen, and the same obligation still offers Pay after one is pending

`Features/Groups/GroupDetailChatView.swift:510`

**Impact.** Every group payment is a CASH handover (PaymentMethodEnum has one case). After the payer requests one, the group thread shows nothing about it: the debt bubble still says the money is owed and still shows its Pay button, because `payableAmount(for:)` falls back to computing from the debt itself when the pay preview stops listing the target (it stops because the pending request reserves it). The payer taps Pay again and the preview answers "nothing to pay" about a debt the same screen shows them owing. After a relaunch it is worse: the only record of the request lives in memory, so the payer can no longer cancel it, cannot see the 24h clock, and has no way to learn the receiver never confirmed. Money sits in limbo with no on-screen representation.

**Why wrong.** The group timeline is built solely from expenses/debts/bundles (`MoneyChatFormatSupport.timelineItems`, GroupDetailChatView.swift:287-293) — payments and cash requests are not timeline items, and the context header counts only open expenses/debts/bundles. `AppState.adoptedCashPaymentRequests` is explicitly session-scoped, so the payer's copy dies on relaunch (B4: no list route). Meanwhile `MoneyChatPaymentTargetSupport.payableAmountForDebt` (lines 102-123) falls through to a debt-derived amount when the target option is absent, so removing the option does not remove the Pay affordance — it only removes the honest one.

**Fix.** Two edits, both inside existing files. (1) Persist the adopted requests: in App/AppState.swift back `adoptedCashPaymentRequests` with the injected `UserDefaults` (encode the `[CashPaymentRequest]` on every `adoptCashPaymentRequests`/upsert, restore on session start, clear on logout beside line 516). This is the app's only record of a group handover and it costs one JSON blob. (2) In GroupDetailChatView, expose the payer's pending requests for this scope and, when a debt/expense id is reserved by one, pass `hasPayableAmount: false` plus a `detail`/`meta` line keyed off a new `group_cash_handover_pending` string ("Cash handover awaiting confirmation — ask them to confirm within 24 hours") so the bubble states the state instead of re-offering a payment the server will refuse. Add the key to en/ru/uz.

> **Verifier correction:** Edit (2) is not implementable as written: CashPaymentRequest carries only `scope_type`/`scope_id` (Models/PayExecutionModels.swift:302-303, 320-321) — there are no per-obligation source ids on the row, so the client cannot tell WHICH debt or expense a pending request reserves and cannot pass `hasPayableAmount: false` per bubble. Do it at scope level instead: render a pinned status row above the timeline ("Cash handover awaiting confirmation — ask them to confirm within 24 hours", with amount and requested-at) whenever `appState.pendingCashPaymentRequests` contains a PENDING request whose scope is this group, and leave the bubbles alone. Edit (1) is sound but needs two guards the proposal omits: key the persisted blob per user id (the store is cleared on logout at AppState.swift:518, but a crash-restore must not resurrect another account's rows), and drop persisted PENDING rows that are older than the assumed 24h window — with no server list route and no expiry, an unbounded persisted cache turns a one-off limbo into a permanent false "pending" claim.

> **Verifier correction:** Part (2) is right and should be done first — suppress `hasPayableAmount` and state the pending handover on the bubble. Part (1) as written is unsound: with no read route (APIEndpoints.swift:132-134), a naked UserDefaults blob can never be reconciled, so a request confirmed on another device or cancelled by the receiver would show "awaiting confirmation" forever — a new lie replacing the old one. Persist it only with a reconciliation rule: drop a persisted request as soon as the pay preview for that scope no longer reserves its obligation (or the obligation is settled/absent), and expire the local copy at the assumed 24h so it cannot outlive the handover window.

#### [groups] Group permission failures tell the user to check their internet connection

`Core/ErrorMessageResolver.swift:38`

**Impact.** Open a group you are no longer an ACTIVE member of — reachable from a Home balance row (the leave dialog explicitly promises "Recorded balances stay on the ledger", so those rows survive), from a push route, or from the 45s-TTL groups cache. `GroupPolicy::view` refuses with a bare Laravel 403 that carries no `code`, so the group screen prints "Something went wrong. Check your connection and try again." The user's connection is perfect; they simply are not in that group any more. They will toggle Wi-Fi, restart the app, and get the identical sentence every time. The banner does at least suppress Retry (403 → `.notAllowed`), which makes the screen read as broken rather than as refused.

**Why wrong.** `readableMessage(for payload:)` returns the generic fallback the instant `code` is nil, discarding `payload.status`, which the app already trusts enough to drive the entire recovery grammar (`APIErrorPayload.recovery`, Core/APIClient.swift:757-767). The generic fallback string itself names the network as the cause: en.lproj/Localizable.strings:1038 `"unknown_error_message" = "Something went wrong. Check your connection and try again."`. The same misattribution covers every code-less 422 in the group flows (M33/M35/M37).

**Fix.** Give the code-less path a status-derived fallback before the generic one, inside this same function: 401/403 → `error_code_no_access` (already exists: "You no longer have access to this chat." — retitle to a scope-neutral "You don't have access to this."), 404 → `error_code_resource_gone` (exists), 409 → a "this changed while you were looking — refresh" line, 422 → a new `error_invalid_input` ("Check the details you entered and try again."), 429 → the existing rate-limited copy, and only 5xx/unclassified → `unknown_error_message`. Also drop "Check your connection" from `unknown_error_message` itself ("Something went wrong. Please try again.") since the offline case has its own `error_offline` string. Add the one new key to en/ru/uz.

> **Verifier correction:** Sound, with one caveat: error_code_no_access (en:1376) currently reads "You no longer have access to this chat." and is already referenced by chat-scoped call sites; retitling it to a scope-neutral sentence is fine but must be done in all three catalogs at once and re-read at its existing call sites so the chat screens don't lose specificity. Also keep the status fallback strictly BELOW the code table (a mapped code must still win) and leave 401 alone — that path is already handled by .reauthenticate/session teardown, so mapping it to a no-access sentence would show copy behind a screen that is about to be replaced by sign-in.

> **Verifier correction:** Sound and it does not violate the errors-off-code rule (HTTP status is machine data, not the server's prose). Two cautions: (a) retitling `error_code_no_access` changes copy already used for mapped `code` paths — check its existing call sites before rewording rather than assuming it is chat-only; (b) keep 401 routed to the existing re-auth handling rather than a banner sentence, since `APIErrorRecovery.reauthenticate` already owns that path.

#### [groups] Member picker matches on the chosen name but prints the passport name, so results look unrelated to what was typed

`Features/Groups/AddMembersView.swift:298`

**Impact.** The user searches "Yulduz" (the name their friend chose and the name that friend wears in every pair chat, group member row and bubble in this app). The live `/users` search matches `display_name` with a prefix LIKE, so the row comes back — but the picker renders `full_name`, the MyID legal name, so the row reads "SAIDOVA GULNORA MAXMUDOVNA". The user sees a stranger's name in response to their friend's name and either scrolls past the right person or ticks the wrong one. This is a selection that goes straight into who owes money, and the partial-failure alert repeats the same wrong name back.

**Why wrong.** `User` already carries `displayName` and the app has a single documented rule for this — `Models/User.swift:553 resolvedDisplayName`, commented "Every surface that names this user reads this one string, so a chosen name can never appear on one screen and the passport name on the next." The picker (and `failureMessage` at line 467) is one of the surfaces that does not read it. Confirmed against the live backend: `UsersListController::applySearch` matches `first_name`/`last_name`/`display_name`, and the payload selects `display_name`.

**Fix.** Replace `user.fullName` with `user.resolvedDisplayName` in both places (the row at 298-300 and the `namesById` build at AddMembersView.swift:467), keeping the empty-string guard and the `user_default_name` fallback. One-word change per site, no new strings. (Separately worth a backend ask: `GET /groups/{id}/members` maps `full_name` off the legal-name accessor and never sends `display_name`, so group member rows have the same mismatch and cannot be fixed client-side.)

> **Verifier correction:** Swapping in `resolvedDisplayName` at both sites is correct for the search-vs-display mismatch, but be explicit that it makes the picker the ONLY surface showing chosen names: the person added as "Yulduz" will appear as "SAIDOVA GULNORA" in the member list and in every bubble until the backend sends `display_name` on `/groups/{id}/members`. Either land the backend ask together with the client change, or show the chosen name as the row title with the legal name as a secondary line (the phone can move to a trailing slot) so the searcher can reconcile the two.

#### [activity-feed] Every Activity row is stamped with the fetch time — the day headers and the "proof-grade" per-row timestamp are fabricated

`Core/ObligationProjectionSupport.swift:14`

**Impact.** The Activity tab is presented as a dated ledger: rows are grouped under day headers ("Today" / "Yesterday" / "9 Mar") and each row carries an exact time-plus-timezone stamp that the code calls proof-grade. `/me/balances` sends no `created_at` at all, so every single row is stamped with the moment the page was fetched. The whole ledger therefore collapses into one "Today" section, and a debt agreed three months ago displays "Jul 27, 14:22 GMT+5" as its recorded moment. Pull-to-refresh silently rewrites every timestamp on screen. In a debt app between two people this is the single most consequential kind of wrong: the app states, precisely and confidently, a moment that never happened.

**Why wrong.** `makeObligations` defaults `fallbackDate` to `Date()` and `MeBalanceItem.asObligation` substitutes it whenever the wire carries no `created_at` (`createdAt ?? fallbackDate`, MeBalanceItem.swift:320). The backend's balance query never selects the column — verified in wepay `ListCurrentUserBalanceItemsAction.php:198-222`, whose `$items[]` literal has `obligation_id`, `type`, `title`, `amount`, `currency_code`, `due_date`, `overdue`, `scope`, `source`, `counterparty`, `amounts` and nothing else. So the fallback is not a rare edge case, it is the only path. `ActivityRowCard.receiptTimestamp` then renders it through `AppDateFormat.receipt`, whose own doc comment sells it as answering "when did this settle", and `ActivitySectionTitleSupport.title(for:)` resolves the always-now date to "Today". A synthesized value is being displayed with the visual grammar of evidence.

**Fix.** Make the absence of a timestamp visible instead of papering over it. In `MeBalanceItem.asObligation`, stop substituting a date: change the `Obligation.createdAt` it builds to carry the empty string when `createdAt` is nil (or make `Obligation.createdAt` optional). `ActivityRowCard.receiptTimestamp` already returns nil for an unparseable date, so the row simply drops its stamp — which is honest. In `ActivityViewModel.makeSections`, rows whose date does not parse already land in the `.distantPast` bucket, which `ActivitySectionTitleSupport` renders with the existing `unknown_date` key ("Unknown date" / "Неизвестная дата" / "Nomaʼlum sana") — so the copy for this already exists in all three languages and needs no new key. Same substitution must be removed from the CSV Date column (see the export finding).

> **Verifier correction:** Fix is sound but two details must change: (1) `Obligation.createdAt` is a non-optional `String` (Models/Obligation.swift:363) and HomeViewSections.swift:801 declares `formatDate(_ isoString: String)`, so use the empty string — making the property optional forces edits in Home too. (2) Once nil is no longer substituted, the `fallbackDate`/`fallbackDateString` parameter in makeObligations is dead and should be removed rather than left as an unused argument. Also note the knock-on: HomeRecentActivityRow's date line (HomeViewSections.swift:715) will then print its "-" placeholder on every row, which is honest but should be a deliberate choice, not a surprise.

> **Verifier correction:** The substitution removal is right and unknown_date really does exist in all three catalogs (en:983, ru:767, uz:774). But dropping the date without touching the grouping puts 100% of rows under a single "Unknown date" header — honest and useless. Pair it with removing the day sectioning in ActivityViewModel.makeSections, and delete the now-dead fallbackDate parameter and fallbackDateString from ObligationProjectionSupport.makeObligations rather than leaving a seam that invites the fabrication back.

#### [activity-feed] The Settled filter can never match a row, and a fully-settled user is told "No activity yet"

`Features/Activity/ActivityViewSupport.swift:76`

**Impact.** Activity offers three equal filter chips — Total / Unpaid / Settled. The Settled chip is permanently "0" and tapping it always lands on "No settled items yet." — for every user, forever, including someone who settled a 5 000 000 so'm debt yesterday. Worse, a long-time user who has paid everything off opens the tab and reads "No activity yet — Recent payments and debts will appear here as you use Qarz-Qurs", as though they had never used the app. The one screen whose job is to prove what was paid can never show a single thing that was paid.

**Why wrong.** `/me/balances` returns ONLY open, not-fully-paid obligations — wepay `ListCurrentUserBalanceItemsAction.php:83-84`: `->where('o.status', ObligationStatusEnum::OPEN->value)->whereRaw('o.amount > COALESCE(pay.paid_minor, 0)')` — and it emits no `status` key at all, so `MeBalanceItem.status` is always nil and `asObligation` resolves `status ?? .open` (MeBalanceItem.swift:319). Every projected `Obligation` is therefore `.open`. `ActivityFilter.settled.includes` tests for `.settled || .closed`, which no row can ever be; `ActivitySummaryCounts.make` computes `settled = total - open = 0`. The filter, its chip numeral, its empty state and its gap card are all unreachable UI built on a field the feed does not carry.

**Fix.** Two honest options, both inside existing files. Minimal: drop `.settled` from `ActivityFilter.allCases` (make the enum `case all, open` and delete the `.settled` branches in `includes`, `title`, `ActivitySummaryCounts.displayText`, and the `activeFilter == .open ? ... : ...` ternaries in ActivityViewSections.swift:339-343 and 941-944) — a two-chip bar that tells the truth beats a three-chip bar with a dead third. Better: keep the chip but relabel the screen's premise — rename the header via `activity_header_subtitle` to say this lists what is still owed, and change `no_activity_desc` so the all-empty state reads "Nothing outstanding" rather than "No activity yet", which is a claim about history the endpoint cannot support. Either way the `activity_filter_empty_settled` / `activity_filter_gap_settled` strings should go with the branch that referenced them.

> **Verifier correction:** Sound. One addition: if `.settled` is removed from `allCases`, ActivityFilteredGapCard (ActivityViewSections.swift:941-944) and the empty-state branch (338-343) collapse to a single non-ternary case, and `activity_filter_empty_settled` / `activity_filter_gap_settled` must be deleted from all three .strings files together so en/uz stay key-for-key (1389 each). Nothing else references ActivityFilter (grep across Features and QarzQursTests), so there is no test to update.

> **Verifier correction:** Both options are sound and stay inside existing files. Prefer the minimal one, but the sweep is wider than listed: ActivityContentSection's systemImage ternary (ActivityViewSections.swift:338) and ActivityFilteredGapCard.title (:939-943) also branch on .settled. Do not leave activity_filter_empty_settled / activity_filter_gap_settled / "settled" behind as orphans — orphan keys have shipped in this repo before. If the empty-state copy is rewritten instead, en and uz must stay key-for-key equal.

#### [activity-feed] The Activity ledger never refreshes itself, so it keeps offering "Pay Now" on debts already settled elsewhere in the app

`Features/Activity/ActivityView.swift:213`

**Impact.** Open Activity, switch to Chats, pay a debt, come back: the debt is still listed as outstanding with a live green "Pay Now" button, the filter chips still count it, and it stays that way for the rest of the app session. Tapping Pay Now opens the pay sheet for money the user already sent. The only way out is to know to pull down. The same staleness applies to anything a counterparty does — a push arrives, the ledger behind it does not move.

**Why wrong.** `fetchIfNeeded` is guarded on `obligations.isEmpty`, so the `.task` that re-runs on every tab switch is a no-op after the first successful load. ActivityView subscribes to `.cashPaymentRequestsCreated` but to nothing else: no `.onReceive(...realtimeScopeUpdated)`, no `scenePhase` observer. That signal is live even with Reverb disabled — `PushNotificationManager.handleForegroundNotification` (line 104) and `handleBackgroundNotification` (line 129) both post `.realtimeScopeUpdated` on every push. ChatsView.swift:165 listens to it and debounces a reload; Activity does not. The one screen in the app whose entire purpose is "what do I still owe" is the one screen with no invalidation.

**Fix.** Add one modifier next to the existing `.onReceive` in ActivityView's body, mirroring ChatsView: `.onReceive(NotificationCenter.default.publisher(for: .realtimeScopeUpdated)) { _ in Task { await viewModel.reconcileAfterQuickPay(); await refreshPendingCashPaymentRequests() } }`. `reconcileAfterQuickPay` is exactly right here — it re-reads the loaded pages in place without touching `isLoading` or the pagination cursors, so nothing collapses to a skeleton and nothing jumps. Add `@Environment(\.scenePhase)` with an `.onChange` doing the same on `.active`, so returning from background does not leave a stale ledger either. No new file, no new strings.

> **Verifier correction:** Sound; `reconcileAfterQuickPay()` (ActivityViewModel.swift:78-113) is indeed the right call — it holds isLoading/cursors and bails on failure rather than blanking the list. One nuance: the finding's aside that "the `.task` re-runs on every tab switch" is wrong (SwiftUI keeps tab roots alive, so `.task` does not re-fire), which makes the staleness worse, not better — the guard is not even the only thing preventing a refresh. Add the scenePhase `.onChange` guarded on `oldPhase != .active` so a transient inactive/active flip (control centre, alert) does not double-fetch.

> **Verifier correction:** The proposed .onReceive(.realtimeScopeUpdated) does NOT fix the headline scenario. That notification is posted only from the push handlers (PushNotificationManager.swift:104-107, 129-132), and SendScopePushToUserAction.php:34 returns early when recipientUserId === actorId — the app never pushes a user their own action, and the local pay path broadcasts only .cashPaymentRequestsCreated, and only when the response carried cash requests (PayViewModel.swift:153-158). To cover "pay in Chats, come back to Activity", change fetchIfNeeded itself: full fetch when obligations.isEmpty, otherwise viewModel.reconcileAfterQuickPay() (correctly chosen — it re-reads loaded pages without touching isLoading or the cursors, ActivityViewModel.swift:81-116). Add the .realtimeScopeUpdated listener and the scenePhase hook on top for counterparty-driven changes. Note reconcileAfterQuickPay bails silently on any page failure, so a failed reconcile leaves stale rows with no signal.

#### [debt-direction] REPAY_EXACT debt detail states "They owe me / You'll be collecting this money back" on the same screen whose CTA is "Record Repayment"

`Features/Debts/DebtDetailSupport.swift:315`

**Impact.** On a REPAY_EXACT debt whose collect leg has settled, the recipient opens the debt and the Details card says "Who owes whom? — They owe me" with the caption "You'll be collecting this money back." — while the pinned bar directly below it says "Record Repayment" and prefills the amount the viewer now owes. One screen makes two opposite claims about who owes whom, and the wrong one is the line the screen exists to answer. The pair chat card deliberately refuses to state this exact fact (PairChatSections.swift:876) precisely because it reverses; the detail screen prints it anyway, so a user who checks the chat and then opens the row gets a blank in one place and a falsehood in the other.

**Why wrong.** `direction` is computed server-side as `DebtDirectionEnum::forViewer($viewerId, $debt->recipient_id)` and `recipient_id` never changes, so `direction` describes only the collect phase forever. For REPAY_EXACT, `AllocateObligationPaymentCoreAction::maybeCreateRepayObligationForSettledDebtCollection` opens a reverse obligation (creditor = participant, debtor = recipient) once the collect leg settles, and both legs are returned in `debt.obligations` with absolute `creditor_id`/`debtor_id`. `resolveDirection` still returns the frozen wire `direction` unconditionally and `make` maps it straight to a headline fact with no mode or stage qualification.

**Fix.** In `DebtDetailSnapshot.resolveDirection` (DebtDetailSupport.swift:386), prefer the live leg over the frozen wire value whenever obligations are present: if any obligation with `status == .open` has `debtorId == currentUserId` return `.iOweThem`; if any has `creditorId == currentUserId` return `.theyOweMe`; only fall back to `debt.direction` when `debt.obligations` is nil/empty (list-sourced or pre-finalize). For a REPAY_EXACT debt still in the collect phase this returns the same answer, so nothing regresses. Additionally, when `debt.mode == .repayExact`, append a stage sentence to `directionExplanation` using a new key `debt_dir_repay_exact_stage_note` ("Once this is collected, the same amount comes back the other way." / ru / uz) added to all three .lproj files and referenced here — an honest "depends on stage" beats both the blank and the reversed assertion.

> **Verifier correction:** Core of the fix (prefer the live open leg, fall back to wire `direction` when `obligations` is nil/empty) is sound and non-regressive for the collect phase. Two corrections: (1) on a multi-participant group REPAY_EXACT mid-life the viewer can be debtor on one open leg AND creditor on another — first-match ordering would then assert one half arbitrarily, so that case must return nil (or the both-ways sentence) rather than pick; (2) group Show sends no `direction` at all (ShowDebtAction.php has no direction key), so the wire fallback only ever fires for pair rows and list-sourced debts — keep resolveDirection's existing bystander guard intact. The new `debt_dir_repay_exact_stage_note` key must land in en, ru AND uz and be referenced from this call site in the same change, or it ships as an orphan.

> **Verifier correction:** The fix is sound and correctly notes it is a no-op during the collect phase, but two adjustments. (1) Order the checks so the OPEN-leg lookup is unambiguous when both legs are open (mid-collect on a multi-participant group debt, where the viewer can be creditor on one row and debtor on another): prefer the leg the viewer must ACT on — an open obligation with debtorId == currentUserId wins over an open creditorId match — otherwise the group creditor who has one participant repaying and another already reversed gets a coin flip. (2) The proposed `debt_dir_repay_exact_stage_note` is worth adding, but it must be appended, not substituted, and only when debt.mode == .repayExact — do not let it fire on COLLECT_ONLY, where nothing comes back. Also note the same frozen-direction bug reaches group debts through the creditorId inference branch at DebtDetailSupport.swift:378-381, so the live-leg preference must run BEFORE that fallback, not only before `debt.direction`.

#### [debt-direction] Debt detail progress card double-counts both REPAY_EXACT legs: a 100 000 so'm debt reads "Paid 100 000 / Remaining 100 000"

`Features/Debts/DebtDetailSupport.swift:213`

**Impact.** The hero card on a fully-collected REPAY_EXACT debt shows the headline amount 100 000 so'm, a progress bar at 50%, "Paid 100 000" and "Remaining 100 000". The user sees a debt that is simultaneously its stated size and twice its stated size, half paid, immediately after it was paid in full. In a money app the summary card is the one thing users screenshot and argue over; it is arithmetically wrong the moment the reverse leg opens.

**Why wrong.** `debt.obligations` on the Show endpoint contains BOTH legs of a REPAY_EXACT debt (the query in Groups/ShowDebtAction.php and ShowPairDebtController.php filters only on `source_id = debt.id`, with no direction filter). The reduce sums every row's `amount` as if the legs were two separate debts, so `total` becomes 2× the debt and `paid` counts the settled collect leg against that doubled total. The same reduce also adds minor units across rows without checking `currencyCode` equality, which the money contract forbids.

**Fix.** Give `DebtDetailProgressSnapshot.make` the debt's mode and creditor so it can pick ONE leg. Concretely: filter to the collect leg (`obligation.creditorId == debt.creditorId`) when that leg still has anything open, otherwise to the reverse leg (`obligation.debtorId == debt.creditorId`), and reduce only over that subset; also drop rows whose `currencyCode` differs from the snapshot's `currencyCode` before summing, since minor units are only addable within one currency. Keep the existing `nil` return when the chosen subset is empty so the hero falls back to the em-dash rather than a fabricated zero.

> **Verifier correction:** The either/or leg filter is unsound as written. (a) Switching the denominator from the collect leg to the reverse leg mid-life makes "Paid" drop back to 0 against a fresh total the instant the collect leg settles — the user sees a payment they just made disappear, which is worse than the current double count. (b) On a multi-participant group REPAY_EXACT, collect legs and reverse legs coexist, so "collect leg if anything is open, else reverse leg" hides whichever set it does not pick. Partition the obligations by leg (`creditorId == debt.creditorId` = collect, else repay) and either render two labelled stage rows, or keep one bar over the collect legs and add a separate line for the outstanding repay total. The currency filter is fine as defensive hygiene but should be described as such, not as the fix.

> **Verifier correction:** The leg-selection logic is right in spirit but its pivot is wrong: it uses `debt.creditorId`, and on a GROUP debt the payload has a creditor_id but the reverse legs make each PARTICIPANT a creditor, so 'filter to obligations where creditorId == debt.creditorId' is correct for collect but 'debtorId == debt.creditorId' picks up all reverse legs at once and re-doubles nothing only by luck. State it as: collect legs are those with creditorId == debt.creditorId; repay legs are the complement; show the collect leg's totals while any collect leg is non-terminal, and switch to the repay set only once every collect leg is settled — and label the card differently in that second phase, because 'Paid 0 / Remaining 100 000' with no explanation on a debt the user just settled is its own confusion. The currency-mixing half of the fix is unnecessary: a debt carries one `currency_code` and every obligation inherits it (AllocateObligationPaymentCoreAction.php:493 copies currency_code from the settled leg), so the cross-currency sum is unreachable — keep the guard if cheap, but do not present it as a live defect.

#### [debt-direction] The group create form calls the people who will OWE money "Lenders"/"Кредиторы"/"Kreditorlar", contradicting the direction line three rows below it

`Features/Debts/CreateDebtSections.swift:242`

**Impact.** On one screen, in this order, the user reads: field label "Кредиторы / Выбрать кредиторов" (Creditors / Select creditors) → direction line "Aziza будет вам должен(-на)" (Aziza will owe you) → note "выбранные вами люди будут должны вам" (the people you select will owe you) → CTA footnote "Долг станет активным после подтверждения выбранными кредиторами" (…after the selected CREDITORS confirm). The sheet they tap into is titled "Выберите кредиторов". Half the screen calls these people creditors/lenders, the other half says they are the ones who will owe. A non-technical Uzbek or Russian user cannot tell which way the debt they are about to create actually runs — which is exactly the fact this form claims to be making unmissable. uz is internally inconsistent too: "Kreditorlar" in the picker vs "qarz beruvchi" (money-giver) in the disabled-CTA reason, both naming the wrong role.

**Why wrong.** The form always sends the creator as `creditor_id` and the selected members as `participants` (i.e. debtors) — `CreateGroupDebtSubmission.creditorId` is documented as "the user the participants owe". The user-facing vocabulary was never updated from the legacy internal `lenderIds` naming, so seven call sites render "lender/creditor" copy over a debtor picker. `borrower_cannot_be_participant` ("Заёмщик не может быть участником") compounds it: that error fires when the CREDITOR is the only selection, so it names the opposite role again.

**Fix.** Rewrite the VALUES of the six existing keys in all three .lproj files (no new keys, no Swift churn, no pbxproj surgery) so they name the debtor side: `lenders` → "Kim qarzdor boʻladi" / "Кто будет должен" / "Who will owe"; `select_lenders` / `select_lenders_title` → "Odamlarni tanlang" / "Выберите людей" / "Select people"; `form_reason_select_lenders` → "…kamida bitta odamni tanlang" / "Выберите хотя бы одного человека…"; `title_amount_lender_required` → "…kamida bitta odam" / "…хотя бы один человек"; `debt_must_accept_generic` → "Tanlangan odamlar qabul qilgach, qarz kuchga kiradi" / "Долг станет активным после подтверждения выбранными людьми". Separately change `borrower_cannot_be_participant`'s value to "Siz oʻz qarzingizda ishtirokchi boʻla olmaysiz" / "Вы не можете быть участником собственного долга" / "You can't be a participant in your own debt", which is what DebtDomainSupport.swift:64-67 actually checks.

> **Verifier correction:** Sound and convention-safe (value-only edits, no new keys, parity preserved). One addition and one caution. Addition: `select_lenders` is also used as the empty-state summary INSIDE the picker button (CreateDebtSections.swift:21), so its new value must read as a placeholder ('Выберите людей'), not as an instruction sentence, or the button face becomes a command. Caution: leave the KEY names alone (the fix says so — hold that line), because renaming them would touch DebugUIStateCatalog.swift and the ru/uz parity counts. Also fold in `debt_direction_lend`'s ru plural problem here rather than treating it as unrelated — the corrected label and the ungrammatical sentence sit three rows apart and will be read as one edit.

#### [debt-direction] The REPAY_EXACT suppression blanks the who-owes-whom line on 100% of default-path debts, because REPAY_EXACT is the default and the mode picker is hidden

`Features/Pairs/PairChatSections.swift:876`

**Impact.** In the pair money chat — the app's primary surface — a debt card shows title, status, amount and byline, and NO statement of who owes whom. Not on an edge case: `CreatePairDebtDraft.mode` and `CreateGroupDebtDraft.mode` both default to `.repayExact` and the mode picker lives inside a `DisclosureGroup` that starts collapsed, so every debt created without expanding "More options" is REPAY_EXACT and therefore loses the line. The user is told at creation time, in bold footnote copy, "Hamkoringiz sizga shu miqdorni qaytaradi" — and then that fact is absent from every subsequent view of the row. The blank is worse than an honest stage-qualified sentence, because the card gives the reader nothing to correct.

**Why wrong.** The suppression is technically justified (the flat line does reverse), but it was applied without a replacement, and the blast radius was not sized against the default mode. The data needed for an honest answer is on the wire — `PairHistoryItem` already decodes `creditorId`/`debtorId`, and the debt Show payload carries per-obligation `creditor_id`/`debtor_id`/`status` — so "state nothing" is not the only safe option.

**Fix.** Replace the bare `return nil` with a stage-qualified line rather than silence. Add one key to all three .lproj files, e.g. `pair_direction_repay_exact_both_ways` = "First %@ pays you, then it comes back." / "Сначала %@ платит вам, потом сумма возвращается обратно." / "Avval %@ sizga toʻlaydi, keyin summa qaytariladi.", pick the leading party from `item.direction`/`creditorId`/`debtorId` exactly as the existing switch does, and render it through the same `directionText` slot at PairChatSections.swift:684. Independently, surface the mode on the create forms (see the separate mode-visibility finding) so the user at least chooses REPAY_EXACT knowingly.

> **Verifier correction:** The single proposed key is viewer-blind and would be false for half the readers: "First %@ pays you, then it comes back" is wrong when `direction == i_owe_them`, where the reader is the one who pays first. Ship two viewer-relative keys (reader-pays-first and reader-is-paid-first) selected off the same `direction`/`creditorId`/`debtorId` switch, or word one name-neutral sentence naming both parties. Also note the row cannot know which leg is live — GetPairHistoryAction sends debt-level ids, not per-obligation legs — so a stage-qualified sentence really is the only honest option here; do not propose inferring the live leg on this surface.

> **Verifier correction:** The proposed string is unsound: 'First %@ pays you, then it comes back' only works when the viewer is the collect-phase creditor. On an `i_owe_them` REPAY_EXACT debt the viewer is the one paying first, and substituting the partner's name into that template states the transaction backwards — reintroducing exactly the reversal the suppression exists to prevent. Two keys are needed, one per viewer role (e.g. `pair_direction_repay_exact_incoming` = 'Avval %@ sizga toʻlaydi, keyin summa qaytariladi.' and `pair_direction_repay_exact_outgoing` = 'Avval siz %@ ga toʻlaysiz, keyin summa qaytariladi.'), both added to en/ru/uz and both referenced from the existing switch so neither ships orphaned. Also drop the second half of the fix (surfacing the mode picker) from this finding — it is finding #10 and should not be double-counted.

#### [expenses-bundles] A bundled expense's detail screen claims "Nothing unpaid for you" with a finished checkmark and never mentions the bundle it belongs to

`Features/Expenses/ExpenseDetailView.swift:190`

**Impact.** The only in-app way to open an expense with a seed is the bundle detail's expense list (BundleDetailSections.swift:231-233). The user taps an expense inside a bundle they owe money on and gets: no "Make payment" button, and a green `checkmark.circle.fill` next to "Nothing unpaid for you on this expense right now." Nothing on the screen says the money moved to the bundle, nothing links back to it, and the checkmark is the app's own glyph for a finished state. A person auditing what they owe is told, on the expense they owe it on, that they owe nothing.

**Why wrong.** Attaching an expense to a bundle deletes its per-expense obligations — payments land on the bundle's own EXPENSE_BUNDLE obligations instead (documented in this repo at Features/Bundles/BundleDetailSupport.swift:200-208). So `ShowExpenseCoreAction` returns `obligations: []` for any bundled expense, `suggestedPayAmount` is nil, and this notice fires unconditionally. It also fires on the very first frame regardless of bundling, because the bundle payload seeds `currentExpense` and carries no `obligations` key at all (ShowExpenseBundleAction.php:73-88), and it persists forever if the detail fetch fails. Meanwhile `bundle_id` IS decoded (Models/ExpenseBundle.swift:76) and IS in the detail payload, but `ExpenseDetailFactsSection` (lines 531-576) renders split type, period, due date and legalization and never the bundle.

**Fix.** Two edits, both inside ExpenseDetailView.swift. (1) In `expenseNotice`, branch on `expense.bundleId != nil` BEFORE the `no_open_obligations` case and return a distinct notice with `systemImage: "square.stack.3d.up.fill"` (never a checkmark) telling the reader the obligations for this expense live on its bundle — new key e.g. `expense_moved_to_bundle_notice` added to en/uz/ru. (2) In `ExpenseDetailFactsSection`, add a fact row when `expense.bundleId != nil` that navigates to `BundleDetailView(groupId:bundleId:)`, so the screen is not a dead end. Also guard the `no_open_obligations` notice on `viewModel.selectedExpense != nil` so the seeded first frame and a failed detail fetch never assert a money fact the client has not actually loaded.

> **Verifier correction:** Sound, with two adjustments. (1) The distinct-notice branch is the valuable half — the glyph is the actual defect, so at minimum swap `checkmark.circle.fill` for a neutral bundle glyph when `expense.bundleId != nil`. (2) The proposed new key must be added to en AND uz to hold the 1389-key parity, and to ru as well (the ru gap is only the DEBUG ui_state_* catalog, not real UI copy) — and it is not done until the Swift call site references it. (3) Drop the suggestion to guard the notice on `viewModel.selectedExpense != nil`: the seed path exists precisely so the pushed screen is not blank, and the notice is not shown at all until the expense is finalized, so the first-frame flash is a sub-second non-issue. Adding that guard would suppress the notice on the legitimate seeded-then-loaded path if the detail call is slow.

> **Verifier correction:** Two corrections. (1) The proposed bundle fact row cannot unconditionally build `BundleDetailView(groupId:bundleId:)` — ExpenseDetailView's `scope` is a ScopeContext that may be `.pair` (PairChatPresentations.swift:84 pushes it that way), so the row must be gated on `case .group(let groupId) = scope`. (2) DetailFactRow is a plain label pair with no tap target; the navigable row needs to be a NavigationLink-wrapped variant, not a DetailFactRow, or the "dead end" half of the fix does not land. The notice branch itself and the `viewModel.selectedExpense != nil` guard are both correct as proposed; the new key must go into en, uz AND ru with en/uz key-parity preserved.

#### [expenses-bundles] Rejecting an expense — irreversible — fires immediately with no confirmation, unlike the identical debt action

`Features/Expenses/ExpenseDetailView.swift:60`

**Impact.** The Reject button in the obligation-terms card commits instantly on a single tap. Rejection is permanent for that participant (the server answers `expense.participant_decision_closed` / `_locked` on any second attempt), and the button sits directly under a full-width Accept button on a scrolling screen — a mis-tap permanently marks the user as having refused a shared bill. There is not even an error haptic on failure, only on success.

**Why wrong.** The repo's own convention, stated in a code comment on the sibling screen, is that rejection earns at least the friction that draft deletion has. DebtDetailView.swift:115-131 gates the identical action behind a `confirmationDialog` with the comment "Rejecting is irreversible for this participant, so it gets at least the friction the far milder draft deletion already has." This same file already gates the much milder draft DELETE behind a confirmationDialog (lines 126-135). The destructive expense action is the one thing on the screen with no confirmation at all.

**Fix.** Add `@State private var showRejectConfirmation = false` to ExpenseDetailView, make `onReject` set it, and attach a `.confirmationDialog` alongside the existing `expense_delete_draft_confirmation` one, mirroring DebtDetailView.swift:117-131 (destructive "button_reject" + `.cancel`). Add `expense_reject_confirm_title` / `expense_reject_confirm_message` to en/uz/ru, worded off the existing `debt_reject_confirm_*` pair ("Rejecting cannot be undone…"). Also add `AppHaptics.error()` on the failure path so a rejected reject is not silent.

> **Verifier correction:** Sound. One improvement: rather than minting expense_reject_confirm_title / _message, reuse the existing debt_reject_confirm_title / debt_reject_confirm_message pair if their copy is scope-neutral — that avoids touching three catalogs and the en/uz parity count entirely. Check the wording first; if either sentence names a debt explicitly, then add the new keys to en, uz AND ru. The AppHaptics.error() addition on the failure path is correct and matches the success-tap asymmetry already in the file.

> **Verifier correction:** Sound. One addition: the reject failure path currently has no user-visible alert either — ExpenseDetailView passes `errorMessage: viewModel.errorMessage` into the content (:47) rather than using DebtDetailView's `actionFailureMessage` alert, and (per finding 9) that message is raw Foundation prose. Adding AppHaptics.error() as proposed is right, but pair it with the resolver fix or the failed reject is felt and then explained in the wrong language. New keys must land in en + uz (key-parity) and ru.

#### [expenses-bundles] A failed bundle-obligations fetch is completely silent and leaves the payer told there is nothing to pay

`Features/Bundles/BundleDetailSections.swift:30`

**Impact.** On a finalized bundle where `GET /bundle/obligations` fails (offline, 5xx, 403), the bundle detail renders normally: no error, no retry, no obligations section, no "Pay" button, no "Your share" line, no "Paid" stat — and a footnote reading "Bundle is finalized. Keep tracking payments in chat." A user who owes money on that bundle is shown a screen that says the work is done and offers them nothing to do, with no indication that anything failed to load.

**Why wrong.** `BundlesViewModel.fetchBundleObligations` sets `errorMessage` on failure (BundlesViewModel.swift:122-125), but `BundleDetailContent` takes no error parameter and renders none — its signature is (groupId, bundle, snapshot, obligations, isLoading, memberNames, currentUserId, onNextStep). `BundleDetailUnavailableState`, the only place `viewModel.errorMessage` is read, is unreachable here because it is gated on `viewModel.selectedBundle == nil` (BundleDetailView.swift:75-97) and the bundle itself loaded fine. The `.alert("action_failed_title")` is driven solely by `actionFailureMessage`, which only `finalizeBundle()` ever sets (BundleDetailView.swift:170-179). With `bundleObligations` empty, `resolveSuggestedPay` returns nil and `resolveNextState(.finalized)` falls to the `bundle_finalized` footnote (BundleDetailSupport.swift:363-366).

**Fix.** Track the obligations fetch separately from the bundle fetch. Add `@Published var obligationsError: String?` to BundlesViewModel (set in `fetchBundleObligations`'s catch, cleared on success), pass it into `BundleDetailContent` as a new parameter, and render `AppErrorBanner(message:onRetry:)` where the obligations section would have been, with `onRetry` calling `viewModel.fetchBundleObligations(bundleId:)`. Crucially, when that error is non-nil the next-step resolver must not emit the `bundle_finalized` "nothing to do" footnote — an unknown obligation set is not the same fact as an empty one, and the screen must not assert the stronger claim.

> **Verifier correction:** Sound and the important half is the second one — suppressing the `bundle_finalized` "nothing to do" footnote when the obligation set is unknown. Note one wiring detail the proposal misses: `fetchBundleObligations` currently writes the SHARED `errorMessage` and clears it on entry, so if you add `obligationsError` you must stop that method from also clobbering the shared field, otherwise a bundle-detail error is wiped by a subsequent obligations call and the unavailable state loses its message. Set `obligationsError` in the catch and leave `errorMessage` to `fetchBundleDetails`.

> **Verifier correction:** Sound, and cheaper than stated: BundleDetailContent has exactly ONE call site (BundleDetailView.swift:78), so the new parameter needs no default and no DebugUIStateCatalog surgery. One thing the fix must spell out: suppressing the `bundle_finalized` footnote means `BundleDetailSnapshot.make` needs to know the obligations fetch failed, so the flag has to be threaded into `resolveNextState` too — a view-only change leaves the false "nothing to do" sentence on screen. `.make` is also the sole constructor of BundleDetailSnapshot (BundleDetailSupport.swift:101), so no other call sites break.

#### [pair-chat] Pair profile screen prints the FX-converted balance under the source currency symbol — two different figures for the same balance on one screen

`Features/Pairs/PairUserInfoView.swift:124`

**Impact.** On a pair whose obligations are all in one currency that is not the deployment's balances currency (a USD loan, extremely common in Uzbekistan — USD is in the bootstrap seed and /enums widens it to 76 codes), the hero card says "You are owed $100.00" and the three rows immediately beneath it say "You get: $1,260,000.00". The rows are the UZS-converted minor units rendered with the USD symbol and USD's 2 decimals. The user is shown a number 12,600× wrong for their own debt, on the screen whose entire job is stating the balance.

**Why wrong.** `owesMinor`/`getsMinor`/`netMinor` come from `current_user_owes_sum` / `current_user_takes_sum`, which `ShowPairAction.php:41-55,72,90-117` runs through `CurrencyConverter::convertMinor(..., $balancesCurrency)` where `$balancesCurrency = config('currency.default_code')`. `formattedCurrency` then labels that converted figure with `involvedCurrencyCodes[0]` — a key of `*_by_currency`, i.e. the ORIGINAL obligation currency. The two are only the same code by luck. The hero (`balanceValueText` → `displayNetMinor`, taken from `netByCurrency`) is correct, which is why the same screen disagrees with itself.

**Fix.** Never mix the two sources. In the single-currency branch (lines 176-197) derive the row values from `netByCurrency`/`currentUserOwesByCurrency[code]`/`currentUserTakesByCurrency[code]` — the same source the hero already uses — and keep `formattedCurrency`'s `involvedCurrencyCodes[0]`. Reserve `currentUserOwesSum`/`currentUserTakesSum` for the case where `involvedCurrencyCodes` is empty, and label THAT with `displayCurrencyCode ?? "UZS"` only. Same class of mix exists at line 191 (`netMinor` rendered with the by-currency code) and must be fixed with it.

> **Verifier correction:** Fix is sound. One addition: also fix the multi-currency hero, which has the same class of mix — when involvedCurrencyCodes.count > 1, `formattedCurrency` falls back to `displayCurrencyCode ?? "UZS"` while `displayNetMinor` falls back to `netMinor` (the converted sum), so the label happens to be right only because the balances currency is UZS by config. Derive that fallback code from `pair.balancesCurrencyCode` (ShowPairAction emits `balances_currency_code`) rather than a hardcoded "UZS" if the model decodes it.

> **Verifier correction:** Simpler and lower-risk than rewriting formattedCurrency: in the single-currency branch call the existing, already-correct currencyMetricsSection(involvedCurrencyCodes[0]) (PairUserInfoView.swift:200-240) minus its code header, since it already reads currentUserOwesByCurrency/currentUserTakesByCurrency and formats each figure with its own code. Keep currentUserOwesSum/currentUserTakesSum only for the involvedCurrencyCodes.isEmpty case, labelled with displayCurrencyCode ?? "UZS".

#### [pair-chat] The pinned hero counts every history row as an "open item", so a fully settled pair reads "Everything is settled — 50 open items"

`Features/Pairs/PairChatView.swift:642`

**Impact.** The one dominant card at the top of the app's primary screen contradicts itself: title "Hammasi hisoblashgan" / value "hisoblashgan" (settled) with the subtitle "50 ta ochiq element". The number is just how many history rows are loaded, so it counts rejected borrow requests, cancelled debts, settled expenses and confirmed cash handovers. Worse, it GROWS as the user scrolls up and paginates (50 → 100 → 150), so the app appears to be discovering new unpaid obligations while the balance stays at zero.

**Why wrong.** On the live path (`/pairs/{id}/history` succeeds) the function short-circuits to `historyItems.count`. `GetPairHistoryAction.php:94-103` concatenates every expense, debt, borrow request, consolidation and cash request in the pair regardless of status — there is no open/closed filter anywhere. The legacy branch below it does filter correctly (`openExpenseCount` = draft|finalized, `openDebtCount` = draft|active), which is exactly the logic the history branch throws away.

**Fix.** Filter the history rows by status per type before counting, using the enums already in the file: `historyItems.filter { switch $0.normalizedType { case "expense": return [.draft,.finalized].contains(ExpenseStatus(rawValue: $0.status ?? 0)); case "debt": return [.draft,.active,.approvalPending,.partiallyAccepted].contains(DebtStatus(rawValue: $0.status ?? 0)); case "borrow_request": return [1,3,4,5].contains($0.status ?? 0); case "cash_payment_request": return $0.cashPaymentRequest?.status == .pending; default: return false } }.count`. Note this also feeds `canCurrentUserConsolidate` (line 636-640), which is gated on a false capability today but would inherit the same lie the moment consolidation is re-enabled.

> **Verifier correction:** Sound in direction; tighten the implementation. Reuse the existing MoneyChatContextMetricsSupport.openExpenseCount/openDebtCount vocabulary rather than re-listing raw status ints inline, and note the enums verified in Models/Enums.swift:264-271 (ExpenseStatus draft=1, finalized=2) and :337-344 (DebtStatus draft=1, active=2, partiallyAccepted=5, approvalPending=6) so the two branches cannot drift again. Also decide deliberately whether partiallyAccepted/approvalPending count as "open" — the legacy helpers today do not, and the two paths must agree or the number will still change when the history endpoint fails.

> **Verifier correction:** The filter predicate is right in spirit but should use the decoded enums rather than raw literals where they exist: DebtStatus (Models/Enums.swift:337-344) has .draft/.active/.partiallyAccepted/.approvalPending, ExpenseStatus has .draft/.finalized, and cashPaymentRequest?.status is already typed. Keep the borrow-request set aligned with the terminal set availableActions uses so the two never drift. Also note openItemCount feeds canCurrentUserConsolidate (PairChatView.swift:636-640), which is dead today because the capability flag is false — fixing the count is worth doing on its own merit, not for consolidation.

#### [pair-chat] A draft pair debt shows NO amount at all in the chat — the number the user was forced to type disappears

`Features/Pairs/PairChatSections.swift:745`

**Impact.** The user types "500 000" in the create-debt sheet (the CTA is disabled until they do — `disabledReason` demands it), taps Create, chooses "Keep as draft", and the row that lands in the chat is a title, a "Draft" status word and empty space where the money should be. The most important fact about the record they just made is missing, with no explanation, until the counterparty accepts. The pair's most common first-run flow ends in a card that looks broken.

**Why wrong.** `GetPairHistoryAction.php:157` emits `'amount' => $debt->finalized_amount === null ? null : (string)…` and `CreateDebtCoreAction.php:66` creates every debt with `'finalized_amount' => null`. So `item.displayAmount` is nil for any DRAFT/APPROVAL_PENDING debt and the whole trailing money column is skipped. The legacy bubble path guards this explicitly (`debtDisplayAmount` doc: "the bubble then shows an em-dash instead of a fabricated 0"), and `debts` is force-cleared to `[]` on the history path (PairDetailViewModel.swift:309-310) so the `debtsViewModel.fallbackAmount` bridge cannot rescue it either.

**Fix.** Add an `else` that renders a localized placeholder instead of nothing, e.g. an em-dash plus a caption keyed on the status: for a debt row with `item.status == DebtStatus.draft.rawValue` show a new key `pair_amount_pending_acceptance` ("Summa qabul qilingandan keyin belgilanadi" / "Сумма фиксируется после принятия" / "Amount is set once accepted") in `palette.textSecondary`, wired at this call site so it is not an orphan key. Add it to en/uz (and ru if not part of the intentional 209 gap).

> **Verifier correction:** Fix is sound and correctly avoids fabricating a 0. Two notes: (a) the same nil applies to APPROVAL_PENDING (status 6) and PARTIALLY_ACCEPTED (status 5) rows, not just DRAFT (1), so key the placeholder off `displayAmount == nil` for debt rows rather than off `status == draft` alone; (b) `copyableAmount` (line 947-953) already returns nil for these rows, so the copy-amount context action correctly stays hidden — do not wire the placeholder string into it.

> **Verifier correction:** Fix is sound, with one convention correction: the new key must go into all three of en/ru/uz. The intentional 209-key ru gap is the DEBUG ui_state_* catalog only — a user-facing key missing from ru.lproj renders as the raw key for Russian users. Rendering just an em-dash in the amount slot (matching the documented legacy bubble behaviour) is the minimum; the caption is the improvement.

#### [pair-chat] REPAY_EXACT debt rows say nothing at all about who owes whom, leaving the chat's most important fact blank

`Features/Pairs/PairChatSections.swift:876`

**Impact.** A REPAY_EXACT debt card in the thread reads: title, status word, bare amount with no sign, byline. Nothing states the relationship. Two rows apart, a COLLECT_ONLY debt says "Aziza sizga qaytaradi" and a borrow request says "Siz Aziza ga qaytarasiz" — so the user learns the app normally tells them, and then concludes the silent card is broken or, worse, guesses. `amountSignPrefix` also returns "" for every debt row (line 955-970), so not even a +/- hints at direction. The suppression is correct about `direction` being half-true; the outcome is a blank where the load-bearing fact belongs.

**Why wrong.** The guard is defensible (`DebtDirectionEnum` describes only the collect leg; `AllocateObligationPaymentCoreAction` creates the reverse claim afterwards), but it returns `nil` and nothing takes its place. Suppressing a half-truth is right; saying nothing is not, because `directionText` is the only line on the card that answers "and this means what for me?"

**Fix.** Do not return nil — return a mode-true sentence. `debt_mode_repay_exact_note` already exists in en/ru/uz ("The debtor returns exactly this amount, and every repayment is confirmed until it is settled.") and is already used by the create form, so reuse it verbatim as this row's direction line: in `directionText`, replace the `guard let viewerDirection else { return nil }` fall-through for `item.mode == .repayExact` with `return "debt_mode_repay_exact_note".localized`. Better still, pair it with the named collect leg — `String(format: "pair_direction_person_repays_you".localized, counterpartyDisplayName)` is true while `status` is DRAFT/APPROVAL_PENDING/ACTIVE and the reverse leg has not been created — but the single mode sentence is the zero-risk, zero-new-key fix that ends the silence.

> **Verifier correction:** Partially unsound as written. `debt_mode_repay_exact_note` (verified present in en/ru/uz at line 1357 and used at CreateDebtFormComponents.swift:194) is a mode EXPLAINER — "The debtor returns exactly this amount, and every repayment is confirmed until it is settled" — not a viewer-relative statement, so dropping it into the direction slot answers "what kind of debt is this", not "what does this mean for me", and it is a full sentence in a `.caption` slot that today holds four words. Prefer the finding's own second option, made explicit: state the collect leg with the counterparty's name while the reverse leg cannot exist yet, and only then fall back to the mode note. Determining "cannot exist yet" from the history row alone needs care — `status == ACTIVE` (2) spans both legs — so if the row cannot distinguish them, add one new key that names both legs in one sentence rather than reusing the create-form copy.

> **Verifier correction:** Do not paste debt_mode_repay_exact_note into the direction slot. It is a two-clause explanatory paragraph written for a form ('The debtor returns exactly this amount, and every repayment is confirmed until it is settled.') and would land in .caption on every debt card in the thread, naming nobody — it swaps a blank for wall-of-text without answering 'who owes whom'. Prefer the finding's own better option: keep the named collect-leg sentence (pair_direction_person_repays_you / pair_direction_you_repay_person, all three languages present) while the row is pre-settlement, i.e. gate on `item.status` being draft/approval_pending/partially_accepted/active, and fall back to silence only once the collect leg has settled and the reverse leg exists. That needs no new keys either.

#### [profile-contacts] "Invite a friend" mints a dead link and offers a Share button, while the same screen's accept path admits invite codes don't work

`Features/Profile/ContactsViewSections.swift:463`

**Impact.** The user taps Invite a Friend, types a number, taps Get Link, and gets a real-looking URL plus a system Share sheet. They send it to a friend over Telegram. The link resolves to nothing (the server generates `Str::random(32)`, returns the URL and throws the token away — no `contact_invites` table exists), and if the friend pastes the code into this same app's "Enter Invite Code", the app answers "Invite codes aren't available yet — ask your friend to add you from their contacts." The app therefore tells the receiver the feature does not exist while still cheerfully selling it to the sender, who has already spent social capital sending a broken link. This is also the action the empty state pushes people toward (`AppEmptyState(... actionTitle: "action_invite_friend")`, line 174).

**Why wrong.** The B15 stopgap was applied to exactly one half of the loop. `ContactsView.acceptInvite()` was made honest for `.notLinkedYet`, but the invite-generation half — the CTA, the empty-state action, the swipe action, the context menu, the ShareLink — still presents a fully functional-looking feature with no caveat anywhere in the copy (`subtitle_invite_friend` = "Generate an invite link by phone number", `section_invite_link` = "Invite Link", `button_share_link` = "Share Link").

**Fix.** Make the sender side as honest as the receiver side. Add one key (`invite_link_not_redeemable_yet`, all three lproj, referenced from a Swift call site) and render it as the footer of the invite-link Section in `InviteContactSheetView`, e.g. EN "This link can't be redeemed in the app yet. Ask your friend to install Qarz-Qurs and sync their contacts — you'll appear in each other's Friends list automatically." Keep the ShareLink (the phone-number match still works once they install) but stop implying the link itself joins them. Same footer belongs under `ContactsInvitesSection`'s "Enter Invite Code" row so the dead end is visible before the user types a code, not after. All edits are inside existing files — no new .swift file, no pbxproj surgery.

> **Verifier correction:** Fix is sound and respects repo conventions (edits inside existing files, new key in all three lproj with a Swift call site). One correction of scope: the honesty footer is also owed to the onboarding/empty-state entry points, and the sender-side phone-match claim in the suggested copy is only true after a device-contacts sync (SyncContactsAction matches on registered phone numbers), so word it as "install the app and sync contacts" rather than implying automatic appearance. Severity is high, not critical: nothing financial is lost and no data is corrupted — the harm is a wasted social action plus a self-contradicting product.

> **Verifier correction:** The fix is sound and convention-safe (existing files, one key in all three lproj with a Swift call site). Two corrections: (1) the link is not merely 'not redeemable' — the URL resolves to nothing at all, so the honest minimum is to stop shipping the URL as the deliverable. Prefer sharing a plain install/how-to message that carries the inviter's phone number rather than the dead token URL; if the ShareLink is kept, the footer must be present or the sender is still misled. (2) The invite endpoint 409s (`contact.user_already_registered`) for anyone already on the app, so the footer copy should say the link is only for people who have not installed it yet.

#### [profile-contacts] Device-contact sync is silently truncated at 500 numbers, then reports "Your contacts are up to date"

`Features/ContactPhoneNormalization.swift:89`

**Impact.** A user with a typical Uzbek phonebook (1000+ numbers is normal — every taxi, every relative) syncs contacts. Only the first 500 normalized numbers in `CNContactStore.enumerateContacts` order — which is not alphabetical and not stable in any way the user can reason about — are sent. Friends beyond that cut are never matched, never appear in Friends, and cannot be picked as a debt counterparty. The app then tells them "Your contacts are up to date. Invite a friend to add more." Re-syncing produces the same truncated set forever. The single feature the whole product depends on (registered counterparties only) silently under-delivers with a confirmation that says everything is fine.

**Why wrong.** The cap is a client-side invention with an inaccurate justification. `SyncContactsController` (real backend) validates only `'phones' => ['required','array'], 'phones.*' => ['string','max:20']` — there is no 500 limit, no pagination contract, nothing. And even if a cap were needed, the user is never told it was applied: `syncStatus` is computed purely from the returned list-size delta (`ContactsViewModel.swift:158-159`), so a truncated sync is indistinguishable from a complete one.

**Fix.** Either send the whole book in chunks (loop `POST /contacts/sync` over 500-number slices from `syncDeviceContacts()`, then fetch the list once) or, if a single request must stay, surface the truncation: have `uniqueNormalizedPhones` report the dropped count and add a `ContactsSyncStatus.partial(Int)` case whose message says how many numbers could not be checked this time. Chunking is preferable — it removes the user-visible gap entirely rather than explaining it. Also fix the stale comment, which asserts a server limit that does not exist.

> **Verifier correction:** The preferred half of the proposed fix is UNSOUND and would make things worse. SyncContactsAction.php:29-33 is destructive-replace: `ContactLink::where('owner_id',$ownerId)->whereNotIn('contact_user_id',$matchedUserIds)->delete()` runs on every call, so chunked POSTs would leave the user with only the LAST chunk's matches — strictly worse than today's truncation. Correct fix: send the whole book in ONE request (delete `maximumSyncPhoneCount` and the break, keeping the existing dedupe), which the server already accepts; then, and only as a defensive second step, add the `ContactsSyncStatus.partial(Int)` case for any cap you decide to keep. Also delete the misleading `ponytail:` comment.

> **Verifier correction:** The chunking half of the proposed fix is UNSOUND and would make the bug much worse. `SyncContactsAction` (wepay dev, app/Domain/Contacts/Actions/SyncContactsAction.php:30-33) has REPLACE semantics: `ContactLink::where('owner_id',$ownerId)->whereNotIn('contact_user_id',$matchedUserIds)->delete()`. A loop of chunked POSTs would leave the user with only the matches from the LAST chunk — the friends list would shrink every sync. Correct fix: raise or remove the client cap and send the whole book in ONE request (the server accepts it), keeping a ceiling only for payload size; and independently make the status honest by adding a `.partial(Int)` case to `ContactsSyncStatus` (it already resolves its sentence at render time, so this stays language-switch safe) plus one key per lproj with a call site. Delete the false comment about a 500-number API limit.

#### [home-balances] Every Home "Recent activity" row is date-stamped "Today", because the projection fabricates created_at that /me/balances never sends

`Core/ObligationProjectionSupport.swift:12`

**Impact.** The Home ledger prints a date under each amount. `/me/balances` carries no `created_at` (confirmed in the live backend: the item array has obligation_id/type/title/amount/currency_code/due_date/overdue/scope/source/counterparty/amounts and nothing else), so every item falls back to `Date()`. `DateParser.shortDateLabel` then resolves that to `"today".localized`, so a debt from three months ago reads "Today" / "Bugun" / "Сегодня" on the app's main screen. The same obligation opened in the Receive/Pay list shows no date at all (`createdAtLabel` is nil there), so the two screens disagree about a fact one of them invented. The identical fabricated timestamp is also the sort key at line 42 (`.sorted { $0.createdAt > $1.createdAt }`), so all keys are equal and "Recent activity" is not ordered by recency at all — it degenerates to the concatenation order, i.e. all Pay rows before all Receive rows, and with `prefix(6)` a user with six or more payables never sees a single "owed to you" row on Home.

**Why wrong.** A money ledger may not display a date it made up. `fallbackDate: Date = Date()` was a reasonable default when the field was merely sometimes-missing; against the real contract it is always-missing, so the fallback is the only value the UI ever renders. Sorting on a constant is a no-op that leaves a section titled "Recent activity" with no recency ordering.

**Fix.** Stop synthesizing the date and stop sorting on it. In `MeBalanceItem.asObligation` pass `createdAt` through unchanged (make `Obligation.createdAt` optional, or keep the sentinel but mark it), and in `HomeViewSections.HomeRecentActivityRow` (line 715) render the trailing caption from `item?.dueDate` (`due_date_value`, which the row's own payload DOES carry) or omit the line entirely when there is no timestamp — `formatDate` already returns "-" for unparseable input, so the branch exists. For ordering, drop the createdAt sort in `ObligationProjectionSupport` and interleave pay/receive deterministically (e.g. by `overdue.daysOverdue` descending, then remaining amount descending), which is the order this screen's job actually implies. All edits land in existing files.

> **Verifier correction:** Two corrections. (1) Do not make `Obligation.createdAt` optional lightly: it is `let createdAt: String` at Models/Obligation.swift:363 and Obligation is decoded from other endpoints that do send it, so the ripple is wider than the note implies; the contained change is to carry the balance item's own `createdAt` (nil) to the row and omit the caption when it is nil — do NOT route through `formatDate`, which renders "-" and would put a dash under every amount. (2) The `due_date` fallback is not a general substitute: the backend selects due_date only for source_type 1/2/5 (debt/expense/consolidation) in ListCurrentUserBalanceItemsAction, so bundle and borrow rows still have nothing, and BalanceListRow already prints a due-date line — repeating it on Home under the amount would read as the transaction date. Prefer omission. For ordering, note the backend already returns `orderByDesc('o.id')`, i.e. newest-first per direction; merging the two already-ordered lists on obligation_id descending is a cheaper and more honest "recent" than the proposed overdue/amount ordering, which is a different section's job.

> **Verifier correction:** Do not make Obligation.createdAt optional: it is a non-optional String (Models/Obligation.swift:363) that other endpoints genuinely populate and that Activity reads (ActivityViewModel.swift:534, ActivityViewSections.swift:1083); widening it ripples through unrelated screens. The contained fix is to default ObligationProjectionSupport.fallbackDate to an empty sentinel and hide the trailing caption in HomeRecentActivityRow when DateParser.shortDateLabel returns nil (today it prints "-", which is still noise). For ordering, note the server already returns newest-first (orderByDesc('o.id')), so interleaving by obligation id descending — or by overdue.daysOverdue then remaining amount — reproduces recency honestly without inventing a timestamp.

#### [home-balances] The Receive/Pay list silently truncates at 100 rows and understates its own total, contradicting the Home tile one tap earlier

`Features/Home/BalanceListViewModel.swift:17`

**Impact.** `/me/balances` hard-caps at 100 rows (`$limit = max(1, min((int) ($filters['limit'] ?? 100), 200))`) and returns `'items_count' => count($items)` — the size of the capped page, not the total. The client never sends `limit` at all (APIEndpoints only emits `page`/`per_page`, which this endpoint does not accept), so a user with 140 open obligations gets exactly 100 rows, a badge that reads "100 items", and `hasMorePages == false` (loadedCount == totalCount), so no spinner, no "load more", nothing that hints 40 debts are missing. Worse, the overview card's headline money comes from `totals.payByCurrency`/`receiveByCurrency`, which `MeBalanceTotals` derives from `balances_by_currency` — the backend sums that block over the SAME capped rows — while Home's bento tile and hero use `global_balances_by_currency` (uncapped, from the totals table). So Home says "Pay 150 000 000 UZS", the user taps it, and the screen it opens says "96 000 000 UZS · 100 items" with no explanation. Search and sort also only ever see the first 100, so searching for guest #120 in a to'yona ledger answers "No matches" — a false statement about their own data.

**Why wrong.** The doc comment on this property asserts the opposite of what the contract delivers ("Backend total for the whole list, not the loaded page"). A debt tracker that drops rows must say so; and two screens one tap apart must not report different amounts for the same money when the correct, uncapped figure is sitting in the very same response payload.

**Fix.** Three edits, all in existing files. (1) In `Core/APIEndpoints.swift` add `limit` to the `.meBalances` case and send the contract maximum (200) instead of the ignored `page`/`per_page`. (2) In `BalanceListSupport.summaryAmountLines`, prefer `totals.globalBalancesByCurrency` (already decoded, already uncapped) over the type-scoped `balancesByCurrency` so the card's headline matches Home. (3) When `items.count == limit`, render a footer row under the list saying the list is showing the first N of your open items (new key `balance_list_truncated_note` in en/ru/uz plus a call site, per repo convention) instead of letting the list end silently — and suppress the "No matches" empty state in favour of that note while searching a truncated set.

> **Verifier correction:** Fix is sound; three additions. (a) Sending `limit` is safe and `page`/`per_page` should be removed rather than left alongside — the controller ignores unknown keys, so they are pure noise today. (b) With no paging on this route, `BalanceListViewModel.loadMore`/`loadMoreIfNeeded` must be retired too, not just made unreachable: page 2 re-requests the identical first 100 and only survives because `appendUnique` returns 0. (c) The truncation footer must not claim a total — `items_count` is the page size, so the copy can only say "showing the first N", never "N of M".

> **Verifier correction:** Sound, with one addition: if you send limit=200 you must also stop deriving hasMorePages from items_count, because the pagination scaffolding in BalanceListViewModel.loadMore is dead against this route (page 2 returns the same rows and appendUnique appends zero). Gate the truncation footer on items.count >= the limit you sent, and keep the money source swap to global_balances_by_currency strictly a source swap — read the row's own pay/receive field for the screen's direction, do not re-sum minor units across currencies.

#### [home-balances] When one of the two balance directions fails to load, Home renders half a ledger as if it were complete

`Features/Home/HomeViewModel.swift:311`

**Impact.** `fetchRecentObligations` fires the pay and receive requests concurrently and collects failures, but only surfaces an error when the MERGED list is empty. If the receive call fails and the pay call succeeds, `obligations` is non-empty, so `activityErrorMessage` is set to nil: Home shows a Recent Activity list containing only what the user owes, with no banner, no retry, and no hint that everything owed TO them was dropped. The hero's counters make it worse — `receiveItemsTotalCount` is only reassigned inside `if let receiveBalancesData`, so it keeps its last successful value and the hero can confidently announce "8 to receive" above a list containing zero receive rows. Pull-to-refresh looks like it worked.

**Why wrong.** Silent partial failure in a financial summary is indistinguishable from "you are owed nothing". The view model already has both typed payloads and the section already knows how to render `AppErrorBanner` with a retry — the information is simply thrown away when the other half happens to have data.

**Fix.** Publish the partial failure instead of dropping it: set `activityErrorMessage`/`activityErrorPayload` whenever `collectedErrors` is non-empty, and have `HomeRecentActivitiesSection` render the banner ABOVE the rows (not only in the `items.isEmpty` branch) so stale rows stay visible with an honest "couldn't load everything — Retry" line. Also null out `payItemsTotalCount`/`receiveItemsTotalCount` for the direction that failed (the hero already handles nil by falling back to the plain "Receive"/"Pay" label, `HomeViewSections.swift:28-40`) so the counters never outlive their data.

> **Verifier correction:** Sound. One addition: `HomeRecentActivitiesSection` currently treats error and rows as mutually exclusive, so the banner has to be added as a sibling above the `LazyVStack` (HomeViewSections.swift:376) rather than by relaxing the existing `else if` chain, or the empty-plus-error case will render twice. Also guard against a double banner with the hero's `heroInlineErrorMessage` when both directions fail.

> **Verifier correction:** Sound. Add one guard: the banner must be rebuilt from collectedErrors on every fetch (it already is, since both fields are reset at the top of fetchRecentObligations), so a successful retry clears it — do not latch the partial-failure flag in separate state that outlives the next load.

#### [home-balances] Home's "Needs your action" inbox can never appear for the person it exists for

`Features/Home/HomeView.swift:139`

**Impact.** The section is gated on `appState.pendingCashPaymentRequestCount`, which is `adoptedCashPaymentRequests.filter { $0.receiverId == userId && $0.status == .pending }.count` (AppState.swift:427-431). The only thing that ever populates `adoptedCashPaymentRequests` is a `POST /pay` response — which happens on the PAYER's device — and the array is a plain in-memory property with no persistence ("Session-scoped by nature: with no read endpoint there is nothing to rehydrate them from on launch", AppState.swift:105-107). The receiver, whose id the filter demands, never makes that call, so on their device the count is structurally always 0. Home therefore never shows "1 cash payment awaiting confirmation" to the one person who has to confirm it, and shows nothing at all in its place — the screen simply asserts, by omission, that nothing is waiting on them while a friend believes they have handed over money.

**Why wrong.** An entire UI section, its animation, its localized one/other copy and its Activity-tab routing are unreachable on the device that needs them. The screen is not merely incomplete, it is quietly misleading: Home's silence is the same silence it shows when there genuinely is nothing to do.

**Fix.** Until the backend ships a list route, make the gap visible instead of invisible. Persist `adoptedCashPaymentRequests` to UserDefaults keyed by user id so at least the payer's own in-flight handovers survive relaunch, and give Home a permanent, low-key entry into the cash-confirmation flow — an always-present row under the hero ("Waiting on a cash payment from someone? Open Activity") rather than a section that only exists when a count the receiver can never receive is greater than zero. New copy needs one key each in en/ru/uz with a Swift call site, per repo convention; no new files.

> **Verifier correction:** The persistence half of the fix does not do what it claims: `adoptedCashPaymentRequests` on the payer's device holds only OUTGOING requests, which the receiver-only filter at AppState.swift:427-431 excludes from the count — persisting them across relaunch would not make the Home section appear for anyone. Persistence is still worth doing for the payer's own "awaiting confirmation" view, but it must be sold as that, not as a fix for this section. For Home, the honest change is the permanent low-key entry point into Activity, and it should reuse the disclosure Activity already ships (`cash_request_inbox_empty_session_only`) rather than minting a fourth string per language.

> **Verifier correction:** Half the proposed fix is a dead end: an always-present 'Open Activity' row would send the receiver to an inbox that can never populate on their device, which trades invisible failure for a visible one that still cannot be acted on. Keep the persistence half — store adoptedCashPaymentRequests in UserDefaults keyed by user id so the PAYER's in-flight handover survives relaunch and stays cancellable — and put the honesty where the user actually is: at the end of the cash pay, tell the payer in the receipt that the receiver must confirm from their own device and that the request cannot be re-listed afterwards. That is one new key per language with a real call site, no new files, and it does not promise the receiver a screen that cannot work.

#### [money-chat-shared] Every code-less server refusal in chat tells the user to "Check your connection" — including group 403s and all 422s

`Core/ErrorMessageResolver.swift:6`

**Impact.** The Chats list error banner, the review sheet's finalize alert, and the group thread's action-failure alert all render this one sentence whenever the payload has no `code`. Per the contract notes M33/M34/M35/M37 that is the DEFAULT for group 403s and for every 422. A user whose finalize was refused because the expense left DRAFT, or who was refused Add-members because they are not the owner, is told their internet is broken. They go turn Wi-Fi off and on, retry, get the same sentence, and conclude the app is broken — while the real cause (their input, their role, the item's state) is never named.

**Why wrong.** `fallbackMessage` is the terminal branch for `decodingError`, `invalidResponse`, and every unmapped `code` (line 39, 53) — i.e. exactly the cases that are NOT transport failures. Real transport failures already have their own honest copy (`error_offline`, `error_timed_out`, `error_server_unreachable`, lines 94-98), so the generic branch has no business blaming the network. The string asserts a diagnosis the resolver explicitly could not make.

**Fix.** Reword the existing key in all three catalogs (no new key, no Swift change, no pbxproj work): en "Something went wrong. Please try again." / ru "Что-то пошло не так. Повторите попытку." / uz "Nimadir xato ketdi. Qayta urinib koʻring.". The network diagnosis stays where it is earned, in `error_offline` / `error_server_unreachable`, which `transportKey(for:)` already routes to.

#### [auth-onboarding] Welcome screen: the passport/face-scan disclosure and the Privacy policy link are drawn in onPrimary ink outside the primary card, making them invisible in both light and dark mode

`Features/Auth/AuthViews.swift:126`

**Impact.** On the very first screen of the app, the honesty block (Setting up an account requires an Uzbek passport and a quick MyID face scan) and the Privacy policy link render as near-invisible text. Light mode is #F7F6F3 on a #F1F0ED page (about 1.05:1). Dark mode is #151311 on #151311, i.e. exactly 1.0:1 - literally the same color. The user sees a hero card and a Get started button with a blank gap between them, taps Get started with no idea a passport and a face scan are required, and cannot find the privacy policy at all.

**Why wrong.** The .background(RoundedRectangle.fill(AppColors.primary)) at line 106-109 applies only to the inner VStack that ends at line 102. The requirements/link VStack at 117-141 is a SIBLING of that card, sitting directly on ChatBackground() (= AppColors.background). It still uses AppColors.onPrimary, which is the inverse ink meant for the primary fill. AppColors.onPrimary is light #F7F6F3 / dark #151311 and AppColors.background is light #F1F0ED / dark #151311 (Core/DesignSystem.swift:247-249, 290-295).

**Fix.** Swap both foregrounds to on-page ink: AppColors.textSecondary for the requirements line (127) and AppColors.primary for the Link content (135), matching every other on-page auth text. Alternatively move the whole VStack (117-141) inside the primary-filled card before line 102 if the design intends it to sit on the accent fill.

> **Verifier correction:** Fix is sound (textSecondary for the requirements line, AppColors.primary for the Link). Note the Link's chevron/arrow glyph inherits from the same foregroundStyle at 135, so one swap covers it. Severity corrected from critical to high: the block is invisible but the screen's only action (Get started) still works and the privacy policy is also reachable post-auth from Profile — it is a disclosure/compliance defect, not a blocked flow.

> **Verifier correction:** Fix is sound. Prefer the first variant (AppColors.textSecondary for the requirements line at 126, AppColors.primary for the Link at 135) — moving the block inside the accent card would push the hero card past the fold on small devices, since AuthMetrics already condenses that card.

#### [auth-onboarding] Every MyID SDK failure is rendered as the generic 'Something went wrong. Check your connection' because the bridge error is not an APIError

`Features/Auth/AuthVerifyOTPView.swift:280`

**Impact.** On the most sensitive screen of onboarding, seven carefully written localized explanations are built and then thrown away. 'MyID finished without a verification code', 'MyID could not be opened', 'The MyID screen is not ready yet', 'MyID is not available in this build', and the four launch-rejection reasons all display as 'Something went wrong. Check your connection and try again.' The user with a perfectly good connection is told to check it, and gets no hint that the real cause is a broken SDK handoff.

**Why wrong.** MyIDSDKBridgeError is a plain LocalizedError struct (AuthVerifyOTPView.swift:290-296), not an APIError and not a URLError. ErrorMessageResolver.readableMessage(for:) returns transportKey only for URLError and payload copy only for APIError; everything else falls through to fallbackMessage = unknown_error_message (Core/ErrorMessageResolver.swift:26-32). So bridgeError.message - already a localized string - is discarded on every path.

**Fix.** Pass the bridge's own sentence first: bridgeError?.message ?? ErrorMessageResolver.readableMessage(for: error). No new file or key needed - auth_myid_failed, auth_myid_network_failed, auth_myid_code_missing, auth_myid_open_failed, auth_myid_screen_not_ready, auth_myid_not_linked and the MyIDSDKLaunchFailure keys already exist in all three languages.

> **Verifier correction:** Fix is sound. One addition: `errorDescription` is already `message`, so an equally clean fix is to teach ErrorMessageResolver to prefer a `LocalizedError`'s own `errorDescription` — but that would let foreign/unlocalized NSErrors leak, which the resolver's comment deliberately prevents, so the call-site `bridgeError?.message ?? …` is the safer form. Severity corrected from critical to high: the error is surfaced and the retry CTA still works; the defect is misattribution, not a dead end.

> **Verifier correction:** Fix is sound and needs no new keys. One addition: apply it at all three call sites' shared sink rather than only line 280 — lines 217 and 250 already pass localized keys directly, so `bridgeError?.message ?? ErrorMessageResolver.readableMessage(for: error)` at 280 is sufficient and keeps the resolver for genuinely foreign errors. Land this together with finding 11's fix, since it is what activates the 'pasport' substring arm.

#### [error-surfacing] Every code-less 4xx/5xx renders as "Check your connection" — the resolver never looks at HTTP status, so validation, permission and server faults all blame the user's network

`Core/ErrorMessageResolver.swift:38`

**Impact.** A user whose input the server rejected (amount over MAX_MINOR, shares that don't add up, a name too long, a malformed date), or who is simply not allowed to do a thing, or who hit a 500 or a rate limit, is told "Something went wrong. Check your connection and try again." Their connection is fine. They will pull-to-refresh, toggle Wi-Fi, and retry the same rejected action forever, because the app named the one cause that is definitely not the problem. Verified against the real backend at ~/Desktop/wepay/bootstrap/app.php: the ValidationException renderer emits 422 as `{message:'Validation error.', errors:{...}}` with NO `code` (53 controllers call validate()), the AuthorizationException renderer emits 403 as `{message:'This action is unauthorized.'}` with NO `code`, the Throwable fallback emits 500 `{message:'Server error.'}`, and Laravel's `throttle:` 429 arrives as a bare HttpException. All four land on `payload.code == nil` and resolve to this one sentence. This is the highest-volume copy defect in the app.

**Why wrong.** `readableMessage(for payload:)` bails on a nil `code` and returns a single fallback that is written as a connectivity sentence. `APIErrorPayload` already carries `status` and already exposes `recovery` (APIClient.swift:757-767) which classifies 403 as `.notAllowed`, 404 `.refresh`, 422 `.fieldError`, 429 `.countdown`. The copy layer ignores all of it. The contract's own rule — localize off `code`, never off `message` — is correct and must be kept; the bug is that when there is no `code` the client falls back to a lie instead of to the status it does have.

**Fix.** Make the code-less path status-aware inside ErrorMessageResolver.swift (no new file needed). Replace the guard with a switch on `payload.status` returning new keys, and reserve the connectivity wording for genuine transport failures only:
  422 -> "error_status_invalid_input"  en: "Some of the details aren't accepted. Check what you entered and try again."
  403 -> "error_status_not_allowed"    en: "You don't have permission to do this."
  404 -> "error_status_gone"          en: "This is no longer available. Refresh and try again."
  409 -> "error_status_state_changed" en: "This changed while you were looking at it. Refresh to see what's true now."
  429 -> "error_status_too_many"      en: "Too many attempts. Wait a moment and try again."
  5xx -> "error_status_server"        en: "The server had a problem. Try again in a moment."
  default -> today's fallbackMessage
Then reword `unknown_error_message` itself to drop "Check your connection" (en: "Something went wrong. Please try again.") so the generic line stops asserting a cause it does not know. Add all 7 keys to en/uz (keeping the 1389=1389 parity) and to ru, and reference each from this switch so none ship as orphans.

> **Verifier correction:** Sound in direction, three corrections. (1) Put the status switch ONLY in `readableMessage(for payload:)` — leave `readableMessage(forServerCode:)` (line 46-56) returning `fallbackMessage`, since it is handed a bare code with no status and is the batch add-members path. (2) Include 401 in the switch mapping to the already-shipped `session_expired` key so this agrees with finding #9 instead of contradicting it. (3) The key count is 6 NEW keys plus a reword of the existing `unknown_error_message`, not 7 new keys; parity math is en/uz 1389 -> 1395 and ru 1180 -> 1186, preserving the intentional 209 gap.

> **Verifier correction:** Sound and convention-compliant (still keyed off status, never off the server's `message`; edits an existing file; new keys referenced from the new switch so nothing ships orphaned). Two corrections: (a) do NOT add a 401 branch here — finding #9 already routes 401/staleSession through APIError, and a status-only 401 branch would fight it; (b) the 429 key must not restate a wait time in prose, because AppErrorBanner already renders the server's own countdown from `retryAfter` (DesignSystem.swift:653-668) and two competing waits read as a contradiction — keep `error_status_too_many` timing-free ("Too many attempts. Try again shortly.").

#### [error-surfacing] Pay flow decides its "nothing left to pay" state by substring-matching English inside an already-localized sentence — works in English, broken in Russian and Uzbek

`Features/Payments/PayFlowSupport.swift:149`

**Impact.** Language-dependent behaviour in the money flow. `errorMessage` here is already `ErrorMessageResolver.readableMessage(for:)` output. en `error_code_nothing_to_pay` = "There is nothing left to pay here." — contains the needle "nothing left to pay", so the English user gets the designed state: error banner suppressed, primary button relabelled "All settled" and disabled (PayFlowComponentSupport.swift:375-379), and `runExecute` short-circuits (PayFlowView.swift:249). ru = "Здесь больше нечего оплачивать." and uz = "Bu yerda toʻlanadigan hech narsa qolmadi." contain none of the four needles. A Russian or Uzbek user on the exact same debt sees a red error banner and a live, enabled "Record cash payment" button, taps it, and it fails again — because `if isNothingToPayState { return }` is false for them. This is precisely the B4 scenario (pay preview answering `payment.no_open_obligations` on a debt the app elsewhere shows as owed), so it is not a rare path.

**Why wrong.** Matching prose is exactly what the codebase's own contract rule forbids, and here it is worse than usual: the string being matched has already been translated, so the match can only ever succeed in one of the three shipped languages. The typed `code` (`payment.nothing_to_pay` / `payment.no_open_obligations`) is available on the thrown error and is what this should switch on.

**Fix.** Stop passing a sentence. Keep the typed failure on the view model: add `@Published private(set) var errorPayload: APIErrorPayload?` to PayViewModel (set alongside `errorMessage` at PayViewModel.swift:114, 177, 215 via `APIErrorPayload.from(error)`), then change the signature to `isNothingToPay(preview:errorPayload:)` and replace the four `contains` lines with `["payment.nothing_to_pay", "payment.no_open_obligations"].contains(errorPayload?.code ?? "")`. Update the two call sites in PayFlowView.swift:24-36. The existing preview-based branches (lines 135-141) stay unchanged. This also lets PayFlowSections.swift:163 finally pass `serverError:` to its banner.

> **Verifier correction:** Sound in direction, with one defect that would introduce a worse bug: `errorPayload` must NOT be `private(set)`. PayFlowView writes `viewModel.errorMessage` directly at PayFlowView.swift:252 (`error_try_again`) and :257 (`payment_already_paid_subtitle`), and PayViewModel sets it at :130 — with a private setter those sites cannot clear a stale payload, and a leftover `payment.nothing_to_pay` code would silently disable the pay button on a debt that IS payable. Make it settable (or add `func setError(_:payload:)`) and null the payload at every site that assigns `errorMessage`, including :43, :92, :135 and :205 where it is cleared.

#### [error-surfacing] Every MyID SDK failure is laundered through a resolver that cannot see it, replacing 7 hand-written localized sentences with "Check your connection" at the app's mandatory identity gate

`Features/Auth/AuthVerifyOTPView.swift:280`

**Impact.** MyID is the gate the whole app sits behind. When the SDK refuses a face match, finishes without a verification code, can't present its sheet, or reports a bad session, the user is told "Something went wrong. Check your connection and try again." — so they check their connection instead of retrying the scan or fixing their passport details. Seven strings are silently destroyed at this one call site: `auth_myid_failed`, `auth_myid_network_failed`, `auth_myid_code_missing`, `auth_myid_screen_not_ready`, `auth_myid_open_failed`, `auth_myid_configuration_missing`, `auth_myid_environment_invalid` (built at AuthVerifyOTPView.swift:314, 350, 363, 463, 477-478). It also kills the passport-mismatch routing: `setMyIDSDKError` tests `message.lowercased().contains("pasport")` (AuthViewModel.swift:221) to bounce the user back to the details step, and the message it now receives can never contain that needle.

**Why wrong.** `MyIDSDKBridgeError` is a `LocalizedError` whose `errorDescription` is already a correctly localized sentence (AuthVerifyOTPView.swift:290-296). `ErrorMessageResolver.readableMessage(for:)` only understands `URLError` and `APIError`; anything else falls straight through to `return fallbackMessage` (ErrorMessageResolver.swift:28-31). So the call site hands the resolver a message that is already perfect and gets the generic line back. Note the sibling completion path (AuthViewModel.applyMyIDCompletionFailure, line 743-776) does this correctly — only the SDK-bridge callback is wrong.

**Fix.** Prefer the bridge's own already-localized sentence, falling back to the resolver only for a foreign error:
    viewModel.setMyIDSDKError(
        bridgeError?.message ?? ErrorMessageResolver.readableMessage(for: error),
        code: bridgeError?.code,
        reason: bridgeError?.reason ?? "unknown_bridge_error"
    )
`bridgeError` is already bound on the line above (line 269), so this is a one-line change with no new type and no pbxproj work. Separately, delete the now-meaningless `|| message.lowercased().contains("pasport")` from AuthViewModel.swift:221 and route the details-mismatch case off `code == 2` alone, or add the real MyID code for it — a prose needle against a translated string can never be a reliable branch.

> **Verifier correction:** Sound as written — `bridgeError` is already bound at AuthVerifyOTPView.swift:269, so it is a one-line change with no new type and no pbxproj work. One addition: `auth_myid_cancelled` (:496) is built on the `sdk_user_exit` path that returns early at :274, so it is intentionally never shown — do not "fix" that one. On the second half, prefer deleting the `contains("pasport")` clause and routing on `code == 2` alone rather than inventing a code; the SDK's exception code is already carried through at :485.

#### [design-consistency] The pair-debt amount field is the only money input in the app with no `MoneyInput.normalizedForDisplay` pass

`Features/Pairs/CreatePairDebtView.swift:472`

**Impact.** On the app's most-used create form ("record a debt" from Home and from a pair chat), typed amounts are never grouped — the hero shows `1000000`, while the sibling "Add expense" sheet reached from the same "+" menu shows `1 000 000` for the same keystrokes. Worse, the `.decimalPad` on a ru/uz keyboard offers a separator: typing `1000,5` or `1000.5` under UZS is accepted by the field and by `isFormValid`, then submitted as `"1000.50"`, which the server rejects with `amount.sub_unit_not_allowed`. That 422 carries no machine `code`, so `ErrorMessageResolver` falls through and the user is told their connection is at fault while the offending character sits visibly in the field.

**Why wrong.** `pairDraftField` in CreatePairDebtView.swift is a near-verbatim copy of the one in CreatePairExpenseView.swift, but the two `.onChange` normalization passes were never copied across. Five of the six money entry fields in the repo run the shared pass — CreatePairExpenseView.swift:532-548, PairChatPresentations.swift:406-415 (borrow request), CreateDebtFormComponents.swift:155-178, CreateExpenseFormComponents.swift:75-95, PayFlowInputCards.swift:261-266 — and the sibling's own comment names this exact failure: "The .decimalPad hands a ru/uz keyboard a comma, and the expense endpoint's `amount` regex takes neither a comma nor a grouping space".

**Fix.** Copy the two guarded passes from CreatePairExpenseView.swift:532-548 onto the `input` chain here: `.onChange(of: text.wrappedValue) { guard showCurrency else { return }; let n = MoneyInput.normalizedForDisplay($0, currencyCode: draft.currencyCode); if n != $0 { text.wrappedValue = n } }` and the matching `.onChange(of: draft.currencyCode)` re-run. Edit only, no new file.

> **Verifier correction:** Sound, with one note: this view has no currency picker (the badge at :412-421 is static Text and `ensureValidCurrency()` only seeds it from prefs), so the `.onChange(of: draft.currencyCode)` half is defensive rather than load-bearing here. Copy it anyway for parity — `normalizedForDisplay` is idempotent — but the text-side `.onChange` is the one that fixes the bug.

#### [localization-integrity] Raw backend tokens are rendered to the user as Title-Cased English via `.replacingOccurrences(of: "_", with: " ").capitalized`

`Features/Pairs/PairChatSections.swift:985`

**Impact.** Any timeline row whose `type` this build does not know renders its wire token as a pseudo-English label — a Uzbek user reading their pair thread sees a row titled "Obligation Consolidation Item #4821" or "Cash Payment Recovery #77" sitting between properly translated rows. The same pattern in Models/Obligation.swift:570 builds the acceptance-document summary shown before a user accepts a debt: every line is `"Planned Amount: 500000"`, `"Due Date: 2026-08-01"` — English label, English `"Yes"`/`"No"` booleans (line 583) — on the one screen where the user is being asked to legally accept an obligation. Both are user-facing text that no translator ever saw and that the language switcher cannot affect.

**Why wrong.** `.capitalized` is also locale-unaware and, applied to a wire token, produces English word order and English vocabulary by construction. The debt-acceptance summary is the higher-stakes of the two: it is consent copy. The repo's own convention elsewhere (`DebtDetailSupport.swift:110` for the `"settled"` overdue bucket) is explicit that "saying nothing beats rendering a raw wire token at the user" — these two sites contradict that stated rule.

**Fix.** PairChatSections.swift:985 — return a localized generic instead of the token: `return "type_activity".localized` (or add one key to all three .strings if no suitable generic exists), matching the `default: return nil` restraint already used in DebtDetailSupport. Models/Obligation.swift:552-574 — map the known summary keys (`planned_amount`, `share_amount`, `due_date`, `currency`, `mode`) through a small `switch` returning existing localization keys, and drop unrecognized keys rather than emitting an English label; replace the `"Yes"`/`"No"` literals at line 583 with `"yes".localized`/`"no".localized`. Both are edits inside existing files.

> **Verifier correction:** Two corrections. (1) The finding's example keys are wrong — the live payload has title/note/period/creditor_name/debtor_name, not planned_amount/due_date — so the switch must map those five. (2) Do NOT "drop unrecognized keys": title and note are user-entered free text and carry the actual meaning of the obligation; dropping them would blank the consent document, which is worse than an English label. Map known keys to localized labels (label_title and label_period already exist at en:815 and en:117; a couple of new keys are needed for creditor/debtor name and note, added to all three files with the Swift call site in the same change) and fall back to the bare value with no label for anything unrecognized. The "Yes"/"No" literals at Obligation.swift:583 are unreachable with the current payload (it contains no booleans) and there are no "yes"/"no" keys in the catalog today, so fixing that line means adding keys for a state nobody can see — leave it or do it last. The PairChatSections.swift:985 half should be reported as currently-unreachable defensive code.

> **Verifier correction:** The proposed mapping is directionally right but must be rebuilt against the real keys, and it does not go far enough. (1) The switch must map title/note/period/creditor_name/debtor_name — not planned_amount/share_amount/due_date/currency/mode, which this payload does not contain. (2) The "Yes"/"No" literals at Obligation.swift:584 are effectively dead for this payload (all five summary values are strings), so that edit is cosmetic. (3) The fix omits the larger part of the same problem on the same card: `acceptanceText` (DebtDetailSections.swift:131), `legalNote` (line 150) and `checkboxLabel` (line 161, `document.checkboxLabel ?? "button_accept_terms".localized`) are also server-supplied English — BuildObligationAcceptanceDocumentAction.php:177 hardcodes 'I reviewed the document and accept this obligation.' — and the client prefers the server string over its own localized key. Making the summary labels localized while the accept button itself still reads English leaves the screen half-fixed.

#### [localization-integrity] Server-supplied push text is passed through verbatim, and the "is this generic filler?" guard can only recognize the filler in English

`Core/PushNotificationManager.swift:980`

**Impact.** The app carries a complete, well-translated push-copy catalog (`push_body_created_by`, `push_subject_title_amount`, `push_noun_*` and ~30 more, all three languages), but `makePresentation` only reaches it when the payload's `body`/`message` field is absent or matches one of five hardcoded English phrases. Any other server sentence — in whatever language the backend generated it — is shown to the user unchanged on their lock screen. If the backend is ever localized, or ever changes its filler wording even slightly ("There is some activity" → "New activity for you"), the guard silently stops firing and users get raw placeholder prose where the app has real localized copy ready to synthesize.

**Why wrong.** This is the same anti-pattern the contract sync eliminated in ErrorMessageResolver — branching on a server sentence instead of a machine field — reproduced one file over. `isGenericActivityText` is language-locked by construction: five `contains` tests on English substrings cannot detect the equivalent Russian or Uzbek filler. `actionKind` at lines 956-970 has the same shape (`contains("cancel")`, `contains("creat")`, `contains("updat")`), so notification classification degrades to `.unknown` for any non-English action text.

**Fix.** Prefer the synthesized, localized presentation over the server sentence rather than the reverse: in `makePresentation` (line 511) and `notificationTitle` (line 574), try `synthesizedBody`/`synthesizedTitle` FIRST and fall back to the server's `explicitBody` only when synthesis returns nil. That makes the app's own translated catalog authoritative and reduces `isGenericActivityText` to a last-resort filter. Confined to PushNotificationManager.swift; no new keys.

> **Verifier correction:** One sub-claim is wrong and should be dropped: actionKind does NOT branch on prose. PushNotificationManager.swift:929-936 reads `reader.firstString(["action", "verb", "event", "event_type", "type"])` joined with route.eventType — machine tokens (the backend sends `'type' => $type`, e.g. "debt.created"), which are English by protocol and stable. Classification does not degrade for non-English users. The proposed reordering (prefer synthesized over explicit) is safe because synthesis already returns nil when it lacks material, but be explicit that it is only a partial remedy: the server's data dict carries `actor_id`, not a name, and no entity title, while synthesizedBody at line 585-595 guards `actor != nil || target != nil || amount != nil` and actorName at :785-801 only reads name fields — so with today's payload synthesis will usually return nil and the English body will still win. The client change is correct and should land, but localized pushes also require the backend to send actor_name/entity_title (or to stop sending prose).

> **Verifier correction:** The proposed fix — prefer synthesized over explicit — is unsound: it changes nothing today (explicitBody is already unreachable) and cannot help, because synthesizedBody bails at line 596 for the production payload, which carries no actor_name, entity title, scope title or amount. The genuine finding in this area is the one the analysis walked past: the entire localized push catalog (~30 keys, three languages) is unreachable, and 100% of pushes reach the user as hardcoded English from BuildScopePushMessageAction.php:32-52. Fixing that requires either the backend sending actor_name/title/amount inside `data` (so synthesizedBody can fire), or a Notification Service Extension to rewrite aps.alert on arrival — neither is a value edit to PushNotificationManager.swift.

### MEDIUM (89)

#### [pay-flow] The receipt shows the PREVIEW's total, not the amount the server actually booked — every money field on PayExecutionResult is decoded and never rendered

`Features/Payments/PayFlowSections.swift:122`

**Impact.** After executing, the big hero number on screen is still the figure quoted by `POST /pay/preview`, with only the eyebrow flipped from "REVIEW" to "AWAITING CONFIRMATION". If the server allocated a different amount at execute time — which it can, because with `review_token`/`review_expires_at` gone there is nothing tying an execute to a preview and nothing forcing a re-preview after the payer sits on the review screen — the payer walks away believing they recorded a number the ledger never took. `total_allocated`, `amount_left`, `requested_amount`, `allocations`, `executed` and `fx_rate` all arrive on the execute response and none of them reaches a pixel; `fx_rate` is used only for an analytics property (PayViewModel.swift:171).

**Why wrong.** `PayFlowReviewStageContent` is fed `reviewedSnapshot.preview` unconditionally, and `PayFlowExecutionResultCard` (PayFlowSections.swift:249-522) reads only `cashPaymentRequests`, `ledgerStatus` and `sourceCurrencyCode`. A grep for `execution.totalAllocated`, `execution.allocations`, `execution.amountLeft`, `execution.executed` and `execution.requestedAmount` across Features/ and Models/ returns zero hits. The two-phase UX therefore has no post-hoc reconciliation at all: the client cannot tell the payer "you reviewed 100 000 but 60 000 was booked" even though it holds both numbers.

**Fix.** In `PayFlowExecutionResultCard`, add a reconciliation line above the request rows: when `execution.totalAllocated != nil && execution.totalAllocated != reviewedPreview.totalAllocated`, state both figures ("You reviewed X; the server recorded Y") using a new key `pay_execution_total_differs` added to en/ru/uz. Pass `reviewedSnapshot.preview.totalAllocated` down alongside `execution` from PayFlowSections.swift:144-154. When they agree, prefer `execution.totalAllocated` over the preview's for the hero so the receipt is sourced from the executed response, not the quote — this is a one-line change in `PayFlowReviewStageContent`'s `preview` argument once `viewModel.execution != nil`.

> **Verifier correction:** The reconciliation line is right; the last sentence of the fix is not. `PayFlowPreviewCard`/`PayFlowReviewStageContent` take a `PayPreviewResult`, while `execution` is a `PayExecutionResult` whose money fields are all `Int?` — you cannot "swap the preview argument" in one line. Either add an optional `overrideTotalMinor: Int?` to `PayFlowPreviewCard` and pass `execution.totalAllocated` into it, or render the reconciliation line only and leave the hero sourced from the preview. Keep the new key in en/ru/uz with a live Swift call site.

> **Verifier correction:** Half of it is unsound. "Prefer execution.totalAllocated for the hero" is not a one-line swap: the hero formats with `presentation.displayCurrencyCode`, derived from the PREVIEW's source/pay codes (PayFlowComponentSupport.swift:224-227), while execution.totalAllocated is denominated in the execution's own `source_currency_code` (ExecutePayCoreAction.php:387, null when the requests span currencies) — swapping the number without swapping the code can mislabel the money. Keep only the reconciliation line, and guard it on both responses reporting the same source currency.

#### [pay-flow] "Left" labels the unallocated remainder of the payer's money as if it were the remaining debt — and renders directly beneath a card that says "Nothing left to pay for this item"

`Features/Payments/PayFlowComponentSupport.swift:236`

**Impact.** `amount_left` is the part of the amount the payer tendered that could NOT be allocated. The review sheet labels it "Left" / "Осталось" / "Qoldi", which every payer reads as "you still owe this much" — the exact opposite. Concretely (the B7 case the brief asks about): Home says the payer owes 100 000, 40 000 of it is locked in a pending cash reservation invisible to /me/balances, the preview allocates 60 000. The hero shows 60 000, and one card below it reads "Left  40 000". No sentence anywhere explains why 40 000 could not be applied. Worse, when the preview allocates nothing at all, `PayFlowNothingToPayCard` renders "Already Paid / Nothing left to pay for this item." and the details card immediately beneath it renders "Left  100 000" — two lines on one screen using the same word to assert opposite facts.

**Why wrong.** `previewPresentation` maps `preview.amountLeft` to the `label_left` string, and `reviewDetailRows` (PayFlowComponentSupport.swift:419-430) keeps that row whenever `amountLeft != 0`. `PayFlowReviewStageContent` (PayFlowSections.swift:659-665) renders `PayFlowNothingToPayCard` and `PayFlowReviewDetailsCard` as adjacent siblings, so both can be on screen simultaneously. `label_left` is also reused with the correct "remaining balance" meaning in `PayFlowFixedTargetContextCard.remainingAmount` (PayFlowInputCards.swift:137) — the same string, two contradictory meanings, two cards apart in the same sheet.

**Fix.** Give the row its own key rather than borrowing the balance label. Add `pay_amount_not_allocated` to en/ru/uz (en "Not applied", ru "Не зачтено", uz "Hisobga olinmadi") and use it for the `left` row in `previewPresentation`, leaving `label_left` to mean remaining balance in the context card. Then add one explanatory footnote under that row when `amountLeft > 0` — a new key `pay_amount_not_allocated_note` ("This part could not be applied to any open item right now.") — so the payer is told the fact instead of inferring the wrong one. Leave `PayFlowFixedTargetContextCard`'s use of `label_left` untouched.

> **Verifier correction:** Sound, and it respects the conventions (new keys in en/ru/uz with a call site, edits inside existing files). One precision: the two labels are one STAGE apart, not "two cards apart in the same sheet" — the context card is details-stage only. That does not change the fix.

#### [pay-flow] Quick-pay sheets swallow a /me/balances failure entirely: no target name, no error, no retry, and the overpayment cap silently disappears

`Features/Payments/PayFlowSections.swift:601`

**Impact.** Every quick-pay entry point (Home, Balance list, Debt detail, Expense detail, Bundle detail, Activity, group/pair chat — 8 of the 9 call sites pass `allowTargetSelection: false` with a fixed target) depends on `/me/balances` to name the obligation. When that call fails, or when the target is not in the response — B8 hard-caps it at 100 rows, `PayTargetOptionsSupport.build` drops any row with `remainingAmount <= 0` (PayDomainSupport.swift:244-245) or a missing currency code (:246) — the payer gets a sheet containing an amount field, a currency picker, and nothing else. The obligation is never named, the counterparty is never named, the "You hand the cash to X" step degrades to the anonymous variant, the review headline falls back to the generic "Selected item", and the overpayment cap that stops them typing more than they owe is silently absent. No error banner, no retry, no explanation.

**Why wrong.** `targetLoadError` and `onRetryTargets` are wired only into `PayFlowTargetCard`, which `PayFlowDetailsStageContent` renders behind `allowTargetSelection && fixedTarget == nil && form.mode == .target` — a condition no quick-pay presenter can ever satisfy. Meanwhile `PayFlowLifecycle` DOES fire the fetch for fixed-target flows (`if fixedTarget != nil || allowTargetSelection`, PayFlowLifecycle.swift:30-32), so the request is made, can fail, and its failure has nowhere to go. `PayFlowFixedTargetContextCard` is gated on `let fixedTargetOption` (PayFlowSections.swift:579), so its absence is indistinguishable from "still loading" — there is no skeleton for it either, so on the happy path it also pops in and shoves the amount field down mid-typing.

**Fix.** In `PayFlowDetailsStageContent`, replace the bare `if fixedTarget != nil, let fixedTargetOption` gate (PayFlowSections.swift:579) with a three-way branch: render the context card when the option resolved; render a redacted placeholder shaped like it while `isLoadingTargets`; and render `AppErrorBanner(message: targetLoadError, onRetry: onRetryTargets)` when the fetch failed or finished without producing the option. `targetLoadError` and `onRetryTargets` are already parameters of this view, so this is a local edit with no new files and no new plumbing. Reuse the existing `pay_no_target_items_guidance` copy for the "loaded but not found" case rather than minting a key.

> **Verifier correction:** Sound and local — `targetLoadError` and `onRetryTargets` are already parameters of `PayFlowDetailsStageContent`, so no new plumbing and no new files.

> **Verifier correction:** The three-way branch is right; the copy reuse is not. `pay_no_target_items_guidance` reads "Nothing to pay here yet. Pick another type, or switch to Everything to settle it all." (en.lproj:1209) — it names a type picker and an Everything mode that a fixed-target quick-pay sheet never renders (PayFlowSections.swift:597-611 gate both on allowTargetSelection && fixedTarget == nil), so it would tell the payer to tap controls that are not on screen. Mint a fixed-target-specific line in en/ru/uz for the loaded-but-not-found case instead.

#### [pay-flow] Every uncoded 4xx from the pay endpoints tells the payer to "check your connection" when their connection is fine

`Features/Payments/PayViewModel.swift:111`

**Impact.** Per M33/M35/M37 the backend's 422s carry no machine `code`. On this screen that means a payer whose amount is invalid, whose obligation just changed state, or whose currency isn't supported is told "Something went wrong. Check your connection and try again." / "Что-то пошло не так. Проверьте соединение…" / "Nimadir xato ketdi. Aloqani tekshirib…". They go check their Wi-Fi, come back, tap the same button, and get the same sentence. Nothing in the copy points at the amount or the item, which is where the actual problem is. This misdiagnosis lands on the app's single highest-stakes screen and on all three of its network calls: preview, execute, and the confirm/cancel/dispute mutations.

**Why wrong.** All three catch blocks call `ErrorMessageResolver.readableMessage(for:)`, which returns `fallbackMessage` = `unknown_error_message` for any payload without a `code` (ErrorMessageResolver.swift:38-41). The resolver already exposes `specificMessage(for:)` for exactly this situation — its doc comment says a screen owning better copy for its own action should use it so an unmapped code leaves the screen "free to say the more useful thing rather than being overwritten by the generic sentence" (ErrorMessageResolver.swift:58-69). Features/ContactsViewModel.swift:191 and :224 already do this. The pay flow, which needs it most, does not.

**Fix.** Switch all three catch sites (PayViewModel.swift:114, :177, :215) to `ErrorMessageResolver.specificMessage(for: error) ?? <pay-specific fallback>.localized`, exactly as ContactsViewModel.swift:224 does. Add two keys to en/ru/uz with Swift call sites in this file: `pay_preview_failed_message` (en: "We couldn't prepare this payment. Check the amount and the item you're paying, then try again.") and `pay_execute_failed_message` (en: "We couldn't record this payment. Nothing has changed yet — check the amount and try again."). Transport failures still resolve first through `specificMessage`'s `transportKey` branch, so a genuinely offline payer keeps the correct offline copy.

> **Verifier correction:** The `specificMessage(for:) ?? <screen fallback>` switch is right and matches ContactsViewModel.swift:191/224. Two corrections: (1) the fallback copy must not confidently blame the amount — the unmapped population is dominated by idempotency and permission faults, so word it as "We couldn't record this payment" without "check the amount"; (2) the higher-value half of this fix is adding the missing codes to ErrorMessageResolver's table itself (at minimum `cash_payment.confirm.expired` and `payment.amount_invalid`), which fixes the copy for every screen rather than one.

> **Verifier correction:** Fix is technically sound but rewrite the proposed copy. "Check the amount and the item you're paying" is a guess that will be wrong most times it fires, because the amount/currency/state refusals already resolve to their own mapped sentences — the fallback only ever runs for uncoded framework validation, a plain 403, or a 5xx. The pay-specific fallbacks should say the action failed and (for execute) that nothing was recorded, without naming a cause the client does not know.

#### [pay-flow] A mixed-currency bundle labels the amount field "UZS" and blocks decimal entry — reintroducing on screen the exact guess the bundle layer deliberately refuses to send

`Features/Payments/PayFlowSupport.swift:58`

**Impact.** `BundleDetailView` passes `defaultPayCurrencyCode: nil` for a bundle spanning more than one currency, on purpose — its comment (BundleDetailView.swift:117-126) explains that a guessed "UZS" would make the server FX-convert against a code nobody chose. The pay sheet then hard-codes that guess back in for display: the suffix beside the amount field reads "UZS", VoiceOver announces "Amount in UZS", and the picker's leading option reads "Default (UZS)". If the leg being settled is USD, the payer types under a soʻm label. Worse, the currency string also drives the fraction rule — `MoneyInput.sanitize` drops the decimal separator and everything behind it for a zero-decimal currency (Core/Extensions.swift:374-388) — so a payer trying to enter $12.50 physically cannot type the cents; the field rewrites it to 1250 characters-stripped as they type.

**Why wrong.** Both display resolvers end in a client-invented `?? "UZS"`: `PayFlowFormState.defaultDisplayCurrencyCode` and `PayFlowView.resolvedDefaultPayCurrencyCode` (PayFlowView.swift:215-217). The code's own comment correctly notes a guess must never reach the wire and `operationInput()` (PayFlowView.swift:313-314) honours that — but the guess still reaches the payer's eyes and, through `applyMoneyRules(to:currencyCode:)` (PayFlowInputCards.swift:260-274), their keyboard. A label the user acts on is not "only cosmetic".

**Fix.** Make the unknown case visibly unknown instead of falsely specific. Change the two resolvers to return `String?`, and in `PayFlowAmountCard` render no currency suffix when it is nil, use the existing `label_amount` alone for the accessibility label, and pass no `currencyCode` to `applyMoneyRules` — i.e. run `MoneyInput.sanitize` with the permissive two-decimal rule so cents are typeable. In `PayFlowPreferencesCard`, when the code is unknown, title the leading option with a plain `option_default` rather than `option_default_currency_resolved` (both keys already exist in en/ru/uz). This keeps every caller-known code exactly as it behaves today and only changes the mixed/unknown bundle path.

> **Verifier correction:** The proposed fix is actively unsafe and must not be applied. Returning `String?` and running `MoneyInput.sanitize` with the permissive two-decimal rule would let "12.50" be submitted for a pay amount the server interprets as UZS — the exact hundredfold overstatement the sanitizer's own comment says it was written to close (Core/Extensions.swift:374-381), and a violation of the whole-som money convention. If anything is worth changing here it is only the source-currency side of the mixed bundle, which is a separate question from the amount field's label.

> **Verifier correction:** The plumbing is understated. `MoneyInput.sanitize` has no permissive mode — its only signature takes `currencyCode: String` and branches on MoneyCodec.isZeroDecimal (Core/Extensions.swift:362-363), as does normalizedForDisplay; "pass no currencyCode" needs a new overload or an optional-code path in Core/Extensions.swift, not just a call-site change. Also, `defaultPayCurrencyCode` is a non-optional `String` on PayFlowScreen and PayFlowDetailsStageContent (PayFlowSections.swift:529-530) and PayFlowPreferencesCard (PayFlowInputCards.swift:285), so making the resolvers optional is a multi-signature change across three files.

#### [pay-flow] Picking a currency for one payment silently rewrites the payer's global default for every future payment

`Features/Payments/PayFlowLifecycle.swift:50`

**Impact.** A payer settling one USD-denominated debt switches the pay currency to USD in that sheet. That choice is persisted to `@AppStorage`, and every subsequent pay sheet that does not force a currency now opens pre-selected on USD — including soʻm debts opened weeks later. Nothing in the UI says the choice is being remembered, there is no "remember this" affordance, and there is no settings screen entry to undo it; the payer has to notice the wrong code in the picker and manually pick "Default" again. Since the picker sits third from the top in a scrolling sheet, the wrong currency is easy to miss, and the consequence is an FX-converted payment.

**Why wrong.** The lifecycle modifier treats any move away from a caller-forced default as a durable global preference. The comment correctly reasons about not persisting the forced seed, but never questions whether a per-transaction pick should be global at all. `applyInitialSelections` then reads it back for every sheet without a forced code (PayFlowSupport.swift:96-103), so a one-off decision made inside one debt becomes the app's standing default silently.

**Fix.** Either scope the persistence or disclose it. The smaller edit is to stop persisting from sheets that arrived with a caller-supplied currency at all — extend the existing guard to `guard defaultPayCurrencyCode == nil else { return }`, so only a free-form pay sheet (the pair-chat "Pay" entry, PairChatPresentations.swift:39-46) can set the standing preference and a quick-pay override stays local to that payment. If the stickiness is intended, add a footnote under the picker in `PayFlowPreferencesCard` — a new key `pay_currency_remembered_note` in en/ru/uz — so the payer knows the app is remembering it.

> **Verifier correction:** `guard defaultPayCurrencyCode == nil else { return }` is a defensible tightening but would also stop the preference from ever being learned from the sheet where users most naturally express it. If anything is done, prefer the disclosure half (a footnote under the picker) over silently narrowing an intentional preference.

> **Verifier correction:** The narrower guard is sound but has a side effect worth stating: `guard defaultPayCurrencyCode == nil else { return }` also stops the free-form pair sheet from persisting whenever that pair publishes a balances_currency_code (PairChatPresentations.swift:44 passes one), leaving almost no path that can ever set the preference. Since the key also drives CreateDebtView and the Home display currency, the honest fix is the disclosure footnote plus a way to reset it, not silent de-scoping.

#### [pay-flow] The cash-request expiry is decoded on every row and shown nowhere, while the borrow flow states its identical window as a wall-clock deadline

`Models/PayExecutionModels.swift:314`

**Impact.** A payer hands over real cash and the receipt shows the request date, a status pill, and the amount — but never a deadline. If the receiver does not confirm within the window the request expires (`CashPaymentRequestStatus.expired = 5` is a real, mapped state with its own `cash_status_expired` label), the ledger takes nothing, and the payer's cash is gone with no record. They were never told a clock was running, so they had no reason to chase the receiver. The very same app does state this for the borrow-request handover: `PairBorrowHandoverClock` computes a deadline from the handover moment and renders "The borrower has %d hours from the handover to confirm. If they don't, the request becomes disputed and no debt is recorded." Two structurally identical cash handovers, one warned about and one not.

**Why wrong.** `expiresAt` is decoded (`Models/PayExecutionModels.swift:357`) and a repo-wide grep for `.expiresAt` outside Auth returns no reader — `PayFlowExecutionResultCard.pendingCashRequestRow` (PayFlowSections.swift:401-481) renders `requestedAt`, `status`, `amount` and `shortfallAmount` only. `PayFlowCashHandoverNote`'s three steps (PayFlowReviewCards.swift:285-289) describe the sequence but state no time limit, so neither before nor after the commit is the window mentioned.

**Fix.** Render it. In `pendingCashRequestRow`, when `request.status == .pending` and `DateParser.parse(request.expiresAt)` yields a date, add a footnote line formatted with a new key `pay_cash_request_deadline` ("Confirm by %@ or this request expires and no balance changes.") in en/ru/uz, using `AppDateFormat.receipt` exactly as `PairBorrowHandoverClock.deadlineText` does (PairChatSections.swift:549-553). Add a duration-only variant to `PayFlowCashHandoverNote` as a fourth step when the deadline is not yet known, mirroring `PairBorrowHandoverClock.windowText`. Note the payload does carry `expires_at` here, so unlike the borrow flow this needs no client-side 24h assumption.

> **Verifier correction:** Sound, and better than the borrow flow's because `expires_at` is a real payload field so no 24h client assumption is needed. Keep the fourth-step duration variant secondary — the payer-facing case that matters is the deadline on the pending row itself.

> **Verifier correction:** Do not render a deadline — DateParser.parse(request.expiresAt) will always return nil so the footnote would never appear, and a duration-only fourth step in PayFlowCashHandoverNote would state a 24h window that does not exist for group cash requests, which is a new dishonesty rather than a fix. If anything changes here it is honesty in the other direction: a pending group cash request never times out, so say the receiver must confirm before anything is recorded, with no time limit implied.

#### [groups] Tapping a group balance row on Home opens the member list, not the group's money thread — a dead end for the one action the row implies

`Features/Home/HomeViewSupport.swift:80`

**Impact.** Home shows "Fam — you owe 250 000". The user taps it expecting the transactions behind that number. For a PAIR row they land in the money thread and can pay. For a GROUP row they land on GroupDetailView: a hero card, a members list, and an Add-members row (only if they own the group). There are no transactions, no Pay action, no bundles, and no link onward to the group thread — GroupDetailView has exactly one outbound navigation, and it is Add Members. The only way to act on the money is to back out, switch to the Chats tab, and find the group there. The helper is even named `chatDestination` and documented as "otherwise the scoped chat", which is what it returns for pairs and not for groups.

**Why wrong.** GroupDetailView is the group *profile*; GroupDetailChatView is the group *chat*. The pair branch returns the chat, the group branch returns the profile, so the same row type behaves differently by scope. This is the fallback destination for every group-scoped obligation without a dedicated detail screen (borrow requests, consolidations, and any row missing `source_id` — including the M23 draft case).

**Fix.** Change the group branch to `GroupDetailChatView(groupId: groupId)` so `chatDestination` returns a chat for both scopes (the group chat's own toolbar already carries a labelled `person.3.fill` link to GroupDetailView, so the profile stays one tap away). If the profile must remain reachable directly from Home, add an equivalent inbound link on GroupDetailView rather than making it the terminus — but the symmetric fix is the one-line switch change.

> **Verifier correction:** The one-line switch change is correct, but note the interaction with finding 16: GroupDetailChatView's title falls back to the literal "Group" (GroupDetailChatView.swift:69-71) while GroupDetailView consults GroupTitleCache (:55). Routing Home rows to the chat without also applying fix 16 trades a navigation dead end for a screen that opens on "Group" — land both edits together.

> **Verifier correction:** The one-line switch to `GroupDetailChatView(groupId:)` is still the more defensible default for a helper named `chatDestination`, but it is a consistency cleanup with no observable user impact today — not a fix for a live dead end. Note it would also drop the `initialTitle` hand-down, which GroupDetailChatView cannot currently use (see finding 16).

#### [groups] A member can never leave an archived group: archiving hides the entire options menu, including Leave, which the server still permits

`Features/Groups/GroupDetailChatSections.swift:45`

**Impact.** Once an owner archives a group, every member — owner included — permanently loses the Leave action. The archived group stays in their Chats list forever with no way to get rid of it. The bottom bar honestly says "Archived — read-only", but leaving is not a write to the group's ledger and the backend allows it: `LeaveGroupAction` checks membership, ACTIVE status and the owner rule, and never looks at `group.status`; `GroupPolicy::leave` likewise has no status check (verified in the live backend clone). So the app is refusing an action the server would accept, with no explanation — the menu button simply is not there.

**Why wrong.** `if !isArchived` wraps the whole `Menu`, not just the mutating entries. Add members and Archive genuinely must go when the group is archived (both are gated by `GroupPolicy::archive`, which requires status ACTIVE); Leave is in the same block only by accident of grouping.

**Fix.** Keep the `Menu` mounted unconditionally and move the archived gate inward: wrap only the Add-members `Section` and the Archive `Button` in `if !isArchived`, leaving the Leave `Button` (and its owner-blocked variant) always present. The existing `leave_group_confirm_*` and `leave_group_owner_blocked_*` copy covers both paths unchanged.

> **Verifier correction:** The structural fix is right. One addition: LeaveGroupAction calls FinancialExitGuardAction::assertUserCanLeaveGroup before flipping the row, so an un-hidden Leave can still be refused for a member with open balances. Make sure that refusal path renders the guard's DomainException code through ErrorMessageResolver rather than the generic sentence (see finding 5) — otherwise unhiding the button just moves the dead end one tap later.

> **Verifier correction:** Fix is sound. Add one thing: the leave will still 409 with `group.leave_has_open_obligations` when money is outstanding (FinancialExitGuardAction.php:20-37), so make sure the failure alert path (`performDestructiveAction` → `actionFailureMessage`) is what renders it — that code IS in the resolver table, so the refusal reads correctly and does not need new copy.

#### [groups] Searching a partial phone number always answers "No users found", which is false

`Features/Groups/AddMembersView.swift:284`

**Impact.** The screen tells the user "Type at least 3 characters to search". They type "9012" or "335 12" — a fragment of their friend's number — and get "No users found. Try another search keyword." The person absolutely exists. The live backend refuses any numeric query under 7 digits (`if (strlen($digits) < self::MIN_PHONE_DIGITS) { return $query->whereRaw('1 = 0'); }`) and returns an empty page, which is indistinguishable from a genuine miss. The app's own hint contradicts the rule it is enforcing, so the user retries variations of a query that can never succeed and concludes their friend is not on the app.

**Why wrong.** `isQueryTooShort` implements only the 3-character floor, which is the rule for *name* queries. For a digits-only term the real floor is 7 digits, and the failure is silent — the server answers 200 with an empty list, so the client renders the "no results" empty state rather than a "keep typing" state. Name searches are also prefix-only (`lower(first_name) like 'term%'`), so a mid-name fragment is likewise a guaranteed empty list that reads as "nobody by that name".

**Fix.** Add a digits-only branch to the existing state machine in AddMembersView. In `AddMembersSearchViewModel`, add `static func isNumericQuery(_:)` (all characters in the trimmed string are digits/space/+/-/parentheses) and a `minimumPhoneDigits = 7` mirroring the controller; treat a numeric query with fewer than 7 digits the same way sub-3-character queries are treated today (clear results, fire no request) and have the view render a distinct `AppEmptyState` with a new `subtitle_search_phone_min_digits` ("Enter the full phone number to find someone"). Also amend `subtitle_try_search` to name the prefix rule ("Search by the start of a name, or by full phone number."). Both strings in en/ru/uz.

> **Verifier correction:** Sound. Keep the numeric detection identical to the server's own test (strip `\D`, then compare against the string with only spaces, `+`, `-`, parentheses removed) or a term like "90-12" will be classified differently on the two sides. Do not also relax the 3-character floor — it still applies to name terms.

#### [groups] Member search silently truncates at 20 results — the match count is decoded and thrown away, and page 2 is unreachable

`Features/Groups/AddMembersView.swift:82`

**Impact.** In a country where a handful of given names cover much of the population, searching "Ali" returns the first 20 matching users ordered by user id (i.e. by signup date — effectively arbitrary to the user) and the screen says nothing about it. There is no "20 of 137", no second page, and no scroll-to-load. If the person the user wants is match 21, the app's answer is a list that looks complete and does not contain them. The user has no way to know whether to narrow the query.

**Why wrong.** The request is hardcoded to `page: 1, perPage: 20` and only `response.data` is kept. `UserListResponse` decodes a non-optional `total` (Models/User.swift:776-779) — the live controller returns it as "the number of matches, not the directory size", plus a `meta.last_page` — so the count needed to tell the truth is already in hand and is discarded on the very next line.

**Fix.** Publish the count: add `@Published private(set) var totalMatches = 0` to `AddMembersSearchViewModel`, set it from `response.total`, and when `totalMatches > users.count` render a footer row under the results card with a new `label_search_showing_count` ("Showing %1$d of %2$d matches — keep typing to narrow it down"). Cheapest honest fix; a full second page can follow later since `.users(search:page:perPage:)` already takes the page argument. Add the key to en/ru/uz (use positional `%1$d/%2$d` so ru/uz can reorder).

> **Verifier correction:** Sound and cheap. Use the positional format as stated, and gate the footer on `totalMatches > users.count` only (never render "20 of 20"). Since `total` is non-optional in the decoder, do not assume it can be absent — if a deployment ever omits it the decode fails before this code runs, which is a separate concern.

#### [groups] Selections made under an earlier query become invisible and unremovable, and their failure lines lose the person's name

`Features/Groups/AddMembersView.swift:464`

**Impact.** The picker keeps selections across searches (it must — you find people one name at a time), but it shows nothing for the ones no longer in the current result list. After searching three names the button reads "Add 3 members" while a single row is on screen and the "3 selected" pill is the only trace. A mis-tap cannot be undone without remembering and retyping that person's name. Worse, if the batch refuses one of those off-screen people, the alert prints a bare "They're already a member of this group" with no name attached, because the name lookup only knows the *current* query's results — the code's own comment calls a nameless reason "unactionable in a batch of five".

**Why wrong.** `results` is `searchViewModel.users`, i.e. strictly the latest query, while `selectedUserIds` persists across queries. `namesById` is therefore built from a set that no longer contains the earlier picks, and the `groupViewModel.members` second pass cannot help — a person being *added* is by definition not yet a member.

**Fix.** Keep a `@State private var selectedUsers: [Int: User] = [:]` alongside `selectedUserIds` (populate/remove it in the row Button at lines 309-318). Use it for two things: (1) render a horizontally scrolling row of removable selection chips above the results card whenever it is non-empty, so every pending pick stays visible and one tap deselects it; (2) seed `namesById` from it in `failureMessage` before falling back to `results`/`members`, so every refused row is named. Both are additions inside this file — no new types, no new strings (chips carry the person's name).

> **Verifier correction:** Both edits are sound, but the naming half is narrower than stated: the second pass over groupViewModel.members DOES resolve the most common refusal, group.member_already_exists, because such a person has a members row — and in fact those users are disabled and subtracted by addableSelectedUserIds (:151-153, :328), so they are rarely even submitted. The genuinely nameless failures are codes like user-not-found/not-active. Keep the selectedUsers map (the chips are the real fix); frame the namesById seeding as covering the residual codes rather than "every refused row".

> **Verifier correction:** Sound; both parts live inside AddMembersView with no new files or strings. Make sure the chip row also feeds `addableSelectedUserIds` correctly — chips must exclude anyone in `existingMemberIds`, otherwise the visible chip count and the CTA count disagree, which is the same class of contradiction the finding is complaining about.

#### [groups] A partially successful add is announced under the title "That didn't go through"

`Features/Groups/AddMembersView.swift:375`

**Impact.** The user selects five people; three are added and two are refused. The alert that appears is headed "That didn't go through" and lists only the two refusals. Nothing says three people DID join. Acknowledging it then dismisses the picker back into a group that silently gained three members — so the headline and the outcome contradict each other, and the user is left unsure whether to redo the whole batch (which would only earn "already a member" for the three who landed).

**Why wrong.** `action_failed_title` ("That didn't go through") is a single hardcoded alert title used for both the total-failure branch (`finishesFlow: false`) and the partial-success branch (`finishesFlow: true`), even though the view model already distinguishes them precisely — `addMembers` returns true only when somebody actually joined, and `lastAddMemberFailures` carries the rest.

**Fix.** Give `AddMembersOutcome` a `title: String` (it already carries `finishesFlow`, so the branch exists). Use `action_failed_title` for the total failure and a new `add_members_partial_title` ("Some people couldn't be added") for the partial case, and prefix the partial message with a new `add_members_partial_summary` line ("%d added.") built from `response.data.added.count` — surface that count by publishing it from `GroupDetailViewModel.addMembers` the same way `lastAddMemberFailures` is. Two new keys in en/ru/uz.

> **Verifier correction:** Sound. Note the added count is not currently published — GroupDetailViewModel.swift:75 computes `addedCount` locally and discards it — so the summary line requires adding a `lastAddedMemberCount` alongside lastAddMemberFailures (set at :81, reset at :66), exactly as the proposal implies but the file does not yet provide.

> **Verifier correction:** Sound in shape. Prefer plural-correct copy for the added count — the repo already routes counted member copy through Localizable.stringsdict via `GroupCountCopy` (that is exactly what the orphan `*_add_members_count` keys in finding 18 are a trap for), so a raw `"%d added."` in Localizable.strings would reintroduce the "1 Members" class of bug in ru/uz.

#### [groups] The create-group sheet stays at the medium detent when it pushes the member picker, squeezing search + results + CTA into half a screen with the keyboard up

`Features/Groups/CreateGroupView.swift:206`

**Impact.** Creating a group leads straight into Add Members — the primary onboarding path for the whole feature. But that push happens inside a sheet pinned at `.medium`, so the picker gets roughly half the screen, minus a search field, minus the "already in group / selected" strip, minus a pinned bottom button, minus the keyboard the search field raises. What is left for the actual list of people is a sliver of one or two rows. Under larger Dynamic Type sizes it is effectively nothing. The user must discover they can drag the sheet up, and the code comment ("can grow to large as ... the member picker is pushed on") describes an automatic behaviour that does not exist — nothing ever changes the detent.

**Why wrong.** `presentationDetents([.medium, .large])` without a `selection:` binding opens at the first detent and gives the code no way to promote it; only the user's drag can. The screen that is presented at that detent is a two-field form, but the destination it pushes is a search-and-select list that needs full height.

**Fix.** Add `@State private var detent: PresentationDetent = .medium`, bind it (`.presentationDetents([.medium, .large], selection: $detent)`), and set `detent = .large` in the same block that sets `showAddMembers = true` after a successful create (line 147-148). The form keeps its compact opening; the picker gets the whole sheet.

> **Verifier correction:** Sound. Also update the stale comment at :203-205 so it describes the binding rather than an automatic behaviour, and consider promoting on `showAddMembers` becoming true rather than only in the create-success block, so any future entry into the picker gets the full sheet.

#### [groups] The member picker prints full phone numbers of arbitrary app users, not just the searcher's contacts

`Features/Groups/AddMembersView.swift:320`

**Impact.** The live `/users` search is no longer scoped to mutual contacts — it matches any ACTIVE user by name prefix or by phone. The picker renders each hit as name + full phone number, so anyone can type common name prefixes and read complete phone numbers of strangers off the screen, three-second scroll at a time. For the person being listed this is their number handed to someone they have never met, from inside an app they joined to track debts with friends.

**Why wrong.** The phone is shown here to disambiguate two people with the same name, which needs only a few digits, not the whole number. The row prints `user.phone` verbatim with no masking and no notion of whether this user is known to the searcher.

**Fix.** Mask by default in the picker: add a small helper (e.g. `PhoneDisplay.masked(_:)` next to the existing formatting helpers) that keeps the country prefix and the last two digits — `+998 ** *** ** 34` — and pass that as `handle`. Show the unmasked number only when the user is already in the local contacts set. Disambiguation survives; harvesting does not. Escalate to the backend team separately if the un-scoped directory search was not intentional.

> **Verifier correction:** The masking idea is right; the gating half is not implementable as written — AddMembersView has no contacts source in scope (no ContactsViewModel, no contact set is injected; the file's only view models are GroupDetailViewModel and AddMembersSearchViewModel), so "show the unmasked number only when the user is already in the local contacts set" would require wiring a new dependency into this screen. Mask unconditionally in the picker instead, and keep enough tail digits to disambiguate two same-name people (last 4 rather than last 2, since 998-prefixed local numbers share long runs). Put the helper inside an existing file per the repo's no-new-files rule.

> **Verifier correction:** Do not mask in the client. The actionable item is the backend ask the finding itself raises: scope `/users` search to contacts/mutuals, or return a server-masked handle. If anything ships in this repo, it should be reducing exposure by *not* rendering a phone for rows the searcher has no relationship with — and even that needs a contacts signal the picker does not have today.

#### [groups] Archiving is confirmed without warning about open money, and an archived group hides the Pay action while the debts stay live

`Features/Groups/GroupDetailChatView.swift:158`

**Impact.** An owner can archive a group that still has unsettled debts — the confirmation says only "The group becomes read-only for everyone. This can't be undone from the app." It does not mention that money is still outstanding. Afterwards every member's action bar is replaced by the "Archived — read-only" label, so the in-group Pay entry point is gone for an obligation that is still payable (and still shown as owed in the bubbles above). The debt has not gone away; only the obvious way to settle it inside its own context has. The user must find the same obligation on Home to pay it, with nothing on the archived screen saying so.

**Why wrong.** Archiving is presented as a read-only switch, but paying an existing obligation is not a group mutation — it goes through `/pay` against the obligation, which archiving does not close. `snapshot.openDebtsCount` is already computed on the profile side, so the count needed for a real warning is one line away.

**Fix.** Two small edits in this file. (1) In `destructiveDialogMessage(for: .archive)`, append a new `archive_group_open_money_warning` ("%d amounts are still open. Archiving doesn't settle them.") when `MoneyChatContextMetricsSupport.openDebtCount(viewModel.debts) > 0`. (2) In the archived bottom bar, keep a single Pay action beside the read-only label when the user still has a payable target (`payViewModel.targetOptions` non-empty), or, if paying an archived group must stay blocked, extend `archived_read_only` to say where to settle instead ("Archived — settle any open amounts from Home"). One new key in en/ru/uz.

> **Verifier correction:** Sound. Raised from low: an irreversible, owner-initiated action silently removes the in-context settle path for live money, and the confirmation omits the one fact that would change the decision. Prefer the first half of the fix (warn with the open count) as the must-do; if the second half keeps Pay in the archived bar, make sure it is gated on payViewModel.targetOptions being non-empty so an archived, fully-settled group does not sprout a Pay button that 409s.

> **Verifier correction:** Both parts are valid, and I can confirm part (2) is server-legal: `PreviewPayAction` authorizes group scope with `Gate::authorize('view', $group)` (PreviewPayAction.php:119-123) and `GroupPolicy::view` tests ACTIVE membership only, with no group-status check — so paying inside an archived group is accepted and a Pay button there would not manufacture a failing tap. If you would rather not reopen an action bar on a read-only screen, the copy-only variant ("Archived — settle any open amounts from Home") is sufficient and cheaper.

#### [activity-feed] The ledger is silently cut off at 100 rows and the summary chips then claim to be complete

`Features/Activity/ActivityView.swift:22`

**Impact.** A user with more than 100 open obligations sees exactly 100, with no indication that anything is missing — no "+" on the count, no notice, no Load more. The chips print a confident "100 / 100 / 0" as a finished total. The screen's own design goes to real trouble to be honest about incompleteness (an em-dash while unknown, a "100+" form while pages remain) and that entire mechanism is defeated at precisely the point where the truncation happens. Every downstream number inherits the lie, including the CSV export, which drains "all" pages and writes a file the code calls the whole ledger.

**Why wrong.** wepay `ListCurrentUserBalanceItemsAction.php:117-119` applies `->limit($limit)` with `$limit = min($filters['limit'] ?? 100, 200)` and then reports `'items_count' => count($items)` — the count AFTER the cut. The client feeds that into `PaginationSupport.resolveHasMoreForBalances`, whose `if let totalCount, totalCount >= 0 { return loadedCount < totalCount }` evaluates `100 < 100` → false. So `hasMoreByType` goes false on the very first page, `hasMorePages` is false, `isComplete` is true, `displayText` drops the "+", and the `ActivityFilteredGapCard` / `ActivityLoadingRow` / `activity_load_more` load-more paths become unreachable copy. `page`/`per_page` are ignored by the endpoint (it reads `limit`), so pagination in this view model does nothing at all.

**Fix.** Treat a full-cap page as evidence of truncation rather than of completeness. In `ActivityViewModel.applyPage`, after computing `hasMore`, add: if `requestedPage == 1 && incomingItems.count >= 100` (name it `serverHardRowCap`), force `hasMore = false` but set a new `@Published private(set) var isTruncated = true`. Thread that into `ActivitySummaryCounts.make(isComplete: !hasMorePages && !isTruncated)` so the chips keep the "100+" form the type already knows how to render, and show a one-line footnote under the list using the same caption treatment as `ActivityPendingCashSection.notice`. One new string key in en/uz (and ru) is needed for that footnote; nothing else changes. Separately, since paging is inert, `APIEndpoints.meBalances` should send `limit` (which the server reads) instead of only `page`/`per_page`.

> **Verifier correction:** Severity is inflated: the truncation is invisible and harmless below 100 open obligations (hasMore correctly goes false because all rows really are loaded), so only a user with 100+ simultaneously-open obligations is misinformed — rare for a personal P2P ledger. The fix is otherwise sound, with one correction: the cap constant must be 100 (the server's `$filters['limit'] ?? 100` default), NOT `pageSize`, which is 20 here (ActivityViewModel.swift:28) and is never honoured by the endpoint. And since `limit` is what the server reads, sending it (capped at 200) is the higher-value half of the fix — it should come first, not "separately".

> **Verifier correction:** Sound in shape, two corrections. (1) Do not hardcode 100 — the ceiling is whatever limit the request carried, defaulting to 100 and capped at 200; send limit explicitly from APIEndpoints.meBalances and compare incomingItems.count against the value actually requested, or the constant desyncs the day the client raises it. (2) isTruncated must be cleared in resetPagination(), or a refresh that drops below the cap leaves the footnote and the "+" form standing forever. The new footnote key needs en, uz and ru plus a Swift call site.

#### [activity-feed] The Activity tab badge is structurally always zero while the card underneath it lists pending handovers

`App/AppState.swift:429`

**Impact.** The Activity tab can show a card headed "Cash confirmation pending" with three live rows, while the tab bar badge above it reads nothing. A user who backgrounds the app has no signal that a cash handover is waiting; a user looking at the tab bar is told there is nothing to do while the screen one tap away says there is. For an action with money and a confirmation deadline behind it, a badge that cannot count is worse than no badge.

**Why wrong.** `locallyKnownPendingCashPaymentRequests` filters `receiverId == userId`, but the only thing that ever populates `adoptedCashPaymentRequests` is the `.cashPaymentRequestsCreated` broadcast, posted from `PayViewModel.swift:153-158` out of the caller's own `POST /pay` response — where the current user is by definition the *payer*, never the receiver. So the filter can never match and `pendingCashPaymentRequestCount` is permanently 0. Meanwhile `ActivityViewModel.adoptCashPaymentRequests` keeps every non-terminal request regardless of side (`filter(Self.isAwaitingResolution)`), so the card does show the payer's outgoing rows. The ActivityViewModel doc comment at line 296-299 states the intent — "the tab badge and this list are one set seen twice rather than two caches" — and the two are filtered on opposite sides of the same handover.

**Fix.** Count what the card can actually show. Change the filter to count rows on which *this* user has an action available, reusing the predicate the row buttons already use: `adoptedCashPaymentRequests.filter { !CashPaymentRequestActionSupport.availableActions(for: $0, currentUserId: userId).isEmpty }`. That yields the payer's cancellable outgoing rows today and will automatically pick up receiver-side rows the day a listing route ships, with no second edit. Keep the `.pending` status implicitly — `availableActions` already returns `[]` for every terminal state (PayFlowComponentSupport.swift:117-118).

> **Verifier correction:** Severity is inflated: because of backend gap B4 (no list route) the receiver's device is never told the request exists at all, so a zero badge is not hiding a receiver-side action item that the app otherwise knows about — the contradiction is between the badge and the *payer's own* card. The proposed fix also silently reverses a documented product decision: AppState.swift:424-425 states "Receiver-only: the payer's own outgoing requests are not an action item for them", and switching to `availableActions(...).isEmpty` would badge the payer for a handover they themselves just initiated, and light up HomeView's banner too. Either make that reversal explicit, or take the honest alternative — drop the badge until a listing route exists — rather than presenting it as a neutral wiring fix. (The mechanical claim about `availableActions` is correct: PayFlowComponentSupport.swift:109-128 returns [] for every terminal status and .cancel for the payer.)

> **Verifier correction:** The proposed availableActions-based filter would badge the tab bar "1" the moment you finish paying cash — nagging you about your own outgoing payment until relaunch — and would simultaneously unhide the Home pending-cash card (HomeView.swift:139-147) for the payer, a bigger visible regression than the silent badge. If anything is worth doing, do the opposite: keep receiver-only badge semantics and make ActivityPendingCashSection's heading say what it actually lists on the payer's device, so card and badge stop appearing to describe the same set. Copy change needs en/uz/ru parity.

#### [activity-feed] The Activity empty state pushes a second copy of the Chats tab inside the Activity tab

`Features/Activity/ActivityViewSections.swift:902`

**Impact.** Tapping "Go to chats" from the empty Activity screen pushes a Chats list onto the Activity navigation stack: the tab bar still highlights Activity, a back button appears above a screen that is supposed to be a tab root, and the user now has two live Chats lists with independent scroll positions, refresh state and unread badges. Opening a chat from there buries them two levels deep in the wrong tab, and the Chats tab they eventually switch to shows none of it.

**Why wrong.** MainTabView.swift:5-9 documents this exact hazard and ships `MainTabRouter` through `@Environment(\.mainTabRouter)` specifically to prevent it — "otherwise it can only push a second copy of that tab's root onto its own stack — which leaves two live instances with independent scroll position, refresh state and badges, and a back button that contradicts the highlighted tab." HomeViewSections.swift:169 and :347 use the router correctly (`mainTabRouter?.select(.activity)`). This is the only remaining site in the app that pushes `ChatsView()` outside MainTabView.

**Fix.** Replace the `@State private var showsChats` + `navigationDestination` pair with the router, exactly as Home does: add `@Environment(\.mainTabRouter) private var mainTabRouter` to `ActivityEmptyState` and make the action `{ mainTabRouter?.select(.chat) }`. The environment value degrades to a no-op outside the tab shell (previews, the DEBUG catalog), so nothing else needs guarding. The `activity_empty_go_to_chats` string stays as-is.

> **Verifier correction:** Sound as written. @Environment(\.mainTabRouter) must be read in ActivityEmptyState itself; the value is injected on MainTabView's TabView so it reaches this view, and it degrades to nil (no-op) in previews and the DEBUG catalog. activity_empty_go_to_chats stays as-is.

#### [activity-feed] Activity rows drop the due date and overdue bucket the same balance row carries and Home renders

`Features/Activity/ActivityViewSupport.swift:168`

**Impact.** The screen whose filter chips exist to answer "which of these should I settle first?" is the one screen that will not say which of them is three months late. The exact same `MeBalanceItem` shown on Home carries "Due: 12 Aug 2026" and a red overdue pill; move to the Activity tab and both vanish. A user comparing the two surfaces sees the same debt with materially different urgency, and the newly-decoded `due_date` / `overdue` fields — added specifically so this feed could answer that question — reach the row and are thrown away.

**Why wrong.** `ActivityItemPresentationSupport.make` builds title, subtitle, detail and progress from the item and reads neither `item.dueDate` nor `item.overdue`, even though `MeBalanceItem` decodes both (MeBalanceItem.swift:27, :40) and the doc comment on `overdue` states the whole point of decoding it was "the one screen that exists to answer 'which of these should I settle first?' could not say which of them was three months late". `BalanceListRowSupport.makePresentation` uses both (`dueDateLabel: dueDateLabel(for: item)`, `overdue: overduePresentation(for: item, cardState:)`, lines 118-119) via the shared `ObligationOverduePresentation`, which is already used by the debt, expense and pay-picker screens. Activity is the only money surface left out.

**Fix.** Add two fields to `ActivityItemPresentation` — `dueDateLabel: String?` and `overdue: ObligationOverduePresentation?` — populate them in `make` from `item?.dueDate` and `ObligationOverduePresentation.make(from: item?.overdue)`, and render them in `ActivityRowCard` alongside the existing `detail`/`progress` lines using the same pill treatment ExpenseDetailView.swift:349 already uses. Both types and all their copy already exist; this is a wiring change inside two existing files with no new strings and no new .swift file.

> **Verifier correction:** Sound as written. Worth noting the same omission hits HomeRecentActivityRow (HomeViewSections.swift:646-694), which builds its row from the identical `ActivityItemPresentationSupport.make` — so adding the two fields to the presentation type fixes both surfaces at once, and the render change is needed in ActivityRowCard and HomeRecentActivityRow if the two are to keep matching (they are explicitly built to match, per the comment at HomeViewSections.swift:657-660).

> **Verifier correction:** Sound. Two notes: ActivityRowCard already stacks title/subtitle/detail/progress/timestamp in one VStack and rows get tall at large Dynamic Type — add due date and overdue as one line, not two, and check at AX5. And never surface the overdue block's English label; build from the bucket token through ObligationOverduePresentation, which exists for exactly that reason.

#### [activity-feed] VoiceOver reads Activity amounts as two separate numbers, using the very format the codebase documents as wrong for accessibility labels

`Features/Activity/ActivityViewSections.swift:1050`

**Impact.** A VoiceOver user hears the "Pay Now" button as "Pay Now, Rent, minus fifty, zero zero zero soʻm" instead of "minus fifty thousand soʻm", and the same fracture on every row summary. On the one button in this screen that spends money, the amount is spoken as two unrelated numbers — which is not just awkward, it is ambiguous about the sum being authorized.

**Why wrong.** `MoneyCodec.currencyString` pins ASCII-space grouping for visual consistency, and `MoneyCodec.voiceOverAmountString` exists precisely to undo that for spoken output — its doc comment states "VoiceOver reads '12 000' with a plain space as two separate numbers; the locale default keeps it a single spoken value. For accessibilityLabels only" (Extensions.swift:238-245). Only HomeView.swift:48 and HomeViewSections.swift:795 use it. Both of Activity's amount-bearing accessibility labels — the Pay Now button label and `rowAccessibilityLabel` at line 1094 — pass `formatAmountString`, the visible ASCII-spaced form. `ActivityPendingCashRow`'s amount has the same problem via `PayFlowComponentSupport.cashRequestAmountText`.

**Fix.** Add a sibling to `formatAmountString` in `ActivityRowCard` — `private func spokenAmountString(_ amount: String) -> String` with the identical body but calling `MoneyCodec.voiceOverAmountString(fromMinorUnits:code:)` — and use it in the Pay Now `accessibilityLabel` and in `rowAccessibilityLabel`, leaving every visible `Text` on `formatAmountString`. Do the same for `ActivityPendingCashRow` by giving its amount `Text` an explicit `.accessibilityLabel` built from `MoneyCodec.voiceOverAmountString`. No new strings, no new files.

> **Verifier correction:** Sound. Also fix ActivitySettledCashCard, which feeds PayFlowComponentSupport.cashRequestAmountText into user-facing copy after a confirmed handover (ActivityView.swift:312-315) — same ASCII-space source. No new strings, no new files.

#### [activity-feed] The exported CSV's Date column is the moment of export, repeated on every row

`Features/Activity/ActivityViewSupport.swift:389`

**Impact.** The user taps Export, shares the file, opens it in Excel — and every row carries the identical timestamp of the moment they pressed the button, under a column header that says "Date". A CSV is the artifact people keep, forward and cite in a disagreement about who owed what when; this one silently asserts that every debt in the ledger was created at the same second on the day it was exported. Unlike the on-screen version, the file outlives the session and travels to people who cannot see where the number came from.

**Why wrong.** The row builder writes `obligation.createdAt` directly, which is the synthesized `fallbackDateString` from `ObligationProjectionSupport` for every row, since `/me/balances` never sends `created_at`. The export path is otherwise carefully built — BOM for Excel, CRLF per RFC 4180, formula-injection escaping, wire-format decimal amounts — which makes the one fabricated column read as authoritative rather than as a placeholder.

**Fix.** Write the date only when it is real. Change the field to `item?.createdAt ?? ""` — an empty cell in a spreadsheet reads as "not recorded", which is exactly true, whereas a wrong timestamp reads as a fact. Once the server does send `created_at`, that same expression starts producing real values with no further edit. If a column with nothing in it is unacceptable, drop `activity_export_column_date` from `headerFields` and the field from the row until the data exists — and add the obligation's `due_date`, which the item genuinely carries, in its place.

> **Verifier correction:** `item?.createdAt ?? ""` is correct and is the right shape for the day the server does send it. Note the dependency: if finding 1's fix lands (Obligation.createdAt becomes ""), this column is already empty and the edit is redundant — so land one of the two, not both blindly. The suggested substitute column (`due_date`) is genuinely available on the item and is a better use of the slot.

> **Verifier correction:** item?.createdAt ?? "" is the right expression, but note the column would then be empty for every row today, not occasionally — so prefer the finding's own alternative: drop activity_export_column_date from headerFields and the field from the row, and put item?.dueDate there instead, which the item genuinely carries (MeBalanceItem.swift:39; server ListCurrentUserBalanceItemsAction.php:202). Whichever is chosen, header and row must change together or every column after it shifts by one.

#### [debt-direction] Debt detail's obligations list drops creditor/debtor and renders both legs as anonymous "Debt 1" / "Debt 2" inside a screen titled "Debt Details"

`Features/Debts/DebtDetailSupport.swift:256`

**Impact.** On a REPAY_EXACT debt the user scrolls past the (reversed) direction line to a section headed "Долги" / "Qarzlar" ("Debts") containing "Долг 1 — Погашено — 0 из 100 000" and "Долг 2 — Открыто — 100 000 из 100 000". Two rows, identical money, no names, no arrows, no indication that row 2 runs the opposite way from row 1. This is the one place on the screen that could answer "who owes whom right now" from authoritative data, and it answers with an ordinal. It also reads as if a single debt contains several other debts, since the screen title is "Сведения о долге" and the section is "Долги".

**Why wrong.** `ObligationSnapshot` decodes `creditorId`, `debtorId`, `fromUserId` and `toUserId` (Models/Obligation.swift:228-231) and the backend populates `creditor_id`/`debtor_id` on every row in both Show actions — but `DebtDetailObligationPresentation.init` keeps only id, status and two money strings, and the row view (DebtDetailSections.swift:505) labels it `String(format: "obligation_index".localized, sequence)`, whose value is literally "Debt %d" / "Долг %d" / "%d-qarz".

**Fix.** Pass `currentUserId` and a `[Int: String]` name lookup (the snapshot already receives `currentUserId`, and `debt.participants` carries `full_name`) into `DebtDetailObligationPresentation.init`, and add a `partiesText: String` field resolved from `obligation.debtorId`/`creditorId` — "Siz → Aziza" / "Aziza → Siz" via a new key `obligation_parties` = "%1$@ → %2$@" (identical in all three languages), substituting the existing `"you".localized` for the current user. Render it in place of the ordinal at DebtDetailSections.swift:505 and drop `obligation_index` from that row. Also change the VALUES of `obligations` and `obligation_index` so a sub-section of a debt screen is not itself called "Debts" (e.g. `obligations` → "Toʻlov majburiyatlari" / "Обязательства по оплате" / "Payment obligations").

> **Verifier correction:** The name lookup as proposed will not resolve. `debt.participants` contains only the debtor side — ShowDebtAction.php and ShowPairDebtController.php both build `participants` from `$debt->participants` (the people who owe), and the creditor/recipient is never in that array — so a `[Int: String]` built from participants cannot name the creditor on a collect leg and would render "Siz → " with a blank. Either (a) render the pair viewer-relatively, which is always derivable: "You owe" when `debtorId == currentUserId`, "Owed to you" when `creditorId == currentUserId`, and a neutral label otherwise; or (b) fall back to the pair partner name / `"member".localized` for any id absent from the lookup. The `obligations`/`obligation_index` value rewrites are sound and are values-only, so no key-parity change.

> **Verifier correction:** Fix is sound and convention-safe (one new key added to all three .lproj, referenced immediately; name lookup threaded into an existing initializer in an existing file). Two notes: (1) `obligation_parties` as '%1$@ → %2$@' is fine in all three languages, but the arrow must NOT be the only carrier of meaning for VoiceOver — give the row an accessibilityLabel that spells the relation in words, or the screen loses the fact entirely for the users who most need it stated. (2) Do not 'drop obligation_index from that row' and leave the key defined-but-unreferenced — the repo has shipped orphan keys before; either keep it as the row's accessibility fallback or delete it from all three files in the same edit.

#### [debt-direction] Debt detail hides per-participant acceptance status, so "Partially accepted" names no one to chase — while the expense twin shows it

`Features/Debts/DebtDetailSupport.swift:226`

**Impact.** A group debt sits in status "Частично принято" / "Qisman qabul qilingan". The creator opens it, sees the status pill and a Participants list of five names with amounts — and nothing that says which two accepted, which rejected, and which have not answered. There is no other surface that carries this. The user's only next action (message the person who is holding it up) is impossible from the screen that reports the blockage.

**Why wrong.** `DebtParticipant.status` is decoded (Models/Obligation.swift:216) and the server sends both `status` and `status_label` for every participant on both Show endpoints, but `DebtDetailParticipantPresentation` has no status field at all, and unlike its sibling `ExpenseParticipantStatus`, the debt-side `ParticipantStatus` enum (Models/Obligation.swift:299) has no `title` property, so nothing in the app can render it. The expense screen already does this and its own code comment states the principle being violated here: "Knowing the expense is 'partially accepted' is useless without knowing whom to chase" (ExpenseDetailView.swift:667-669).

**Fix.** Add `var title: String` to `ParticipantStatus` in Models/Obligation.swift reusing the existing `participant_status_pending` / `_accepted` / `_rejected` keys (already present in en, ru and uz) plus one new key `participant_status_fulfilled` for the fourth case, added to all three .lproj files. Add `statusText: String` and `isRejected: Bool` to `DebtDetailParticipantPresentation`, and render them in `DebtDetailParticipantRow` (DebtDetailSections.swift:439) as a caption under the name, tinted `AppColors.error` only for rejected — byte-for-byte the treatment ExpenseDetailView.swift:670-676 already ships, so the two detail screens stop disagreeing.

> **Verifier correction:** Sound and repo-compliant (ParticipantStatus lives in the existing Models/Obligation.swift, so no pbxproj surgery). One addition: the new `participant_status_fulfilled` key must go into en, ru and uz and be referenced by the new `title` switch in the same change — a key added without the switch case is exactly the orphan pattern the conventions warn about.

> **Verifier correction:** Fix is sound. One correction: `fulfilled` (rawValue 2) already exists in the enum, so the new `participant_status_fulfilled` key is required in all three files as stated — but check the backend's status_label for that case before inventing copy, because ShowPairDebtController already ships a server-rendered `status_label` and two different words for the same state across screens is the disagreement this finding is trying to end. Prefer the server label as a fallback only; the localized key must lead, since errors and states are resolved off machine values here, never off server prose.

#### [debt-direction] Pair debt amount field has none of the currency sanitization its group sibling runs: a fractional UZS amount is accepted, and a too-long entry says "Enter an amount" over a full field

`Features/Pairs/CreatePairDebtView.swift:100`

**Impact.** Two concrete failures. (1) The `.decimalPad` offers a separator, so a user types "500 000.50" for a UZS debt; the form validates it, the CTA enables, they submit, and only after a network round trip do they get "Bu valyutada kasr qism ishlatilmaydi" — a refusal the identical group-debt form prevents before the tap. (2) A user who fat-fingers 15+ digits pushes the value past MAX_MINOR; `amountMinor` returns nil, `isFormValid` goes false, and the disabled-CTA reason reads "Введите сумму, чтобы продолжить" ("Enter an amount to continue") while the field is visibly full of digits — the app tells them to enter something they just entered. (3) Nothing groups the digits, so a UZS amount renders "500000000" while every other money field in the app renders "500 000 000".

**Why wrong.** `pairDraftField` builds a bare TextField with only `.keyboardType(keyboard)` — no `.onChange` running `MoneyInput.normalizedForDisplay`, which the group hero (`CreateDebtAmountHero`, CreateDebtFormComponents.swift:155-178) runs on both the text and the currency code, and whose own doc comment says it is "the one pass every amount field runs". The pair form also has a currency picker under More Options, so the stale-fraction-after-currency-switch case the group form explicitly guards against is reachable here too.

**Fix.** In `pairDraftField` (CreatePairDebtView.swift:424), gate on `showCurrency` and attach the same three modifiers the group hero uses: `.onChange(of: text.wrappedValue) { text.wrappedValue = MoneyInput.normalizedForDisplay($0, currencyCode: draft.currencyCode) }`, `.onChange(of: draft.currencyCode) { text.wrappedValue = MoneyInput.normalizedForDisplay(text.wrappedValue, currencyCode: $0) }` and an `.onAppear` running the same pass. That single change kills the fractional-UZS 422, clamps to the domain ceiling so the "Enter an amount" contradiction cannot occur, and adds the app-standard thousands grouping — no new files, no new strings.

> **Verifier correction:** Sound. Two notes: gate the modifiers on `showCurrency` as proposed so the title/period fields are never sanitized, and expect the fractional-UZS symptom to surface today as the generic connection error rather than the fraction copy — `error_code_amount_sub_unit_not_allowed` is mapped in ErrorMessageResolver.swift:332-333 but the 422 that carries it has no `code` per the contract sweep, which makes the current behaviour worse than the finding describes, not better.

> **Verifier correction:** Fix is sound and is the right shape (three modifiers, existing file, no new strings, no pbxproj). Two adjustments: (1) gate on `showCurrency` as proposed but guard the write with `if normalized != wrapped` exactly as the group hero does (CreateDebtFormComponents.swift:159-162) — an unconditional assignment inside .onChange on a Binding can bounce the caret to the end mid-typing, which is a worse regression than the bug being fixed; (2) `MoneyInput.normalizedForDisplay` clamps to the domain ceiling, which kills the 'Enter an amount' contradiction by truncation — confirm that is the desired behaviour rather than surfacing 'amount too large', because silently rewriting a user's digits in a money field needs to be a deliberate choice, and the group form already made it.

#### [debt-direction] A failed pull-to-refresh on the debt detail screen is completely silent

`Features/Debts/DebtsViewModel.swift:49`

**Impact.** The user opens a debt, pulls to refresh to check whether their counterparty has accepted or paid, the request fails (offline, 500, expired scope). The spinner retracts and absolutely nothing changes: no banner, no toast, no stale-data marker. They read amounts and a status that may be minutes or days old and believe they just confirmed them. On a screen whose whole job is reporting money state, a silently-failed refresh is a trust failure.

**Why wrong.** `fetchDebtDetails` stores the message on `errorMessage`, but `DebtDetailView` only ever renders `AppErrorBanner(message: viewModel.errorMessage ?? ...)` in the terminal `else` branch, which is unreachable once `selectedDebt` is non-nil (DebtDetailView.swift:37 `} else if let snapshot {`). `fetchDebtDetails` also never clears `errorMessage` on success, so the value can be stale by the time anything does read it.

**Fix.** Clear `errorMessage = nil` at the top of `fetchDebtDetails` and set it only on failure (matching `fetchDebts`, DebtsViewModel.swift:24). Then in `DebtDetailView`, inside the `else if let snapshot` branch, add a `.safeAreaInset(edge: .top)` (or a row at the head of `DebtDetailContent`) that renders `AppErrorBanner(message:)` with a retry closure whenever `viewModel.errorMessage != nil` — the same component and retry affordance already used in the empty branch, so a refresh that failed over existing content is reported in place instead of vanishing.

> **Verifier correction:** Sound. Add one more site while in the file: `deleteDraftDebt` (DebtsViewModel.swift:229-232) also fails to clear `errorMessage` on entry, so a stale refresh error can be surfaced verbatim as the reason a delete failed via DebtDetailView.swift:202-203. Also clear `errorMessage` on the success path of fetchDebtDetails, not only at entry, so the in-place banner disappears once a retry succeeds.

> **Verifier correction:** The `errorMessage = nil` at the top of fetchDebtDetails is correct and worth doing on its own (it matches fetchDebts, DebtsViewModel.swift:24). The banner half needs tightening: a .safeAreaInset(edge: .top) banner would collide with the existing .safeAreaInset(edge: .bottom) action bar's layout budget on small devices and would sit above the navigation content on every failed pull. Prefer an inline row at the head of DebtDetailContent, or reuse the screen's existing failure channel — `actionFailureMessage` (DebtDetailView.swift:13) already exists for action failures and presenting refresh failures through the same affordance keeps one error grammar on the screen instead of two.

#### [debt-direction] The collect-vs-repay decision — whether the money ever has to come back — is hidden inside a collapsed disclosure on both create forms

`Features/Debts/CreateDebtSections.swift:124`

**Impact.** `DebtMode` is the difference between "this is a gift/collection, nothing comes back" (COLLECT_ONLY) and "the exact amount must be returned, with a legally-framed acceptance document" (REPAY_EXACT). Both forms default to REPAY_EXACT and bury the picker behind a collapsed "More options" row, so a user recording a to'yona contribution or a shared purchase silently creates a binding return obligation and never reads the one sentence that would have told them ("Qarzdor aynan shu summani qaytaradi va qarz toʻliq yopilgunga qadar har bir toʻlov tasdiqlanadi"). The choice is at least as consequential as direction, which the same form treats as an always-visible, explained, up-front decision.

**Why wrong.** The design comment at CreateDebtSections.swift:129-131 calls mode "a genuine secondary choice", but the mode determines whether a reverse obligation is ever created at all (`AllocateObligationPaymentCoreAction` gates the repay claim on `mode === REPAY_EXACT`) and it is the sole reason the who-owes-whom line is suppressed elsewhere in the app. Nothing on the collapsed form face names it: the CTA footnote mentions only acceptance, never repayment terms.

**Fix.** Move `CreateDebtModePicker` out of the `DisclosureGroup` and onto the form face in both CreateDebtSections.swift (above the DisclosureGroup, after the direction note) and CreatePairDebtView.swift:128-136 (directly under `CreateDebtDirectionPicker`). It already ships its own plain-language caption via `CreateDebtModeCopy.explanation(for:)` in all three languages, so no new strings are required and no new files are created. Leave currency/period/due-date in More Options — those are genuinely secondary.

> **Verifier correction:** Sound — no new strings, no new files, the picker already ships its caption. Keep the direction control above the mode control on both forms so the two segmented pickers read in order of consequence, and re-check the group form's `.animation(…, value: draft.mode)` at CreateDebtSections.swift:178 still animates sensibly once the picker is outside the disclosure.

> **Verifier correction:** Fix is sound and convention-clean: CreateDebtModePicker already renders CreateDebtModeCopy.explanation(for:) inline (CreateDebtFormComponents.swift:283-287) in all three languages, so promoting it adds no keys and no files. One correction: promoting the control is necessary but not sufficient while the DEFAULT stays .repayExact — a segmented picker pre-set to the binding option still ships that option to anyone who does not read it. Either the promotion must be paired with an explicit no-preselection state, or the finding should say plainly that the default is the load-bearing half of the defect and the picker's visibility is the mitigation.

#### [expenses-bundles] Equal-split preview shows figures that don't add up to the total, and its "leftover" note prints "0 soʻm"

`Features/Expenses/CreateExpenseView.swift:97`

**Impact.** In a group expense of 1 000 soʻm across 3 people the form says "Split equally — each of 3 pays ≈ 333 soʻm" and directly under it "Leftover 0 soʻm is added to one person's share." 333×3 = 999. The leftover is 1 soʻm, not 0. Worse cases: 50 soʻm across 8 people renders "≈ 6 soʻm" each with NO leftover note at all (48 ≠ 50), and 7 soʻm across 2 people renders "≈ 4 soʻm" each — a preview claiming the two participants together pay 8 soʻm on a 7 soʻm bill. This is the last screen before the user commits money, and the two lines contradict each other.

**Why wrong.** The remainder is taken modulo the participant count in MINOR units, but UZS is a zero-decimal currency: MoneyInput strips the decimal separator (Core/Extensions.swift:380-391), so `amountMinor` is always a multiple of 100 and the real displayable unit is 100 minor units, not 1. `amountMinor % participantCount` therefore returns a sub-soʻm quantity (1, 2, …) which `MoneyCodec.currencyString` formats with maximumFractionDigits = 0 (Core/Extensions.swift:274-275) and prints as "0 soʻm". The same off-by-granularity bug hits `perPersonShareText` two lines above: `amountMinor / participantCount` lands mid-soʻm and the formatter rounds it (halfEven), so the per-head figure is rounded down in some cases and UP in others — 350 minor (3.50 soʻm) renders "4". Verified numerically by running MoneyCodec's exact NumberFormatter configuration.

**Fix.** Compute the split at the currency's own displayable unit. Add a helper to the existing `ExpenseAmountPresentationSupport` enum in Features/Expenses/ExpenseDomainSupport.swift (no new file, so no project.pbxproj surgery):

    static func evenSplit(totalMinor: Int, participants: Int, currencyCode: String?) -> (shareMinor: Int, remainderMinor: Int)? {
        guard participants > 1, totalMinor > 0 else { return nil }
        let step = MoneyCodec.isZeroDecimal(currencyCode) ? 100 : 1
        let units = totalMinor / step
        return (units / participants * step, units % participants * step)
    }

`MoneyCodec.isZeroDecimal` already exists and is internal (Core/Extensions.swift:227). Then have both `perPersonShareText` and `splitRemainderText` read `shareMinor`/`remainderMinor` from it. For 1 000 soʻm × 3 this yields "≈ 333 soʻm" + "Leftover 1 soʻm"; for 50 × 8, "≈ 6 soʻm" + "Leftover 2 soʻm"; for 7 × 2, "≈ 3 soʻm" + "Leftover 1 soʻm". No new localization keys needed — `split_each_pays` and `split_remainder_note` already exist in all three catalogs. Add a unit test pinning shown-share × N + leftover == total.

> **Verifier correction:** The fix is sound and respects the conventions (helper inside the existing ExpenseAmountPresentationSupport enum, no new .swift file, `MoneyCodec.isZeroDecimal` confirmed internal at Core/Extensions.swift:227, and split_each_pays / split_remainder_note confirmed present in en:1043/1308, uz:1043/1308, ru:827/1092). One correction: `step` must be derived from `MoneyCodec.isZeroDecimal(currencyCode)` AFTER `normalizedCurrencyCode`, since the call sites pass `draft.currencyCode` raw and a lowercase or nil code must still resolve to UZS — `isZeroDecimal` already normalizes internally, so pass the raw value straight in and do not pre-default it to "UZS". Also guard `participants > 0` before the division in the non-zero-decimal branch. The cheapest correct subset, if only one edit is wanted, is the remainder line: computing the leftover at the displayable unit is what removes the "Leftover 0 soʻm" sentence.

> **Verifier correction:** Fix is sound and lands where claimed — ExpenseAmountPresentationSupport does exist at Features/Expenses/ExpenseDomainSupport.swift:3, MoneyCodec.isZeroDecimal is internal at Core/Extensions.swift:227, and `units % participants * step` parses as `(units % participants) * step` (same precedence, left-associative), so the arithmetic is right. Two refinements: (a) the same helper must also be used by CreateExpenseSections' allocation summary path if it ever splits, and (b) the invariant test should assert shownShare × N + leftover == total for zero-decimal AND two-decimal codes, since step=1 must leave existing USD behaviour byte-identical.

#### [expenses-bundles] Mixed-currency bundle hero shows no total and silently hides the user's own share, with no explanation

`Features/Bundles/BundleDetailSupport.swift:98`

**Impact.** A bundle holding, say, a 100 USD expense beside a 500 000 UZS one renders a hero card with a title, a status pill and a divider — and no money figure at all. The user gets no explanation for the blank; the screen just looks broken or empty. Worse, "Your share: …" is nested inside the `if let plannedAmountText` block, so the one figure that IS computable and honest for that user (their own outstanding total, in the single currency their own rows name) disappears along with the bundle total.

**Why wrong.** Withholding a cross-currency sum is correct — minor units are only addable within one currency. But the payload already carries the honest answer and the client discards it: ShowExpenseBundleAction.php:97-102 emits `summary.totals_by_currency` as an array of `{currency_code, total_planned_amount, total_paid}`, and `BundleSummary` (Models/ExpenseBundle.swift:481-503) decodes only the three scalar keys and never `totals_by_currency`. So a refusal that should be "here are the totals, one line per currency" degrades to a blank. And `yourShareText` is independently computed and independently guarded against the mixed case (BundleDetailSupport.swift:316-317) — it does not need the bundle total to exist, it is just structurally trapped under it in the view.

**Fix.** Two edits. (1) In Models/ExpenseBundle.swift, add `let totalsByCurrency: [BundleCurrencyTotal]?` to `BundleSummary` (with a nested `BundleCurrencyTotal: Codable, Hashable` decoding `currency_code` / `total_planned_amount` / `total_paid` via `decodeMinorUnitsIfPresent`) — same file, no new .swift file. Add a `plannedAmountLines: [String]` to `BundleDetailSnapshot` that is one formatted line per currency when the bundle is mixed and the single existing string otherwise. (2) In BundleDetailSections.swift, lift the `yourShareText` block out of `if let plannedAmountText` so it renders whenever the snapshot has one, and render `plannedAmountLines` in a VStack under the "label_planned" caption. Never leave the hero's money slot blank with no sentence in it.

> **Verifier correction:** Split the fix by value. The one-line lift of the `yourShareText` block out of `if let plannedAmountText` is the whole user-facing win and should be done on its own — it needs no model change, no new key and no new file. Decoding `totals_by_currency` into BundleSummary plus a `plannedAmountLines` array on the snapshot is a larger change for a rare state; if it is done, the per-currency amounts must be decoded with `decodeMinorUnitsIfPresent` (never a float) and rendered as separate lines, never summed. Whatever happens, the hero must not keep a silently empty money slot: if no line can be produced, print a short explanatory caption instead of nothing.

> **Verifier correction:** Sound, with one accuracy correction and one implementation note. Accuracy: BundleSummary decodes FOUR keys, not three — it also has `currency_code` (Models/ExpenseBundle.swift:484, 490). Implementation: BundleSummary has a hand-written `init(from:)` (:494-503), so the new `totalsByCurrency` will NOT be picked up by synthesis — it must be decoded explicitly there, and its CodingKeys case added. BundleDetailSnapshot is constructed only by `.make` (:101), so adding `plannedAmountLines` breaks nothing.

#### [expenses-bundles] Four ExpensesViewModel failure paths bypass ErrorMessageResolver and show device-language Foundation prose

`Features/Expenses/ExpensesViewModel.swift:311`

**Impact.** A user running the app in Uzbek on a phone set to English who goes offline sees "The Internet connection appears to be offline." — English, in an Uzbek UI — instead of the app's own "Internet aloqasi yoʻq. Tarmoqni tekshirib, qayta urinib koʻring." This reaches the user in four places in this dimension: the pair create-expense banner (CreatePairExpenseView.swift:194), the bundle Add-Expenses sheet's load-failure banner (BundleAddItemsView.swift:130-137), the expense detail banner after an Accept/Reject failure, and after a Close-expense failure.

**Why wrong.** These four sites assign `error.localizedDescription` while every other method in the same file correctly uses `ErrorMessageResolver.readableMessage(for:)` (lines 60, 87, 158, 243). `APIError` happens to be safe because its `errorDescription` already routes through the resolver (Core/APIClient.swift:832-852), but a raw `URLError` does not: `ErrorMessageResolver.transportKey` (Core/ErrorMessageResolver.swift:90-108) exists precisely to map `.notConnectedToInternet` / `.timedOut` / `.cannotConnectToHost` onto `error_offline` / `error_timed_out` / `error_server_unreachable` in the APP's language, and its own doc comment says Foundation prose is "wrong for an app with its own language switcher." Bypassing it defeats that. It also loses the `.cancelled` suppression, so a cancelled request can surface as a visible error banner.

**Fix.** Replace `error.localizedDescription` with `ErrorMessageResolver.readableMessage(for: error)` at ExpensesViewModel.swift:32 (fetchExpenses), :117 (decideExpenseParticipant), :133 (closeExpense) and :311 (fetchPairParticipants). Four one-line edits, no new keys, and it makes the file internally consistent with its own four correct call sites.

> **Verifier correction:** The fix is correct as written — four one-line substitutions, no new keys, no new files. Drop one incorrect justification: `readableMessage(for:)` does NOT suppress cancelled requests either. `transportKey` returns nil for `.cancelled` and the function then falls through to `fallbackMessage` (Core/ErrorMessageResolver.swift:99-101, 28-31), so a cancelled request still surfaces a visible generic banner after the change. If cancellation suppression is actually wanted, it needs an explicit `if (error as? URLError)?.code == .cancelled { return }` at the call sites — do not claim the resolver provides it.

> **Verifier correction:** The four line numbers are right, but one supporting claim in the rationale is wrong and should not be carried into the fix write-up: switching to `readableMessage(for:)` does NOT restore any ".cancelled suppression". transportKey returns nil for `.cancelled` (Core/ErrorMessageResolver.swift:99-101) and readableMessage then falls through to fallbackMessage (:28-31), so a cancelled request still surfaces as "Something went wrong…" either way. If suppressing cancellations matters, the call sites need an explicit `if (error as? URLError)?.code == .cancelled { return }`, or `specificMessage(for:)` (:70-81), which is the API that can express "nothing to say".

#### [expenses-bundles] The pair expense form rewrites the app-wide default currency on every picker touch, even when the user cancels

`Features/Pairs/CreatePairExpenseView.swift:256`

**Impact.** A user opens New Expense in a 1:1 chat, taps USD in the currency picker to check what a figure looks like, then hits Cancel and discards the draft. The app's default currency is now USD: the next new debt, the next new expense and the pay sheet all open in dollars in a soʻm-denominated product. Nothing was created, but a persistent app-wide preference changed.

**Why wrong.** The sibling group form does the opposite and documents why, committing the preference only after a successful create: CreateExpenseView.swift:326-330 — "The currency is only a lasting preference once it has actually been used to create something; mid-edit exploration must not rewrite the app-wide default." The pair form writes it eagerly from an `onChange`, which is exactly the mid-edit exploration that comment forbids. Because `preferredPayCurrencyCode` is an `@AppStorage` key it survives the sheet, the screen and app relaunch.

**Fix.** Delete the `.onChange(of: draft.currencyCode)` block and move the assignment into the success branch of `submitButton`, exactly as CreateExpenseView.swift:329 does: after `viewModel.createExpense(...)` returns true, set `preferredPayCurrencyCode = submission.currencyCode` before `AppHaptics.success()`. The existing `.onChange(of: preferredPayCurrencyCode) { ensureValidCurrency() }` keeps the picker consistent, and removing the write also removes a write-read feedback loop between the two onChange handlers.

> **Verifier correction:** Sound — the success-branch write mirrors CreateExpenseView.swift:329 exactly and `submission.currencyCode` is available at CreatePairExpenseView.swift:283. Keep `.onChange(of: preferredPayCurrencyCode) { ensureValidCurrency() }` and the `.onAppear` seed so the picker still opens on the stored default.

> **Verifier correction:** Sound. Verify while editing that `ensureValidCurrency()` (invoked from `.onChange(of: preferredPayCurrencyCode)` at :252-254 and `.onAppear`) does not re-derive draft.currencyCode from the stored preference in a way that leaves the picker stuck after the write is removed — the pair sheet seeds its draft currency from that same @AppStorage value, so seeding must stay while only the write-back moves.

#### [expenses-bundles] Pair expense submit failure puts the message at the end of a long scroll and gives no error haptic

`Features/Pairs/CreatePairExpenseView.swift:194`

**Impact.** The user taps a Create button pinned to the bottom safe area; it spins and stops. On a form with "More options" expanded and a custom-shares card open, the explanation for that dead button is the last item in the scroll content, out of view, and no haptic marks the failure — the same tap that succeeds produces a success tap, so the failed tap producing nothing reads as "my tap didn't register." Users re-tap and re-fail.

**Why wrong.** The group form solved this and left the reasoning in place: CreateExpenseView.swift:245-252 hoists the banner into the same `safeAreaInset` as the button, with "A submit failure explains the button that just stopped spinning, so it rides with the button instead of sitting below the fold at the end of a long form." CreateBundleView.swift:161-166 and BundleAddItemsView.swift:224-234 both follow the same pattern. The pair form is the only create surface in this dimension that does not, and it also omits the `AppHaptics.error()` that CreateExpenseView.swift:332-334 fires on failure.

**Fix.** Move the `AppErrorBanner` out of the ScrollView's VStack and into the existing `safeAreaInset(edge: .bottom)` VStack above `disabledReason` and `submitButton` (lines 206-219), matching CreateExpenseView.swift:245-265. Add an `else { AppHaptics.error() }` to the submit button's `if await viewModel.createExpense(...)` so failure is felt as well as seen.

> **Verifier correction:** Sound as written. Land it together with finding 12's `errorMessage = nil` on sheet appear — hoisting an inherited stale error into the pinned inset would otherwise make that leak more prominent, not less.

> **Verifier correction:** Sound. Note the interaction with finding 12: once the banner moves into the pinned inset it becomes MORE prominent, so the stale-inherited-error clear proposed there becomes a prerequisite rather than an optional companion — otherwise a chat-list failure from before the sheet opened will sit pinned above the Create button from the first frame.

#### [expenses-bundles] Create-expense sheets open pre-populated with an unrelated error from the host chat's last list refresh

`Features/Expenses/CreateExpenseView.swift:250`

**Impact.** If the group or pair chat's expense list refresh failed (offline for a moment, a 5xx), the user then taps "New expense" and the sheet opens with a red error banner already sitting above the Create button, before they have typed anything or submitted anything. It reads as "this form is broken" and there is no way to dismiss it short of submitting.

**Why wrong.** Both create sheets bind to the chat host's shared `ExpensesViewModel` — GroupDetailChatPresentations.swift:71-76 passes `viewModel: expensesViewModel`, PairChatPresentations.swift:47-49 does the same — and both render `viewModel.errorMessage` unconditionally. `createExpense` only clears `errorMessage` at line 201, i.e. after the user has already pressed Create and passed local validation, so the stale sentence is on screen for the whole editing session. Every other error surface in this dimension is scoped to the action that produced it.

**Fix.** Clear the inherited diagnosis when the sheet appears. Add `viewModel.errorMessage = nil` to the existing `.task` in CreateExpenseView (lines 286-291, before `await loadMembersIfNeeded()`) and to CreatePairExpenseView's `.task` (line 236). Two one-line edits. The stricter alternative — giving each create sheet its own `@State private var submitError: String?` fed from the create call's return — is cleaner but touches more code.

> **Verifier correction:** The `.task` clear is the right minimal fix and each sheet gets a fresh view on presentation, so it runs every time. Two cautions: place `viewModel.errorMessage = nil` BEFORE `await loadMembersIfNeeded()` as proposed, since that call can itself set an error you must not wipe; and do not extend this to a general `onAppear` clear on the detail screens, where the shared errorMessage is the only error surface. The per-sheet `@State submitError` alternative is cleaner but would strand the create-failure copy unless every call site is migrated — prefer the two-line version.

> **Verifier correction:** Sound. Sequence it correctly in CreateExpenseView: `viewModel.errorMessage = nil` must run BEFORE `await loadMembersIfNeeded()` (:287), since that path can itself set membersLoadError and a later clear would be racing an in-flight fetch. Same ordering in the pair sheet's `.task` relative to fetchPairParticipants.

#### [pair-chat] `due_date` and `overdue` are on every debt/expense history row and the chat renders neither — a four-month-late debt looks identical to one due next week

`Models/Pair.swift:324`

**Impact.** In the thread where people actually chase money, nothing ever says a debt is late. `GetPairHistoryAction.php:168,170` sends `due_date` and the full `overdue` bucket object for every debt row (and `:129,131` for expenses), and the app already owns localized copy for all six buckets in all three languages plus a day-count plural. The user has to open each row's detail screen to learn what the timeline could have told them at a glance.

**Why wrong.** `PairHistoryItem.CodingKeys` has no `due_date` and no `overdue`, so the fields are dropped at decode and `PairHistoryItemCard` has nothing to draw. This is precisely the class of gap the sync sweep was supposed to close on balance rows — the pair timeline was not updated with them.

**Fix.** Add `case dueDate = "due_date"` and `case overdue` to `PairHistoryItem`, decode `overdue` as the existing `OverdueMetadata` (Models/Obligation.swift:488, same `bucket`/`due_date`/`days_overdue` shape `OverdueBucket::payload` emits). In `PairHistoryItemCard.content`, under `statusText`, render `ObligationOverduePresentation.make(from: item.overdue)` as a `Label(presentation.title, systemImage: presentation.systemImage).foregroundStyle(presentation.tint)` with `presentation.detail` as the day count — zero new localization keys, zero new files, and the same tone rules DebtDetailSupport already established (red only at 90+).

> **Verifier correction:** Fix is sound (no new files, no new keys, reuses ObligationOverduePresentation). One caveat: `overdue` on a settled row is emitted with the settled flag, so gate the label on the row not being terminal — otherwise settled expenses will start carrying an overdue chip. Follow BalanceListRowSupport.swift:280-282, which already applies that kind of guard.

> **Verifier correction:** Fix is sound and convention-clean (existing file, existing presentation type, zero new keys). One caution: OverdueBucket is emitted for expenses too but the debt/expense rows are the only ones carrying it, so the render must be nil-guarded per row type rather than assumed present.

#### [pair-chat] Every refresh throws away the paginated history, so returning from a debt detail teleports the reader back to the newest 50 rows

`Features/Pairs/PairDetailViewModel.swift:307`

**Impact.** The user scrolls up through three pages of history, taps a debt to read it, comes back — and the older rows are gone, the position is lost, and they have to scroll and wait through the same three page loads again. The same wipe fires on app foregrounding, on any realtime event, after every borrow/cash action, and on every sheet dismissal, because all of them route into `fetchPairDetails()`.

**Why wrong.** `refreshPairHistorySnapshot` REPLACES `historyItems` with page one instead of merging into what is already loaded. The class already owns the correct merge (`mergingHistoryItems`, used only by `loadMoreHistoryIfNeeded`). And `MoneyChatLifecycleModifier` calls `scheduleRefresh()` from `.onAppear`, which SwiftUI re-fires when the view reappears after a `navigationDestination` pop — so the most common interaction in the thread destroys the reader's context.

**Fix.** Merge instead of replace: keep already-loaded older rows by refreshing page one over the top of the existing array — `historyItems = Self.mergingHistoryItems(nextHistoryItems, with: historyItems)` (incoming page one first so it wins on `logicalId`, existing older pages preserved), and only overwrite `historyPagination` when the current cursor is nil. Guard the state loss at the source too: track a `hasLoadedOnce` flag in `PairChatView` so `.onAppear` after a detail pop refreshes without resetting paging.

> **Verifier correction:** Directionally right but incomplete. `mergingHistoryItems(a, with: b)` returns `a + b.filter { unseen }` — it appends, it does not re-sort, so passing (page one, existing) preserves order only while nothing older has been touched since; a row whose `event_at` moved will end up out of chronological position. Re-sort the merged array by `eventAt` descending after merging. Also handle deletions: a row removed server-side will now live forever in the local array, so scope the merge to rows older than page one's oldest `event_at` rather than blanket-preserving everything.

> **Verifier correction:** The merge direction needs care: mergingHistoryItems(existing, incoming) keeps `existing` first and de-dupes by logicalId, so passing the fresh page as `existing` (as proposed) is right for winning on updated rows, but it will also re-order any row whose position changed, and it silently keeps rows the server has since deleted. Simpler and safer: only skip the wipe when historyPagination indicates more than one page has been loaded, and leave the single-page case replacing as it does today.

#### [pair-chat] All borrow requests — including rejected, cancelled and settled ones — are pulled out of the timeline and permanently pinned to the bottom under "Borrow requests"

`Features/Pairs/PairChatSections.swift:299`

**Impact.** A borrow request rejected in March sits at the very bottom of the chat, below today's messages, under a heading that reads as "things awaiting you". A thread with a history of loans ends in a stack of five or ten dead cards the user must scroll past every single visit. And because paginating older history feeds more of them in, scrolling UP makes new cards appear at the BOTTOM — the opposite of every chat convention.

**Why wrong.** `borrowRequestsSnapshot` collects `historyItems.compactMap(\.borrowRequest)` with no status filter (PairDetailViewModel.swift:362), `mergeBorrowRequests` appends the older pages' requests to it (`:340`), and `shouldRenderHistoryItem` then removes EVERY borrow row from its chronological place because its id is in that list. The section comment claims the opposite of what the code does.

**Fix.** Pin only what is genuinely pending. In `PairChatTimelineContent`, pass `borrowRequests.filter { ![2, 6, 7, 8, 9].contains($0.status) }` (the same terminal set `availableActions` already uses at line 1341) into `PairBorrowRequestsSection`, and change `shouldRenderHistoryItem` to hide a borrow history row only when that filtered set contains it — so terminal requests stay in the timeline at their own date, and only live decisions get lifted to the bottom.

> **Verifier correction:** Sound, and the terminal set is correct — `![2, 6, 7, 8, 9].contains(status)` is verified at PairChatSections.swift:1341. Filter once in the view model (where `borrowRequests` is built) rather than at the call site, so that `shouldRenderHistoryItem` and the pinned section read the same array by construction and cannot disagree; filtering only at the section call site while leaving `shouldRenderHistoryItem` on the unfiltered array would make terminal rows vanish from both places.

> **Verifier correction:** Sound in shape. Two cautions: (a) the terminal-status set must be read from the same place availableActions uses rather than re-typed as literals, or the two will drift; (b) borrowRequestsSnapshot also hydrates active cash attempts via per-request detail calls (PairDetailViewModel.swift:370-390) — filter for RENDERING only, in the view, and leave the view model's snapshot unfiltered so that hydration logic is untouched.

#### [pair-chat] In-chat action failures blame the user's connection for server-state and validation errors

`Features/Pairs/PairChatView.swift:451`

**Impact.** Accept a borrow request that the other side just cancelled, confirm a cash handover that already expired, or trip any 422 — and the alert says "Nimadir xato ketdi. Aloqani tekshirib, qayta urinib koʻring" ("Check your connection and try again"). The user's connection is fine. They toggle airplane mode, re-open the app, retry, and hit the same wall, never learning that the request is gone or the state moved on.

**Why wrong.** `ErrorMessageResolver.readableMessage(for:)` returns `fallbackMessage` for any payload without a machine `code`, and `unknown_error_message` is worded as a connectivity diagnosis in all three languages. Per the contract audit, group 403s (M34) and several 422s (M33/M35/M37) carry no `code`, so this is the ordinary outcome for a whole class of failures — and this alert is the pair chat's only report channel for borrow decisions, cash confirm/dispute and consolidation decisions.

**Fix.** Stop letting a codeless 4xx inherit the offline sentence. `APIErrorPayload.from(error)` already exposes the HTTP status (PairsViewModel uses it at line 183). Add a status-aware branch to `ErrorMessageResolver` — for 400/403/409/422 with no `code`, return a new key `error_action_not_possible` ("Bu amalni hozir bajarib boʻlmadi. Yangilab, qayta urinib koʻring." / "Это действие сейчас невозможно. Обновите и попробуйте снова." / "That action isn't possible right now. Refresh and try again.") — and keep `unknown_error_message` for transport-shaped failures only. Wire it at both pair-chat call sites (451 and 479) plus the consolidation one (524) so the key is not an orphan.

> **Verifier correction:** The proposed status-aware branch is a reasonable improvement to ErrorMessageResolver in general, but it must not be justified by these call sites. If it is done, do it once in ErrorMessageResolver for codeless 400/403/409/422 and wire it at the app's error entry point rather than at three pair-chat sites; and check `APIErrorPayload.from(error)` actually exposes an HTTP status before assuming it (the finding cites PairsViewModel.swift:183 for that, which was not verified here).

> **Verifier correction:** Sound and does not violate the errors-off-code rule (HTTP status is a machine field, not prose). One correction: put the branch inside ErrorMessageResolver.readableMessage(for payload:) itself — APIErrorPayload.status is available there (Core/APIClient.swift:725-727) — rather than wiring three call sites, so every screen benefits and the new key cannot become an orphan or drift. Keep unknown_error_message for the transport and decode paths (:16-21,:31). New key must land in en, ru and uz.

#### [pair-chat] The "Ask to borrow" sheet opens showing a stale error banner about a completely different failed action

`Features/Pairs/PairChatPresentations.swift:233`

**Impact.** A cash confirm fails, or the history load fails, or a borrow decision 403s. The user then taps Add → "Ask to borrow cash", and the empty form greets them with a red banner accusing them of something they have not done yet. They cannot clear it except by filling and submitting the form.

**Why wrong.** `PairBorrowRequestSheet` renders `viewModel.errorMessage` from the SHARED `PairDetailViewModel`, which is written by `fetchPairDetails`, `mutateBorrowRequest`, `decideConsolidation`, and even by `PairChatView.performCashRequestAction` (`viewModel.errorMessage = payViewModel.errorMessage`, PairChatView.swift:478). Its `.onAppear` (lines 293-297) only validates the currency and never clears the error. The sibling `CreatePairDebtView` gets this right and documents exactly why: "errorMessage is shared with the chat-scoped view model, so a failed list fetch must not greet a brand-new form."

**Fix.** Add `viewModel.errorMessage = nil` to `PairBorrowRequestSheet`'s existing `.onAppear` block (line 293), matching CreatePairDebtView.swift:239-244. Do the same in `PairConsolidationSheet` (line 514), which has the identical shared-error banner with no `.onAppear` clear.

> **Verifier correction:** Fix is sound. Add the same `.onChange` staleness clearing CreatePairDebtView uses (:237-238) so an error raised by this form's own submit stops accusing a field the user has already corrected — otherwise the sheet trades an on-open stale banner for a post-submit stale one.

> **Verifier correction:** Sound and correctly scoped (edit to an existing .onAppear, no new file, no new key). Also worth applying to PairConsolidationSheet (:514) as proposed, though that sheet is behind the server-disabled consolidation capability today and therefore not user-reachable.

#### [pair-chat] Timeline type glyphs are locked to a 28pt circle while their font scales, so the icons clip at accessibility text sizes

`Features/Pairs/PairChatSections.swift:667`

**Impact.** For the older readers this product is explicitly aimed at, every card in the thread shows a cropped fragment of its cart / banknote / hand icon inside a 28pt disc once Dynamic Type passes the larger accessibility sizes. The glyph is the only thing distinguishing an expense from a debt from a borrow request (the palette is monochrome, so `toneColor` is the same ink for all of them), so at large text the row loses its type cue entirely.

**Why wrong.** `.font(.subheadline.weight(.bold))` scales the symbol with Dynamic Type, but `.frame(width: 28, height: 28)` fixes the layout box and `.clipShape(Circle())` crops whatever overflows it. The avatar sitting immediately beside it in the same card gets this right with `@ScaledMetric(relativeTo: .body) private var avatarDiameter: CGFloat = 28` (line 608) and even documents why — "a frozen circle clips two characters at the first Dynamic Type step". The same reasoning was not applied to the glyph tile, nor to the identical tiles in `PairBorrowRequestCard` (line 1128) and `PairConsolidationProposalCard` (line 1400).

**Fix.** Reuse the scaled metric that is already declared in this struct: `.frame(width: avatarDiameter, height: avatarDiameter)`. Add the same `@ScaledMetric(relativeTo: .body) private var glyphDiameter: CGFloat = 28` to `PairBorrowRequestCard` and `PairConsolidationProposalCard` and apply it to their tiles.

> **Verifier correction:** Fix is sound. Note `avatarDiameter` is declared on PairHistoryItemCard, so reusing it there is a one-word change, but the two sibling structs need their own `@ScaledMetric` property as the finding says. Also scale the surrounding HStack spacing implicitly by leaving AppSpacing alone — do not additionally hardcode a larger constant, or the row will over-grow at default sizes.

> **Verifier correction:** Sound and minimal. Reusing avatarDiameter in PairHistoryItemCard is fine (same 28pt base, same .body relativity); the two new @ScaledMetric declarations for the borrow and consolidation cards keep those structs self-contained. Cap the growth if the row starts to dominate at AX5 — a ScaledMetric with no ceiling will take the tile past 60pt.

#### [profile-contacts] The invite sheet keeps the previous friend's phone number and invite link, so the second invite can share the first person's link

`Features/Profile/ContactsView.swift:339`

**Impact.** User invites Aziz, gets a link, taps Close. Later they tap "Invite a Friend" again: the field still holds Aziz's number and the Invite Link section still shows Aziz's link with a live Share button. They edit the number to Bobur's and tap Get Link. If that call fails (409 `contact.user_already_registered` is the single most likely failure — Bobur is on the app), the error banner appears but Aziz's link is still sitting below it, unchanged, next to a Share button. The user shares the wrong person's invite link.

**Why wrong.** `presentInviteSheet()` only flips the presentation flag; nothing resets `invitePhone` or `viewModel.inviteLink`, and there is no `onDismiss` for the invite sheet (the accept sheet got one at line 269, the invite sheet did not). `inviteLink` is a `@Published` on a `@StateObject` that lives for the whole screen, so it outlives the sheet that produced it.

**Fix.** In `presentInviteSheet()` clear the sheet's state before presenting: `invitePhone = ""; viewModel.inviteLink = nil; viewModel.errorMessage = nil`, and add `onDismiss: { viewModel.inviteLink = nil; viewModel.errorMessage = nil }` to the `.sheet(isPresented: $showInviteSheet)` at line 243, mirroring the accept sheet's existing `onDismiss` at line 269. Additionally clear `inviteLink` at the top of `ContactsViewModel.inviteContact(phone:)` so a failed second request can never leave the first link on screen.

> **Verifier correction:** Fix is sound as written. Note the ordering detail: `interactiveDismissDisabled(isInvitingContact || !invitePhone.isEmpty)` at :267 means the sheet cannot be swipe-dismissed with a non-empty field, so the reset must also run on the Close-button path — clearing in `presentInviteSheet()` covers it, but adding `onDismiss` as proposed is the safer belt-and-braces. Severity reduced to medium: the link the user mis-shares is inert either way (finding #1 proves no invite link resolves), so the real damage is confusion, not a wrong-recipient link that works.

> **Verifier correction:** Sound and matches the accept sheet's existing pattern. Land it together with finding #5's scoped invite error, otherwise the two edits fight over `viewModel.errorMessage`. Note `interactiveDismissDisabled(... || !invitePhone.isEmpty)` at ContactsView.swift:~264 means a leftover number also silently disables swipe-to-dismiss on reopen — clearing `invitePhone` in `presentInviteSheet()` fixes that too and should be called out so the change isn't reverted as cosmetic.

#### [profile-contacts] "This is the name your contacts see" is false — display_name reaches no other user; contacts and chats show the MyID passport name

`Features/Profile/EditNameView.swift:74`

**Impact.** A user renames themselves to something their friends will recognise (a nickname, a shop name, "Aka Jasur") believing the app when it says "This is the name your contacts see." It is seen by nobody. Their friends' Friends list, every pair chat header, and every group member row keep showing the passport name from MyID. The user has changed a label that only they can see, and has no way to learn that from the app.

**Why wrong.** Verified against the live backend clone (~/Desktop/wepay): `display_name` is emitted by exactly two routes — `MeController.php:46` (yourself) and `UsersListController.php:38` (the add-members search). `ListContactsController` maps only `id/first_name/last_name/phone`; `ListPairsAction` returns `'full_name' => $other?->full_name` built from first/last name. The client agrees: `Contact` (ContactsViewModel.swift:7-18) has no display-name field at all, and `ContactPresentation` (ContactsViewSupport.swift:9-14) joins `firstName`/`lastName`. So the footer states a fact the contract contradicts.

**Fix.** Reword `edit_display_name_subtitle` in en/ru/uz so it stops promising visibility the API does not deliver — e.g. EN "The name shown on your own profile. Your passport name from MyID stays on everything your friends see." (ru/uz equivalents). The key already exists and is already referenced, so this is a strings-only edit; keep the second sentence about MyID, which is accurate. If the product intent really is friend-visible names, that is a backend ask (add `display_name` to the contacts/pairs/groups payloads) and the copy must not run ahead of it.

> **Verifier correction:** Reword-only fix is sound and needs no new key. Extend the scope: the same promise is made during onboarding — UpdateUserNameController.php:38-40 documents the profile step as "this is how your contacts will see you" — so audit ProfileSetupView's copy in the same pass, otherwise the lie survives one screen upstream. Severity lowered to medium: it is a false statement in a footer with no financial consequence and no destructive action attached.

> **Verifier correction:** Sound, and correctly strings-only (key and call site already exist, no parity change). One correction: the same false promise is echoed in onboarding — `ProfileSetupView`/`AuthViewModel` treat this field as "how your contacts will see you" (the backend controller comment quotes that exact phrasing). Reword the Profile footer and audit the onboarding step's copy in the same pass, or the app will still make the promise once, earlier.

#### [profile-contacts] A contacts-load failure leaks into the invite sheet as if the invite had failed

`Features/Profile/ContactsView.swift:246`

**Impact.** The user opens Contacts on a bad connection; the list fails to load and shows the retry banner. They tap "Invite a Friend" to add someone by number instead. The invite sheet opens already displaying a red error banner ("Couldn't read your contacts. Please try again.") before they have typed a single digit. It reads as "this invite failed", so they close the sheet and give up on an action that was never attempted.

**Why wrong.** The screen deliberately keeps a separate `loadErrorMessage` "so invite failures never leak into the Friends card" (comment at lines 76-79), but the reverse direction is unguarded: the sheet is handed the raw shared `viewModel.errorMessage`, which `fetchContacts()`/`syncDeviceContacts()` also write to (ContactsViewModel.swift:133 and :165). Nothing clears it when the sheet is presented.

**Fix.** Give the invite sheet its own scoped error exactly like the accept sheet already has (`@State private var acceptInviteError`): add `@State private var inviteErrorMessage: String?`, set it from the `onSubmit` closure when `viewModel.inviteContact` returns false (reading `viewModel.errorMessage` at that moment), pass that to `InviteContactSheetView`, and clear it in `presentInviteSheet()` and in the sheet's `onDismiss`. Same fix commit as finding #2.

> **Verifier correction:** Fix is sound and mirrors an in-repo pattern. Sequencing caveat: `inviteContact` sets `errorMessage = nil` at ContactsViewModel.swift:174 before the request, so reading `viewModel.errorMessage` in the `onSubmit` closure after the await is correct — do not read it before. Severity reduced to medium: it is a misleading banner, not a lost action; the CTA below it still works and the banner is cleared the moment the user submits.

#### [profile-contacts] Searching Contacts with no matches shows an empty card under a header that still counts every contact

`Features/Profile/ContactsViewSections.swift:179`

**Impact.** The user pulls down the Friends list, types "kar" in the search field, and nothing matches. The Friends section renders the Sync row, then nothing at all — but its header still reads "Friends on Qarz-Qurs   12". A card that claims twelve friends and shows zero rows reads as a broken screen, not as "no matches", and there is no prompt to clear the query or invite that person instead.

**Why wrong.** The empty-state branch keys off the unfiltered `contacts` (deliberately, per the comment at 96-99), and the final `else` renders `contactRows`, which iterates `filteredContacts` — so the zero-match case falls through to a `ForEach` over an empty array with no filtered-empty treatment. The count passed to `AppSectionHeader` is also `contacts.count`, not the filtered count. The app already has the exact convention for this: `BalanceListView.swift:125-135` renders `AppEmptyState(systemImage: "magnifyingglass", title: "balance_no_results_title".localized, subtitle: "subtitle_try_search".localized)` for the same situation.

**Fix.** Add a filtered-empty branch before the final `else`: `else if filteredContacts.isEmpty { AppEmptyState(systemImage: "magnifyingglass", title: "balance_no_results_title".localized, subtitle: "subtitle_try_search".localized, actionTitle: "action_invite_friend".localized, action: onInvite) }`. Both keys already exist in all three lproj (no new keys), and the invite action makes the dead end actionable. Also pass the filtered count to the header while a query is active so the badge never contradicts the visible rows.

> **Verifier correction:** Fix is sound; both keys already exist so no localization work is needed and `AppEmptyState`'s `actionTitle:`/`action:` parameters are already exercised at :170-176. One refinement: place the new branch after the `loadError` branch but before `contacts.isEmpty`, or the load-error path (which also renders `contactRows`) will hit it first and replace a real error with "No matches".

> **Verifier correction:** Mostly sound; both keys verified present in all three lproj. One correction: do NOT attach `actionTitle: "action_invite_friend"` to the no-match state. Per findings #1 and #12 the invite loop is dead server-side, so pointing a frustrated searcher at it manufactures a second dead end. Render the plain no-match empty state and pass the filtered count (or nil) to `AppSectionHeader` while a query is active.

#### [profile-contacts] The Profile hero prints the user's own phone as a raw 12-digit run while every contact row shows it grouped

`Features/Profile/ProfileViewSupport.swift:21`

**Impact.** Under their own name on the flagship Profile card the user sees `998901234567` — no plus, no grouping — while one screen away every friend's number reads `+998 90 123 45 67`. Their own number is the hardest one on the screen to read back to a bank clerk or verify at a glance, and the long-press "Phone Number" copy action on the hero copies that same unformatted string. When the account has no phone at all the copy action still fires and puts the literal words "No phone" on the clipboard.

**Why wrong.** `user.phone` arrives from `/me` as bare digits — the backend stores `PhoneNormalizer::normalize()` output, `str_starts_with($digits,'998') && strlen === 12` → `"998901234567"`. The repo already owns the display formatter (`ContactPhoneNormalization.formattedForDisplay`, used by `Contact.formattedPhone`), but the Profile presentation does not call it. The DEBUG screenshot catalog seeds `phone: "+998901234567"`, which is why this never showed up in the rig.

**Fix.** `phoneText = user?.phone.map(ContactPhoneNormalization.formattedForDisplay) ?? "no_phone".localized` (the formatter already returns its input unchanged when it can't normalize, so nothing regresses). Separately, gate the hero's copy context menu on a real number — store the raw phone on `ProfileAccountPresentation` as an optional and only build the `Button` in `ProfileAccountSection` (ProfileViewSections.swift:89-96) when it is non-nil, so "No phone" can never reach the clipboard.

> **Verifier correction:** Fix is sound. `formattedForDisplay` returns its input unchanged when `normalize` fails (:39-41), so it is safe on any value. Small correction to the second half: `ProfileAccountPresentation` is `Equatable` with `let` fields, so adding an optional raw phone means updating the memberwise init at :12-26 — keep it a stored `let rawPhone: String?` set to `user?.phone` and gate the context-menu Button on it, rather than re-deriving it in the view.

> **Verifier correction:** The formatter change is sound (`formattedForDisplay` returns its input unchanged when it cannot normalize). The second half is over-engineering for an unreachable case: `User.phone` is optional in the model but every authenticated session is phone-verified, so "No phone" on the clipboard is not reachable in production — skip the `ProfileAccountPresentation` restructuring and, if anything, just guard the context-menu button on a non-empty phone string.

#### [profile-contacts] Profile's payment-currency row is a hand-rolled pull-down that becomes a 77-row blind scroll once /enums lands

`Features/Profile/ProfileViewSections.swift:218`

**Impact.** Before the capabilities fetch this row is a tidy 3-item menu. After `/enums` widens the supported list to the backend's 76 codes — which it does mid-session — the same row becomes a 77-entry pull-down with no search field, no grouping and no way to jump: a user looking for UZS or USD scrolls past AED/AFN/AMD by feel. Every other currency choice in the app (create debt, create expense, both pay-flow pickers) switches to a searchable sheet with the user's recent codes pinned on top at exactly this threshold.

**Why wrong.** `CurrencyPickerControl` exists precisely for this and even documents the case ("76 rows in a menu has no search field, no grouping and no way to jump") and ships an `allowsSegmented: false` mode described as being for "the compact trailing slots (a settings row)". `PayFlowInputCards.swift:306-313` uses it for the *same* preference with the *same* "DEFAULT" leading tag. Profile is the one screen still hand-rolling `Picker(...).pickerStyle(.menu)` over the raw code list.

**Fix.** Replace the inline Picker with the shared control, copying the pay-flow call site verbatim: `CurrencyPickerControl(selection: preferredPayCurrencyCode, options: currencyOptions, title: "label_default_pay_currency".localized, leadingOptions: [CurrencyPickerLeadingOption(tag: "DEFAULT", title: "option_backend_default_currency".localized)], allowsSegmented: false)`. It degrades to the same `.menu` under 9 rows, so nothing changes before `/enums` lands, and it fixes the 76-code case for free. No new keys, no new files.

> **Verifier correction:** Fix is sound and verbatim-copyable from the pay-flow call site. One adjustment: the Profile row currently renders the picker inside its own `HStack` with `SettingsLabelRow` + `Spacer(minLength:)`; keep that wrapper (the shared control is only the trailing element) and drop `.labelsHidden()`/`.pickerStyle(.menu)`, since `CurrencyPickerControl` owns its own style resolution. Preserve `.settingsSelectionFeedback(preferredPayCurrencyCode.wrappedValue)`.

> **Verifier correction:** Sound as written — the call site copies PayFlowInputCards.swift:306-313 verbatim, no new keys, no new files. Only caveat: the row currently wraps the picker in a hand-built `HStack` with `SettingsLabelRow` + `Spacer`; keep that wrapper and swap only the `Picker` for `CurrencyPickerControl(... allowsSegmented: false)`, otherwise the glyph and `subtitle_payment_currency_backend` disappear.

#### [profile-contacts] The Push Notifications toggle stays ON and says "Important updates" when iOS-level permission is denied

`Features/Profile/ProfileViewSections.swift:236`

**Impact.** A user who declined the notification prompt (or turned Qarz-Qurs notifications off in iOS Settings) sees a Profile row reading "Push Notifications — Important updates" with the switch ON. They will never receive a debt request, a payment confirmation or a cash-handover alert, and the app insists notifications are enabled. If they tap the toggle off and on again they are bounced to iOS Settings with no explanation of why.

**Why wrong.** The binding reads only the local preference (`PushNotificationManager.isPushPreferenceEnabled`, a bare `UserDefaults` bool defaulting to `true`); the system authorization state is fetched and published (`authorizationStatus`, refreshed by `applyStoredPreferences()` at ProfileView.swift:155) but no view ever reads it. `enablePushFlow`'s `.denied` branch silently calls `openAppSettings()` and leaves the stored preference `true`, so the row's ON state survives a refusal.

**Fix.** Pass `pushNotificationManager.authorizationStatus` into `ProfilePreferencesSection` and, when it is `.denied`, render the row as off-and-blocked exactly the way `ProfileSecuritySection` already handles an unavailable app lock: swap the subtitle for a new key (`subtitle_push_denied`, three lproj + this call site, e.g. EN "Turned off in iOS Settings — tap to open"), and make the row open `UIApplication.openSettingsURLString` instead of silently flipping a preference that cannot take effect. The existing `subtitle_face_id_unavailable` row is the in-repo pattern to copy.

> **Verifier correction:** Fix is sound and the cited in-repo pattern is real (ProfileSecuritySection swaps in `subtitle_face_id_unavailable` and `.disabled(!isLockAvailable)` at ProfileViewSections.swift:270-275). Two additions: (1) `.provisional`/`.ephemeral` are treated as authorized by `enablePushFlow`, so gate the new copy on `== .denied` only, not on `!= .authorized`; (2) `refreshAuthorizationStatus()` is only called from ProfileView's `.task`, so also refresh on scene-phase `.active` or the row will still lie for a user who revoked permission in iOS Settings and swiped straight back.

> **Verifier correction:** Sound, and `ProfileSecuritySection`'s unavailable-lock row is the right in-repo pattern to copy. Two additions: the new key must land in en/ru/uz with the Swift call site in the same commit (en and uz must stay key-for-key), and `.provisional`/`.ephemeral` should be treated as authorized, not denied, so quiet-delivery users are not told notifications are off.

#### [profile-contacts] A failed account deletion silently kills push notifications for the rest of the session

`App/AppState.swift:333`

**Impact.** The user taps Delete Account, confirms, and the server refuses (the realistic case: open debts). They see "That didn't go through" and carry on using the app — but their APNs token has already been unregistered from the backend and `unregisterForRemoteNotifications()` has already run. From that moment they receive no debt requests, no payment confirmations and no cash-handover alerts, with no indication anything changed, until the app is cold-launched again (`PushNotificationManager.configure()` is the only re-registration path outside login). In a two-sided money app, missing the counterparty's confirmation request is a real financial consequence.

**Why wrong.** The teardown runs before the request that might fail, and the catch block only builds an error message — it never restores push. There is no `handleSessionActivated()`/`enablePushFlow` call on the failure path.

**Fix.** Move the push teardown after the successful `DELETE` (immediately before `clearLocalSessionState()`), or restore it in the catch block with `pushManager.syncCurrentUserId(currentUser?.id); pushManager.handleSessionActivated()`. Moving it is cleaner — nothing about the delete request needs the token gone first. While there, cover the three `isCurrentSession` early-returns: they return `false` with `accountDeletionErrorMessage == nil`, so `ProfileView.deleteAccount()` (ProfileView.swift:170-179) shows no alert, no haptic and no change at all after a confirmed destructive action.

> **Verifier correction:** Fix is sound; moving the teardown to immediately before `clearLocalSessionState()` is the right shape and nothing in the DELETE depends on the token being gone. Add one detail the fix omits: `pushManager.syncCurrentUserId(nil)` at :332 must move with it, otherwise a failed delete leaves the stored user id cleared while the token is restored. For the early-return path, set `accountDeletionErrorMessage = ErrorMessageResolver.fallbackMessage` before returning false rather than leaving it nil.

> **Verifier correction:** Sound. Moving the teardown to just before `clearLocalSessionState()` is the right shape; if instead restoring in `catch`, call `pushManager.syncCurrentUserId(currentUser?.id)` then `handleSessionActivated()` (which is preference-gated, so it will not resurrect push for a user who turned it off). The secondary point about the three `isCurrentSession` early returns is also correct — they return false with a nil error message, so `ProfileView.deleteAccount()` shows nothing after a confirmed destructive action — but that is a distinct silent-failure defect and should be tracked separately rather than buried here.

#### [profile-contacts] Every friend row offers "Invite a Friend" by swipe and long-press — an action that must fail, and that ignores the row it came from

`Features/Profile/ContactsViewSections.swift:231`

**Impact.** Swiping any row in Friends reveals a primary-tinted "Invite a Friend" action. Everyone in that list is already a registered Qarz-Qurs user (that is the only way they got there), so the invite is guaranteed to come back `409 contact.user_already_registered`. Worse, the action carries no row context: it opens an empty invite form, so a user who swiped Bobur's row to "invite Bobur" is staring at a blank phone field (or, per finding #2, at someone else's leftover number and link). Two different broken expectations from one gesture.

**Why wrong.** `onInvite` is a zero-argument closure wired straight to `presentInviteSheet` (ContactsView.swift:172, 339-341); the contact whose row was swiped is discarded. And the row-level placement implies "invite this person", which is the one invite the server always refuses.

**Fix.** Drop the invite affordance from the per-contact swipe action and context menu entirely — it belongs on the empty state and in the Invites section, where it already lives twice. Keep the long-press copy-number action, which is the genuinely useful row-scoped courtesy. If a row-level action is wanted, make it "Start a chat" (what the row already does) or a share-my-invite action that at least prefills, but do not offer to invite someone the server knows is already registered.

> **Verifier correction:** Fix is sound: removing the row-level invite is correct, and the copy-number context-menu item (:218-224) is worth keeping. Refinement: the "Start a chat" alternative is redundant — the row's own Button already does exactly that (:202-209) — so drop that suggestion and simply delete the swipe action and the invite context-menu item, leaving the two legitimate invite entry points (empty state :170-176 and ContactsInvitesSection :309-328).

> **Verifier correction:** Sound — removing the invite from the per-row swipe and context menu is right, and the copy-number long-press should stay. Drop the 'or make it Start a chat' alternative: tapping the row already starts the chat, so a duplicate swipe action for the same destination is noise.

#### [profile-contacts] Contacts pushes money chats onto the Profile tab, creating a second live copy of a conversation the Chats tab also owns

`Features/Profile/ContactsView.swift:288`

**Impact.** Tapping a friend in Profile → Contacts opens their money conversation inside the Profile tab. The back button says "Contacts", the Profile tab now sits three levels deep on a chat, and the Chats tab still holds its own separate instance of that same conversation with independent scroll position and refresh state. Accepting an invite does the same thing with a group chat. The user's mental model of "my chats live in the Chats tab" breaks, and returning to Chats shows a stale copy of the conversation they were just in.

**Why wrong.** This is the precise anti-pattern the shell documents and provides an API to avoid — `MainTabView.swift:5-9`: "a tab root that wants to send the user to a sibling tab must be able to name it, otherwise it can only push a second copy of that tab's root onto its own stack — which leaves two live instances with independent scroll position, refresh state and badges." `AppState.requestNavigation(to: ScopeContext)` plus `MainTabView.activateChatTabIfNeeded()` already implement the correct hand-off, and the `mainTabRouter` is in this view's environment. Contacts uses neither.

**Fix.** In `openPairChat(for:)` and the `.accepted` branch of `acceptInvite()`, replace the local `navigationDestination` push with the shell hand-off: `appState.requestNavigation(to: .pair(id: pair.id))` (and `.group(id:)` for the group case), which `MainTabView` already turns into a Chats-tab activation. Delete both `navigationDestination` blocks and the `showPairChat`/`selectedPairId`/`showGroupChat`/`selectedGroupId` state they need. This also removes the two `EmptyView()` dead-end branches, which today can push a blank screen if the id is nil.

> **Verifier correction:** Fix is directionally right but needs one correction: from ChatsView.swift:147 the user is ALREADY on the Chats tab, and handing off via `requestNavigation` there means popping ContactsView and re-pushing the chat at the tab root — verify `activateChatTabIfNeeded()` handles the already-selected case without dropping the navigation before deleting the local destinations. Also the `.accepted` group branch is currently dead in practice (the accept endpoint is a stub that returns `inviter_id: null`, ContactsViewModel.swift:213-215), so prioritise the pair path. Deleting both `EmptyView()` branches is correct and removes the blank-push hazard.

> **Verifier correction:** Sound. The incidental win is real: both `navigationDestination` blocks fall back to `EmptyView()` when the id is nil, which would push a blank screen — currently unreachable because the id is assigned immediately before the flag, but it disappears with the refactor.

#### [profile-contacts] Settings has no support channel and no way to re-read the legal documents the user was forced to accept

`Features/Profile/ProfileView.swift:116`

**Impact.** A user whose money is stuck — a cash handover the other side never confirmed, an account they cannot delete, a debt they dispute — has nowhere in the app to reach a human. There is no Help, no Contact us, no Telegram, no email, not even a copyable version string (the version row is plain, non-selectable `Text`). And the terms they were made to accept behind a full-screen blocking gate can never be opened again: `LegalReacceptanceView` is presented only while `requiresLegalAcceptance` is true, and nothing else in the app renders `requiredLegalDocuments`. The Legal & privacy section contains exactly one outbound link, to the privacy policy.

**Why wrong.** Verified across all three .strings files: there is no `support`, `help`, `contact_us`, `faq`, `terms` or `about` key anywhere in the catalogue, and no `mailto:`/Telegram/help-centre URL in any Swift file. For a regulated-adjacent financial product handling real debts between real people, an in-app support path and re-readable terms are baseline, not polish.

**Fix.** Add two rows to the existing `section_legal_privacy` Section (no new files): (1) a support row using the same `Link` + `SettingsLabelRow` shape as `ProfileLegalSection`, pointing at a real channel (Telegram or `mailto:` with the version and user id prefilled in the subject); (2) a terms row that presents the already-decoded `appState.currentUser?.legal` documents read-only, reusing the `LegalDocumentReviewCard` view that already exists in QarzQursApp.swift. Both need new keys in three lproj with Swift call sites. Also make the version row `.textSelection(.enabled)` so a support conversation can start with an accurate build number.

> **Verifier correction:** Fix is sound and stays inside existing files. Two corrections: (1) `LegalDocumentReviewCard` is `private struct` in QarzQursApp.swift:529 — reusing it from ProfileViewSections.swift requires dropping `private`, which is a real (small) edit the fix should name; (2) `requiredLegalDocuments` (AppState.swift:181) returns only documents whose acceptance is still OUTSTANDING, so it is empty for a user who has already accepted — a re-read row driven off it would show nothing. The terms row must read `currentUser?.legal`'s full document list, or link out to hosted terms alongside the existing privacy URL. Do not put the user id in a mailto subject line without asking.

> **Verifier correction:** Sound in shape, with one dependency the fix must state: no support URL exists anywhere in the repo, so this cannot land without the product owner supplying a real channel — shipping a placeholder mailto would be worse than nothing. The re-readable-terms half is fully actionable today: `LegalDocumentReviewCard` already exists at QarzQursApp.swift:529 and `appState.currentUser?.legal` is already decoded, so it needs only a row plus keys in three lproj with call sites.

#### [home-balances] The Home hero shows an unlabelled FX-converted figure as the headline balance for a user whose debts are not in that currency

`Features/Home/HomeViewModel.swift:146`

**Impact.** `overallByViewCurrency` comes from the backend's `global_totals_by_view_currency`, where every entry is the WHOLE portfolio converted into that view currency (the server builds one entry per view currency — always UZS and USD — via `CurrencyConverter`, using the live CBU rate). `totalBalanceCurrencyCode` picks the selected code (UZS by default, since `preferredPayCurrencyCode` is unset until the user touches a picker), and `HomeView.totalBalanceText` renders that number bare, in the largest type on the screen, with no qualifier. A user whose only debt is $100 therefore lands on "You are owed 1 260 000 soʻm" as fact, while the one exact figure — 100 USD — is demoted to the small secondary line and is the one that gets the "≈" marker (`overallByViewSummaryText`, line 207). The headline also drifts day to day with the CBU rate for a debt whose amount never changed, which in a peer-to-peer ledger reads as the app losing track of the money.

**Why wrong.** The approximation marker is on exactly the wrong line. The primary, unqualified number can be a conversion, and the exact, settleable amount is the one flagged as approximate. Sign convention and arithmetic are fine; the currency attribution is not.

**Fix.** Decide the headline currency from money the user actually holds, not from the view-currency menu: prefer a code present in `payByCurrency`/`receiveByCurrency` (the real per-currency sums from `global_balances_by_currency`) and fall back to the selected view currency only when the user genuinely holds more than one currency. When the rendered code is NOT a held currency, prefix the headline with "≈" and move the exact holding to the secondary line — i.e. swap which of the two lines carries the marker in `HomeView.totalBalanceText` / `HomeViewModel.overallByViewSummaryText`. Both are existing files; the "≈" glyph is already in use so no new key is needed for the marker itself.

> **Verifier correction:** Re-picking `totalBalanceCurrencyCode` alone is unsafe: `totalBalanceDisplayMinorUnits` (HomeViewModel.swift:163-172) looks the amount up by that same code and falls through to a `netByCurrency` map and finally to the scalar `totalBalance`, so changing the code without changing the amount source can print a net computed one way under a label from another. The minimal correct change is to leave the code resolution alone and move the marker: prefix the hero with "≈" whenever `totalBalanceCurrencyCode` is not the user's only held currency (i.e. `payByCurrency`/`receiveByCurrency` keys minus that code is non-empty), and drop the "≈" from `overallByViewSummaryText` entries that name a genuinely held currency.

> **Verifier correction:** Sound in direction. One constraint: totalBalanceDisplayMinorUnits (HomeViewModel.swift:166-173) must be resolved from the same code you pick for the headline, or the label and the number will come from different maps; it already falls back to netByCurrency for a held code, so keep the two selections in one computed property rather than two.

#### [home-balances] A balance row whose title happens to contain "draft"/"qoralama"/"черновик" is relabelled Draft and loses its Record-payment button

`Features/Home/BalanceListRowSupport.swift:377`

**Impact.** `cardState` is derived by substring-sniffing user-authored text. `/me/balances` sends no `status` at all, so `item.status` is always nil and `item.title`/`item.sourceTitle` (the free text the counterparty typed when creating the debt or expense) are the only inputs. An expense split titled "Draft beer" — or any Uzbek title containing "qoralama", or a Russian one containing "черновик" — is rendered with the amber warning accent and an "expense_draft" status pill, and `canPayNow` (line 350) excludes `.draft`, so the row's Record-payment button disappears. The user is told a real, payable debt is an unfinished draft and is given no way to settle it from the list.

**Why wrong.** Financial state must come from the machine field, never from display text. The keyword list is also matched case- and diacritic-folded against three languages at once, so the false-positive surface is every title in the app.

**Fix.** Delete `isDraftLike`/`containsDraftKeyword` and the `.draft` branch from `cardState(for:)`. This feed is restricted server-side to OPEN obligations (`->where('o.status', ObligationStatusEnum::OPEN->value)`), so `.open` is the correct and only state a row from `/me/balances` can be in; drafts simply never appear here. If a draft indicator is wanted later it must key off a real enum field, not off the title.

> **Verifier correction:** Sound, and the `where('o.status', ObligationStatusEnum::OPEN->value)` justification is confirmed in the real backend. One mechanical caveat: `.draft` is switched on in four places (cardState 173, accentRole 193-194, statusLabel 229-231, canPayNow 350) plus `overduePresentation`; remove the case from `BalanceListRowCardState` consistently or leave the case and only delete the `isDraftLike` call, otherwise the build breaks on non-exhaustive switches. `expense_draft` stays referenced from Models/Enums.swift:314, so no key is orphaned.

> **Verifier correction:** Fix is sound and is a pure deletion (isDraftLike, containsDraftKeyword, the .draft branches in cardState/accentRole/statusLabel/canPayNow). Note that .settled and .closed are equally unreachable on this feed for the same reason, so the footer's status branch (BalanceListRowSupport.swift:361-363) becomes dead too — leave it or remove it deliberately, but do not add a new status source.

#### [home-balances] "Newest first" and "Oldest first" in the sort menu do nothing — the rows carry no timestamp

`Features/Home/BalanceListSupport.swift:152`

**Impact.** Two of the four sort options are dead. `/me/balances` sends no `created_at`, so `item.createdAt` is nil on every row: `.recent` returns the array untouched and `.oldest`'s comparator falls to `case (.none, .none): return false` for every pair, producing the identical order. The user opens the toolbar menu, picks "Oldest first", sees the checkmark move onto it, and the list does not change — the classic "is it broken or is my data like that?" moment, on the screen whose whole job is deciding what to chase first. (Swift's `sorted(by:)` is documented as not stable, so the order is at best unchanged and at worst arbitrary.)

**Why wrong.** A control that acknowledges the tap and then does nothing is worse than an absent control, and the data to make it meaningful is right there: every row carries `due_date` and an `overdue` bucket with `days_overdue`.

**Fix.** Replace `.recent`/`.oldest` with dimensions this payload can actually order by: sort on `item.dueDate` (soonest-due first / latest-due last) or on `item.overdue?.daysOverdue` descending ("Most overdue"), keeping `.amount` and `.name` as they are. That means re-pointing `BalanceSortOption`'s two cases and their `balance_sort_recent`/`balance_sort_oldest` strings (retitle in en/ru/uz — the keys already exist in all three) and updating `BalanceListViewModel.sortedItems` (lines 165-184), which sorts on the same absent field.

> **Verifier correction:** Mostly sound, but the claim about `BalanceListViewModel.sortedItems` is wrong and that change should NOT be made: that function (BalanceListViewModel.swift:164-184) sorts over `enumerated()` and falls back to `lhs.offset < rhs.offset`, so it is an explicitly stable no-op that preserves the backend's `orderByDesc('o.id')` order — it misorders nothing and is the reason `.recent` is genuinely newest-first. Only `BalanceSortOption`'s two cases, their `systemImage`s, the `balance_sort_recent`/`balance_sort_oldest` values in en/ru/uz (values only — keys and the en/uz 1389-key parity stay intact) and `BalanceListSupport.sorted` need to change.

> **Verifier correction:** Do not re-point both cases at due_date and do not retitle the strings — 'Newest first' already tells the truth. The one-line honest fix is `case .oldest: return items.reversed()`, because the server hands back strictly newest-obligation-first, so the reversal of the filtered set IS oldest-first. That needs no localization change at all. If a due-date or most-overdue dimension is wanted, add it as a new case with new en/uz/ru keys plus its call site, rather than silently redefining an existing label.

#### [home-balances] "Pay all" throws away the currency it knows and always opens the sheet denominated in UZS

`Features/Home/BalanceListSupport.swift:13`

**Impact.** `payAll` hands `PayFlowView` nil for both currency codes; `PayFlowView.resolvedDefaultPayCurrencyCode` then resolves `MoneyCodec.normalizedCurrencyCode(defaultPayCurrencyCode) ?? "UZS"` (PayFlowView.swift:216). A user whose group debts are all in USD taps "Pay all" and gets a UZS sheet — the per-row "Record payment" path right above it does the opposite, passing `item.displayCurrencyCode` for exactly this reason. Worse, `payAllScopeOptions` groups by scope only, so a scope holding both UZS and USD obligations offers a single "Pay all" button with no way to express which currency the handover is in, and no warning that the other currency will be left behind.

**Why wrong.** The information needed is already in the items the function is iterating. Since `PaymentMethodEnum` has exactly one case (CASH), every one of these is a physical cash handover, and the currency of that handover is not a detail the payer can be left to discover inside the sheet.

**Fix.** Give `payAll` a `currencyCode: String?` parameter and build the option list per (scope, currency): in `payAllScopeOptions`, key the dictionary on the scope plus `item.displayCurrencyCode`, and title a multi-currency scope's entries with the currency (the existing confirmation dialog already handles more than one option). Pass that code through as both `defaultPayCurrencyCode` and `defaultSourceCurrencyCode`, exactly as `quickPayRequest(for:)` does at lines 204-205.

> **Verifier correction:** Sound, with one thing to state explicitly: today the DEFAULT selection makes the client send `pay_currency_code: nil` on purpose (PayFlowView.swift:305-314 documents that a guessed code must never reach the wire), so passing a real code through `payAll` changes the request body as well as the label. That is the desired behaviour here — the code would be derived from the items, not invented — but the change must go through `defaultPayCurrencyCode`, never through `resolvedDefaultPayCurrencyCode`, or the `?? "UZS"` guess leaks onto the wire.

> **Verifier correction:** Keying the dialog on (scope, currency) is heavier than the problem: it produces two same-titled 'Pay all' buttons for a mixed scope with no wording to tell them apart, which is worse than today. Simpler and safer: when every pay-eligible item in the scope shares one displayCurrencyCode, pass that code as both defaultPayCurrencyCode and defaultSourceCurrencyCode; when a scope holds more than one currency, keep nil and let the sheet's own picker decide — the preview will still show the truth.

#### [home-balances] A partly paid row shows an "Unpaid" pill directly above its own "Paid 300 000 of 500 000" progress line

`Features/Home/BalanceListRowSupport.swift:233`

**Impact.** `/me/balances` sends no `status` field, so `item.status` is nil on every row and `statusLabel` falls through to the hardcoded default, whose en value is "Unpaid" (`obligation_status_open`). The same row then renders `paymentProgress` whenever `amounts.total > 0` — which the backend always sends — so a debt with 300 000 of 500 000 already paid displays the pill "Unpaid" one line above the caption "Paid 300 000 soʻm of 500 000 soʻm" and a 60%-filled bar. On a fully unpaid row the same code prints "Paid 0 soʻm of 500 000 soʻm" with an empty bar on all 100 rows, so the pill is either contradictory or pure wallpaper, and it takes width priority over the direction caption (the code's own comment at lines 152-156 notes the caption gets crushed by it).

**Why wrong.** Two elements of the same row state opposite things about the same obligation, and the one that is wrong is the one printed in a status pill. The label is also asserted, not read: nothing in the payload supports it.

**Fix.** Return nil from `statusLabel` when `item.status` is nil — the list is a feed of open obligations by construction, so "Unpaid" adds nothing and the pill should only appear when the server actually names a status. Additionally, align `paymentProgress` with the rule the Activity screen already applies (`ActivityViewSupport.progressText`, which requires `paidAmount > 0`): show the progress line only when something has actually been paid, so an untouched debt stops carrying a 0% bar.

> **Verifier correction:** The stated precedent is wrong. `ActivityViewSupport.progressText` guards on `paidAmount > 0 || item.status != .open` (Features/Activity/ActivityViewSupport.swift:217-223) — and because `/me/balances` never sends `status`, `nil != .open` evaluates true, so Activity renders the same "Paid 0 of N" line. Activity is not already applying the stricter rule. Fixing only the balance row would make the two screens disagree in the opposite direction; gate on `paid > 0` in both places (or in one shared helper). The `statusLabel`-returns-nil half is correct as written.

> **Verifier correction:** The statusLabel half is sound. The second half misreads the precedent: ActivityViewSupport.progressText guards on `paidAmount > 0 || item.status != .open`, and since item.status is nil the optional comparison `nil != .open` is TRUE, so Activity also renders 'Paid 0 of X'. Do not 'align' with it — state the rule directly in both places: render the progress line and bar only when paidAmount > 0.

#### [money-chat-shared] Group rows are stamped and sorted by the group's CREATION date in a list documented as recency-ordered

`Features/Chats/ChatsViewSupport.swift:122`

**Impact.** A group where money moved this morning shows the date it was created ("14 May") in the trailing column and sinks below every direct chat touched more recently, because pair rows use `updatedAt` and group rows use `createdAt`. The user's busiest group can sit at the bottom of the list forever while a dormant 1:1 sits at the top, and the date beside it reads as "nothing has happened here since May" — which is false.

**Why wrong.** `ChatsView` merges pairs and groups into one list and sorts on `lastActivityAt` (`(pairItems + groupItems).sorted(by: ChatsListSupport.isMoreRecent)`, ChatsView.swift:50), and `makePairRowItem` correctly feeds it `pair.updatedAt ?? pair.createdAt` (line 85). `makeGroupRowItem` feeds creation time into the same two fields. `AppGroup` simply never decodes `updated_at` (Models/Group.swift:31-44), even though `GET /groups` paginates the Eloquent model directly (backend/app/Domain/Groups/Actions/ListUserGroupsAction.php:20-27), so `updated_at` is on the wire and is being thrown away.

**Fix.** Add `updatedAt` to `AppGroup` alongside the existing `createdAt` (one CodingKey + one `decodeIfPresent` in the existing initializer, Models/Group.swift:31/43/71 — no new file), then mirror the pair path here: `let lastActivity = group.updatedAt ?? group.createdAt` and pass it to both `timestampText:` and `lastActivityAt:`. If a deployment turns out not to send `updated_at`, the `?? createdAt` keeps today's behaviour rather than regressing.

> **Verifier correction:** The proposed fix is largely inert as written. (a) GET /groups/{id} does not return updated_at at all — backend/app/Http/Controllers/Api/Groups/ShowGroupController.php:26-47 hand-builds the payload with 'created_at' only — and GroupsViewModel.enrichGroupsWithDetailBalancesIfNeeded REPLACES the list group with the detail group wholesale (GroupsViewModel.swift:260, `sourceGroups.map { detailsById[$0.id] ?? $0 }`), so any updatedAt decoded from the list is thrown away for every hydrated group, which is most of them. Any fix must merge the list timestamps forward at line 260 rather than swapping the object. (b) Even then it buys nothing for recency, because no backend write touches groups.updated_at. The honest fix in this repo is to stop calling the field last activity for groups: either label the group row's date as "created" (or drop the trailing date for group rows) so the list does not assert a recency it cannot know, or make the timestamp derive from a source that does move (e.g. the newest chatItems createdAt already loaded for that group).

> **Verifier correction:** The proposed fix does not actually deliver recency. `groups.updated_at` only moves when the Group ROW is written (title/description/status); creating a debt or expense inside the group does not touch it — there is no `$touches` on the model, and ListUserGroupsAction.php orders by `latest('id')`, not by activity. Adopting `updated_at` would therefore swap one wrong date ("created") for another wrong date ("last renamed"), which is harder to explain, not easier. Sound options inside this repo: (a) stop asserting recency for group rows — leave `timestampText` as the creation date but stop feeding it to `lastActivityAt`, and sort dateless rows by title as `isMoreRecent` already does, so the list never claims a group is stale; or (b) keep `createdAt` and relabel. A genuine last-activity value has to come from the server (newest timeline item per group), which is out of scope for this pass — say so rather than shipping `updated_at` as if it fixed it.

#### [money-chat-shared] A realtime refresh that lands inside the 1.5s throttle window is silently DISCARDED, not deferred — the chats list keeps showing a pre-payment balance

`Features/Chats/ChatsView.swift:264`

**Impact.** Settling a debt emits a burst of realtime scope events. The first one refreshes the list; the second, arriving less than 1.5s after that refresh finished, is thrown away entirely. The Chats list (and the tab badge it publishes) then shows the balance from BEFORE the settlement until the user leaves the tab and comes back. In a money app the row says you still owe someone you just paid.

**Why wrong.** The retry loop clears `queuedReloadTargets` at the top of each iteration, then on the throttled branch re-reads that just-cleared value into `nextTargets`. `nextTargets` is therefore always empty on the throttled path, the `while !nextTargets.isEmpty` condition fails, and the loop exits without ever performing the requested load. `isLoadingChats` is also never set on this path, so nothing else re-queues it. The throttle was meant to coalesce, but it drops.

**Fix.** Defer instead of dropping. On the throttled branch, keep the targets and wait out the remaining window rather than re-reading the cleared queue, e.g. capture `let deferredTargets = nextTargets` before clearing, and on throttle `try? await Task.sleep(for: remaining)` then `continue` with `nextTargets = deferredTargets`. A minimal alternative that fixes the data loss with no timing change: move `queuedReloadTargets = []` / `queuedForceRefresh = false` to AFTER the throttle check, so a throttled iteration falls through with the caller's targets still queued.

> **Verifier correction:** The primary fix (capture the targets before clearing, sleep the remaining window, then continue) is sound. The "minimal alternative" is NOT: moving the two clears below the throttle check leaves line 265 `nextTargets = queuedReloadTargets` reading a queue that is still empty on the first iteration, so the load is dropped exactly as before; and if the assignment is removed instead, the `continue` spins a synchronous busy loop on the MainActor for up to 1.5s, which is worse than the bug. Drop that alternative and keep only the deferred version — or simplest of all, delete the throttled `continue` branch and let a throttled forced refresh fall through as a non-forced load.

> **Verifier correction:** Prefer the second (minimal) option, not the first: move `queuedReloadTargets = []` / `queuedForceRefresh = false` to AFTER the throttle check so a throttled iteration falls through with the caller's targets intact. The sleep-based variant adds a timing behaviour that nothing tests and can extend a load past a view teardown; the queue-ordering fix is a two-line move that changes no timing at all.

#### [money-chat-shared] Pair and group bubbles render the same sentence from two different key sets, and the Uzbek halves have drifted apart and are ungrammatical

`Features/Chats/MoneyChatDetailSupport.swift:22`

**Impact.** "You owe 500 000 so'm" on a debt card reads "Siz 500 000 soʻm qarzsiz" in a 1:1 chat and "Siz 500 000 soʻm qarzingiz bor" in a group chat — the second mixes a 2nd-person subject with a 3rd-person possessive existential and needs "Sizning …" or "…qarzdorsiz" to be grammatical. Likewise "You are owed %@" is "Sizga %@ qarz" in pair and "Sizga %@ qarzi bor" (subjectless) in group. The Uzbek user sees the same fact phrased two different, partly broken ways depending on which thread they opened.

**Why wrong.** `MoneyChatSurfaceCopy.detailTextConfig` routes `.pair` and `.group` to disjoint key sets for an identical sentence. Verified against the catalogs: en and ru are BYTE-IDENTICAL across each pair (`you_owe`/`detail_you_owe` both "You owe %@" / "Вы должны %@"), which proves these are duplicates rather than deliberately different copy — and the only language where they differ, uz, is the one that drifted. The same split hits the group hero: `label_group_owes_you` = "Guruh sizga qarz" and `label_you_owe_group` = "Siz ushbu guruhda qarz" are predicate-less where the pair equivalents (`title_you_are_owed`, `you_need_to_pay`) are complete sentences, and "settled" has three different Uzbek renderings in this one feature (`settled` = "Toʻlangan", `label_group_settled` = "Guruh hisoblashtirilgan", `chat_all_settled` = "Hammasi hisoblashgan").

**Fix.** Collapse the duplicate: point the `.group` case at the pair keys (`you_are_owed` / `you_owe` / `settled`) — safe because en and ru are already identical, and it inherits the grammatical uz. Leave the now-orphaned `detail_you_owed`/`detail_you_owe`/`label_settled` entries in place (removing keys is a separate cleanup) or delete them from all three catalogs together to keep en/uz key-for-key. Separately, fix the group hero uz strings in place: `label_group_owes_you` → "Guruh sizga qarzdor", `label_you_owe_group` → "Siz ushbu guruhga qarzdorsiz", `label_group_settled` → "Guruhda hammasi hisoblashildi".

> **Verifier correction:** Collapsing .group onto the pair keys is right, but "it inherits the grammatical uz" is wrong — the pair form is the worse of the two. "Siz %@ qarzsiz" reads as "you are WITHOUT debt" (-siz is the privative suffix) and is the more damaging string in a debt app. Fix the uz text first, then collapse: you_owe → "Siz %@ qarzdorsiz", you_are_owed → "Sizga %@ qarz berilgan" (or "%@ sizga qarzdor"). Also drop the label_settled part of the change — it is byte-identical to `settled`, so pointing settledKey at either is a no-op and only the key-count cleanup is at stake. Keep en/uz key-for-key if any keys are deleted.

> **Verifier correction:** Do not route `.group` at the pair keys as the primary fix — that inherits "Siz %@ qarzsiz", which is itself ambiguous in Uzbek (the -siz suffix reads as the privative "without debt" as readily as the 2nd-person copula). Fix the Uzbek strings themselves, in place, in all three uz entries: you_owe → "Sizning %@ qarzingiz bor", detail_you_owe → same, you_are_owed / detail_you_owed → "Sizga %@ qarzdor" (or "Sizga %@ qaytarilishi kerak"). That is a strings-only change, touches no Swift, keeps every key referenced, and preserves en/uz key-for-key parity. Collapsing the duplicate key sets is then an optional follow-up, not the fix — and if it is done, the orphaned detail_* keys must be deleted from en AND uz together or the 1389/1389 parity breaks. The group-hero uz corrections as proposed are sound.

#### [money-chat-shared] Every money bubble's "who and when" byline fails WCAG AA contrast in light mode (≈4.2:1, ≈3.9:1 on settled cards)

`Features/Chats/MoneyConversationBubbleSections.swift:28`

**Impact.** The line that says who recorded the money and when — "Aziza • Today 14:32", the attribution on a financial record — is the faintest text on the card, at 11pt. In daylight, on a cheap screen, or for an older user (the stated audience), it is the first thing that becomes unreadable. On a settled or closed card, whose fill is `surfaceAlt` rather than white, it is worse still.

**Why wrong.** `contentTertiary` dilutes an already-secondary token by a further 18%. Composited: `AppColors.textSecondary` light = #5F5E5A at 82% over `AppColors.surface` light = #FFFFFF gives ≈#7C7B78, a contrast ratio of ≈4.23:1 against white — under the 4.5:1 AA threshold for text this size. Over `bubbleFill` for a closed card (`palette.surfaceAlt` = #F7F6F3, MoneyConversationBubbleSections.swift:9) it drops to ≈3.93:1. The un-diluted token clears comfortably at ≈6.5:1, and the dilution also weakens the `lightHighContrast` variant that the Increase Contrast setting is supposed to strengthen.

**Fix.** Delete the dilution: `var contentTertiary: Color { AppColors.textSecondary }` (one line, keeps every call site). Hierarchy on that row is already carried by `.font(.caption)` against the `.subheadline` title and `.title2` amount above it, so nothing visually collapses — and the High Contrast variants start working again.

#### [auth-onboarding] After the 5-attempt OTP lockout the step becomes a silent dead end: the explanation is erased by the first keystroke and a complete 6-digit code does nothing

`Features/Auth/AuthStep1PhoneView.swift:483`

**Impact.** On auth.otp_attempts_exceeded the user is told 'Too many incorrect attempts. Request a new code to continue.' The instant they touch a digit that line disappears (setOTPCode nils errorMessage), and because step 2 has no submit button at all, typing all six digits produces nothing - no spinner, no error, no navigation. The screen just sits there with six digits in it. A person who did not read the message in the second before typing has no way to learn why the app stopped responding.

**Why wrong.** verifyOTP sets isPhoneOTPSent = false on lockout (AuthViewModel.swift:515). submitOTPIfComplete then bails on that guard and returns without any user-visible consequence, while step 2's bottom slot is `bottom: { _ in EmptyView() }` (line 403-405) so there is no manual Verify control to fall back on. Meanwhile setOTPCode (AuthViewModel.swift:126-129) clears errorMessage unconditionally, wiping the only explanation.

**Fix.** Two edits, no new files. (1) In submitOTPIfComplete, before returning, if code.count == 6 and !viewModel.isPhoneOTPSent set viewModel.errorMessage = "auth_otp_attempts_exhausted".localized so the dead challenge re-announces itself. (2) In AuthViewModel.setOTPCode, only clear errorMessage when isPhoneOTPSent is true, so the lockout copy survives typing.

> **Verifier correction:** Both edits are sound and stay in-file. Minor: gate edit (1) on `autoSubmittedCode != code` too, or the message will be re-assigned on every keystroke past six digits. Severity corrected from high to medium because the visible Resend control (Step2, lines 386-399) is a working exit.

> **Verifier correction:** Both edits are sound and stay inside existing files with existing keys. Minor caution on (2): gating the errorMessage clear on isPhoneOTPSent also means a step-1 validation message (auth_enter_valid_phone) would survive typing in the code field — restrict the condition to currentStep == 2 or clear only when isPhoneOTPSent is true AND the code is being shortened.

#### [auth-onboarding] Step 1 never reads resendAvailableAt, so a throttled Send code has no countdown and the button stays enabled for an unwinnable retry loop

`Features/Auth/AuthStep1PhoneView.swift:96`

**Impact.** When requestOTP is refused with auth.otp_resend_cooldown or auth.otp_resend_limit the user never leaves step 1 (go(to: 2) only runs on success). They see 'A code was just sent...' or 'Too many code requests. Please wait and try again.' with a fully enabled Send code button and no duration anywhere. Tapping it earns the identical 429 forever. The wait can be up to a full hour (max_sends_per_hour = 5), and the app has the exact number - it just never shows it on this screen.

**Why wrong.** requestOTP's catch stores the server's retry_after into resendAvailableAt (AuthViewModel.swift:449-451), but that property is only consumed by Step2PhoneCodeView.resendSecondsRemaining. Step1PhoneView's CTA is gated purely on canRequestOTP (phone.count == 9), so the cooldown it just learned about is invisible on the one screen where the failure actually happened.

**Fix.** Wrap step 1's CTA in the same TimelineView(.periodic(from: .now, by: 1)) step 2 already uses, disable it while resendAvailableAt is in the future, and title it with the remaining wait (reuse resend_code_in, or the m:ss clockLabel per the next finding). All edits stay inside AuthStep1PhoneView.swift.

> **Verifier correction:** Fix is sound and self-contained. Severity corrected from high to medium: a localized error sentence IS shown (auth_otp_cooldown / auth_otp_rate_limited both say 'wait'), so the user is not lied to — they are only denied the duration and allowed to re-tap into the same refusal.

> **Verifier correction:** Fix is sound but incomplete. Also give step 1 a way back into the code screen while a send is still live: when viewModel.isPhoneOTPSent is true and the number is unchanged, the CTA should read 'Enter code' and call go(to: 2) rather than burning another SMS. That removes the trap; the countdown alone only labels it.

#### [auth-onboarding] The resend countdown prints raw seconds, so the hourly SMS cap reads 'Resend code in 3593 s'

`Features/Auth/AuthStep1PhoneView.swift:388`

**Impact.** The backend's auth.otp_resend_limit hands back retry_after of up to 3600 seconds (oldest challenge in the hour window + 1h). The resend button then renders 'Resend code in 3593 s' / 'Отправить снова через 3593 с' / 'Qayta yuborish: 3593 soniya', ticking down one second at a time for an hour. Nobody reads 3593 seconds as 'about an hour'; it reads as a bug or a huge arbitrary number, and it is the only place the wait is communicated at all.

**Why wrong.** resendSecondsRemaining returns whole seconds and the label formats them with resend_code_in = "Resend code in %d s", a string only sensible below 60. The same view already owns a m:ss formatter (clockLabel, line 459-461) used for the code-expiry notice, but the resend button does not use it - and even m:ss is wrong above 60 minutes.

**Fix.** Format the wait with a duration formatter rather than a raw %d: below 60s keep resend_code_in, above that use Self.clockLabel(for:) inside a %@ variant (a new key alongside auth_code_expires_in, added to en/ru/uz with a Swift call site here). Both changes live in AuthStep1PhoneView.swift plus the three .strings files.

> **Verifier correction:** Fix is sound, but the new key must be a %@ variant (e.g. resend_code_in_clock) added to en/ru/uz with the call site in this file — a %d→%@ change to the EXISTING resend_code_in would crash-format nothing but would silently break any other consumer; there is none today, so either route works. Severity corrected from high to medium: it degrades only when the server hands back a wait longer than a minute, and the value shown is at least honest.

> **Verifier correction:** Sound in shape, but clockLabel gives '59:53' for the hourly cap, which is barely better. Use a coarse duration instead: keep resend_code_in below 60s, and above it render minutes ('Resend code in about %d min') via one new key added to en/ru/uz with the call site here — that satisfies the parity rule and reads correctly in all three languages, where a bare m:ss does not.

#### [auth-onboarding] errorMessage survives step navigation, so an OTP error is rendered under the phone field on step 1

`Features/Auth/AuthViewModel.swift:64`

**Impact.** Type a wrong code, tap the back chevron, and step 1 shows a red triangle with 'That code is incorrect. Check it and try again.' underneath the phone number field - a message about a code, on a screen that has no code field. The same leak carries MyID errors ('Accept the required terms', session failures) backwards onto the phone screen when the user steps back from step 3. The message only clears if the user edits a phone digit.

**Why wrong.** go(to:) mutates navDirection and currentStep and nothing else; no step-entry code path resets errorMessage. Step1PhoneView renders AuthErrorText(viewModel.errorMessage) unconditionally at line 90, and its onAppear only calls focusPhoneIfReady/syncPhoneText.

**Fix.** Clear errorMessage inside go(to:) on BACKWARD navigation (navDirection == .back), which is the only case where the message belongs to a step the user is leaving. Forward jumps must keep it, because restartPhoneConfirmation and applyMyIDCompletionFailure deliberately set a message and then navigate.

> **Verifier correction:** The proposed fix is UNSOUND. Clearing on `navDirection == .back` would erase three deliberate messages that are set immediately before a BACKWARD jump: startMyIDSession's spent-token guard sets auth_confirm_phone_before_myid then `go(to: 1)` from step 3/4 (AuthViewModel.swift:572-573); restartPhoneConfirmation does the same (813-818); setMyIDSDKError sets auth_myid_details_mismatch then `go(to: 3)` from step 4 (221-225). Correct fix: clear errorMessage in the user-initiated back handlers only — goBackToPhone (AuthStep1PhoneView.swift:500-503) and AuthMyIDDetailsView.goBack (200-203) — or add a `clearingError: Bool = false` parameter to go(to:) that the two back handlers pass. Severity corrected from high to medium: it is a stale, non-blocking line.

> **Verifier correction:** The proposed fix is UNSOUND as written. Its own rationale assumes restartPhoneConfirmation and applyMyIDCompletionFailure are forward jumps — they are not. restartPhoneConfirmation sets errorMessage then go(to: 1) from step 3 (AuthViewModel.swift:813-818) and applyMyIDCompletionFailure sets errorMessage then go(to: needsPhoneReconfirmation ? 1 : 3) from step 4 (770-773); by go(to:)'s own rule (line 66) both are .back, so clearing on backward navigation would erase exactly the two messages the fix says it preserves. Clear it at the user-initiated affordance instead — nil errorMessage inside goBack()/goBackToPhone (or in Step1PhoneView.onAppear when navDirection == .back and the message was not just assigned) — which leaves both deliberate paths intact.

#### [auth-onboarding] restartWithDifferentPhone wipes the terminal-failure explanation, dropping the user on a blank phone screen with no reason given

`Features/Auth/AuthViewModel.swift:824`

**Impact.** The two answers the contract says cannot be retried - 'This phone number already belongs to a different verified person' and 'This passport is already linked to another account' - are shown with a CTA labelled 'Use a different number'. Tapping it clears the message and the phone field and returns to step 1 completely blank. The user is back at the start with zero indication of what happened or that re-entering the same number is pointless, so the most likely next action is to retype the number that was just rejected.

**Why wrong.** The sibling recovery path restartPhoneConfirmation() (line 813-818) deliberately keeps an explanation (errorMessage = auth_confirm_phone_before_myid) across the same navigation. restartWithDifferentPhone nils it instead, and showsVerificationRestartNotice is false, so step 1 renders nothing.

**Fix.** Keep the reason across the reset: capture terminalFailure.messageKey before clearing and assign it to errorMessage after setPhoneDigits(from: "") (setPhoneDigits itself nils errorMessage, so the assignment must come last). Both auth_myid_pinfl_conflict and auth_myid_pinfl_already_linked already exist in all three languages.

> **Verifier correction:** Fix is sound, including the ordering caveat (setPhoneDigits nils errorMessage, so the assignment must come after it). Severity corrected from high to medium: the user has just read the same explanation on step 4 before tapping the CTA, so this is lost context on a deliberate action rather than an unexplained event.

> **Verifier correction:** If touched at all, do not re-assert the message on step 1; instead branch the CTA title on myIDTerminalFailure so pinflAlreadyLinked offers a support/sign-in route rather than 'Use a different phone number', which cannot resolve a passport conflict.

#### [auth-onboarding] 'No required legal documents are available. Please try again later.' is shown for the healthy no-consent-needed case, contradicting the pre-ticked consent toggle right below it

`Features/Auth/AuthMyIDDetailsView.swift:100`

**Impact.** When the server legitimately answers acceptance_required=false with an empty document list, AuthViewModel sets acceptedLegalTerms = true, so the user sees a consent toggle already switched ON labelled 'I have read and accept the required terms' sitting directly under a line telling them no documents are available and to try again later. The screen simultaneously says nothing is wrong and something is wrong. The identical string also renders when the fetch FAILED, so the two opposite states are indistinguishable.

**Why wrong.** The card branches only on requiredLegalDocuments.isEmpty && !isLoading, which is true for both the success-with-nothing-to-sign case (AuthViewModel.swift:543) and the network-failure case (AuthViewModel.swift:545-548). One error-flavoured string serves both.

**Fix.** Split the branch on whether the load succeeded. When acceptedLegalTerms is already true (server said nothing to accept), hide this line and the toggle entirely - there is nothing to consent to. Keep auth_no_legal_documents only for the failure case, alongside the existing AuthErrorText.

> **Verifier correction:** Fix is sound. One caveat: hiding the Toggle entirely when acceptedLegalTerms is already true also hides it in the (rare) case where the server said acceptance_required with an empty list — but that combination cannot set the flag (line 543 requires both), so the branch is safe. Prefer keying the branch on an explicit load-outcome state (loaded-empty vs failed) rather than on acceptedLegalTerms, so the two cases stay distinguishable if 543 ever changes.

> **Verifier correction:** Sound. Add one detail: distinguishing the two cases needs a stored flag, since requiredLegalDocuments.isEmpty is identical in both — carry the outcome on the existing view model (e.g. set errorMessage on failure only, and key the 'nothing to accept' branch on acceptedLegalTerms == true) rather than adding a type or file.

#### [auth-onboarding] Loading the legal documents silently un-ticks a consent the user already gave

`Features/Auth/AuthViewModel.swift:543`

**Impact.** If the terms fetch fails on step 3, the user can still tick the consent toggle (it is always interactive) and tap Continue. startMyIDSession then re-runs the fetch, which on success overwrites acceptedLegalTerms with false, visibly un-ticking the switch the user just turned on, and the guard immediately below refuses with 'Accept the required terms'. From the user's side the app un-checked their box and then blamed them for it, with no line saying new terms just arrived.

**Why wrong.** loadRequiredLegalDocuments assigns acceptedLegalTerms unconditionally rather than only seeding it, and startMyIDSession calls it lazily (line 555-557) at the exact moment the user's own value is live.

**Fix.** Only widen the flag, never narrow it: acceptedLegalTerms = acceptedLegalTerms || (response.data.acceptanceRequired == false && response.data.requiredDocuments.isEmpty), and when newly fetched documents arrive after a user tick, show the existing auth_accept_required_terms line explaining that the terms just loaded and need a fresh look.

> **Verifier correction:** The proposed `acceptedLegalTerms = acceptedLegalTerms || …` widening is UNSOUND as a consent mechanism: it converts a tick made while zero documents were on screen into acceptance of documents the user has never seen, and those hashes are then posted as acceptedRequest (AuthViewModel.swift:583). Correct fix: make the blind tick impossible instead — disable the Toggle while `requiredLegalDocuments.isEmpty && !acceptedLegalTerms` (i.e. terms not successfully loaded), and keep line 543 as the single source of truth. If a tick must survive, only preserve it when the newly fetched document set is identical to the one that was on screen.

> **Verifier correction:** The proposed fix is UNSOUND. `acceptedLegalTerms = acceptedLegalTerms || ...` would treat a tick made while the list was empty as acceptance of documents that arrived afterwards and were never displayed — the client would then post acceptedDocuments (line 590) for versions the user never saw. Keep the reset; fix only the explanation: when a load lands documents while acceptedLegalTerms was true, set errorMessage to the existing auth_accept_required_terms (or a review-the-newly-loaded-terms line) and scroll the card into view, so the un-tick reads as 'here are the terms' rather than 'you did not consent'.

#### [auth-onboarding] Onboarding step 5/6 failures bypass ErrorMessageResolver and blame the network or a pull-to-refresh that does not exist

`Features/Auth/AuthViewModel.swift:1005`

**Impact.** 'Skip for now' on the name step shows 'Couldn't load your details. Pull down to refresh.' - the auth scaffold is a plain ScrollView with no .refreshable anywhere, so the one instruction given is impossible to follow. completeAuth on the contacts step is the same shape: any failure, including a 401 or a 403, prints 'Sign-in couldn't be completed. Check your connection and try again.' to a user whose connection is fine. This is exactly the M33/M35/M37 misattribution class, self-inflicted here rather than caused by a codeless 422.

**Why wrong.** Both catch blocks hardcode a single string and never consult ErrorMessageResolver, so mapped machine codes (auth.user_inactive, identity.name_locked, resource_not_found) that DO have localized copy are discarded. updateProfile at line 971-978 already does the right thing - it falls back only when the resolver has nothing better - so the pattern exists in the same file.

**Fix.** Mirror updateProfile: let readable = ErrorMessageResolver.readableMessage(for: error); errorMessage = readable == ErrorMessageResolver.fallbackMessage ? <a new onboarding-specific key> : readable. And replace error_fetch_user here with copy that does not promise pull-to-refresh - the existing failed_complete_signin is closer, or add one key across en/ru/uz with a call site.

> **Verifier correction:** Fix is sound. Simplification: no new key is needed for skipProfileSetup — reuse `failed_complete_signin` or `error_try_again`; the only mandatory change is dropping the pull-to-refresh instruction, since error_fetch_user is used elsewhere (it is a shared key, so do not reword it in place without checking its other call sites).

> **Verifier correction:** Sound, and no new key is actually needed for the worse half: error_fetch_user's 'pull down to refresh' is the whole defect, and the existing error_try_again / failed_complete_signin copy already fits a tap-again screen. Prefer reusing an existing key here over adding one, since a new key must be added to en/ru/uz and wired to a call site to satisfy the convention.

#### [auth-onboarding] A token invalidation after MyID silently returns the user to the welcome screen with no explanation

`Features/Auth/AuthViewModel.swift:720`

**Impact.** Once MyID completes, the app clears the marker that would explain a restart. If the session token is then rejected on step 5 or 6 (a 401 on /me or on the name save), handleSessionExpired tears the session down and the whole view tree swaps back to the welcome page. Someone who has just handed over a passport and a face scan is dropped at 'Get started' with no message at all, and the natural conclusion is that the verification failed and has to be redone from scratch.

**Why wrong.** AppState.handleSessionExpired -> clearLocalSessionState() sets .signedOut without publishing any reason, and AuthViewModel.bootstrap's .signedOut branch reads showsVerificationRestartNotice from wasVerificationInProgress(), which completeMyID has already set to false on the line quoted below. So the one notice designed for exactly this situation is guaranteed not to fire.

**Fix.** Have AppState.handleSessionExpired re-arm the marker (or publish a signed-out reason) when the state being torn down was .onboarding, so Step1PhoneView's existing auth_verification_restarted banner explains the reset instead of leaving a blank screen. No new key needed.

> **Verifier correction:** The fix as written is not directly implementable: verificationInProgressKey, wasVerificationInProgress and setVerificationInProgress are all `private static` on AuthViewModel (45, 110-124), so AppState cannot re-arm the marker without widening access. Cheaper and self-contained: in bootstrap's .signedOut branch use `showsVerificationRestartNotice = Self.wasVerificationInProgress() || currentStep > 1` before resetting currentStep — the view model already knows it was mid-flow. Also confirm the copy fits (auth_verification_restarted, en:1177, says verification starts over and the number is safe to re-enter — it does).

> **Verifier correction:** Sound, and correctly needs no new key. Gate the re-arm on the torn-down state being .onboarding so a normal signed-in expiry (which lands on a different screen entirely) does not start showing a verification-restart banner.

#### [error-surfacing] Laravel's `errors` map is decoded, stored, unit-tested — and rendered nowhere, so the only actionable content on a code-less 422 is discarded

`Core/APIClient.swift:314`

**Impact.** On the one class of failure where the server actually explains itself per-field ("amount must not be greater than 999999999999", "participants is required"), the user sees none of it. Create Debt, Create Expense, Create Bundle, Add Members, Edit Name and the Pay sheet all swallow the field map and print the generic connectivity sentence instead, leaving the person staring at a form with no idea which field is wrong.

**Why wrong.** `serverErrorPayload` captures `errors` into `fieldErrors`, `APIErrorPayload` documents it as "Laravel's validation map, field name to sentences", and `fieldMessages(for:)` exists to read it — but a repo-wide grep for `fieldErrors`/`fieldMessages` outside APIClient.swift returns only QarzQursTests/AppCapabilitiesTests.swift:1715-1716. Not one view or view model consumes it. The plumbing was built and never connected.

**Fix.** The server's field sentences are English prose and must not be shown verbatim (contract §1). Use their *presence and keys* instead. Add to APIErrorPayload (Core/APIClient.swift, existing file): `var invalidFieldKeys: [String] { Array(fieldErrors.keys) }`. Then in the new 422 branch from finding #1, when `!fieldErrors.isEmpty`, map the known backend field names to localized field labels the app already ships (`amount`, `title`, `participants`, `display_name`, `due_date`, `currency_code`) and render "Check: {Amount}, {Participants}" via a new `error_status_invalid_fields` format key. Where a field name has no mapping, fall back to `error_status_invalid_input`. This keeps localization off `code`/keys, never off `message`, while giving the person the one thing they need — which field.

> **Verifier correction:** The mapping step is unsound as written. Laravel emits dotted and indexed field paths (`participants.0.user_id`, `custom_shares.2.amount`, `items.0.amount`), so `Array(fieldErrors.keys)` will miss a flat `amount`/`participants` label table on exactly the nested forms that produce the most 422s. Normalize first — drop numeric path components and take the leading segment — before lookup, then de-duplicate and sort the resulting labels so the sentence does not reshuffle between renders. Everything else (presence-and-keys only, never the server's English sentences) is correct and consistent with contract §1.

> **Verifier correction:** Mostly sound — using key presence rather than the server's English sentences respects the §1 rule. Two corrections: (a) Laravel emits nested keys (`participants.0.user_id`, `shares.2.amount`), so `invalidFieldKeys` must reduce each key to its root segment before lookup or the map will miss on exactly the array-shaped validators that fail most; (b) drop the "map six field names" ambition — hardcoding a backend field-name table in the client is drift-prone. Ship only the reliable half: when `fieldErrors` is non-empty, resolve `error_status_invalid_input` ("Check what you entered"); add the per-field label mapping later, per screen, where the screen already owns localized labels for its own inputs.

#### [error-surfacing] ExpensesViewModel renders `error.localizedDescription` at four sites, leaking "(Swift.CancellationError error 1.)" and device-language Foundation prose into a uz/ru UI

`Features/Expenses/ExpensesViewModel.swift:32`

**Impact.** Two distinct leaks in the expense screens (rendered at ExpenseDetailView.swift:395, CreateExpenseView.swift:251 and BundleAddItemsView.swift:135). (a) `APIClient.joinInFlightGET` resumes a detached caller with a bare `CancellationError()` (Core/APIClient.swift:283) — a Swift `CancellationError` is not a `LocalizedError`, so its `localizedDescription` is the raw "The operation couldn't be completed. (Swift.CancellationError error 1.)", which is what an Uzbek user sees in the red error banner after a routine navigate-away-and-back. (b) For a `URLError`, `localizedDescription` is Foundation's string in the DEVICE language, not the app's — an Uzbek-speaking user on an English phone gets "The Internet connection appears to be offline." The resolver's `transportKey` (ErrorMessageResolver.swift:90-108) exists specifically to prevent this and is bypassed. Sites: lines 32 (fetchExpenses), 117 (add payment), 133 (closeExpense), 311 (fetchPairParticipants). The neighbouring `fetchExpenseDetails` at line 60 does it correctly, which shows this is an oversight, not a policy.

**Why wrong.** `localizedDescription` on an arbitrary `Error` is developer diction localized to the device, not the app. The repo has exactly one sanctioned way to turn an error into user copy and this file skips it in four of its six catch blocks.

**Fix.** Replace all four occurrences with `errorMessage = ErrorMessageResolver.readableMessage(for: error)`, matching line 60 in the same file. Then add the cancellation guard from finding #6 so the CancellationError case shows nothing at all rather than a generic sentence.

> **Verifier correction:** Correct, but the ORDER matters and the finding does not say so. In these catch blocks `isLoading = false` is assigned before `errorMessage` (ExpensesViewModel.swift:30-32); if finding #6's `guard !isCancellation(error) else { return }` is placed "at the top of each catch block" as written there, it will skip the `isLoading = false` and leave the expense list spinning forever after a routine tab switch. Reset the loading flags first, then guard, then assign.

#### [error-surfacing] Cancelled requests become visible "Something went wrong. Check your connection" banners in 13 of 15 view models — the resolver hands the decision to callers and almost no caller decides

`Core/ErrorMessageResolver.swift:99`

**Impact.** Ordinary navigation produces phantom failures. Switching tabs, backing out of a chat mid-load, or pull-to-refreshing twice cancels an in-flight task; `APIClient` throws `CancellationError` (APIClient.swift:283) or a `URLError.cancelled`, and the catch block paints a red error banner telling the user to check a connection that is working perfectly. Only BalanceListViewModel.swift:36-56 and GroupDetailViewModel.swift:228-233 filter it. DebtsViewModel, ExpensesViewModel, PairsViewModel, PairDetailViewModel, GroupsViewModel, BundlesViewModel, ActivityViewModel, ContactsViewModel, UsersViewModel, PayViewModel, HomeViewModel and AppState all surface it as a real error.

**Why wrong.** `transportKey` deliberately returns nil for `.cancelled` and documents the intent — "Callers decide whether a cancelled request is worth surfacing" — but the surrounding `readableMessage(for:)` then falls through to `fallbackMessage` at line 31, so a caller that does nothing special gets the generic sentence rather than silence. Two identical private `isTransientCancellation` helpers were written in two files, which is the tell that this belonged in Core all along.

**Fix.** Hoist the predicate into ErrorMessageResolver (existing file, no pbxproj work):
    static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }
Then add `guard !ErrorMessageResolver.isCancellation(error) else { return }` at the top of each catch block that assigns an errorMessage, and delete the two duplicated private helpers in BalanceListViewModel.swift:36 and GroupDetailViewModel.swift:228 in favour of it. (Drop BalanceListViewModel's `error.localizedDescription == "cancelled"` string comparison at line 53 while doing so — it is a fourth prose match that only works in English.)

> **Verifier correction:** Sound. One note in support: the `error.localizedDescription == "cancelled"` comparison the fix proposes deleting sits at BalanceListViewModel.swift:53-56, and the comment immediately above it (lines 49-52) already documents it as vestigial from the pre-typed-payload era — so removing it is safe, not merely tidy.

> **Verifier correction:** Sound, and hoisting into ErrorMessageResolver keeps it inside an existing file. Two corrections: (a) place the guard AFTER the `isLoading = false` / `isLoadingMore = false` resets in each catch, not at the top — a top-of-catch return strands the spinner (see BalanceListViewModel.swift:88, which already does this correctly, versus the naive placement); (b) dropping the `error.localizedDescription == "cancelled"` comparison at BalanceListViewModel.swift:53 is correct and safe — the comment above it already records that the flattened-sentence path it defended no longer exists.

#### [error-surfacing] 25 of 33 AppErrorBanner call sites drop the typed payload, so the contract's recovery grammar is bypassed and a 404 on a deleted debt offers a Retry that can only 404 again

`Features/Debts/DebtDetailView.swift:72`

**Impact.** `AppErrorBanner` was built to obey the status policy — no Retry on a 403 ("the answer will not change"), no Retry on a 404 (refresh instead), a live countdown on a 429 — but only via the optional `serverError:` parameter, which 25 of 33 non-DEBUG call sites omit. Nine of those omitting sites still render a Retry button. The clearest damage is Debt Detail: open a debt a counterparty just deleted, get 404 `pair.debt_not_found` -> "This is no longer available", and the screen hands the user a Retry that re-issues the same 404 forever. Same shape at BundleDetailSections.swift:73 (missing bundle), BundleAddItemsView.swift:135/228, ActivityViewSections.swift:29/320, ContactsViewSections.swift:282, PayFlowInputCards.swift:450/462. A 429 anywhere in that set shows an immediate Retry that just earns another 429 instead of the countdown the banner already knows how to draw.

**Why wrong.** The banner defaults to `.retry` when `serverError` is nil (Core/DesignSystem.swift:634-636), so omitting the parameter silently opts out of the whole policy. The convenience initialiser `AppErrorBanner(message:error:onRetry:)` at DesignSystem.swift:708-710 exists to make passing it free, and the eight sites that were fixed (BalanceListView, the three HomeViewSections, GroupDetailSections, AddMembersView, ChatsView, CreateExpenseSections) prove the pattern — the sweep just stopped short.

**Fix.** Store the payload wherever the sentence is stored, then pass it. DebtsViewModel already has `errorMessage`; add `@Published private(set) var errorPayload: APIErrorPayload?` set via `APIErrorPayload.from(error)` in the same catch blocks (DebtsViewModel.swift:33, 57, 115, 170, 193, 224, 244) exactly as GroupDetailViewModel.swift:95-96 does, then here use `AppErrorBanner(message:..., onRetry: ..., serverError: viewModel.errorPayload)`. Repeat for BundlesViewModel, ActivityViewModel, ExpensesViewModel and PayViewModel and update their nine banner sites. For the sites whose sentence came from a non-server source, the existing `AppErrorBanner(message:error:onRetry:)` convenience initialiser is a one-token change.

> **Verifier correction:** Sound. Correct the headline count to 24 of 32 non-DEBUG call sites (8 already pass `serverError`).

> **Verifier correction:** Sound and cheap — GroupDetailViewModel.swift:95-96/222-223 is the working template, and `AppErrorBanner(message:error:onRetry:)` at DesignSystem.swift:708-710 already exists for the rest. Prioritise the two sites where the message and the affordance actively disagree (DebtDetailView.swift:72, BundleDetailSections.swift:73 — both can render "this is no longer available" beside a live Retry) and treat the other twenty-two as follow-on tidy-up rather than shipping a seven-view-model sweep for a low-severity defect.

#### [error-surfacing] AppErrorBanner never announces itself, so a failed Save is completely silent to VoiceOver on every create form in the app

`Core/DesignSystem.swift:638`

**Impact.** A VoiceOver user taps Save on Create Debt, Create Expense, Create Group, Create Bundle, Create Pair Debt or Add Bundle Items; the request fails; a red banner appears somewhere in the scroll view; nothing is spoken and focus does not move. The button reads as dead. They will tap it repeatedly. Only two surfaces in the whole app announce their failures — PayFlowSections.swift:203 posts a raw announcement and AuthErrorText.swift:40-46 does it for the auth steps — and both had to hand-roll it because the shared banner does not.

**Why wrong.** `AppErrorBanner` is documented as "The one error surface" but renders a plain `Label` inside a `VStack` with no announcement, no `.accessibilityAddTraits(.isStaticText)` focus move, and no `onAppear`/`onChange` hook. The app already has the sanctioned channel — `AppAccessibility.announce` at DesignSystem.swift:750-756, which correctly no-ops when VoiceOver is off — sitting 100 lines below in the same file, unused by the banner.

**Fix.** Add two modifiers to the banner's outermost view in Core/DesignSystem.swift (no new file):
    .onAppear { AppAccessibility.announce(message) }
    .onChange(of: message) { AppAccessibility.announce($0) }
That fixes all 33 call sites at once. Then delete the now-duplicated raw `UIAccessibility.post` at PayFlowSections.swift:203 so the pay sheet does not speak the same sentence twice.

> **Verifier correction:** The `onChange` line as written is a latent bug. `.onChange(of: message) { AppAccessibility.announce($0) }` is ambiguous on an iOS 17+ target: the modern two-parameter overload binds `$0` to the OLD value, so the banner would announce the PREVIOUS sentence on every change. Write it explicitly as `.onChange(of: message) { _, newValue in AppAccessibility.announce(newValue) }`. The `.onAppear` half is fine as proposed, and deleting the now-duplicated raw post at PayFlowSections.swift:203 is correct.

> **Verifier correction:** Right idea, wrong syntax for this codebase: the repo uses the iOS-16 single-parameter form (`.onChange(of: message) { newValue in ... }` — AuthErrorText.swift:40, PayFlowSections.swift:198), so `{ AppAccessibility.announce($0) }` should follow that shape and guard the non-empty case as AuthErrorText does. Deleting the raw post at PayFlowSections.swift:203 is correct, but keep the `scroll(proxy, to: .error, anchor: .bottom)` on the line above it — that is the sighted user's affordance and is unrelated.

#### [accessibility] A completed cash payment is never announced to VoiceOver — only the failure is

`Features/Payments/PayFlowSections.swift:195`

**Impact.** A VoiceOver user taps "Pay", the sheet spins, and then… nothing is spoken. The bottom bar silently swaps from Pay to Done, a result card is inserted mid-scroll, and focus never moves — so the only feedback for the app's single most consequential action (recording a cash handover that the other party must confirm) is a haptic buzz that is identical in shape to the failure buzz. The same user IS told, out loud, when the payment fails, because the error branch three lines below posts an announcement. So the user learns "silence means it probably worked" and has to hunt by swipe through the sheet to find out whether the outcome was Recorded, Awaiting confirmation, Not recorded or Mixed — four materially different money outcomes.

**Why wrong.** `PayFlowScreen` has two sibling `onChange` handlers on the same `ScrollViewReader`. The execution handler scrolls and stops; the error handler scrolls AND announces. An async result that mutates the screen without moving focus is exactly the case `AppAccessibility.announce` was hoisted into Core for (Core/DesignSystem.swift:745-757: "Screens that mutate or fail without a focus change … otherwise leave a VoiceOver user in silence"), and the pay flow uses it for failure but not for success. The outcome string is already computed and localized: `PayFlowExecutionResultCard.outcomeTitle` (PayFlowSections.swift:306-314) maps the outcome onto `pay_recorded` / `pay_cash_confirmation_pending` / `pay_cash_not_recorded` / `pay_cash_mixed_title` / `pay_cash_no_request_title`, all of which already exist in all three .strings files. `PayFlowScreen` already calls `PayFlowComponentSupport.executionOutcome(for:)` itself at line 59 to build `executionEyebrow`, so the fact is in scope at the announcement site.

**Fix.** Promote the outcome copy out of the private card so both call sites share it: move `outcomeTitle`/`outcomeDescription` onto `PayFlowComponentSupport` (Features/Payments/PayFlowComponentSupport.swift, an existing file) as `static func outcomeTitle(_ outcome: PayExecutionOutcome) -> String` and have `PayFlowExecutionResultCard` call it. Then in the execution handler: `guard hasExecution, let outcome = executionOutcome else { return }; scroll(proxy, to: .execution, anchor: .top); AppAccessibility.announce(PayFlowComponentSupport.outcomeTitle(outcome))`. Use `AppAccessibility.announce`, not a raw `UIAccessibility.post` — it already guards on `isVoiceOverRunning` and trims. No new localization keys. While there, apply the same one-liner to the three cash-request callbacks in Features/Payments/PayFlowView.swift:106-132, which today also resolve to haptics only.

> **Verifier correction:** Fix is sound as written (use AppAccessibility.announce, hoist outcomeTitle onto PayFlowComponentSupport — that file exists at Features/Payments/PayFlowComponentSupport.swift, so no new .swift file). One refinement: an announcement posted in the same frame the result card is inserted is frequently dropped by UIKit because the layout change preempts it. Post it after the scroll settles (a short Task/asyncAfter, or pair it with an .accessibilityFocused binding on the result card) rather than inline in the onChange body.

#### [accessibility] Chat Add/Pay pills use a hard 56pt height inside a clipping shape — labels are cut off at accessibility text sizes

`Features/Chats/MoneyConversationComposer.swift:171`

**Impact.** At the accessibility Dynamic Type sizes (AX1–AX5) — the sizes the app's own Profile > Text size row actively pushes older users toward — the two primary actions of every money conversation, Add and Pay, have their glyph and text vertically sliced. The user sees the middle band of a plus sign and a headless/footless word inside a pill that refuses to grow. These are the only controls that let a person record or settle money from a thread, so the app's core verbs become the least legible thing on the screen precisely for the reader who asked for bigger text.

**Why wrong.** `.frame(height: 56)` is a fixed height, not a floor, and `MoneyChatActionPillBackground` then clips the content to the pill shape (`.clipShape(shape)` on the pre-iOS-26 branch, `glassEffect(.regular…, in: shape)` on the iOS 26 branch), so overflow is cut rather than merely spilling. The existing `minimumScaleFactor(0.75)` only rescues the `Text`; it does not apply to the `Label`'s SF Symbol, which stays at the full `.headline` metric (~53pt at AX5, ~64pt line box) and cannot fit a 56pt box. The in-file comment already names the hazard ("a vertical character-stack that the fixed 56pt pill then clips") but fixes only the wrapping half of it. Every other CTA in the app got this right: `AppPrimaryButtonStyle` uses `.frame(minHeight: 56)` (Core/DesignSystem.swift:810) and `CashActionButtons` uses `.frame(minHeight: 44)`.

**Fix.** Change `.frame(height: 56)` to `.frame(minHeight: 56)` and add symmetric `.padding(.vertical, AppSpacing.small)` so the pill grows with its content instead of guillotining it — the same shape `AppPrimaryButtonStyle` already uses. Optionally collapse the `Label` to text-only at `dynamicTypeSize.isAccessibilitySize` (the pattern `BalanceListRowHeaderSection` uses at Features/Home/BalanceListRowSections.swift:95) so the row does not become two enormous glyph-led pills on a 320pt phone.

> **Verifier correction:** Fix is sound (`minHeight` + vertical padding). Note the clipping only occurs on the pre-iOS-26 branch; on iOS 26 the same change is still required, but to stop the glyph spilling over the thread rather than to stop a cut.

> **Verifier correction:** Correct the mechanism claim before fixing: on iOS 26 `glassEffect(.regular…, in: shape)` (MoneyConversationComposer.swift:228-233) does NOT clip content — it only paints a background — so on iOS 26 the label overflows the pill instead of being sliced; the guillotine is specific to the pre-26 `.clipShape` branch. The remedy (`minHeight` + symmetric vertical padding, and optionally dropping to text-only at `dynamicTypeSize.isAccessibilitySize` as BalanceListRowSections.swift:88-95 already does) fixes both.

#### [accessibility] AppAvatar's circle is a raw CGFloat, so initials overflow the well at every Dynamic Type step above default

`Core/DesignSystem.swift:442`

**Impact.** On Home's contacts strip, the lender picker, the contacts directory, group members, expense participants and the Profile identity hero, the initials inside every avatar are drawn with a scaling text style on top of a circle that never scales. One step above the default text size the two letters already touch the rim; at accessibility sizes they render two to three times wider than the disc and spill over the name beside them, so the row reads as overlapping glyphs. `AppAvatar` is documented as "The one avatar. Every person or group circle in the app renders through this" — so the failure is app-wide and is worst on exactly the small sizes (`AppIconSize.small` = 36pt in the lender picker's stacked avatars).

**Why wrong.** `size` is a plain stored `let` used directly as the `Circle` frame, while the overlaid `Text` uses `.subheadline`/`.title3`, which are Dynamic Type styles. There is no `@ScaledMetric`, no `lineLimit`, and no `minimumScaleFactor`, and the `Text` is an `.overlay` (unclipped), so the glyphs escape the circle rather than shrink inside it. Three other components in the codebase discovered this independently and each worked around the primitive locally instead of fixing it: `MoneyChatBubbleParticipantChip` ("a frozen 15pt well clipped two characters at the first step", Features/Chats/MoneyConversationBubbleSections.swift:358-360), `ChatsConversationRow` ("a frozen circle crowds them at the first step", Features/Chats/ChatsViewSections.swift:187-191) and `PairHistoryItemCard` (Features/Pairs/PairChatSections.swift:606-608). Ten of the twelve `AppAvatar(` call sites pass a raw constant and get no protection at all.

**Fix.** Scale the well inside the primitive, using the pattern `AppSelectionGlyph` already establishes 700 lines below in the same file (Core/DesignSystem.swift:1145-1152): add `@ScaledMetric(relativeTo: .body) private var scaledSize: CGFloat` plus an `init(name: String, size: CGFloat = AppIconSize.medium)` that does `self._scaledSize = ScaledMetric(wrappedValue: size, relativeTo: .body)`, keep the original `size` only for the `>= AppIconSize.large` font branch, and frame the `Circle` at `scaledSize`. Add `.lineLimit(1).minimumScaleFactor(0.7)` to the initials as a belt-and-braces guard for three-letter edge cases. Then delete the three local `@ScaledMetric` workarounds so there is one rule again. Same file, no new .swift file, no project.pbxproj change.

> **Verifier correction:** One factual slip and one hazard. (a) Of the three cited 'local workarounds', only ChatsConversationRow and PairHistoryItemCard are AppAvatar call sites; `MoneyChatBubbleParticipantChip` (MoneyConversationBubbleSections.swift:354-369) is a hand-rolled Text-in-Circle that does not use AppAvatar, so it cannot be 'deleted' as a workaround — it needs the same treatment #10 proposes. (b) Landing the @ScaledMetric inside AppAvatar while ChatsViewSections.swift:195 and PairChatSections.swift:615 still pass already-scaled values DOUBLE-scales those two avatars; those two @ScaledMetric declarations must be removed in the same edit, and ChatsConversationRow's separator inset (which derives from the unscaled `avatarBaseSize`, ChatsViewSections.swift:170-179) must be re-checked because it will no longer match the rendered diameter.

> **Verifier correction:** Two corrections. (1) Scaling the well at the full ScaledMetric rate turns a 44pt disc into ~130pt at AX5 inside dense list rows (Home contacts strip, contacts directory) — that is a different layout break. Keep the growth but rely on the added `.lineLimit(1).minimumScaleFactor(0.7)` to absorb the rest, or clamp the scaled diameter. (2) If AppAvatar scales internally you MUST simultaneously strip the caller-side scaled arguments at ChatsViewSections.swift:195 and PairChatSections.swift:615 or those two avatars double-scale. Also note only two of the three cited 'workarounds' are AppAvatar callers — MoneyChatBubbleParticipantChip (MoneyConversationBubbleSections.swift:358-369) is a hand-rolled well and is not deleted by this change.

#### [accessibility] Three loading skeletons run a forever-looping pulse that ignores Reduce Motion

`Features/Expenses/ExpenseDetailView.swift:279`

**Impact.** A user with Reduce Motion on — set precisely because continuous animation triggers nausea, dizziness or migraine — opens an expense, a bundle, or the "add items to bundle" sheet and gets a full-screen block that breathes between 60% and 100% opacity every 1.8 seconds for as long as the network takes. There is no way to stop it and no way to skip past it, because it IS the screen while loading. The identical component on Group detail, the money chat, and the Activity ledger correctly freezes.

**Why wrong.** WCAG 2.3.3 (Animation from Interactions) and Apple's Reduce Motion contract both require looping decorative motion to stop when the setting is on. Four skeletons in this codebase read `@Environment(\.accessibilityReduceMotion)` and gate both the animation and the `isDimmed` latch — Features/Groups/GroupDetailSections.swift:165-168 even carries the comment "WCAG 2.3.3: a forever-looping shimmer becomes a still, redacted skeleton under Reduce Motion, matching MoneyChatLoadingSkeleton". These three copies of the same component were never updated: they declare no `reduceMotion` environment value at all and pass the `repeatForever` animation unconditionally. Byte-identical defect at Features/Bundles/BundleDetailSections.swift:112 and Features/Bundles/BundleAddItemsView.swift:416.

**Fix.** In each of the three structs (`ExpenseDetailLoadingSkeleton`, `BundleDetailLoadingSkeleton`, `BundleAddItemsLoadingSkeleton`) add `@Environment(\.accessibilityReduceMotion) private var reduceMotion` and copy the sibling's two lines verbatim: `.animation(reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isDimmed)` and `.onAppear { isDimmed = !reduceMotion }`. The `!reduceMotion` latch matters — gating only the animation would still snap the opacity to 0.6 in one frame. No new files, no new keys.

> **Verifier correction:** Sound, with one note: the two siblings are not identical — GroupDetailLoadingSkeleton and MoneyChatLoadingSkeleton use `isDimmed = !reduceMotion`, but ActivityLoadingSkeleton (ActivityViewSections.swift:435) still uses `isDimmed = true` while gating only the animation, so it snaps to 0.6 opacity. Copy the GroupDetail form, and fix Activity's latch while there.

#### [accessibility] Expense detail's overflow menu is icon-only with no accessibility label

`Features/Expenses/ExpenseDetailView.swift:103`

**Impact.** VoiceOver announces the only overflow control on the expense screen as "ellipsis circle" — a raw SF Symbol name, in English, regardless of whether the app is running in Uzbek or Russian. It is the sole route to "Copy amount" and to "Delete draft", the screen's one destructive action, so a blind user has no way to know from the announcement that anything actionable lives behind it.

**Why wrong.** An icon-only `Menu` label supplies no accessible name, so VoiceOver falls back to the symbol's own description. The app already knows this and fixes it on the structurally identical control in Features/Chats/ChatsView.swift:130-134, where the same bare `Image(systemName: "plus")` menu label carries `.accessibilityLabel("new_chat_accessibility".localized)`. Every other icon-only button audited (Home's "+" at HomeViewSections/HomeView.swift:239, the auth back chevron at AuthScaffold.swift:234, the search-clear at AddMembersView.swift:205, the jump-to-latest chevron at MoneyChatScreenScaffold.swift:178) is labelled. This one is the exception.

**Fix.** Add `.accessibilityLabel("expense_more_actions".localized)` to the `Menu` (beside the existing `.disabled`). No key in the catalogue fits — `menu_more_ways` is the chat add-menu's nested-submenu title and would misdescribe this — so add one new key to all three of Resources/{en,ru,uz}.lproj/Localizable.strings (en "More actions", ru "Другие действия", uz "Boshqa amallar"), keeping en/uz key-for-key. The Swift call site above is what makes the key non-orphan.

#### [accessibility] Pair-chat cash and borrow rows are not combined for VoiceOver, so the trust-critical rows read as six fragments

`Features/Pairs/PairChatSections.swift:619`

**Impact.** In a 1:1 money thread, a debt or expense card is one clean VoiceOver stop ("Debt, Lunch, You owe, Pending, 120 000 soʻm, Aziza, yesterday"). A cash-payment or borrow-request card sitting right beside it in the same thread is six or seven separate swipes — type glyph, title, direction line, status line, legalization notice, byline, and a naked amount with no owner attached to it. Those are exactly the rows that carry Confirm / Dispute for a cash handover and Accept / Reject for a loan, so the user has to reassemble the facts of an irreversible money decision from fragments, in a rotor order that puts the bare number nowhere near the person it concerns.

**Why wrong.** The combine modifier is applied inside the `Button` branch only. `PairHistoryItem.canOpenDetail` (Models/Pair.swift:318-322) returns true for exactly `expense`, `debt` and `obligation_consolidation`; `cash_payment` and `borrow_request` fall to the `else` branch and render `content` raw, with no accessibility grouping anywhere up the chain (the outer `HStack` at :613 and the `.frame(maxWidth:)` at :631 add none). The comment two lines above states the intended rule — "type, title, direction, status, amount and byline are facets of the same row, not six stops in the rotor" — and the rows it does not reach are the ones where getting it wrong costs the most.

**Fix.** Move the grouping out of the `Button` label and onto the `Group`, so both branches get it: replace the `else { content }` with `content.accessibilityElement(children: .contain)` and drop the inner `.accessibilityElement(children: .combine)`, applying `.accessibilityElement(children: .combine)` to the descriptive `VStack` inside `content` (the block at :674-735, above the `cashActionButtons` at :715) instead. That yields one spoken sentence for the facts on every row type while keeping the 44pt Confirm/Dispute and Accept/Reject capsules as their own directly focusable buttons on the rows that have them — which the current `.combine`-inside-a-Button arrangement demotes to rotor custom actions on openable rows.

> **Verifier correction:** The proposed fix is self-defeating as written. `cashActionButtons` lives INSIDE the VStack the fix names (the ViewThatFits at PairChatSections.swift:714-727 sits between the legalization Label at 709 and the byline at 731), so applying `.accessibilityElement(children: .combine)` to that VStack swallows the Confirm/Dispute and Accept/Reject buttons into the combined element — the exact outcome the fix says it wants to avoid. Group only the descriptive run: wrap title/direction/status/legalization in a nested VStack with `.combine`, leave the ViewThatFits and the byline as siblings, and put `.accessibilityElement(children: .contain)` on the row so both branches are traversable.

> **Verifier correction:** The proposed fix is unsound as written and would make things worse. It says to apply `.accessibilityElement(children: .combine)` to 'the descriptive VStack ... above the cashActionButtons at :715' — but the ViewThatFits action block IS inside that same VStack (it starts at line 715 and the VStack runs to 735). Combining that VStack would swallow the Confirm/Dispute and Accept/Reject buttons into a text blob and destroy the very controls this finding exists to protect. Correct approach: extract the purely descriptive Texts (title, direction, status, legalization notice, byline) into their own VStack and apply `.combine` to that, leaving the cash-action ViewThatFits as a sibling; and if you use `.accessibilityElement(children: .contain)` on the outer row, verify the trailing amount column is folded into the descriptive element rather than left stranded.

#### [accessibility] Chats loading skeleton ships untranslated English placeholder strings and skips the app's loading accessibility treatment

`Features/Chats/ChatsViewSections.swift:393`

**Impact.** The Chats tab — one of four roots, and the first screen after Home for most sessions — has a first-load placeholder built out of the literal English strings "Conversation title" and "Balance summary line", and it is the only skeleton in the app that does not declare itself as loading to VoiceOver. Every sibling skeleton speaks one localized "Loading" and hides its shape; this one leaves three redacted rows exposed as ordinary content, so the state is unannounced and, wherever the redaction does not suppress text, the strings surface in English to a Russian or Uzbek reader.

**Why wrong.** Two deviations from the app's own convention in one component. First, hardcoded English in Swift: no `.localized`, no key. Second, the missing pair `.accessibilityElement(children: .ignore)` + `.accessibilityLabel("loading".localized)` that `MoneyChatLoadingSkeleton` (Features/Chats/MoneyChatScreenScaffold.swift:238-239), `ActivityLoadingSkeleton`, `ExpenseDetailLoadingSkeleton`, `BundleDetailLoadingSkeleton` and `GroupDetailLoadingSkeleton` all carry — and `MoneyChatLoadingSkeleton` carries it *despite* also being `.redacted(reason: .placeholder)`, which is the app's own verdict that redaction alone is not sufficient accessibility cover.

**Fix.** Two edits in this file. (1) On `ChatsLoadingSkeleton` (line 360-381), append `.accessibilityElement(children: .ignore)` and `.accessibilityLabel("loading".localized)` after the existing `.redacted(reason: .placeholder)` — key already exists in all three catalogues, and this alone removes the English from the spoken output. (2) Replace the two literals with non-semantic width stand-ins so no English can ever leak: swap the `Text` views for `RoundedRectangle(cornerRadius: AppRadius.small).fill(AppColors.surfaceInset).frame(height: 18)` / `.frame(height: 15)` with `.frame(maxWidth: 200)` / `.frame(maxWidth: 140)`, matching how `ActivityLoadingSkeleton` (Features/Activity/ActivityViewSections.swift:405-418) builds its rows out of shapes rather than fake copy. No new keys.

> **Verifier correction:** Correct the impact claim before acting on it: `.redacted(reason: .placeholder)` at line 380 replaces the glyphs with placeholder bars, so 'wherever the redaction does not suppress text, the strings surface in English' does not describe any state a sighted Russian or Uzbek user can reach — the visible defect is nil and the exposure is VoiceOver-only plus future-regression risk. Both proposed edits are otherwise sound and correctly ordered (the ignore+label pair is the load-bearing one; the shape swap is hardening). No new keys, same file — convention-clean.

#### [design-consistency] Pair chat renders its thread in two completely different visual languages depending on whether the history payload came back

`Features/Pairs/PairChatSections.swift:256`

**Impact.** A 1:1 chat looks like a different product depending on a network response. When `/pairs/{id}/history` returns rows, every debt/expense is a flush left-aligned `PairHistoryItemCard` — a 16pt-radius card with a pale 28pt circle glyph, a byline and a trailing chevron. When history is empty (first page failure, a pair whose history endpoint returns nothing, or a freshly-created pair), the exact same debts and expenses render as `MoneyChatInteractiveBubble` — a 28pt-radius chat bubble with an avatar disc, a status pill strip, a large rounded amount and an inline Pay affordance. Same screen, same data, two designs, and the switch is invisible to the user. The group chat only ever shows the bubble form, so which of the two a pair chat shows also decides whether it matches the group chat sitting one tab away.

**Why wrong.** Two components solve the same job (render one money item in a money thread) and the app picks between them on a data condition rather than a design intent. Both screens already share `MoneyChatScreenScaffold`, `MoneyChatEmptyState` and `MoneyChatTransactionActions`, which makes the divergence in the one part the user actually reads — the items — the loudest inconsistency in the app. The fallback branch is also the *newer* design, so the primary path is the stale one.

**Fix.** Pick one item design for both branches and both chats. The cheapest correct move is to map `PairHistoryItem` into the same `MoneyChatBubblePresentation` the `chatItems` branch already builds and delete `PairHistoryItemCard`, keeping only the pair-specific extras (the cash confirm/decline pair, the legalization notice) as optional slots on `MoneyChatBubbleCard`. All of this fits inside the existing PairChatSections.swift + MoneyConversationBubbleSections.swift, so no new .swift file / pbxproj surgery is needed.

> **Verifier correction:** The fix direction is backwards for the effort involved. The bubble branch is the FAILURE fallback, reached only when /pairs/{id}/history throws; the card branch is 100% of the healthy app. Porting the primary path onto bubbles means re-homing everything PairHistoryItemCard carries that the bubble presentation does not — consolidation rows priced off `displayAmount` (:745), the directionText line (:681-686), the legalization notice, `pairSettleBounce`, and the cash confirm/decline pair — a large refactor of the working path to satisfy a rare one. Cheaper and safer: render the legacy fallback items through `PairHistoryItemCard` by mapping Expense/Debt into `PairHistoryItem`, or drop the legacy fallback branch entirely and show the existing `MoneyChatEmptyState` error variant (already wired at :209-216 with retry) when history fails. Either way the change stays inside PairChatSections.swift.

> **Verifier correction:** Do not delete PairHistoryItemCard. It is the PRIMARY path (the bubble branch is the legacy fallback), and it carries pair-only slots the bubble does not have: the cash confirm/decline pair, the confirmationDialog at lines 643-655, the legalization notice, and `.pairSettleBounce(item.status)`. If unification is wanted, converge the FALLBACK onto the card, not the card onto the bubble — otherwise the rare degraded path dictates the design of the common one.

#### [design-consistency] Three separate implementations of the trust-critical cash confirm/decline pair; the pair-chat copy has no disabled or in-flight state

`Features/Pairs/PairChatSections.swift:787`

**Impact.** Confirming a cash handover in a pair chat gives no feedback at all while the request is in flight: the pill is `.disabled(isUpdatingCashRequest)` but renders pixel-identically to its enabled self — no dimming, no spinner, no label change. The user taps Confirm on a sum of money, nothing visibly happens, and the natural response is to tap again. The same action in the Activity inbox dims blocked pills to 0.4 and puts a spinner inside the pressed one; the same action in the pay result card is a third implementation again.

**Why wrong.** `CashActionButtons` (Features/Payments/PayFlowActionComponents.swift:7) is documented as "The one blessed treatment for the trust-critical cash confirm/decline pair, wherever it appears (pay result card, activity inbox, pair chat)" — but it has exactly one call site (PayFlowSections.swift:369). The activity inbox re-implements it at ActivityViewSections.swift:576-614 and the pair chat re-implements it again here, each with different disabled semantics and inverted confirm colours. The Activity copy's own comment states the rule the pair-chat copy breaks: "A disabled pill that renders exactly like an enabled one turns a blocked tap into a bug report."

**Fix.** Delete both re-implementations and route all three surfaces through `CashActionButtons`, after adding to it the one capability only the Activity copy has: a `performingAction: CashPaymentRequestUserAction?` parameter that renders the tinted `ProgressView().controlSize(.small)` inside the pressed pill and applies `.opacity(0.4)` to the other, blocked pills. `CashActionButtons` already carries `usesInverseStyle` and `isDisabled`, so the call sites become `CashActionButtons(actions:usesInverseStyle:isDisabled:performingAction:onSelect:)`. All edits land in existing files.

> **Verifier correction:** The fix omits that `CashActionButtons` ITSELF has no visible disabled treatment — PayFlowActionComponents.swift:40 is a bare `.disabled(isDisabled)` with no opacity — so routing the pair chat through it as-is would ship the same bug at a new address. The consolidation must add BOTH the `performingAction` spinner and the `.opacity(0.4)` blocked treatment to `CashActionButtons` before any call site migrates. Also note the Activity copy embeds `Label`-based context-menu actions and a `usesInverseStyle` card context; migrating it needs the inverse branch (already present at :44-57), so keep `usesInverseStyle: true` at that call site.

> **Verifier correction:** The fix must ADD the in-flight/dim treatment to CashActionButtons, not merely route to it — as written the proposal implies the blessed component already has it. Also keep the pair-chat confirmationDialog: routing through CashActionButtons must pass `onSelect: { pendingCashAction = $0 }`, not the network call, or the audit trail for a cash confirm loses its confirmation step.

#### [design-consistency] The same in-row settle button ships with two different verbs and two different shapes across Home, Activity and the balance list

`Features/Activity/ActivityViewSections.swift:1038`

**Impact.** One obligation offers the user two different promises depending on which screen they are on. In Activity the in-row button says "Pay Now" / "Оплатить сейчас" / "Hozir toʻlash" in a capsule with no glyph. On Home the identical row for the identical obligation says "Record payment" / "Записать оплату" / "Toʻlovni qayd etish" in a capsule with no glyph. In the Receive/Pay balance list it says "Record payment" in a 16pt-radius squircle *with* a `creditcard.fill` glyph. Since every payment in this app is a cash handover the counterparty must still confirm, "Pay Now" over-promises what the button does, and the shape/glyph drift makes the same control look like three different controls.

**Why wrong.** Three hand-rolled copies of the same in-row CTA, each choosing its own label key, its own container shape and its own glyph, and each carrying a comment claiming parity with the others. Features/Home/HomeViewSections.swift:699-700 says "Amount and Record-payment are typeset like ActivityRowCard so one obligation reads as one object on both screens" while using a different string key than ActivityRowCard does.

**Fix.** Pick one key — `button_record_payment` is the honest one for a cash-handover product — and one shape. Add a small `AppInlineSettleButton(amountText:action:)` next to `AppStatusPill` inside Core/DesignSystem.swift (Capsule, `AppColors.primary`/`onPrimary`, `minHeight: 44`, `lineLimit(1)`, `minimumScaleFactor(0.8)`, the shared accessibility label), then replace all three call sites. Leave `button_pay_now` in the .strings files only if another call site still references it; otherwise remove it from all three catalogs together to keep en/uz key parity.

> **Verifier correction:** Sound. Two additions: (1) the Home copy at :723-736 has NO `.accessibilityLabel`, while Activity (:1049-1052) and the balance list (:323) both supply "<verb>, <title>, <amount>" — the shared component must carry that label so the Home fix is also an a11y fix; (2) `button_pay_now` also appears at ActivityViewSections.swift:1051 and :1071, so all three references must go before the key is removed, and it must be dropped from en/ru/uz together to preserve the 1389/1389 en-uz parity.

> **Verifier correction:** Sound, with one guard: `button_pay_now` is also used as the context-menu `payTitle` at ActivityViewSections.swift:1071, so removing the key means updating that call site too — otherwise the long-press menu and the pill disagree in the opposite direction. Delete the key from en/ru/uz together in the same change so the en↔uz key-for-key parity and the intentional ru gap both hold.

#### [design-consistency] Three primary CTAs use system `.borderedProminent` instead of `AppPrimaryButtonStyle` — and the App Lock screen shows both geometries in one stack

`App/QarzQursApp.swift:393`

**Impact.** On the App Lock screen the two mutually exclusive primary buttons are drawn by two different systems: when biometrics are available the "Unlock" button is a `.borderedProminent` pill at 50pt with the system's corner radius; when they are not, the "Turn off lock" button in the same slot is `AppPrimaryButtonStyle` at 56pt with a 22pt continuous radius. The primary CTA also changes height and shape between the legal re-acceptance gate, the invite sheets and every create form. And unlike `AppPrimaryButtonStyle`, the `.borderedProminent` versions have no design-system disabled treatment — the label is pinned to `AppColors.onPrimary` regardless, so the disabled state is whatever the framework paints under near-white text rather than the `tertiaryBackground` fill + `textSecondary` label the app defined.

**Why wrong.** `AppPrimaryButtonStyle` (Core/DesignSystem.swift:794-815) is the app's one CTA, and it explicitly handles the disabled case: `let foreground = usesActiveAppearance ? AppColors.onPrimary : AppColors.textSecondary` / `let background = usesActiveAppearance ? AppColors.primary : AppColors.tertiaryBackground`. Three call sites bypass it — QarzQursApp.swift:393 (unlock), QarzQursApp.swift:518 (legal accept), Features/Profile/ContactsViewSections.swift:614 (`SheetPrimaryActionButton`, used by both invite sheets, and disabled-by-default on open) — and each re-derives geometry by hand at `minHeight: 50`.

**Fix.** Swap all three to `.buttonStyle(.appPrimary(isLoading:))` and drop the hand-rolled `.frame(minHeight: 50)` / `.foregroundStyle(AppColors.onPrimary)` / `.tint(AppColors.primary)` from the labels — the style supplies foreground, fill, 56pt height, 22pt continuous radius, disabled colours and `appPressFeedback`. Keep the `ProgressView().tint(...)` inside the label as the other `.appPrimary` call sites do (e.g. Features/Groups/AddMembersView.swift:394-397).

> **Verifier correction:** Sound. One note: at QarzQursApp.swift:507-517 the legal CTA swaps its whole label for a bare `ProgressView()` inside a ZStack — moving to `.appPrimary(isLoading:)` should pass `isLoading: appState.isAcceptingLegalDocuments` so the style keeps the active fill while disabled, otherwise the in-flight button drops to the `tertiaryBackground` disabled treatment and reads as dead. Same for `SheetPrimaryActionButton`'s `isSubmitting`.

> **Verifier correction:** Drop the headline claim: the App Lock screen does NOT show both geometries in one stack — QarzQursApp.swift:379 and :401 are the two arms of `if isLockAvailable`, mutually exclusive, so no user ever sees them together. Also, when swapping to `.appPrimary()`, remove the label's own `.frame(maxWidth: .infinity)` and `.frame(minHeight: 50)` (the style supplies both) and re-check the two sites that sit inside `.background(.bar)` padding wrappers (QarzQursApp.swift:523, ContactsViewSections.swift:618) so the bar height does not jump 6pt and reflow the sheet's safe-area inset.

#### [design-consistency] The pair-chat type glyph is a near-invisible pale disc where Home, Activity and the balance list all use a filled near-black squircle

`Features/Pairs/PairChatSections.swift:671`

**Impact.** The leading icon that says whether a row is a debt, an expense, a bundle or a cash request is effectively unreadable as a container in the pair chat: a 28pt circle filled `surfaceAlt` sitting on a `surface` card (~1.04:1 in light, ~1.09:1 in dark). The same concept on Home (HomeViewSections.swift:661-668), Activity (ActivityViewSections.swift:966-974) and the balance list (BalanceListRowSections.swift:124-131) is a 48pt near-black `AppRadius.small` squircle with a white glyph. Moving between screens, the identical object changes identity. The circle is also frozen at 28pt while the sibling avatar in the very same row (line 608) is `@ScaledMetric`, so at large text sizes the glyph and avatar drift apart.

**Why wrong.** Four screens draw the same "obligation type" affordance and one of them picked a different shape, a different size token and a different fill. `toneColor` (lines 1010-1022) additionally switches over the type to return `AppColors.primary` / `.warning` / `.success` — all three of which are aliases of `.primary` — so the branching implies a per-type tint the palette does not actually provide, leaving only the `default: .secondary` case visually distinct.

**Fix.** Match the other three screens: `.foregroundStyle(AppColors.onPrimary)`, `.frame(width: AppIconSize.control, height: AppIconSize.control)`, `.background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))`. Collapse `toneColor` (lines 1010-1022) to a single `AppColors.onPrimary` since every branch resolves to the same hue today.

> **Verifier correction:** Do not jump straight to 48pt `AppIconSize.control` here. That token is sized for full-width ledger rows; PairHistoryItemCard is a bubble-width chat card whose own avatar is 28pt, and a 48pt tile would dominate it. The defensible fix is to keep the chat scale but fix the two real defects: make the container legible (`AppColors.primary` fill + `AppColors.onPrimary` glyph, `RoundedRectangle(cornerRadius: AppRadius.small)` to match the shape grammar) and make it scale (`@ScaledMetric` at 28, mirroring `avatarDiameter` at :608). Collapsing `toneColor` to `AppColors.onPrimary` is correct. Preserve `.pairSettleBounce(item.status)` and `.accessibilityLabel(typeTitle)` from :673-674 — the fix as written does not mention them.

> **Verifier correction:** The `toneColor` collapse is the one part worth keeping — every branch except `default` resolves to the same hue today, so the switch is dead code that reads as an unshipped per-type tint. The container swap to a filled near-black squircle should be treated as a deliberate emphasis decision for a chat thread (where a solid near-black tile per row is heavy), not as a defect fix.

#### [localization-integrity] 14 Russian push and activity strings hard-code masculine past-tense verbs, so every notification about a woman is ungrammatical

`Resources/ru.lproj/Localizable.strings:940`

**Impact.** Roughly half of all push notifications a Russian-speaking user receives are grammatically wrong about the person who acted: "Малика создал расход", "Дилноза оплатил долг", "Гулнора добавил участника в Семья". In Russian the past tense agrees with the subject's gender and there is no gender-neutral past form, so this is not a nuance — it reads as broken machine translation on the app's most visible surface, the lock screen. These are the exact strings a user shows a friend when explaining what the app does.

**Why wrong.** The repo already knows this problem and solved it twice: `obligation_direction` (ru line 820) is "%1$@ должен(-на) %2$@" and `debt_direction_lend` (ru line 819) is "%@ будет вам должен(-на)" — both use the standard (-а)/(-на) hedge. The push catalog was written without applying the same convention, and no gender is available in the push payload (`actorName(reader:)` at PushNotificationManager.swift:785-801 reads only name fields), so there is no way to select the right form at runtime.

**Fix.** Two options, both value-only edits to ru.lproj/Localizable.strings with no Swift change. (a) Apply the existing hedge convention: "%1$@ создал(-а) %2$@", "%1$@ оплатил(-а) %2$@", etc. (b) Better for a lock screen — restructure to a gender-free nominal form, which also matches what the Uzbek strings already do ("%2$@ — %1$@ tomonidan yaratildi"): "%2$@ — новый расход от %1$@" / "%2$@: оплата от %1$@". The 14 affected keys are ru lines 940-947, 950, 952, 953, 955, 956.

> **Verifier correction:** Option (a), applying the existing (-а)/(-ла) hedge, is the correct one because it matches the convention already shipping at ru:819-820. Two corrections to the mechanics: the hedge for these verbs is the feminine -а ending, so it is "создал(-а)", "оплатил(-а)", "отменил(-а)" — NOT "должен(-на)", which hedges an adjective. Option (b) (nominal restructuring) should be dropped: it would desynchronise ru from the shared `actorFormatKey` %1$@/%2$@ argument order used for all three languages at PushNotificationManager.swift:603, and getting the argument roles wrong in a positional format string is a crash-class risk, not a copy risk.

> **Verifier correction:** Both proposed value-only edits are technically sound Russian and worth applying as latent-defect hygiene, but the fix does not deliver the claimed benefit: the whole push catalog is dead against today's payload. The actionable finding here is the one level up — every push a Qarz-Qurs user receives is hardcoded English from BuildScopePushMessageAction, and the client's translated push catalog is unreachable. Option (b) (gender-free nominal form, matching uz:1156 "%2$@ — %1$@ tomonidan yaratildi") is the better of the two if the catalog is ever wired up.

#### [localization-integrity] The universal error fallback blames the user's internet connection for every server error that carries no `code`

`Core/ErrorMessageResolver.swift:7`

**Impact.** Per the contract audit, group 403s (M34) and every 422 (M33/M35/M37) reach the client with no machine `code`. `readableMessage(for:)` therefore falls through to `unknown_error_message`, which in all three languages tells the user to check their connection. A user whose Wi-Fi is fine, who has just typed a share split that doesn't add up or tried to leave a group with open obligations, is told the problem is their network. They will retry, toggle airplane mode, walk to a window — none of which can ever work, because the input or the account state is what the server rejected. This is the single most common wrong sentence in the app and it sends people down a dead-end recovery path.

**Why wrong.** The connectivity attribution is redundant with copy that is already precise: `error_offline` ("No internet connection…") and `error_timed_out` ("The request took too long. Check your connection…") are returned by `transportKey(for:)` at lines 90-108 for the URLError cases where connectivity really IS the cause. `unknown_error_message` is reached only when the transport succeeded — the server answered — so connectivity is the one thing it can definitively rule out. The string asserts the opposite.

**Fix.** Value-only edit to the three `unknown_error_message` entries (en line 1360-region, ru, uz) — drop the connectivity clause and keep it honestly non-committal: en "Something went wrong. Please try again.", ru "Что-то пошло не так. Повторите попытку.", uz "Nimadir xato ketdi. Qayta urinib koʻring." No Swift change and no new keys; `error_offline` / `error_timed_out` keep saying the connection thing where it is actually true.

> **Verifier correction:** Fix is sound and correctly scoped to three value-only edits with no Swift or key changes. Worth noting it makes the copy honest rather than actionable — the user still is not told what to correct, because the missing server `code` is the root cause. Also confirm no unit test asserts the current wording before editing.

#### [localization-integrity] Uzbek case suffixes are written with a space after the placeholder in 14 strings, while 4 other strings correctly attach them

`Resources/uz.lproj/Localizable.strings:1318`

**Impact.** Uzbek grammatical case is a suffix, written attached to the word. A Uzbek user sees "Siz Alisher ga qaytarasiz", "Siz Alisher ga qarzdorsiz", "Alisher Dilnoza ga qarzdor", "Naqd pulni Alisher ga shaxsan topshirasiz" — every one of these reads like a text-substitution bug to a native speaker, on the direction lines that are the most important sentence on the screen. Meanwhile four strings in the same file get it right ("%@dan naqd pul", "%@ga naqd pul"), so the app is visibly inconsistent with itself within a single conversation thread.

**Why wrong.** -ga/-ka/-qa (dative), -dan (ablative), -da/-dagi (locative), -gacha (terminative) are bound morphemes and take no space; -bilan, -uchun and the classifier -ta are separate words and correctly DO take a space (those instances are fine and should not be touched). The file uses both conventions for the bound ones, which means this is a copy-review miss rather than a deliberate style choice — the correct form is already present at uz lines 149, 1101, 1102, 1103.

**Fix.** Value-only edits to uz.lproj/Localizable.strings closing the space on the bound suffixes at lines 300 (activity_detail_you_owe → "Siz %@ga qarzdorsiz"), 1034, 1036 (→ "%1$@ %2$@ga qarzdor"), 1060, 1121, 1205, 1206, 1208, 1283, 1318, 1496, 1497 ("%@gacha"), plus the two orphans at 334 and 428 if they are kept. Leave lines 302/1164/1165/1243 (bilan, uchun) and every "%d ta" untouched — those are separate words and are already correct.

> **Verifier correction:** Correct for the person-name placeholders (uz:300, 1034, 1036, 1283, 1318) — those are unambiguous and should close up to "%@ga". Do NOT blindly close the ones whose placeholder resolves to digits or a clock time: uz:1205/1206/1208 and uz:1121 take formatted money, and uz:1496/1497 (`"%@ gacha"`) take a time string. Uzbek orthography attaches a suffix to a spelled word but hyphenates it after a numeral, so "18:00gacha" is not an improvement over "18:00 gacha". For the money strings the amount ends in the currency word, so "soʻmdan" is fine — but that depends on the formatter always appending it, which should be confirmed at the call site before editing. Leave bilan/uchun/"%d ta" untouched, as the finding correctly says.

> **Verifier correction:** Fix is sound; the line list is accurate (uz:334 paid_format and uz:428 obligation_format are indeed the two orphans, both confirmed absent from the Swift call sites). One addition the fix misses: uz:1319 "pair_direction_person_repays_you" = "%@ sizga qaytaradi" is already correct and must not be touched, and uz:1208 "%@ dagi summa" is a VoiceOver label, so closing that space also fixes how the amount field is spoken.

#### [localization-integrity] Russian "Вы вернёте %@" puts the payee in the nominative where the verb requires the dative, so it reads as "you will return Alisher"

`Resources/ru.lproj/Localizable.strings:1318`

**Impact.** On the pair conversation header — the line that states who owes whom — a Russian user reads "Вы вернёте Алишер". `вернуть` takes the returned object in the accusative and the recipient in the dative (`Алишеру`), so a bare nominative name parses as the direct object: the sentence literally says the user will hand Alisher back. On a debt screen, a direction sentence that can be read backwards is worse than no sentence.

**Why wrong.** Names cannot be inflected at runtime from a `%@` substitution, so the copy has to be restructured to a case that a nominative name fits. The mirror string `pair_direction_person_repays_you` = "%@ вернёт вам" is correct precisely because the placeholder there is the grammatical subject; only the first-person direction needs the rewrite.

**Fix.** Value-only edit to the ru entry, restructuring so the name lands in a nominative-safe slot: "Вы вернёте долг: %@" or, matching the app's label-style elsewhere, "Возврат в адрес: %@". Same treatment for `debt_direction_borrow` if it has the same shape. No Swift change.

> **Verifier correction:** The rewrite is sound and the label-with-colon shape is already the house solution — ru:818 is `"debt_direction_borrow" = "Вы будете должны: %@";`. Drop the finding's closing suggestion to give debt_direction_borrow "the same treatment": it does not have the same shape and is already correct. Confine the edit to the single ru:1102 value.

> **Verifier correction:** The rewrite for pair_direction_you_repay_person is sound. But the suggested 'same treatment for debt_direction_borrow' is unnecessary and would be a regression to check for: ru:818 is already "Вы будете должны: %@", which uses exactly the colon restructure being proposed and is grammatically fine as-is. Only the one key needs changing.

### LOW (78)

#### [pay-flow] The overpayment cap never runs against a pre-filled amount, because it arrives after onAppear and nothing re-triggers the money pass

`Features/Payments/PayFlowInputCards.swift:227`

**Impact.** Quick-pay sheets pre-fill the amount (`defaultAmount: snapshot.suggestedPayAmount` from Debt detail, Bundle detail, Balance list). The cap that exists to stop the payer recording more than is owed is derived from `/me/balances`, which lands asynchronously after the field has already been seeded and normalized. Because the money pass only re-runs on a change to the text or to the currency, a pre-filled amount that exceeds the outstanding balance is never clamped and the "Adjusted to the amount still owed" notice never appears. The payer taps straight through to review and the server rejects it with `obligation.payment_exceeds_remaining` — a failure the cap was written specifically to prevent. Typing a single extra character afterwards makes the number suddenly snap down, which looks like the field is fighting them.

**Why wrong.** `applyMoneyRules` is invoked from three places — `.onChange(of: amountText)`, `.onChange(of: currencyCode)` and `.onAppear` — but `overpaymentCapMinor` is a plain `var` property that changes when the parent recomputes `activeTargetOption` from freshly-loaded `viewModel.targetOptions` (PayFlowSections.swift:545-568). No observer watches it, so the cap silently changes from nil to a real figure without the field being re-normalized, and `didCapOverpayment` is left stale as well.

**Fix.** Add a third observer next to the existing two: `.onChange(of: overpaymentCapMinor) { _ in applyMoneyRules(to: amountText, currencyCode: currencyCode) }`. `applyMoneyRules` is documented as idempotent, so re-running it costs nothing, and this closes the gap for exactly the same reason the `currencyCode` observer exists — the function's inputs can move without the text moving.

> **Verifier correction:** Sound as written — the one-line `.onChange(of: overpaymentCapMinor)` mirrors the existing `currencyCode` observer and `applyMoneyRules` is idempotent.

#### [pay-flow] PayFlowReviewSummaryCard and reviewSummaryRows are dead code — no call site anywhere, including the DEBUG catalog

`Features/Payments/PayFlowComponentSupport.swift:295`

**Impact.** No direct user impact — nothing renders. Reporting it because it is the reason the review stage never states the pay-currency / source-currency pair or the payment channel as labelled rows: that card was written to do it and was never wired up. Today the only statement of the channel on the review screen is the small "Cash" capsule in the hero, and the source/pay currency codes appear nowhere as text — a payer who set two different currencies must infer the pairing from the FX-rate string alone. It also means ~60 lines of pay code are unexercised by any screen or test and will silently rot.

**Why wrong.** A repo-wide grep for `reviewSummaryRows` and `PayFlowReviewSummaryCard` across all .swift files returns only their own declarations (PayFlowComponentSupport.swift:295 and PayFlowReviewCards.swift:339). `PayFlowReviewStageContent` builds its rows from `reviewDetailRows` instead, which filters everything except `left` and `fx_rate` (PayFlowComponentSupport.swift:419-430).

**Fix.** Decide one way. Either delete both symbols (an edit inside two existing files, no pbxproj work), or — better for the FX case — widen `reviewDetailRows`'s filter to keep `source_currency` and `pay_currency` whenever the two codes differ, so a converted payment states both currencies in words rather than only inside the rate string. Do not resurrect `PayFlowReviewSummaryCard` itself; `PayFlowReviewDetailsCard` already renders the row shape.

> **Verifier correction:** Deletion is fine as housekeeping. Do NOT widen `reviewDetailRows` to re-add `source_currency`/`pay_currency` rows — the fx_rate row already states the pair, and two more code-only rows would add noise to a screen the code comments say was deliberately trimmed.

> **Verifier correction:** Deleting both is the right call, but note the widen-the-filter alternative overlaps finding 8: previewPresentation already appends `source_currency` and `pay_currency` rows (PayFlowComponentSupport.swift:245-262) and reviewDetailRows (:419-430) is the only thing filtering them out, so that half is a two-case change in the existing filter and needs no resurrection of dead code.

#### [pay-flow] The target-list skeleton carries hardcoded English placeholder text and an accessibility label that does not suppress it

`Features/Payments/PayFlowInputCards.swift:537`

**Impact.** While the payable-items list loads, three redacted rows are drawn from the literal strings "Placeholder title" and "Placeholder subtitle". The container carries `.accessibilityLabel("loading_pay")`, but applying a label to a plain `VStack` whose children are each their own accessibility element does not replace those children — it needs `.accessibilityElement(children: .ignore)`. So a VoiceOver user is at risk of hearing the untranslated English placeholder rows instead of the intended "Loading pay items…", and a sighted user sees English glyph shapes under the redaction blur in a Russian or Uzbek app.

**Why wrong.** `.accessibilityLabel` on a container is only authoritative once the container has been collapsed into a single element. Every other combined element in this flow does it correctly — `PayFlowChannelHint` uses `.accessibilityElement(children: .combine)` (PayFlowInputCards.swift:34), `PayFlowFixedTargetContextCard` the same (:102). The skeleton is the one place the pattern was skipped, and it is also the one place with untranslated literals in the whole Payments folder.

**Fix.** Add `.accessibilityElement(children: .ignore)` immediately before the existing `.accessibilityLabel("loading_pay".localized)`, matching the pattern used by the other combined elements in this file. Replace the two English literals in `targetOptionSkeletonRow` (PayFlowInputCards.swift:579, :582) with non-linguistic width placeholders such as `String(repeating: "0", count: 14)` and `String(repeating: "0", count: 10)`, keeping the same fonts so the row geometry is unchanged.

> **Verifier correction:** The `.accessibilityElement(children: .ignore)` line is correct and cheap — apply that half regardless, it matches the pattern at PayFlowInputCards.swift:34 and :102. The literal replacement is optional hygiene, not a user-facing fix; if done, keep `String(repeating:)` placeholders at the same fonts so row geometry is unchanged.

> **Verifier correction:** Keep `.accessibilityElement(children: .ignore)` — correct and consistent with this file's own convention. The literal replacement is optional polish, not a defect fix, since redaction already hides the glyphs; if done, `String(repeating: "0", count:)` does change the skeleton's width because a monospaced-digit run has a different advance than the proportional body/subheadline text, so the "row geometry is unchanged" claim does not hold for those two lines.

#### [groups] The member search field has no 64-character cap, so a long paste fails permanently with an unexplained error and a Retry that can never work

`Features/Groups/AddMembersView.swift:180`

**Impact.** Paste a name with trailing junk, or any string over 64 characters, into the member search and every keystroke afterwards produces "Couldn't load people. Pull down to refresh." with a Retry button. Tapping Retry re-sends the same over-long query and earns the same 422 forever. Nothing on screen says the query is too long, and the offending text stays in the field. The sibling form in this very flow already solves this: CreateGroupView truncates the title at the backend's own 120-character ceiling rather than letting the request be made.

**Why wrong.** `APIEndpoints` sends `search` verbatim (Core/APIEndpoints.swift:349-354, deliberately, with a comment saying the server's 422 is "a message the caller can show") — but the caller shows a fixed sentence that says nothing about length, and the 422's `.fieldError` recovery still permits Retry (Core/APIClient.swift:812). The client enforces the server's `min:3` and clamps `per_page` to 50 but ignores `max:64`.

**Fix.** Mirror CreateGroupView.swift:103-106 exactly: add `static let maximumQueryLength = 64` to `AddMembersSearchViewModel` (documenting `UsersListController` `max:64` alongside the existing `MIN_SEARCH_LENGTH` mirror) and attach `.onChange(of: searchText) { if $0.count > max { searchText = String($0.prefix(max)) } }` to the TextField — the existing search `onChange` at line 443 then only ever sees a legal query. Typing simply stops at the ceiling, exactly as the group-name field does.

> **Verifier correction:** Fix is sound as written. Severity lowered because the trigger is a >64-character paste into a people-search field — typing a name never reaches the ceiling — so the state is real but rarely entered.

> **Verifier correction:** If landed anyway, mirroring CreateGroupView.swift:103-106 is the right shape, but cap on unicode scalars the way `AuthViewModel.clampedDisplayName` does (Laravel's `max` is `mb_strlen`), not on Swift `Character` count, or an emoji/ZWJ paste still trips the 422 the cap was meant to prevent.

#### [groups] The member search failure tells the user to pull down to refresh on a screen that has no pull-to-refresh

`Features/Groups/AddMembersView.swift:88`

**Impact.** When the directory search fails, the banner reads "Couldn't load people. Pull down to refresh." The AddMembers `ScrollView` has no `.refreshable` modifier, so pulling down does nothing at all — the user tugs the list, watches it bounce back, and concludes the app is frozen. The banner is simultaneously showing a Retry button, i.e. the copy names an affordance that does not exist while the working affordance sits unmentioned right beneath the sentence.

**Why wrong.** `error_load_users` was written for a screen with pull-to-refresh (it is the shared string, also used by the dead UsersViewModel) and reused here verbatim. This screen's recovery is the banner's own Retry, wired at line 281.

**Fix.** Drop the stale instruction from the shared string in all three catalogs: `"error_load_users" = "Couldn't load people."` (ru/uz likewise), letting the banner's Retry button be the only stated recovery. No Swift change needed, and the string keeps its single key so en/uz parity is untouched.

> **Verifier correction:** Fix is sound (string-only, single key, parity untouched). Severity lowered: the working recovery is a labelled button directly under the sentence, so the copy is misleading rather than blocking. If the string is edited, check its other consumer (Features/UsersViewModel.swift:36) still reads sensibly — it does, since the sentence only loses an instruction.

> **Verifier correction:** Sound. The other call site is Features/UsersViewModel.swift:36, which has no UI at all, so trimming the shared string is safe — but note QarzQursTests/AppCapabilitiesTests.swift:2707 asserts on `"error_load_users".localized`, which keeps passing since it resolves the key rather than the literal.

#### [groups] "In group" and "%d already in group" count people who left, and disagree with the member count on the group's own profile

`Features/Groups/AddMembersView.swift:531`

**Impact.** Someone who left the group appears in the picker greyed out with a pill reading "In group", and is counted in the header's "5 already in group". The group profile one screen away says "3 people in this group" for the same group, because it filters to active+invited. So the app states two different membership numbers, and labels a person who left as being in the group. Since the server also refuses to re-add them (`group.member_already_exists`), the user is left with an unexplained, permanently disabled row and no idea why the friend who left cannot be brought back.

**Why wrong.** `existingMemberIds` is deliberately status-blind (correct — it must match what the server will refuse), but the *label* attached to that set claims present membership. `GroupProfileSnapshot.make` (Features/Groups/GroupDetailSupport.swift:126) filters `.active || .invited` for the same concept, so the two surfaces are answering the same question with different sets.

**Fix.** Keep the status-blind set for the disable rule, but label it truthfully. Pass the member's `MemberStatus` into `MemberSelectRow` and show "In group" for active/invited and a new `label_member_left` ("Left this group") for left/removed; change the header string to a status-neutral `label_cannot_be_added` ("%d can't be added") or restrict the count to active+invited so it matches the profile. Two string changes in en/ru/uz plus one extra parameter on the row.

> **Verifier correction:** Sound. Prefer the status-specific pill over changing the header count semantics — the count must keep matching the set the server will refuse, otherwise "3 can't be added" and the disabled rows stop agreeing with each other. So: pass `MemberStatus` down, show "Left this group" for left/removed, and reword the header to a status-neutral "%d can't be added" as the finding's alternative suggests.

#### [groups] Group chat opens on the generic title "Group" even when the app already knows the name

`Features/Groups/GroupDetailChatView.swift:69`

**Impact.** Opening a group thread from a push notification, or any route that cannot hand a title down, shows "Group" in the navigation bar until the snapshot request lands — and it stays "Group" for as long as the fetch takes or forever if it fails. The user tapped "Studio Board" and arrived somewhere called "Group". The sibling profile screen does not do this: GroupDetailView reads `GroupTitleCache` for exactly this reason.

**Why wrong.** `GroupTitleCache` exists, is populated by both view models on every successful fetch (`GroupTitleCache.record`), and is consulted by GroupDetailView.swift:55; the chat screen — the more commonly opened of the two — never asks it.

**Fix.** `viewModel.group?.title ?? GroupTitleCache.title(for: groupId) ?? "label_group".localized`. One line, same cache the profile screen already uses.

> **Verifier correction:** Sound, one line, uses the cache the sibling screen already trusts.

#### [groups] Orphan localization keys: label_add_members_count / button_add_members_count ship in all three catalogs with no call site

`Resources/en.lproj/Localizable.strings:858`

**Impact.** No direct user impact — these are translator and maintenance debt, and a trap for the next person: both read "Add %d Members", which is exactly the copy the Add-members button shows, so a future edit is likely to land on a dead key while the real (plural-aware) string in Localizable.stringsdict goes untouched. That is precisely the "1 Members" regression the stringsdict was introduced to prevent.

**Why wrong.** The button copy is produced by `GroupCountCopy.addMembers(_:)` → `add_members_count`, which lives in Localizable.stringsdict for en/ru/uz. `label_add_members_count` (en:858, uz:649, ru:644) and `button_add_members_count` (en:970, uz:761, ru:754) have no `.localized` reference anywhere in the Swift sources (verified across the whole repo, DebugUIStateCatalog included).

**Fix.** Delete both keys from all three Localizable.strings files (2 lines each × 3 languages). en and uz each lose 2 keys, so the required key-for-key parity holds, and ru keeps its intentional −209 gap.

> **Verifier correction:** Sound; removing two keys from en and uz preserves the 1389/1389 parity and leaves ru's intentional −209 gap untouched. Confirm the keys are also absent from the stringsdict files before deleting, so the plural entry the button actually uses is not caught in the sweep.

#### [activity-feed] The feed has no ordering: all rows share one timestamp, so pay and receive appear as two unrelated blocks under a chronological header

`Core/ObligationProjectionSupport.swift:42`

**Impact.** Under a header that says "Today", the list runs every debt the user owes first, then every debt owed to them — with no visible rule and no divider explaining the switch. The two halves of the same relationship (what you owe Dilshod, what Dilshod owes you) land far apart in the list rather than next to each other. There is no "most recent first" ordering despite the day-grouped presentation promising one, and because the sort key is identical for every element the order is not even guaranteed to be stable across refreshes.

**Why wrong.** The sort key is `DateParser.parse(projection.obligation.createdAt) ?? .distantPast`, and every projection's `createdAt` is the same synthesized `fallbackDateString` (see the timestamp finding), so the comparator returns false for every pair. Swift's `sorted(by:)` is not documented as stable, so the only thing keeping any order is the concatenation `payProjections + receiveProjections` — which is a query-direction grouping, not chronology. The section header machinery (`ActivitySectionTitleSupport`, the per-day `LazyVStack` in ActivityListSection) is built entirely around a chronological ordering that does not exist.

**Fix.** Stop pretending to sort by a date that isn't there and make the grouping mean something. Since the feed is one flat set of open obligations with no timestamps, replace the day sectioning in `ActivityViewModel.makeSections` with a two-section split the data can actually support — "You owe" and "Owed to you", derived from `item.balanceType`, using the existing `home_balance_payable` / `home_balance_receivable` keys that Home already announces. That removes the false "Today" header, puts the ordering under deliberate control, and reuses copy that exists in all three languages. If day-grouping is wanted back later it should return with a real `created_at` from the server, not a fallback.

> **Verifier correction:** This is a second consequence of the same root cause as finding 1, not an independent defect, and its user-visible harm is much smaller: "everything I owe, then everything owed to me" is a coherent order that a reader will not experience as random. More importantly the two proposed fixes CONFLICT and cannot both be applied — finding 1's fix routes every row into the `.distantPast` bucket so the header reads "Unknown date", while this one proposes deleting day sectioning entirely in favour of a You-owe / Owed-to-you split. Pick one; the pay/receive split is the better end state, but then finding 1's reliance on the `unknown_date` header disappears and the per-row `receiptTimestamp` (ActivityViewSections.swift:1007-1012) still has to be dropped separately.

> **Verifier correction:** Fold into finding 1's remedy rather than tracking separately: once the fabricated date is gone the day sectioning must go with it, and splitting into "You owe" / "Owed to you" off item.balanceType using the existing home_balance_payable / home_balance_receivable keys is the right landing place. Do not describe it as fixing an ordering instability — there is none.

#### [activity-feed] Activity shows owed money as a negative number while Home shows the identical row as a positive with a direction label

`Models/MeBalanceItem.swift:296`

**Impact.** The same debt reads "50 000 soʻm" with an up-arrow and a "You owe" label on Home, and "-50 000 soʻm" with no direction glyph at all in Activity. A user moving between the two tabs cannot tell whether the minus sign means something different — a credit, a correction, a refund — or is just the other screen's house style. In a ledger where the sign of a number is the whole meaning, two conventions in one app for one row is a comprehension failure, and the Activity row leans on it as its only direction cue in the amount column.

**Why wrong.** `asObligation` negates the amount for the pay direction, and `ActivityRowCard.formatAmountString` renders it straight through `MoneyCodec.currencyString`, which prefixes "-" for negative minor units (Extensions.swift:256). `BalanceListRowSupport.makePresentation` line 83 does the opposite — `max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)` — and carries direction in dedicated fields instead (`directionText`, `directionIconName: type == .receive ? "arrow.down.left" : "arrow.up.right"`, lines 105-109). Activity's `detail` line does say "You owe %@" when a counterparty name is present, but it is a footnote in secondary grey two lines away from the amount, and it disappears entirely when `counterpartyFullName` is missing — leaving a bare minus sign as the only direction signal.

**Fix.** Adopt Home's convention in Activity rather than inventing a second one. Keep `signedAmount` for any internal comparison that needs it, but have `ActivityRowCard` render `abs()` of the amount and add the direction glyph Home uses — `Image(systemName: item?.balanceType == .receive ? "arrow.down.left" : "arrow.up.right")` beside the figure, with the `home_balance_payable` / `home_balance_receivable` strings as its accessibility label. Those keys already exist in all three languages and are already the words Home speaks, so the two surfaces would finally agree on both the number and the sentence.

> **Verifier correction:** Two corrections. (1) The claim that Home shows this row unsigned with an up-arrow is wrong — that is BalanceListView's row (Features/Home/BalanceListRow.swift → BalanceListRowSupport), a drill-down, not the Home tab's recent-activity list. (2) Adopting BalanceListRowSupport's abs()+arrow convention in Activity would make Activity disagree with HomeRecentActivityRow, which renders the *same* projected obligation. The convergent fix is the opposite: give ActivityRowCard the HomeRecentActivityRow treatment — `AppMoney.signedText(minor:currency:incoming:)` plus `AppMoney.directionColor(incoming:)` plus the `home_balance_payable`/`home_balance_receivable` accessibility title (HomeViewSections.swift:766-791) — which is a copy of code that already exists and already speaks all three languages. Severity is lowered because Activity's row does state direction in words on its detail line ("You owe %@", ActivityViewSupport.swift:196-203) and a leading minus is a conventional, not a misleading, cue.

> **Verifier correction:** Sound, with one correction: the detail line does vanish when neither counterparty nor scope title survives (detailText returns nil, :190-211), and item can be nil for a row whose lookup missed — so drive the glyph off item?.balanceType with a fallback to the sign of obligation.amount. Keep signedAmount internally; only rendering changes. home_balance_payable / home_balance_receivable as the accessibility label needs no new keys.

#### [activity-feed] A foreground push whose payload the app cannot route is swallowed entirely — no banner, no sound

`Core/PushNotificationManager.swift:97`

**Impact.** If a notification arrives while the app is open and its payload does not carry a resolvable pair/group scope, the user is shown nothing at all: no banner, no sound, no entry in Notification Center. The notification is simply gone, and unlike a delivery failure there is no trace of it anywhere. Any future notification type that is not scope-shaped — an account, security, verification or announcement push — is invisible to every user who happens to have the app open.

**Why wrong.** `handleForegroundNotification` returns `[]` — the "present nothing" option set — whenever `resolveProcessableRoute` returns nil. That happens for any payload where `ScopeContextResolver.resolveContext` finds no `pair_id`, `group_id`, or `context_id`/`scope_id` plus a matching type string (ScopeContext.swift:153-173). Suppressing presentation is the right call for a data-only refresh push, but it is applied as the fallback for "I could not understand this", which is the one case where the system default (show it) is safe and the override is not. The de-duplication guard (`registerRouteIfNeeded`, 2-second window) shares the same return path, so a genuinely distinct notification whose fingerprint collides is also silently dropped.

**Fix.** Distinguish "unroutable" from "deliberately silent". Have `resolveProcessableRoute` return an enum or have `handleForegroundNotification` check `ScopeContextResolver.resolvePushRoute(fromUserInfo:) == nil` first and, in that case, return `[.badge, .sound, .banner, .list]` so iOS presents whatever the payload actually says. Reserve the `[]` return for the case where a route WAS resolved and the client re-presented it or deliberately treated it as a refresh. Same change applies to the self-authored and de-duplicated branches: a duplicate should suppress, an unparseable payload should fall through.

> **Verifier correction:** Fix direction is right (fail open on "I could not parse this", fail closed only on "I deliberately handled this"), but it should be scoped as hardening, not as a live bug — no payload the server emits today is unroutable. Also correct the dedup half of the proposal: `registerRouteIfNeeded` keys on a fingerprint that includes entity, actor and `occurredAt` (ScopeContext.swift:120-134), so a genuine collision inside the 2-second window is close to impossible; suppressing duplicates there is correct and should stay.

> **Verifier correction:** No change warranted now. If a non-scope push type ships later, the right shape is to fall through to [.badge,.sound,.banner,.list] when resolvePushRoute returns nil while keeping [] for the self-authored and deduplicated branches — but do not land that today against a payload shape the backend never emits.

#### [activity-feed] Every unpaid row carries a redundant "0 soʻm paid of 50 000 soʻm" line the guard was written to suppress

`Features/Activity/ActivityViewSupport.swift:221`

**Impact.** Each row in the ledger gains a fourth line of grey text restating that nothing has been paid — information the amount column already conveys. On a list of twenty open debts that is twenty lines of noise pushing the real content (title, type, counterparty) further apart and making the rows taller for no gain, worst at large Dynamic Type where every row already runs to four or five lines.

**Why wrong.** The guard reads `paidAmount > 0 || item.status != .open`, whose clear intent is "show progress only when something has actually been paid, or the item is finished". `MeBalanceItem.status` is always nil because `/me/balances` emits no `status` key, and `nil != ObligationStatus.open` evaluates to true, so the second clause is unconditionally satisfied and the first is never consulted. The suppression is inert. `paidAmount` and `totalAmount` are always present in the real payload (`amounts.paid` / `amounts.total`), so the outer guard never trips either.

**Fix.** Drop the dead status clause and keep only the condition that can be evaluated: change the last guard line to `paidAmount > 0 else { return nil }`. Partially-paid rows keep their progress line, fully-unpaid rows lose the redundant one. If the intent was also to show progress on finished items, that has to key off something the feed actually carries — but the feed only ever returns open items, so there is nothing to gate.

> **Verifier correction:** Sound and minimal. Worth stating in the change that removing the clause is not a behavioural regression: the feed only ever returns open obligations, so there is no finished item whose progress the clause could have been protecting.

#### [debt-direction] "Delete draft" and "Reject" render as ordinary text buttons — `.buttonStyle(.plain)` cancels the destructive role's red

`Features/Debts/DebtDetailSections.swift:51`

**Impact.** The two irreversible controls on the debt detail screen — deleting a draft debt and rejecting a debt obligation — look identical to any neutral text button: default label colour, no red, no icon, sitting in the same full-width shape as benign actions. Users scan for red before tapping destructive controls; here there is none, on a screen where "Reject" is permanent ("Rejecting cannot be undone. The debt stays on record as rejected."). The app's own convention proves the intent: `ProfileDeleteAccountRow` uses `Button(role: .destructive)` with no style override and renders red.

**Why wrong.** `.buttonStyle(.plain)` opts out of SwiftUI's role tinting, so `role: .destructive` becomes decorative — the label keeps whatever foreground it inherits, and neither button here sets `foregroundStyle`. The same mistake exists on the expense twin (ExpenseDetailView.swift:894-901), so it is a copy-paste of one wrong pattern, not a deliberate style.

**Fix.** Add `.foregroundStyle(AppColors.error)` to both labels (DebtDetailSections.swift:52 and :169) — the palette already reserves `AppColors.error` for exactly this and `ObligationOverduePresentation` documents that reservation. Keep `.buttonStyle(.plain)` so the layout (full width, 48pt minHeight) is unchanged; only the ink changes. Apply the same one-line fix to ExpenseDetailView.swift:895 so the two detail screens stay identical.

> **Verifier correction:** Sound as a one-line change on all three call sites (DebtDetailSections.swift:52 and :169, ExpenseDetailView.swift:895). Keep `.buttonStyle(.plain)` as proposed so the 48pt full-width geometry is untouched, and verify the red still clears contrast on the `appSurface` card in dark mode before landing.

> **Verifier correction:** Fix is correct and minimal. Add only that AppColors.error must be verified against the card background in BOTH colour schemes at the DebtDetailSections.swift:174 site (that button sits inside an .appSurface card, not on the screen background) — a destructive tint that fails contrast in dark mode trades one affordance failure for another. Applying the same line to ExpenseDetailView.swift:895 is right and keeps the twins identical.

#### [debt-direction] The group form's direction line breaks Russian agreement with multiple names and splices a "+2" token mid-sentence, then repeats itself in the next row

`Features/Debts/CreateDebtSections.swift:35`

**Impact.** With three or more selected people a Russian user reads "Aziza, Bekzod +1 будет вам должен(-на)" — a singular verb with a gendered parenthetical attached to a comma-list plus a bare "+1", on the line the form nominates as its single most important fact. Immediately below it the same claim is restated generically: "Групповой долг работает только в одну сторону: выбранные вами люди будут должны вам." Two consecutive footnote-sized lines saying the same thing, one of them ungrammatical.

**Why wrong.** `debt_direction_lend` was authored for the pair form, where `%@` is exactly one person's name (CreatePairDebtView.swift:57), and is reused here with `lendersSummaryText`, which is a joined list or a `names_plus_more` ("%1$@ +%2$d") construction. Russian requires plural agreement ("будут вам должны") and the app carries no .stringsdict, so a single string cannot serve both arities.

**Fix.** Add one plural-arity key `debt_direction_lend_many` to all three .lproj files ("%@ будут вам должны" / "%@ sizga qarzdor boʻladi" / "%@ will owe you") and select it in `directionText` when `selectedLenderNames.count > 1`, keeping `debt_direction_lend` for the single-name case that the pair form also uses. Then delete the now-redundant static `debt_group_direction_note` Text at CreateDebtSections.swift:118-122 — the named line above it already says the same thing with the actual people in it, and dropping it removes the duplication without orphaning the key (leave it defined; it is one line, and removing the call site is the point).

> **Verifier correction:** The plural key is sound. Deleting the static `debt_group_direction_note` Text is NOT: `directionText` returns nil while no lenders are selected (CreateDebtSections.swift:36), so removing that Text leaves the form with no direction statement at all in its initial state — the exact regression the note was added to prevent. Gate it instead: render `debt_group_direction_note` only when `directionText == nil`, keeping the call site alive and the empty form explained.

> **Verifier correction:** The plural key is right (added to all three .lproj, referenced immediately — parity and no-orphan both satisfied), though the en and uz values are unchanged text and exist only to keep the three files key-for-key, which is correct here. Reject the second half: deleting the `debt_group_direction_note` call site strands a defined key with no reference, which is exactly the orphan pattern the repo conventions call out as having shipped before, and the note carries a fact the named line does NOT — that a group debt can ONLY run one way, which is why there is no direction picker on this form. Keep it; if the duplication grates, shorten its value rather than removing its only call site.

#### [debt-direction] Browsing the currency picker inside a pair debt draft rewrites the app-wide preferred pay currency, even if the draft is cancelled

`Features/Pairs/CreatePairDebtView.swift:232`

**Impact.** A user opens a new pair debt, expands More options, taps USD to see what it looks like, then cancels the whole sheet. Their app-wide preferred pay currency is now USD: the next debt form, the next expense form and the pay flow all open pre-set to USD in a so'm-denominated market. Nothing told them a global setting changed, and nothing undid it when they discarded the draft.

**Why wrong.** Three sibling create forms have three different policies for the same preference: the group debt form deliberately never writes it (CreateDebtView.swift:280-281 — "A per-draft currency choice is not a settings change; the Profile row stays authoritative"), the expense form writes it only after a successful submit (CreateExpenseView.swift:329), and this form writes it on every picker change regardless of outcome.

**Fix.** Delete the `.onChange(of: draft.currencyCode)` block and instead write the preference inside `submitDebt()` after `created == true`, as `preferredPayCurrencyCode = submission.currencyCode` — exactly the shape CreateExpenseView.swift:329 uses. Apply the identical change to CreatePairExpenseView.swift:257, which carries the same copy-pasted block, so all four create forms share one policy.

> **Verifier correction:** Sound. One caveat to carry into the change: `.onChange(of: preferredPayCurrencyCode) { ensureValidCurrency() }` stays at :229-231, so writing the preference after a successful submit will feed back into `draft.currencyCode`; harmless because the sheet dismisses immediately, but the write must go after `created == true` and before `dismiss()`, and the same ordering applies to the CreatePairExpenseView twin.

> **Verifier correction:** Fix is sound and is the right convergence target (adopt the expense form's write-on-success policy across all four create forms). One caution: the view also has .onChange(of: preferredPayCurrencyCode) { ensureValidCurrency() } at :229-231, so writing the preference inside submitDebt() will re-enter ensureValidCurrency during the submit path — harmless because validatedSelection is idempotent, but write the preference AFTER the dismiss/success handling rather than before, so a validation bounce cannot rewrite draft.currencyCode under an in-flight submission.

#### [debt-direction] The debt detail participants list shows the reader's own legal name as if they were a third party

`Features/Debts/DebtDetailSupport.swift:231`

**Impact.** On an `i_owe_them` pair debt the sole participant IS the reader, so the Participants section renders "Nematov Jakhongir — 500 000 so'm" — the user's own full name listed back at them as a counterparty. Everywhere else the app substitutes first person (`"you".localized`, e.g. PairChatView.swift:302), so the debt detail is the one screen that talks about the reader in the third person, which briefly reads as a second, unknown person on the debt.

**Why wrong.** `DebtDetailParticipantPresentation.init` takes only the participant and a currency code; `currentUserId` is available in `DebtDetailSnapshot.make` (it is already threaded in for direction, pay amount and delete gating) but is never passed down, so no first-person substitution is possible.

**Fix.** Add a `currentUserId: Int?` parameter to the initializer and pass it from the existing call site at DebtDetailSupport.swift:326-328; when `participant.userId == currentUserId`, set `displayName = "you".localized` (a key already present in en, ru and uz). One-parameter change inside an existing file, no new types, no new strings.

> **Verifier correction:** Fix is sound — one optional parameter on an existing initializer in an existing file, reusing a key that exists in all three languages (en:111, ru:106, uz:111). Add only that AppAvatar-style initials are not in play on this row (it uses a static person.fill glyph, DebtDetailSections.swift:433), so unlike the expense twin there is no avatar to keep in sync with the substituted name — the change is genuinely one line of display logic.

#### [expenses-bundles] Pair expense equal-split preview rounds the per-person share and discloses no remainder at all

`Features/Pairs/CreatePairExpenseView.swift:334`

**Impact.** Creating a 1:1 expense of 7 soʻm shows "Split equally — each of 2 pays ≈ 4 soʻm" — two people paying 8 soʻm on a 7 soʻm bill. For 1 001 soʻm it shows "≈ 500 soʻm" each (1 000 ≠ 1 001). The pair form has no leftover line whatsoever, so unlike the group form it never even hints that the two figures may not sum to the total the user just typed.

**Why wrong.** `amountMinor / 2` is integer division in minor units on a currency whose real unit is 100 minor units, then `currencyString` rounds the sub-soʻm result to whole soʻm (halfEven) — so the displayed share can be higher OR lower than the true share. The sibling group form at least attempts a disclosure (`splitRemainderText`, CreateExpenseView.swift:92-104); the pair form has no equivalent, so this is both a wrong figure and a missing disclosure. Verified numerically with MoneyCodec's exact formatter configuration.

**Fix.** Route `equalShareText` through the same `ExpenseAmountPresentationSupport.evenSplit(totalMinor:participants:currencyCode:)` helper proposed for finding 1, with `participants: 2`, and add the missing remainder line below it using the existing `split_remainder_note` key (already present in en/ru/uz), matching CreateExpenseSections.swift:180-186. Both call sites then share one implementation, which is what keeps them from drifting again.

> **Verifier correction:** If the shared helper from finding 1 is written anyway, routing this call site through it is free and worth doing for consistency — but do NOT add a remainder line to the pair form. A permanent "Leftover 1 soʻm" caption on a two-way split is clutter, and the group form's note exists only because the leftover there can be a meaningful share of a many-way split.

> **Verifier correction:** Sound. `split_remainder_note` is genuinely present in all three catalogs (en:1308, uz:1308, ru:1092), so adding the line needs no new keys. Note the pair sheet's card is laid out inside the ScrollView VStack, so the new line belongs next to the existing equalShareText at CreatePairExpenseView.swift:89-94, not in the safeAreaInset.

#### [expenses-bundles] Three localized pair-split failure messages can never reach the user; the resolver replaces them with "Check your connection"

`Features/Expenses/ExpenseDomainSupport.swift:160`

**Impact.** When a pair custom split fails to build — the pair's two users can't be resolved, the typed shares don't cover both people, or the shares don't sum to the amount — the user is shown "Something went wrong. Check your connection and try again." Their connection is fine; their split is wrong, and the app has a precise sentence for each of the three cases, translated into all three languages, that it throws away. This is the exact misattribution pattern the audit brief flags for backend 422s, except here it is entirely client-side and fixable in this repo.

**Why wrong.** `pairBuildError` wraps the message in a plain `NSError` under `NSLocalizedDescriptionKey`. `ExpensesViewModel.createExpense` catches it at line 241-245 and runs it through `ErrorMessageResolver.readableMessage(for:)`, which is not a URLError and not an `APIError`, so it falls off the end of the switch and returns `fallbackMessage` (Core/ErrorMessageResolver.swift:28-31) — by design, to stop foreign server prose from leaking. The three keys `pair_split_both`, `pair_split_inclusive` and `custom_share_sum_mismatch` are referenced at exactly one Swift call site each (these throws) and nowhere else, so they are effectively orphans that pass the key-referenced convention check while being unreachable at runtime.

**Fix.** Stop laundering a locally authored message through the server-error resolver. `DomainMessageError` already exists in this codebase and its `.message` is surfaced verbatim (ExpensesViewModel.swift:195-197). Change the three `throw pairBuildError(...)` sites to throw `DomainMessageError(message:)`, and in `createExpense`'s catch block resolve with `(error as? DomainMessageError)?.message ?? ErrorMessageResolver.readableMessage(for: error)`. That is a three-line change in ExpenseDomainSupport.swift plus one line in ExpensesViewModel.swift, needs no new keys, and makes the existing en/ru/uz copy reachable.

> **Verifier correction:** The proposed fix is technically correct and cheap (DomainMessageError exists at Features/Debts/DebtDomainSupport.swift:3 and its `.message` is already surfaced verbatim in createExpense's validation branch at ExpensesViewModel.swift:195-197), so it is fine to land opportunistically. Correct one factual claim in the write-up: these keys are not "effectively orphans" — custom_share_invalid and custom_shares_total_mismatch are both referenced from live, reachable UI (CreatePairExpenseView.swift:185, CreateExpenseView.swift:368-372), so only pair_split_both / pair_split_inclusive are confined to the unreachable throws.

> **Verifier correction:** Fix is sound and the cited anchors are real: DomainMessageError is declared at Features/Debts/DebtDomainSupport.swift:3 (same module, no import needed) and its `.message` is surfaced verbatim at ExpensesViewModel.swift:193-197. Add one caveat: `custom_share_invalid` (thrown at ExpenseDomainSupport.swift:172 through the same pairBuildError) has the identical problem and is reachable via the group path as a DomainMessageError, so convert all FOUR throws, not three, or the file keeps two conventions for one class of error.

#### [expenses-bundles] Pair custom split is a dead end when participants fail to load: the copy promises "try again" and there is no way to try again

`Features/Pairs/CreatePairExpenseView.swift:148`

**Impact.** Switch a 1:1 expense to Custom Split while the pair fetch fails and the card shows "Couldn't load the people in this pair. Please try again." in red — with no Retry button, no tappable region, and a permanently disabled Create button (`isFormValid` requires exactly 2 resolved participants). The only escape the user can discover is Cancel, which throws away everything they typed. The literal instruction on screen is an action the screen does not offer.

**Why wrong.** The failure path sets `pairUsers = []` (via `fetchPairParticipants`, which swallows the error and returns []) and renders a bare `Text`. The only re-fetch trigger is `.onChange(of: draft.splitType)` guarded on `newValue == .custom` (lines 242-249), so re-running it requires the user to guess that toggling the segmented control to Equal and back re-tries. Every sibling failure state in this dimension gets a real Retry: `CreateExpenseParticipantsSection` passes `onRetryLoadMembers` into `AppErrorBanner` (CreateExpenseSections.swift:189-195), `BundleAddItemsView` does the same (BundleAddItemsView.swift:135-137), and `BundleDetailUnavailableState` does too.

**Fix.** Replace the bare `Text` with `AppErrorBanner(message: "error_load_participants".localized, onRetry: { Task { isLoadingParticipants = true; pairUsers = await viewModel.fetchPairParticipants(); isLoadingParticipants = false } })`, extracting that closure body into a `private func loadPairParticipants() async` reused by `.task` and `.onChange`. Uses the existing key and the existing shared banner — no new localization, no new file.

> **Verifier correction:** Sound and convention-clean (existing key, existing AppErrorBanner, no new file). Add one thing the finding under-sells: while participants are unresolved, `disabledReason` misattributes the blocker — `customSharesMatchAmount` returns false on an empty participant set (CreateExpenseSupport.swift:191), so the CTA reason reads "Custom shares must add up to the total amount" when the real problem is that the people never loaded. The extracted `loadPairParticipants()` fix should be paired with a `participantIds.isEmpty` branch in `disabledReason` (CreatePairExpenseView.swift:313-325) returning the load-failure sentence instead.

> **Verifier correction:** Sound and uses only existing pieces. Refine it: extract `private func loadPairParticipants() async` as proposed and reuse it from `.task` (:236-241), `.onChange(of: draft.splitType)` (:242-249) AND the new onRetry, otherwise the file grows a third copy of the same three lines. Also gate the banner on `!isLoadingParticipants` so the retry does not flash the error while the refetch is in flight.

#### [expenses-bundles] Two different sentences for the same custom-share rule render on screen at the same time

`Features/Expenses/CreateExpenseSections.swift:268`

**Impact.** While the custom shares don't add up, the group create form shows "Custom shares must add up to the planned amount." in red inside the shares card AND "Custom shares must add up to the total amount." in gray under the Create button — two paraphrases of one rule, using two different nouns ("planned amount" vs "total amount") for the field the form labels "Planned Amount (UZS)". The reader has to check whether they are being told two different things.

**Why wrong.** `error_custom_shares_total` and `custom_shares_total_mismatch` are separate keys with separate wording in all three catalogs, and the two conditions that show them are the same condition: `!totalsMatch` here, and the `!customShareTotalsMatch` branch of `disabledReason` at CreateExpenseView.swift:368-372. This is a duplicated-copy defect, not a duplicated-state one — the disabled-reason line is a deliberate and good pattern, it just must not restate a message already visible eight points above it in different words.

**Fix.** Suppress the bottom line when the card is already saying it: in `disabledReason` (CreateExpenseView.swift:368-372) return nil for the `!customShareTotalsMatch` case, since `CreateExpenseCustomSharesSection` is always visible when `splitType == .custom` and already renders the inline error. Keep the `custom_share_invalid` branch, which covers the case the card does not (a share that is present but zero/unparseable). No key changes.

> **Verifier correction:** The proposed fix is actively harmful and should not be applied as written: `disabledReason` is also the CTA's `accessibilityHint` (CreateExpenseView.swift:350-351), so returning nil for the mismatch case leaves a VoiceOver user with a silently disabled Create button and no spoken reason — the red inline Text is not attached to the button and will not be read on focusing it. If this is touched at all, the correct change is a pure copy edit: make `custom_shares_total_mismatch` say "planned amount" so both lines use the field's own noun, across en, uz and ru. Keep both surfaces.

> **Verifier correction:** Sound as far as it goes, but incomplete: the pair form has the same collision and the fix should cover it in the same pass — CreatePairExpenseView.swift:184-188 renders "custom_shares_total_mismatch" inline in the card AND :321-323 returns the same key as disabledReason, so there the identical sentence is printed twice on one screen, which is worse than the group form's paraphrase. Returning nil from the pair disabledReason's custom branch fixes it with no key changes.

#### [expenses-bundles] ExpenseRow carries two dead affordances and a context menu that is shadowed by an outer one

`Features/Expenses/ExpenseRow.swift:96`

**Impact.** The row's context menu declares "Expense details" and "Delete draft" entries that no user can ever reach, because the sole call site passes neither closure. Its "Copy amount" entry is also duplicated: the single call site wraps the row in a NavigationLink and attaches `.appMoneyContextMenu(copyAmount:)` on top, so two long-press menus with the same action are declared over the same pixels.

**Why wrong.** `ExpenseRow` is instantiated exactly once in production code — BundleDetailSections.swift:235, `ExpenseRow(expense: expense)` — with no `onOpen` and no `onDelete`, so both `if let` branches are permanently false. The outer `.appMoneyContextMenu(copyAmount:)` at BundleDetailSections.swift:240-242 declares the identical Copy-amount button via Core/DesignSystem.swift:1258-1290. Nothing here is user-visible as a bug, but it is duplicated behaviour that will drift, and the two unused parameters advertise capabilities the type does not deliver.

**Fix.** Delete the whole `.contextMenu { … }` block from ExpenseRow along with the `onOpen` and `onDelete` parameters, leaving the outer `.appMoneyContextMenu(copyAmount:)` at the call site as the single money-row long-press grammar. If a draft delete is wanted in the bundle list, add it through `appMoneyContextMenu`'s existing `destructiveTitle` / `onDestructive` parameters rather than a second menu.

> **Verifier correction:** Fine as a cleanup, with one caveat: deleting the inner `.contextMenu` changes which long-press treatment the user gets (the outer `appMoneyContextMenu` carries the app's lift/preview grammar from Core/DesignSystem.swift:1258-1290), so verify the row still lifts correctly after removal. Do not add a draft-delete entry as part of this — no call site wants one, and adding an unconfirmed destructive action to a list row would be a worse defect than the dead parameters.

> **Verifier correction:** Deleting the block and the two parameters is safe (one call site, no DEBUG catalog usage) — but frame it as cleanup, not a user-facing fix. If it is done, the one real micro-regression to avoid losing is the shared modifier's AppHaptics.selection() on copy, which the inner menu currently omits; removing the inner menu actually gains that, which is the only user-perceptible outcome of the change.

#### [expenses-bundles] Bundle obligation rows always show the outgoing-payment arrow, even after the obligation settles

`Features/Bundles/BundleDetailSections.swift:325`

**Impact.** On a settled bundle every obligation row still wears the filled "money going out" arrow. The only signal that a row is finished is the ABSENCE of the small "pending" pill beside the amount — a negative cue. Scanning a bundle for what is still outstanding requires reading each row's trailing column instead of its leading glyph, and a settled bundle looks visually identical to an unpaid one.

**Why wrong.** The sibling expense obligation row solves this and animates the transition: ExpenseDetailView.swift:750-755 uses `obligation.status == .open ? "arrow.up.right" : "checkmark"` with `.expenseSymbolReplaceTransition()`. The bundle row hardcodes the arrow, even though it already reads `obligation.status` four lines below to decide whether to show the pending pill (BundleDetailSections.swift:355-361), so the state is right there.

**Fix.** Change the glyph to `obligation.status == .open ? "arrow.up.right" : "checkmark"` and add the existing `.bundleSymbolReplaceTransition()` (already defined in this file at lines 400-407) so it cross-fades on reload, matching ExpenseObligationRow exactly. One-line change plus one modifier.

> **Verifier correction:** Sound and minimal — `bundleSymbolReplaceTransition()` is confirmed to exist in the same file (BundleDetailSections.swift:400-407) and is already Reduce-Motion-safe. Keep the filled `AppColors.primary` background for both states so the row's leading rhythm does not shift.

> **Verifier correction:** Sound and exactly as small as claimed. Worth pairing with the same file's own stated rule at BundleDetailSupport.swift:136-138 — "the checkmark is reserved for settled bundles" — so the row glyph and the header status pill agree on what a checkmark means.

#### [expenses-bundles] closeExpense is the only ExpensesViewModel action that does not clear the previous error before running

`Features/Expenses/ExpensesViewModel.swift:122`

**Impact.** Tapping "Close expense" while a previous failure is still on screen leaves that older, unrelated message visible for the whole duration of the request, so the user cannot tell whether the message they are reading describes the tap they just made or the one before it.

**Why wrong.** Every sibling in this file resets `errorMessage = nil` on entry (lines 24, 51, 66, 95, 141, 201), and BundlesViewModel spells out the rule in a comment at line 63-65: "Every request clears the previous diagnosis, otherwise a stale error from one screen greets the user on the next one." `closeExpense` skips it. The window is short in the success case because `fetchExpenseDetails` nils it, but it covers the entire in-flight period and the whole failure case.

**Fix.** Add `errorMessage = nil` immediately after `isLoading = true` in `closeExpense`, matching every other method in the file.

> **Verifier correction:** Fix is correct and risk-free (one line, matching every sibling in the file) — worth taking as part of finding 9's edits to the same method, but not worth a standalone change.

> **Verifier correction:** Sound and complete as written.

#### [pair-chat] The byline names the row's creator next to the last-modified time, so "Aziza • Today" appears for something Aziza did in April

`Features/Pairs/PairChatSections.swift:830`

**Impact.** You pay part of a debt Aziza recorded three months ago. The row jumps to the bottom of the thread stamped "Aziza • Today 14:32" — asserting Aziza did something today when what happened today was YOUR payment. In a shared money ledger, misattributing who acted and when is the exact thing the record exists to prevent.

**Why wrong.** `bylineText` joins `sender.name` (derived from `creator_id`) with `eventLabel`, and `eventLabel` formats `item.eventAt` — which `GetPairHistoryAction.php:262-265` defines as `updated_at ?? created_at`. Creator and last-touch time are two different facts glued into one sentence. `created_at` IS on the wire for expense, debt and consolidation rows (`:132,171,236`) and simply is not decoded.

**Fix.** Add `case createdAt = "created_at"` to `PairHistoryItem` and build the byline from the creation moment — `MoneyChatFormatSupport.timeLabel(item.createdAt ?? item.eventAt, …)` — so "who" and "when" describe the same event. Keep `eventAt` for ordering only. If the last-touch time is worth showing, it belongs on its own line with its own label, not fused to the author's name.

> **Verifier correction:** Fix is only half right. Swapping the byline to `created_at` while the row's POSITION in the thread is still ordered by `event_at` produces a new inconsistency: a row created in April but touched today would sit at the bottom of the chat stamped "3 April", which reads as a sort bug. Either keep the byline on `event_at` and drop the name from it (leaving attribution to the card's side/avatar, which already encodes author), or show both explicitly — author + created date on the byline, and a separate "updated" caption — but do not change the timestamp in isolation while ordering stays on `event_at`.

> **Verifier correction:** Sound, but eventAt must stay the ordering key AND the pagination key — stableId is built from it (Models/Pair.swift:308) and the cursor is derived from the same sort key server-side, so the change must be display-only. Swapping the byline to created_at also means a row that just changed status shows an old date at the newest end of the thread, which can read as its own inconsistency; a status-change line is the better carrier for 'what happened today'.

#### [pair-chat] Cash-handover rows are titled with a raw database id: "Naqd toʻlov #4821"

`Features/Pairs/PairChatSections.swift:989`

**Impact.** Every cash payment in the thread — the app's signature trust moment, the row that carries the Confirm / Dispute buttons — is headlined with an internal primary key. Two handovers to the same person are distinguishable only by that meaningless number, and the card reads as unfinished software at the moment the user is being asked to swear that money changed hands.

**Why wrong.** `CashPaymentRequestFormatter::format` emits no `title` key at all (verified in the real backend), so `PairHistoryItem.title` decodes to `""` and the card falls back to `"\(typeTitle) #\(item.id)"`. The same file already calls a row id "a database internal that reads as broken" when it strips one off the disbursement line (line 1188-1193), and Activity's equivalent row solves it properly by naming the counterparty (`ActivityPendingCashRow.headlineText`, ActivityViewSections.swift:474).

**Fix.** For `normalizedType == "cash_payment_request"`, build the fallback title the way Activity does — the counterparty's name (`counterpartyDisplayName`, already available on this struct) with `type_cash_payment` demoted to the caption line — and drop `#id` entirely. Keep `#id` at most for the unknown-type default branch, where there is genuinely nothing else to say.

> **Verifier correction:** Fix is sound. Keep `type_cash_payment` visible somewhere on the card (the glyph's accessibility label at :674 already uses `typeTitle`, so VoiceOver is covered, but the sighted caption should not silently lose the type word when the headline becomes a person's name).

> **Verifier correction:** Sound. Note counterpartyDisplayName already falls back to 'user_default_name' when counterpartyName is nil, so the new title can never render empty; and typeTitle must still appear somewhere on the row (the glyph's accessibilityLabel currently carries it), or VoiceOver loses the row type from the combined announcement.

#### [pair-chat] Per-item Pay and Finalize are dead on the live timeline path — the settle affordance exists only in the fallback that runs when the server is broken

`Features/Pairs/PairChatSections.swift:244`

**Impact.** There is no way to pay or send-for-approval a single obligation from the thread. Tapping a row pushes a detail screen; the only settle control is the global "Pay" pill, which opens PayFlow prefilled with the whole net balance. A user who wants to clear one 200 000 debt out of four must navigate away or retype the amount. Ironically the one-tap Pay control DOES exist — it just only renders when `/pairs/{id}/history` fails and the app falls back to the legacy lists.

**Why wrong.** The history branch renders `PairHistoryItemCard`, which has action buttons for cash requests only. `MoneyChatInteractiveBubble` — which carries `payTitle`, `payAction`, the long-press Pay verb, the accessibility Pay action and the finalize summary sheet — is in the `else` branch. Consequently `expensePresentation`, `debtPresentation`, `payableAmount(for:)`, `makeTargetedPayRequest(for:)`, `selectedSummary` and the whole `ChatItemSummarySheet` are unreachable whenever the server is healthy, while `PairChatView` still computes and passes all of them.

**Fix.** Give `PairHistoryItemCard` the same two verbs the bubble has. It already receives `currentUserId` and the row's amount/currency; add optional `payRequest: MoneyChatTargetedPayRequest?` and `onFinalize` parameters supplied from `PairChatView` (which already computes both), then (a) reuse the existing `appMoneyContextMenu(onPay:payTitle:…)` long-press verb — a one-argument change at line 635 — and (b) render a capsule Pay button in the same `ViewThatFits` block the cash rows use when `payRequest != nil`. No new file, no new keys (`pay_this_debt`, `pay_this_expense`, `finalize_debt`, `finalize_expense` all exist and are already referenced).

> **Verifier correction:** Fix is workable but overstated in benefit. Adding the long-press Pay verb at :635 is the cheap, safe half. The capsule Pay button is not free: PairHistoryItemCard has no equivalent of the bubble's `presentation.canPay` gate, so PairChatView would have to supply a nil `payRequest` for every non-payable row (drafts with `displayAmount == nil`, settled/rejected/cancelled rows, rows where the viewer is the creditor) — otherwise the thread grows Pay buttons that only buy a 422. Specify that gate before adding the button, and consider instead deleting the now-unreachable presentation plumbing in PairChatView if the shortcut is not taken, so the dead code stops implying a feature that does not render.

> **Verifier correction:** If pursued at all, do only part (a) — adding onPay to the existing appMoneyContextMenu at PairChatSections.swift:635. Part (b), a capsule Pay button on every payable row, would put a second competing settle CTA on cards that already have a tap target and, on cash rows, an existing button pair — that is a design change needing its own justification, not a bug fix.

#### [pair-chat] An unrecognised history row type renders the raw wire token as its name, in English, in all three languages

`Features/Pairs/PairChatSections.swift:984`

**Impact.** The day the backend adds a row type this build predates, every ru and uz user sees a card labelled "Obligation Adjustment" or "Payment Reversal" — untranslated engineering vocabulary derived from a database enum — as the card's type and, via `fallbackTitle`, as its headline too.

**Why wrong.** The default branch string-manipulates `item.type` into a title instead of admitting the type is unknown. Every other unknown-value path in this file deliberately renders nothing rather than a wire token (`PairTimelineStatusCopy` returns nil, with a doc comment saying an unmapped code is "better left unsaid than rendered as 'Unknown'"); the type name is the one place that rule was not applied.

**Fix.** Return a neutral localized noun for the default branch — `"type_record".localized` ("Yozuv" / "Запись" / "Record") — and drop the `#id` from `fallbackTitle` for unknown types so the card reads as a generic ledger entry rather than as leaked internals. Add the one key to en/uz (+ru) with this call site as its reference.

> **Verifier correction:** Sound, with one repo-convention caveat the finding half-states: `type_record` does not exist today (grep returns nothing in Resources or Features), so it must be added to en AND uz to keep the key-for-key parity at 1389 each, plus ru — this key is user-facing copy, not a DEBUG `ui_state_*` catalog key, so it is NOT part of the intentional 209-key ru gap and must be added there too.

> **Verifier correction:** If tidied anyway, the neutral-noun approach is right but the new key still costs a three-language edit for a branch nobody reaches; returning the existing type_record-equivalent or simply hiding the type word (matching PairTimelineStatusCopy's documented 'better left unsaid' rule already used in this file) is cheaper and needs no key at all.

#### [pair-chat] A failed load inside one conversation says "Your chats couldn't be loaded" — the list screen's copy

`Features/Pairs/PairChatSections.swift:213`

**Impact.** The user is standing inside one person's thread. The failure message talks about all their chats in the plural, which reads as a bigger, scarier, account-wide outage than the one request that actually failed, and it does not match the screen they are looking at.

**Why wrong.** `chats_load_failed` ("Chatlarni yuklab boʻlmadi" / "Не удалось загрузить чаты") is the ChatsView list-level string reused as this thread's empty-error title. The subtitle beneath it is already the specific error, so the title is the only thing framing the scope — and it frames it wrongly.

**Fix.** Add and use a thread-scoped key, e.g. `chat_thread_load_failed` ("Bu suhbatni yuklab boʻlmadi." / "Не удалось загрузить этот разговор." / "This conversation couldn't be loaded."), referenced here so it is not an orphan. The group chat's equivalent empty-error should adopt the same key.

> **Verifier correction:** Sound. Same parity rule as above: the new key must land in en, uz and ru, and be referenced from both PairChatSections.swift:212 and GroupDetailChatSections.swift:191 in the same change so it never ships as an orphan.

> **Verifier correction:** Sound; new key must land in en, ru and uz and be referenced at this call site in the same edit so it cannot ship as an orphan. Reusing it for the group thread's equivalent state is right — one key, two call sites, no drift.

#### [pair-chat] The hero subtitle repeats the balance it already displays, and truncates it once more than one currency is involved

`Features/Chats/MoneyConversationContextCard.swift:75`

**Impact.** On an ordinary single-currency pair the card reads "You are owed / 120 000 soʻm / 3 open items · +120 000 soʻm" — the same number twice, once with a sign nothing explains. On a genuine multi-currency pair the by-currency line is the ONLY place the per-currency split is stated, and `lineLimit(2)` truncates it: with the open-items line taking line one, "+1 200 000 soʻm • -$50.00 • +1 000 ₽" gets cut mid-currency.

**Why wrong.** `byCurrencySummaryText` returns non-nil for ANY non-empty `netByCurrency`, including a single entry, so `subtitle` appends a redundant signed copy of the hero value (MoneyChatContextSupport.swift:100-105). And the subtitle is a two-line box holding a deliberate `"\(openItemsText)\n\(byCurrencySummary)"` — every additional currency has to fit on line two.

**Fix.** Two small changes: in `MoneyChatBalanceSupport.byCurrencySummaryText`, return nil when `netByCurrency.count <= 1` (the hero already states that figure with the right code, resolved through `summaryCurrencyCode`); and raise this `lineLimit` to 3 — or drop it and let the card grow — so a three-currency split is never cut. Both are single-line edits in existing files.

> **Verifier correction:** Mostly sound, but verify the hero before suppressing the subtitle line. The hero's `value` (MoneyChatContextSupport.swift:126-139) formats with `summaryCurrencyCode ?? "UZS"`, and `summaryCurrencyCode` (:158-175) returns nil unless a single code can be resolved — so the single-currency case the fix relies on does resolve correctly, but only when the by-currency dictionaries are populated. Guard the suppression on `netByCurrency.count == 1 && summaryCurrencyCode != nil` so an empty-dictionary/fallback path cannot end up with neither the summary line nor a correctly-coded hero.

> **Verifier correction:** Sound, but check the group hero before changing byCurrencySummaryText: it is shared support code and the group copy path (MoneyChatContextSupport.swift:105-118) does not use the summary, so the count<=1 guard is safe there — still, PairUserInfoView.balanceValueText also calls it (PairUserInfoView.swift:113-117) and already guards on isMultiCurrency, so the guard must not change what that screen renders. Dropping lineLimit entirely is preferable to raising it to 3: at large Dynamic Type even two currencies overflow.

#### [pair-chat] Archiving a chat removes the only row that can reach the un-archive control, with no confirmation and no undo

`Features/Pairs/PairChatView.swift:568`

**Impact.** The user taps ⋯ → Archive (or long-presses the row in the list, where the same action sits one tap deep with no confirmation at all). The thread closes, the row vanishes from the chat list, and the "Unarchive" item they would need lives inside the thread that just disappeared. Recovery exists only via a Home balance row (which needs a non-zero balance) or by re-opening the person from Contacts. A settled relationship archived by mistake is, for practical purposes, gone from the chat list forever.

**Why wrong.** `toggleArchive` writes the flag and dismisses; `PairsViewModel.reprojectVisiblePairs` then filters archived pairs out of `pairs` (line 113-115) and no screen offers an archived section or filter. `ChatsViewSections.swift:133-138` even documents the loop — "Un-archiving is not offered here because archived rows are already hidden — it lives in the thread overflow" — without noticing that the thread is what was just hidden. `isArchived == true` in `PairChatToolbarMenu` is therefore an all-but-unreachable branch.

**Fix.** Cheapest honest fix: after archiving, post the app's existing transient status/undo affordance from the chat list with an "Undo" action that calls `PairChatLocalStateStore.shared.setArchived(false, for: pairId)`. Structurally better: give ChatsView an "Archived" disclosure row that projects `allPairs.filter(localState.isArchived)` — `PairsViewModel` already keeps the unfiltered `allPairs` for exactly this purpose, so it is a projection plus a section, no model change.

> **Verifier correction:** Sound; prefer the structural half. `PairsViewModel.allPairs` is already the unfiltered source (:117-120) with the quoted intent comment, so an Archived disclosure section in ChatsView is a projection plus a section and no model change. If only the undo affordance is done, make sure it survives the `dismiss()` at :573 — the toast has to be posted from the list, not from the thread being torn down, or it will never appear.

> **Verifier correction:** Sound; prefer the structural option. The undo-toast variant has a subtlety: toggleArchive dismisses the thread, so the toast must be posted from the chat LIST (which is what appears next), not from the view that is disappearing. The ChatsView 'Archived' disclosure section is the honest fix and is cheap — allPairs is already kept unfiltered for exactly this (PairsViewModel.swift:72) — but it needs a section-title key in en, ru and uz.

#### [profile-contacts] A changed biometric enrollment is detected, published, and never shown to anyone

`Core/AppLockManager.swift:12`

**Impact.** If a face or fingerprint is added to the device — the exact signal that someone else may now be able to open the app — the manager notices and sets a flag whose whole documented purpose is to warn the user. No view reads it. The lock screen shows the same generic "App Locked / Confirm it's you" it always shows, and the user is never told that the set of people who can unlock their debt ledger changed.

**Why wrong.** `biometricStateChanged` has exactly two writers (lines 139 and 158) and, outside tests, zero readers: `AppLockView` in QarzQursApp.swift renders only `manager.errorMessage`. The doc comment promises a surface that does not exist.

**Fix.** Read it in `AppLockView`: when `manager.biometricStateChanged` is true, render a warning above the Unlock button using a new key (`app_lock_biometry_changed`, three lproj + this call site), e.g. EN "Face ID or Touch ID on this device has changed since you last unlocked. Use your device passcode if you didn't do this." `AppErrorBanner` is already imported into that file for `errorMessage`, so this is one `if` block. If the warning is genuinely not wanted, delete the property and its doc comment rather than leaving dead security state.

> **Verifier correction:** Fix is sound and cheap — AppErrorBanner is already in that file for `errorMessage`, so the warning is one `if` block plus one key in three lproj with a call site. Severity lowered to low: nothing the user sees is wrong or broken; a security warning that was never designed into the UI is simply absent, which is dead code plus a missing nicety rather than a defect a user encounters. Prefer a non-error visual treatment (the banner is styled for failures, and a changed-enrollment notice is informational).

> **Verifier correction:** Reframe as cleanup, not a user-facing fix. If the warning is wanted, adding it to `AppLockView` is fine but needs a key in all three lproj plus the call site; otherwise delete the property and its doc comment. Do not report this as a security defect — no protection is currently weaker than the app claims.

#### [profile-contacts] The "found N contacts" confirmation renders below every other section, off-screen for any real contact list

`Features/Profile/ContactsView.swift:184`

**Impact.** The user taps Sync Phone Contacts at the top of the screen. The one piece of feedback that says it worked — "Found 3 contacts on Qarz Qurs" — is appended as the last section of the List, below the whole Friends roster and the Invites section, and auto-dismisses after four seconds. With more than a screenful of friends it is never seen: the user watches the sync spinner stop with no visible confirmation and taps Sync again.

**Why wrong.** The comment calls it a "page-level toast", but it is an ordinary List section at the bottom of scrollable content with a 4-second lifetime (`.task(id:)` at lines 237-242). Feedback for a control at the top of the screen is placed as far from that control as the layout allows.

**Fix.** Move both status sections (`syncStatus` and the success `statusBanner`) to the top of the `List`, directly under the sync reminder and above `ContactsFriendsSection`, so the confirmation appears beside the control that produced it and inside the initial viewport. Alternatively render them in a `.safeAreaInset(edge: .top)` so scroll position cannot hide them.

> **Verifier correction:** Both proposed placements work; prefer moving the sections to the top of the `List` over `.safeAreaInset(edge: .top)`, because the screen already installs a `.searchable` navigation-bar drawer at :215-218 and a top safe-area inset would compete with it for the same band. Whichever is chosen, move both status sections together so the success/sync toasts do not end up in two different places.

> **Verifier correction:** Sound. Prefer the `.safeAreaInset(edge: .top)` variant over reordering the List sections: moving them into the List still lets them scroll away if the user has already scrolled down when the sync completes, whereas the inset is anchored. Keep the render-time `syncStatus.message` resolution exactly as-is — it is what keeps the toast language-switch safe.

#### [profile-contacts] A display name can never be removed once set — the field the backend accepts as null cannot be cleared

`Features/Profile/EditNameView.swift:42`

**Impact.** A user who sets a nickname and later wants their real (MyID) name back on their profile cannot get it. Clearing the field disables Save, so the only route is to retype their passport name by hand as a *display* name — which then silently overrides the verified one forever. There is no Reset or Remove affordance anywhere on the screen.

**Why wrong.** The backend explicitly supports clearing: `UpdateUserNameController.php:27` validates `'display_name' => ['nullable','string','max:100']` and lines 61-64 store `null` when the trimmed value is empty, at which point `User.resolvedDisplayName` (Models/User.swift:553-556) correctly falls back to the legal name. The client's own guard is the only thing blocking a supported, wanted operation.

**Fix.** Allow the empty save when a display name currently exists: `isLoading || (trimmedDisplayName.isEmpty && (appState.currentUser?.displayName?.isEmpty ?? true))`, and have `save()` send an empty string (which the server nulls) in that case. Add a footer line or a destructive-role "Use my MyID name" row so the affordance is discoverable rather than implicit in an empty field — one new key in three lproj plus the call site.

> **Verifier correction:** Fix is sound. One correction: `AppState.updateName(displayName:)` (AppState.swift:305-317) sends `["display_name": displayName]` and then merges the response with `currentUser?.withDisplayName(response.data.displayName)` — verify `withDisplayName` accepts and stores `nil` rather than treating nil as "leave unchanged", or the hero will keep showing the old nickname after a successful clear. Prefer the explicit destructive-role "Use my MyID name" row over merely allowing an empty save; an empty field that suddenly enables Save is not discoverable.

> **Verifier correction:** The binding change is sound. Correction on the discoverability half: prefer a plain destructive-role "Use my MyID name" row that clears the field and saves, over a footer sentence — a footer explaining that an empty field can be saved contradicts the disabled Save button users still see in the no-display-name case. Also make `save()` guard on the new condition rather than `!isSaveDisabled` alone, so an empty save is not silently swallowed.

#### [profile-contacts] Turning app lock ON immediately locks the user out and demands biometrics on the spot

`Core/AppLockManager.swift:97`

**Impact.** The user flips the Face ID switch in Profile out of curiosity. The whole app is instantly replaced by the lock screen and a system biometric prompt. If they cancel — the natural response to an unexpected prompt — `requiresManualRetry` latches and they are left staring at "App Locked" with Unlock and Log Out as the only options, having done nothing but toggle a setting. Nothing warned them the switch would take effect before they left the app.

**Why wrong.** The manager already reasons correctly about this for a fresh sign-in — "A fresh sign-in already proves user presence. Preserve an existing lock, but wait until the next background transition before locking a new session" (lines 84-86) — and then does the opposite for a preference change. Presence is equally proven: the user is holding the phone, tapping a switch, seconds after unlocking the device.

**Fix.** Apply the same rule as `handleSessionChange`: on enabling the preference, clear any error and let the lock engage on the next `.inactive`/`.background` transition (which `handleScenePhaseChange` already does) instead of setting `isLocked = true` synchronously. The protection is identical from the user's point of view — the app is locked the next time they leave it — without ambushing them inside Settings.

> **Verifier correction:** Fix is sound: `handleScenePhaseChange` (:57-73) already locks on `.inactive`/`.background`, so deferring is a genuine no-op for protection. One correction — do not simply delete the `isLocked = true`; the enable path must still clear stale state (`requiresManualRetry = false; errorMessage = nil`) so the next background transition locks cleanly, and `prepareAtLaunch` must keep its own `isLocked = true` for cold start. Also confirm the Profile toggle gives some acknowledgement, since with the lock deferred the switch would otherwise produce no visible effect at all.

> **Verifier correction:** If changed at all, deferring the lock to the next background transition is NOT security-equivalent as the finding claims: it leaves a window where the setting reads ON while the app is unprotected in the foreground, and removes the immediate proof that biometrics work on this device. A better small fix is to keep the immediate lock but suppress the automatic prompt on this one path (leave `requiresManualRetry` false and let the user tap Unlock), so nothing is ambushed and nothing latches.

#### [profile-contacts] Profile calls it an "invite token" while the screen it opens calls it an "invite code"

`Features/Profile/ProfileViewSections.swift:109`

**Impact.** The Contacts row in Profile promises "…or accept an invite token" — ru "примите токен приглашения", uz "taklif tokenini qabul qiling". "Token" is untranslated developer jargon, and it is the *only* place in the app that uses it: the destination screen and every other string say invite **code** (`action_accept_token` = "Enter Invite Code", `section_invite_token` = "Invite code", `placeholder_token` = "Invite code"). A non-technical user reading the Uzbek line has to guess whether a "token" is the same thing as the "kod" they were sent.

**Why wrong.** The subtitle key was not updated when the user-facing vocabulary settled on "code". Two names for one object, one screen apart, one of them a loanword with no meaning in the target languages.

**Fix.** Edit `profile_contacts_subtitle` in all three lproj to use the same word as the destination screen — EN "Sync your phonebook, invite a friend, or enter an invite code", ru "…или введите код приглашения", uz "…yoki taklif kodini kiriting". Strings-only, key and call site already exist.

> **Verifier correction:** Fix is sound and strings-only. Worth pairing with finding #1: this subtitle advertises an accept path that currently cannot link anyone (ContactsView.swift:397-409), so if the honesty caveat lands, the subtitle wording should be settled in the same pass rather than reworded twice.

> **Verifier correction:** Sound and correctly scoped as strings-only with no parity change. While editing, note the destination's own keys have the same drift — `section_invite_token` and `placeholder_token` are token-named identifiers whose VALUES read 'code'; leave the keys alone (renaming would break en/uz key-for-key parity and orphan call sites) and change only the visible strings.

#### [profile-contacts] The brand name is spelled two ways on the same screen: "Qarz-Qurs" in the header, "Qarz Qurs" in the sync confirmation

`Resources/en.lproj/Localizable.stringsdict:1`

**Impact.** After a sync the Contacts screen shows the section header "Friends on Qarz-Qurs" and, a few rows below, the toast "Found 3 contacts on Qarz Qurs" — hyphen and no hyphen, simultaneously visible. Same in ru ("Найдено 3 контакта в Qarz Qurs" under "Друзья в Qarz-Qurs") and uz. It is small, but it is the product's own name rendered inconsistently in the one place the user is being asked to trust it with their contact book.

**Why wrong.** `contacts_found_count` in all three .stringsdict files writes the brand unhyphenated, while every .strings occurrence on the same screen (`section_friends`, `contacts_sync_desc`, `no_contacts_desc`) uses the hyphenated form the app title and privacy URL use.

**Fix.** Change "Qarz Qurs" to "Qarz-Qurs" in the `contacts_found_count` plural variants of en/ru/uz Localizable.stringsdict (uz becomes "Qarz-Qursda"). Grep the rest of the stringsdict files for the same unhyphenated form while you are in there.

> **Verifier correction:** The fix under-scopes the problem. The unhyphenated brand is NOT confined to the stringsdicts: it also appears in Localizable.strings at `contact_sync_info` (en:26, ru:21, uz:26), `synced_contacts_count` (en:27, ru:22, uz:27) and `contacts_on_app_badge` (en:1181, ru:965, uz:1181) — and `contact_sync_info` renders on the onboarding sync screen directly under `contacts_sync_desc`-style hyphenated copy. Fix all nine .strings values plus the three stringsdict entries in one pass (uz needs "Qarz-Qursda" / "Qarz-Qursdagi"), and add a grep guard so the unhyphenated form cannot reappear.

> **Verifier correction:** Sound. `.stringsdict` files are not part of the en/uz key-parity count, so the edit is parity-safe; just keep the `%d` positional tokens and the ru `one/few/many/other` categories intact.

#### [profile-contacts] The unlock screen tells the user to sign out while the button below it offers a way in

`Core/AppLockManager.swift:128`

**Impact.** On a device that can evaluate no authentication policy (no passcode set), the lock screen shows an error banner reading "Device authentication is unavailable. To keep your data protected, sign out and check your device passcode settings." — and directly beneath it a button reading "Turn off app lock" with a hint explaining that turning it off opens the app. Two contradictory instructions on one screen, one of which (sign out) throws away the session and forces a full phone re-verification the user does not need.

**Why wrong.** `unlock_unavailable` predates the `app_lock_turn_off` escape hatch added in `AppLockView` (QarzQursApp.swift:397-411) and was never re-written; both are rendered simultaneously because `errorMessage` and `isLockAvailable == false` are set by the same condition.

**Fix.** Reword `unlock_unavailable` in all three lproj to stop prescribing sign-out and to point at the control that is actually on screen — EN "This device can't verify you: no passcode or biometrics are set up." — leaving the recovery instruction to the existing `app_lock_turn_off_hint` below it. Strings-only; the key and call site already exist.

> **Verifier correction:** Sound and strings-only. Ensure the replacement does not name Face ID specifically — the policy evaluated is `deviceOwnerAuthentication`, so the true cause is 'no passcode or biometrics enrolled', which the proposed EN wording gets right; carry that neutrality into ru and uz.

#### [profile-contacts] Settings rows hand-roll label + trailing Picker, defeating the layout adaptation the app's own text-size feature depends on

`Features/Profile/ProfileViewSections.swift:124`

**Impact.** The Accessibility section offers "Largest text, easiest to read", which raises the whole app's Dynamic Type floor to `.accessibility1` — aimed squarely at the older users this market skews toward. At that size the Appearance, Language, Payment currency and Text size rows are each an HStack of a fixed 42pt glyph tile, a two-line wrapping label, and a menu picker on the same line. In a stock SwiftUI Form a `Picker` reflows its value below its label at accessibility sizes; here `labelsHidden()` plus a hand-built label column removes that behaviour, so the picker value is squeezed against the trailing edge (ru "Автоматически", "Как в настройках устройства") exactly for the users who enabled the setting.

**Why wrong.** Every other settings row family in the app either has no trailing control (Legal, Logout, Delete) or uses a `Toggle`, which SwiftUI does keep laid out. Only the four picker rows opt out of the framework's adaptation by hiding the picker's own label and supplying their own fixed-direction HStack.

**Fix.** Wrap the four picker rows in a size-aware container: read `@Environment(\.dynamicTypeSize)` and, when `.isAccessibilitySize`, lay the row out as a `VStack(alignment: .leading)` (label block above, picker below, full width) instead of the HStack — the same `ViewThatFits`/size-check pattern the app already applies elsewhere for long localized labels. Alternatively adopt `.pickerStyle(.navigationLink)` for these rows inside the List, which pushes the options to their own screen and removes the width contest entirely.

> **Verifier correction:** The diagnosis is right but the two proposed remedies are not equivalent. `.pickerStyle(.navigationLink)` is the cleaner fix for language and appearance, but it is wrong for payment currency, which should instead adopt `CurrencyPickerControl` per finding #8 — that control already resolves to a searchable sheet and would be undone by a navigationLink style. Recommend: currency → CurrencyPickerControl (#8); the remaining three → `@Environment(\.dynamicTypeSize)` with a VStack fallback at `.isAccessibilitySize`, since a VStack keeps the glyph/label column intact where navigationLink would restyle the row. Verify against the actual `.accessibility1` floor the app ships, not the system maximum.

> **Verifier correction:** The `.pickerStyle(.navigationLink)` alternative is UNSOUND as written: these pickers all call `.labelsHidden()`, so a navigation-link picker renders a titleless row, and adopting it properly means deleting the hand-built `SettingsLabelRow` — losing the glyph and the subtitles (`subtitle_payment_currency_backend`, `AppTextScale.subtitle`, `AppAppearance.subtitle`) the accessibility story depends on. Use only the first option: read `@Environment(\.dynamicTypeSize)` and reflow to a leading-aligned `VStack` when `.isAccessibilitySize`. Also drop the claim that the repo already has a `ViewThatFits` precedent — I did not verify one, so describe it as a new local pattern. This overlaps finding #8: adopt `CurrencyPickerControl` for the currency row first, then apply the reflow to the remaining three.

#### [home-balances] Pay rows show the full amount and prefill the full amount while a cash handover for that obligation is already pending confirmation

`Features/Home/BalanceListRowSupport.swift:83`

**Impact.** Pending cash reservations are invisible to `/me/balances` (B7), so `remaining_amount` still contains money the user has already physically handed over and is waiting on the receiver to confirm. The row prints that full figure as what they owe, keeps a live "Record payment" button, and `BalanceListSupport.quickPayRequest` prefills the pay sheet with the same un-reserved figure (`defaultAmount = outstandingAmount(for: item)`, line 196). Since the pay preview DOES subtract reservations server-side, the user is walked into submitting an amount the server will reject — and a 422 on this path carries no machine `code` (M33), so it surfaces as "check your connection" while their connection is fine. The client is not blind here: `AppState.adoptedCashPaymentRequests` holds this session's pending handovers with their scope.

**Why wrong.** The screen whose entire purpose is "how much do I owe and to whom" overstates the amount and offers an action that cannot succeed, while the app already holds the contradicting fact in memory.

**Fix.** `CashPaymentRequest` carries `scopeType`/`scopeId` (but no source id), so mark at scope granularity: read `AppState`'s pending outgoing requests in `BalanceListView`, and for rows whose scope matches, render a note under the amount ("cash handover awaiting confirmation — N soʻm") reusing the existing `BalanceListRowDueSection` slot, and prefill the pay sheet with `outstanding - reservedForScope` instead of the raw remaining. `BalanceListView` would gain an `@EnvironmentObject var appState` and the presentation an extra parameter — edits to existing files only. One new key per language plus its call site.

> **Verifier correction:** Two corrections. (1) Drop the 422/M33 rationale — the server allocates partially and returns `amount_left`, which the pay sheet already displays and already converts into a disabled "nothing to pay" state, so the user is not walked into a rejection. (2) The proposed arithmetic is unsound: `CashPaymentRequest` carries scope, not obligation (the allocation breakdown is server-side only), so subtracting a scope-level reserved total from a single row's outstanding under-states every other row in that scope and would create a new wrong number. If anything is done, it must be a non-numeric note on rows in a scope with a pending handover from this session, and `adoptedCashPaymentRequests` is `private` on AppState (App/AppState.swift:107) so a read accessor would have to be added.

> **Verifier correction:** The proposed prefill of `outstanding - reservedForScope` is unsound and would introduce a real money-display bug: with only scope granularity, a reservation against one group obligation would be subtracted from an unrelated obligation in the same group, understating a debt that nothing has been paid against. If anything is done here, it must be informational only — a note on rows in a scope with a session-known pending handover — and it must never alter a displayed or prefilled amount.

#### [home-balances] Home never refreshes its ledger when the user returns to the tab

`Features/Home/HomeView.swift:345`

**Impact.** `hasLoadedHomeContent` is a one-shot @State guard, so the balances fetch runs exactly once per Home lifetime. Recording a debt from the Chats tab, confirming a cash payment in Activity, or settling anything outside Home leaves Recent Activity and the hero's "N to receive / N to pay" counters showing the pre-change world when the user switches back — `handleAppear` refreshes only `/me` and the pending-cash count. The user's only recovery is to know to pull down. (The Home-initiated create and quick-pay flows do force a refresh on sheet dismissal, which is what makes the stale case look like a bug rather than a policy.)

**Why wrong.** Home is the app's landing screen and the app's whole subject changes from other tabs; a one-shot load makes the flagship screen the least current one in the app.

**Fix.** Keep the guard for the very first load, but re-enter `loadHomeContent(forceRefresh: false)` on every appearance — `MeBalancesRepository` already de-duplicates in-flight calls and holds a 12-second TTL, so a tab switch costs nothing while a real change is picked up. Alternatively refresh when `appState.currentUser` changes (the `onChange` at line 253 already fires there and currently only recomputes stats).

> **Verifier correction:** Sound, and the repository facts check out: `MeBalancesRepository` (Features/Home/HomeViewModel.swift:4-32) is an actor with a 12s `cacheTTL` and an `inFlight` de-dup map, so re-entering on every appearance is cheap. Note that within the 12s window the re-entry returns the cached payload, so a change made and returned-from very quickly still shows stale rows — acceptable, but the fix should not be described as making Home always current. The `onChange(of: appState.currentUser)` alternative is weaker: it fires only when the /me object actually changes and would not pick up a settlement that leaves the user's scalars untouched.

> **Verifier correction:** Sound. MeBalancesRepository's 12s TTL and in-flight de-duplication are real (cacheTTL default 12, cache hit at line 58-60), so re-entering loadHomeContent(forceRefresh: false) on every appearance costs nothing on a rapid tab flip.

#### [home-balances] The item-count badge picks its plural form from the device locale, not the in-app language

`Features/Home/BalanceListView.swift:40`

**Impact.** `item_count` is a stringsdict plural, and the app selects its language itself (LocalizationManager loads the ru/uz .lproj bundle directly) while `String(format:)` chooses the plural CATEGORY from the process locale. I verified this against the repo's own ru stringsdict on a scratch bundle: with the ru strings and an en process locale, 5 renders as "5 позиции" (the `other` form) and 21 as "21 позиции", where Russian requires "5 позиций" and "21 позиция"; passing `Locale(identifier: "ru_RU")` produces the correct forms. This bites any user whose device is Uzbek or English and who selects Russian in-app: the badge is ungrammatical until the app is relaunched (the AppleLanguages mirror only takes effect on the next launch), and it is the same defect for every other stringsdict key the app formats this way.

**Why wrong.** The app deliberately decouples the in-app language from the device language, so every localized format must be resolved with `LocalizationManager.shared.locale` rather than with whatever the OS is set to.

**Fix.** Format with the in-app locale: `String(format: "item_count".localized, locale: LocalizationManager.shared.locale, count)`. Best done once as a helper on String (e.g. `func localizedFormat(_ args: CVarArg...)` next to `var localized` in Core/LocalizationManager.swift) and applied to the stringsdict call sites, so the pattern cannot regress.

> **Verifier correction:** Sound. Worth stating that the same defect applies to every other stringsdict key formatted this way (`open_items_count`, `contacts_found_count`, …), so the shared `String` helper next to `var localized` is the fix, not a one-line patch at this call site — and the helper must live in Core/LocalizationManager.swift, since a new .swift file would require project.pbxproj surgery.

> **Verifier correction:** Sound. Use LocalizationManager.shared.locale rather than String.localizedStringWithFormat, which would resolve against the device locale and reintroduce the same bug. Putting the helper next to `var localized` in Core/LocalizationManager.swift keeps it to an existing file, and updating the five stringsdict call sites listed above changes no keys, so en/uz parity and the intentional ru gap are untouched.

#### [money-chat-shared] The Chats tab badge counts money OTHER people owe you, so it can never be cleared

`Features/Chats/ChatsViewSupport.swift:181`

**Impact.** The red numeric badge on the Chats tab is the count of conversations with any non-zero balance — including every conversation where the user is the creditor and has nothing to do. For the target user (a person keeping a daftar of who owes them), that badge is permanently lit at 5, 9, 12 and cannot be brought to zero by any action. It trains the user to ignore tab badges, which then also neuters the Activity badge next to it, which counts genuinely actionable pending cash requests.

**Why wrong.** `ChatsView` documents this badge as "the only shell-level cue that a conversation is waiting on the user" (ChatsView.swift:294-295), but the predicate is `balance.owes != balance.gets` — any imbalance in either direction. Being owed money is not a pending action. Contrast `MainTabView.swift:71` (`pendingCashPaymentRequestCount`), which badges only things that need a decision.

**Fix.** Count only conversations where the user is on the paying side, so the badge is clearable: for both the pair and group filters, replace `balance.owes != balance.gets` with `balance.owes > balance.gets`, and in `hasUnsettledCurrencyBalance` keep only the negative entries (`netByCurrency.contains { $0.value < 0 }`). The `isUnsettled` row dot can stay bidirectional — it is a glance cue, not a call to action.

> **Verifier correction:** The mechanical change is correct as written (`balance.owes > balance.gets` in both filters, and `netByCurrency.contains { $0.value < 0 }` in hasUnsettledCurrencyBalance), but treat it as a product decision, not a bug fix: it silently redefines the badge from "unsettled" to "you owe", and the row dot (isUnsettled, line 100/126) would then disagree with the badge. If it is adopted, update the ChatsView.swift:294-295 comment in the same edit so the documented meaning and the predicate stop contradicting each other.

> **Verifier correction:** The proposed predicate flip is not obviously an improvement and should not ship as-is: `balance.owes > balance.gets` makes the badge stop counting exactly the rows this product exists for — the daftar user tracking who owes THEM — so the badge would read 0 while the user is owed money in nine chats, and it would then silently disagree with the row's `isUnsettled` dot the fix proposes to leave bidirectional. If the goal is a clearable badge, remove the Chats badge entirely (Activity's `pendingCashPaymentRequestCount` already carries the actionable count and is the honest place for it). If the goal is keeping an at-a-glance open-balance count, leave the predicate alone and stop treating it as an action cue — the doc comment at ChatsView.swift:294-295 is what is wrong, not the arithmetic.

#### [money-chat-shared] In a real pair chat the shared interactive bubble never renders: no inline Pay, no Finalize, no share receipt — all of which the group chat has

`Features/Pairs/PairChatSections.swift:244`

**Impact.** Identical money in a 1:1 and in a group behaves differently. In a group, a payable card carries a one-tap Pay capsule, a long-press menu with Pay / Details / Copy / Share receipt, and a review sheet with a Finalize button. In a 1:1 — where `historyItems` is non-empty for every conversation that has ever had activity — the user gets a history row with a chevron: no Pay affordance, no Finalize, no share-receipt action (the proof-grade receipt built in `MoneyChatFormatSupport.shareReceipt` is unreachable there), and finalizing your own draft costs a trip through the detail screen.

**Why wrong.** `PairChatTimelineContent` renders `PairHistoryItemCard` whenever the history endpoint returned anything and only falls back to `MoneyChatInteractiveBubble` in the `else` branch. `PairChatSections.swift:597-770` shows `PairHistoryItemCard` exposes only cash-request actions and `onOpen` — it has no `payAction`, no finalize path, and its context menu is `.appMoneyContextMenu(onDetails:copyAmount:)` with no `onPay` and no `shareText`. Since `PairDetailViewModel` treats history as primary and the legacy lists as a fallback (`historyItems = []` only on failure, PairDetailViewModel.swift:65-68), the shared interactive path is dead in the pair host in normal operation.

**Fix.** Give `PairHistoryItemCard` the two verbs the group card has, inside the existing file: pass the host's `targetedPayRequestForDebt`/`ForExpense` down and, when `item` resolves to a payable source, render the same `MoneyChatBubblePayAffordance`-equivalent capsule wired to `@Environment(\.moneyChatInlinePay)` (already published to the pair thread by `moneyChatCommonSheets`); and add `shareText:` to its `.appMoneyContextMenu` using `MoneyChatFormatSupport.shareReceipt`. If that is too large for this pass, the minimum honest fix is to add the inline Pay capsule only — Finalize is at least reachable through the detail screen, whereas Pay-from-card is not reachable at all.

> **Verifier correction:** Rank the two halves the other way round. Adding shareText: MoneyChatFormatSupport.shareReceipt(...) to the existing .appMoneyContextMenu at PairChatSections.swift:635 is the cheap, genuinely-unreachable-capability fix and should be done first. The inline Pay capsule is a convenience (whole-balance Pay already exists in the action bar) and requires threading targetedPayRequestForDebt/ForExpense plus @Environment(\.moneyChatInlinePay) into PairHistoryItemCard — note PairHistoryItem is a history projection, so it must first be mapped back to a payable debt/expense id, which the finding does not account for.

> **Verifier correction:** Reverse the priority. The cheap, high-value half is `shareText:` on the existing `.appMoneyContextMenu` at PairChatSections.swift:634-637 using `MoneyChatFormatSupport.shareReceipt` — that action is currently reachable from nowhere in a 1:1, which is the only genuinely unreachable thing here, and it is a proof artefact in a debt app. The inline Pay capsule is the larger, lower-value half (the hero Pay already covers the pair's natural whole-net payment) and should be deferred, not treated as 'the minimum honest fix'. Also note `PairHistoryItemCard` already hosts a `confirmationDialog`; adding a second inline action path needs care that the cash-action buttons and a Pay capsule cannot both appear on one row.

#### [money-chat-shared] Group threads have no cash-handover surface at all, though every group payment is a cash handover

`Features/Groups/GroupDetailChatSections.swift:206`

**Impact.** `PaymentMethodEnum` has exactly one case, so 100% of group Pays open cash requests that the receiver must confirm. The pair thread renders those requests inline with Confirm / Dispute / Cancel buttons. The group thread renders nothing: after PayFlow dismisses, the payer sees a thread that looks exactly as it did before, with the same debt still showing its full amount and its Pay button, and no row anywhere saying "waiting for X to confirm". Combined with B4 (no list route, the payer's copy dies on relaunch), a group member can hand over cash and then have no in-app evidence it ever happened.

**Why wrong.** `GroupDetailChatTimelineContent` switches over exactly three timeline kinds — expense, debt, bundle — and the group host never reads `payViewModel`'s cash requests at all (`GroupDetailChatView.swift:504,514` use `payViewModel.targetOptions` only). The pair host wires `performCashRequestAction` and `isUpdatingCashRequest` into its timeline (PairChatView.swift:147-148) and renders the buttons at PairChatSections.swift:715-728. Nothing about cash is pair-specific; the group path simply was not built.

**Fix.** Surface what the client already holds. `PayViewModel` in the group host receives the execution response containing `cashPaymentRequests`; render them above the composer with the same `CashActionButtons` component the pair path uses (Features/Payments/PayFlowActionComponents.swift), gated on `CashPaymentRequestActionSupport.availableActions`. Until B4 gives a list route this is session-scoped, so the copy must say so rather than implying persistence — reuse `cash_status_pending` and add the pending amount, and keep the row visible for the payer for the session in which it was created.

> **Verifier correction:** Do not build a second cash inbox in the group thread — that is exactly the two-caches-that-agree-by-luck failure ActivityViewSupport.swift:334-342 was written to prevent. If the group thread is to show handovers, it must read through the same CashPaymentRequestInboxStore seam (AppState.adoptCashPaymentRequests / adoptedCashPaymentRequests) rather than PayViewModel's local copy, or it will show rows the store has already retired. Also note the pair thread's cash rows come from the SERVER (PairHistoryItem.cashPaymentRequest), not from PayViewModel, so a group equivalent fed from the pay response is strictly weaker than the pair one and its copy must say session-scoped, reusing cash_request_inbox_session_only rather than a new key.

> **Verifier correction:** Drop the 'no in-app evidence' framing and the plan to re-render the inbox inside the group thread — Activity already owns that list, and duplicating it creates two caches of the same session-scoped set, which is exactly what ActivityViewModel.attachInboxStore was written to avoid. The honest, smaller fix is in the group thread's own state: while a pending cash request exists for an obligation, stop presenting that obligation as payable (suppress the Pay capsule via the same `canPay` gate the presentation already has) and say why, reusing `cash_status_pending`. That removes the double-pay invitation without inventing a second inbox, and it degrades correctly around B4 because it needs only the request the client was handed by POST /pay.

#### [money-chat-shared] Both chat timelines key their ForEach on array offset while the item type carries a stable id

`Features/Groups/GroupDetailChatSections.swift:207`

**Impact.** When an item is cancelled, rejected, or filtered out mid-thread, every card below it shifts up one index. SwiftUI sees the LAST row as removed and every other row as "same identity, new content", so the wrong bubble plays the removal fade, the insert/slide transitions baked into `MoneyChatBubble` fire on the wrong side of the screen, and per-row view state (the scaled avatar metrics, the settled-checkmark bounce) re-attaches to a different money card. The user sees a card visibly "become" a different amount rather than the real one disappearing.

**Why wrong.** `MoneyChatTimelineItem` is `Identifiable` with a genuinely stable id (`"expense-\(id)"` / `"debt-\(id)"` / `"bundle-\(id)"`, MoneyChatFormatSupport.swift:8-14) that is deliberately unique across kinds, and `MoneyChatBubble` ships an asymmetric insertion/removal transition (MoneyConversationBubble.swift:254-260) that only means anything under stable identity. Using `\.offset` throws that away. The same mistake is duplicated in the pair host at PairChatSections.swift:257, so both branches of the shared engine are affected.

**Fix.** `ForEach(chatItems) { item in` — `MoneyChatTimelineItem` already conforms to `Identifiable`, so the enumeration and the `id:` argument both drop out. Apply the identical change at PairChatSections.swift:257 so the two hosts stay in step. (Note the pair history branch four lines above already does the right thing with `id: \.stableId`.)

> **Verifier correction:** The one-line change (`ForEach(chatItems) { item in`, applied at both sites) is correct and harmless — keep it as a hygiene item so a future `withAnimation` around a reload does not silently inherit the bug. Just do not sell it as fixing an animation the user is seeing today; nothing in either host animates these arrays.

#### [money-chat-shared] The thread hero can label a balance "so'm" that is not in so'm, because the shared snapshot hardcodes UZS and the pair host withholds the currency it knows

`Features/Chats/MoneyChatContextSupport.swift:136`

**Impact.** The single biggest number in a money thread can carry the wrong currency word. Whenever the by-currency map is absent or holds more than one code, `summaryCurrencyCode` resolves to nil and the hero prints the FX-converted net with a literal "UZS" label. USD lending is routine in Uzbekistan, so a mixed UZS+USD pair reliably takes this path; it is only correct today by the accident that the deployment's `currency.default_code` happens to be UZS.

**Why wrong.** Two separate gaps. (a) `value(for:summaryCurrencyCode:)` falls back to a hardcoded `"UZS"`. (b) The two hosts diverge on what they feed it: the group host passes `fallbackCurrencyCode: currentUserObligations?.currencyCode` (GroupDetailChatView.swift:603) while the pair host passes `fallbackCurrencyCode: nil` (PairChatView.swift:626) — even though `viewModel.pair?.balancesCurrencyCode` is used 450 lines earlier for the Pay prefill (PairChatView.swift:175) and `Models/Pair.swift:11-22` documents it as the ONLY correct label for these scalars ("the hardcoded 'UZS' it replaced was a guess that reached the wire"). And even where the fallback is passed, `summaryCurrencyCode` discards it whenever any by-currency code exists (`guard allCodes.isEmpty else { return nil }`, MoneyChatContextSupport.swift:173) — i.e. in exactly the multi-currency case where the FX-converted scalar is what gets displayed.

**Fix.** Two one-line edits, no new files. (1) In `MoneyChatContextMetricsSupport.summaryCurrencyCode`, drop the `guard allCodes.isEmpty` gate so the caller-supplied balances currency is used as the last resort in the multi-currency case too — that value is by definition the currency the FX-converted scalar is stated in. (2) In `PairChatView.pairSummaryCurrencyCode`, pass `fallbackCurrencyCode: viewModel.pair?.balancesCurrencyCode` instead of nil, matching the group host. The `?? "UZS"` in `value` then becomes genuinely unreachable and can stay as a compile-time backstop.

> **Verifier correction:** Edit (2) — passing viewModel.pair?.balancesCurrencyCode as fallbackCurrencyCode — is correct and should be made. Edit (1) is riskier than described: dropping the `guard allCodes.isEmpty` gate does not only change the last resort, because the fallbackSourceCodes branch above it (line 170-172) runs FIRST, so a pair holding two currencies in its by-currency map but only one loaded item would then label the FX-converted scalar with that single item's currency — a wrong label rather than no label. If the gate is relaxed, relax it only for the caller-supplied balances currency: skip fallbackSourceCodes when allCodes.count > 1 and return normalizedCurrencyCode(fallbackCurrencyCode) directly, since that is by definition the currency the FX scalar is stated in.

> **Verifier correction:** Both proposed edits are technically sound and worth landing as hardening — passing `viewModel.pair?.balancesCurrencyCode` in PairChatView is strictly better than nil, and dropping the `guard allCodes.isEmpty` gate does make the caller-supplied balances currency the last resort in the multi-currency case, which is by definition the currency the FX-converted scalar is stated in. Only the framing needs correcting: this is a latent-deployment fix, not a live money-display bug, and `?? "UZS"` should stay as a compile-time backstop rather than being described as 'unreachable' (it still fires whenever the pair has no balances currency at all).

#### [money-chat-shared] stringsdict plurals are resolved against the device locale, not the in-app language, so the Russian "open items" line is ungrammatical after a language switch

`Features/Chats/MoneyChatContextSupport.swift:96`

**Impact.** The thread hero's subtitle ("3 открытых позиций") is picked from the wrong plural category. Verified experimentally against a real bundle + stringsdict: with a non-Russian process locale, count 3 yields "3 открытой позиции" and count 7 yields "7 открытой позиции" — the fraction-agreement form, which reads as broken Russian. A user in Uzbekistan whose phone is set to Uzbek or English and who picks Russian in the app gets this for the whole session in which they switched (`LocalizationManager` mirrors the choice into `AppleLanguages`, which only takes effect at the next launch).

**Why wrong.** `String(format:)` with no locale selects the plural variant using the PROCESS locale, while the format string itself was loaded from a per-language bundle by `LocalizationManager.localized(_:)` (Core/LocalizationManager.swift:82-100). I confirmed the two are independent: `String(format: raw, 3)` → "3 открытой позиции" vs `String(format: raw, locale: Locale(identifier: "ru_RU"), 3)` → "3 открытые позиции". `LocalizationManager.shared.locale` already exists (line 54) and is used for date formatting, but `String.localizedStringWithFormat` and `String(format:locale:)` appear nowhere in the repo — every stringsdict plural has this defect; this is the money-chat instance.

**Fix.** Pass the in-app locale at the plural call sites: `String(format: "open_items_count".localized, locale: LocalizationManager.shared.locale, openItemCount)` here and at line 117. (Also worth noting: `open_items_count` is duplicated in BOTH Localizable.strings and Localizable.stringsdict; I verified the stringsdict entry wins, so the .strings copy is dead and is a trap for anyone editing the visible text.)

#### [money-chat-shared] The compact overlapping-avatar row appears in the design catalog but can never render in the shipping app

`Features/Chats/MoneyConversationBubble.swift:192`

**Impact.** Design reviews and screenshot sets show money cards with a stack of overlapping participant circles; no user ever sees one. The shipped card always uses the wide chip row instead. Anyone signing off the design from `DebugUIStateCatalog` screenshots is approving a layout that does not ship.

**Why wrong.** `MoneyChatBubble.init(presentation:)` — the only initializer either host calls — forwards `participantTags` but never `compactParticipantTags`, so the parameter always takes its `[]` default and `compactParticipantLayout.visibleTags.isEmpty` is always true at MoneyConversationBubbleSections.swift:171. A repo-wide grep finds non-empty values passed only at DebugUIStateCatalog.swift:2984 and :3118, which are DEBUG-only and therefore not user-visible. `MoneyChatPresentationSupport` has no field to source them from.

**Fix.** Decide and act, don't leave it half-wired. Either (a) delete `compactParticipantTags`, `compactParticipantLayout`, `MoneyChatBubbleCompactParticipantsRow`, `MoneyChatBubbleCompactParticipantCircle` and `MoneyChatBubbleSupport.compactParticipantLayout`, and drop the two catalog call sites — the wide chip row already handles overflow with `+N`; or (b) if the compact stack is the intended treatment for group cards with 4+ participants, forward it here (`compactParticipantTags: presentation.participantTags.count > 3 ? presentation.participantTags : []`) so what ships matches what is reviewed.

> **Verifier correction:** If this is picked up at all, take branch (a) — delete `compactParticipantTags`, `compactParticipantLayout`, `MoneyChatBubbleCompactParticipantsRow`, `MoneyChatBubbleCompactParticipantCircle`, `MoneyChatBubbleSupport.compactParticipantLayout` and the two catalog call sites. Branch (b) is not a cleanup, it is a shipped design change (`presentation.participantTags.count > 3` silently swaps the treatment on real group cards) and must not be smuggled in as the fix for dead code; it needs its own design decision.

#### [money-chat-shared] "Copy amount" on a chats-list row copies a marketing sentence when the row has no amount

`Features/Chats/ChatsViewSections.swift:84`

**Impact.** Long-pressing a settled or brand-new conversation and choosing "Copy amount" puts "Draft, finalize, and settle in chat" (or "Settled") on the clipboard. The user pastes it into a message to their counterparty expecting a number.

**Why wrong.** The fallback chains to `item.subtitle`, which for any row without a single-direction amount is `summary.text` — the balance sentence for a mixed row, but `chat_default_description` (the onboarding blurb) for a row with no balance data at all, per `ChatsListSupport.pairSummary` line 209-213. The menu item promises an amount and the branch that fires has none.

**Fix.** Only offer the action when there is something to copy: wrap the Button in `if let amountText = item.amountText { … UIPasteboard.general.string = amountText … }`. A mixed-currency row (amountText nil, text = "You owe X • You get Y") is the one case worth keeping — carry that explicitly by adding a `copyableText: String?` to `ChatsConversationRowItem` set to the amount, or to `summary.text` only for `.mixed`, and gate on that.

> **Verifier correction:** Take the simple half only: `if let amountText = item.amountText { Button { UIPasteboard.general.string = amountText } … }`. The mixed-currency carve-out is not worth a new field on `ChatsConversationRowItem` — the mixed `summary.text` is "You owe X • You get Y", which is still not an amount and still fails the label's promise; a user who wants that reads it off the row. Keep the struct as-is and delete the now-unused `subtitleColor` in the same pass, since nothing reads it.

#### [money-chat-shared] The archived-group row treatment is almost certainly dead, and archiving drops the group out of Chats with no forwarding address

`Features/Chats/ChatsViewSupport.swift:110`

**Impact.** The user archives a group from its thread, is returned to the list, and the group is simply gone — no "Archived" row, no filter, no undo (the confirmation says "can't be undone from the app" but never says it will vanish from this list). The row style built to keep it "distinguishable at a glance" never gets the chance.

**Why wrong.** `GET /groups` filters to ACTIVE membership on an ACTIVE group (backend/app/Domain/Groups/Actions/ListUserGroupsAction.php:20-22 — vendored copy, documented as stale, so treat as strong indication rather than proof), so `group.status == .archived` should never be true for a row in this list, and there is no other producer of `groups` (GroupsViewModel.swift:95-107). Separately, `typeColor` — the field the archived branch actually varies — is never read by the row: `ChatsConversationRow` renders the badge with a fixed `AppColors.primary` fill (ChatsViewSections.swift:200-206), so even if an archived row did appear, only the glyph would differ.

**Fix.** Either make the state reachable or stop pretending it exists. Cheapest honest fix: extend `archive_group_confirm_message` to say the group leaves the Chats list and stays reachable from its open balances on Home. If archived groups should be listed, keep them in `GroupsViewModel.groups` after a successful `archiveGroup()` (status flipped locally) and render them at the bottom — and then make the row actually read `item.typeColor` for the badge fill instead of the hardcoded `AppColors.primary`, otherwise the archived styling still does nothing. Note `subtitleColor` is dead in the same way and can be deleted from `ChatsConversationRowItem`.

> **Verifier correction:** One correction to the "keep them listed" option: GroupDetailViewModel.archiveGroup() (line 141-148) calls requestVoid, so there is no updated group object to flip a local status against, and the Chats list would drop the row again on the next /groups fetch regardless of what the client does locally — archived groups cannot be listed without a backend change. That makes the copy fix (extend archive_group_confirm_message) the only fix actually available in this repo; propose it as the fix, not the fallback, and pair it with deleting the now-provably-dead typeColor/subtitleColor fields from ChatsConversationRowItem.

> **Verifier correction:** The copy edit to `archive_group_confirm_message` is the only part worth keeping, and even that is optional — but if it is made, it must land in en, ru AND uz together to preserve parity, and the claim it would add ('stays reachable from its open balances on Home') is unverified: nothing in this pass established that an archived group is still openable from Home. Do not promise a route that has not been confirmed to exist. The listing-archived-groups branch of the fix should be dropped outright: it depends on the vendored, documented-stale backend copy and would build UI for a state the server does not return.

#### [auth-onboarding] setMyIDSDKError decides navigation by substring-matching localized prose for 'pasport'

`Features/Auth/AuthViewModel.swift:221`

**Impact.** Behaviour is driven off a rendered sentence rather than the machine code, in direct violation of the contract rule. Any MyID failure sentence that happens to contain the substring is relabelled 'Your passport data or date of birth does not match MyID' and force-navigates the user back to step 3, discarding the real reason. Uzbek is the trap language: auth_myid_pinfl_already_linked, error_code_identity_pinfl_required, auth_myid_secure_explanation and auth_passport_data all contain 'pasport'. This is currently masked only because the previous finding funnels every SDK failure into the generic sentence - fixing that one activates this one.

**Why wrong.** code == 2 is the real, locale-independent SDK signal and is already checked. The || message.lowercased().contains("pasport") arm adds a locale-dependent guess on top of a string that is by construction already translated.

**Fix.** Delete the substring arm and keep `if code == 2`. If a second SDK code also means a details mismatch, add it as an explicit numeric case rather than matching prose.

> **Verifier correction:** Fix is sound (delete the substring arm, keep `code == 2`). Severity corrected from medium to low because no reachable message currently matches the needle — it is a latent trap, not a live defect. It should nonetheless be removed in the same change as finding 2, or that fix will make it live.

> **Verifier correction:** Fix is correct (delete the substring arm, keep `if code == 2`). Sequence it with finding 2: that fix is what starts routing localized bridge sentences — including uz strings containing 'pasport' — into this comparison, so the two edits must land in the same change or the landmine arms itself.

#### [auth-onboarding] The 5-attempt OTP lockout is never explained before it fires and burns the challenge

`Features/Auth/AuthStep1PhoneView.swift:347`

**Impact.** The backend allows exactly 5 wrong codes and then burns the challenge so that even the correct code is refused. Nothing in the app - not the subtitle, not the wrong-code error, not any notice - mentions that attempts are limited or how many are left. The single mention of attempts in the entire catalogue is the post-mortem auth_otp_attempts_exhausted. Someone squinting at a slow SMS types four near-misses with no warning and then finds the code they finally read correctly is rejected.

**Why wrong.** After a wrong code the screen shows only error_code_otp_invalid ('That code is incorrect. Check it and try again.'), which implies unlimited retries. A grep of en.lproj for attempt-related copy returns exactly one key, the lockout one.

**Fix.** Add one key (e.g. auth_otp_attempts_warning, 'After several wrong codes this code stops working and you will need a new one') to en/ru/uz and render it under AuthErrorText once errorMessage is non-nil on step 2. The client cannot count attempts - the backend sends no counter - so a static rule statement after the first failure is the honest form.

> **Verifier correction:** Fix is workable but is a copy addition, not a defect repair; if adopted, word it without a hard number (the client cannot know the server's limit and hardcoding '5' would go stale silently). Severity corrected from medium to low.

> **Verifier correction:** Not recommended as filed. If anything is added, it belongs in the wrong-code state only after a repeat failure, and the client cannot detect that without a server-sent remaining-attempts value — so this is a backend ask, not an in-repo fix.

#### [auth-onboarding] The birth-date field's only visible format hint, DD.MM.YYYY, is a hardcoded English literal

`Features/Auth/AuthMyIDDetailsView.swift:67`

**Impact.** A Russian or Uzbek user typing their passport birth date sees the Latin mnemonic DD.MM.YYYY, which is meaningless in either language (ru expects ДД.ММ.ГГГГ, uz KK.OO.YYYY). Getting the order wrong is the single most common cause of the MyID mismatch that costs the whole verification run, and the localized explanation exists only as a VoiceOver hint (auth_birth_date_input_hint), which sighted users never hear.

**Why wrong.** The placeholder is passed as a raw Swift literal instead of a .localized key, unlike every other user-visible string on the screen. The passport sibling one line down has the same problem but AD1234567 is a genuine sample value, so only the date one is a translation gap.

**Fix.** Add auth_birth_date_placeholder to en/ru/uz ('DD.MM.YYYY' / 'ДД.ММ.ГГГГ' / 'KK.OO.YYYY') and pass prompt: "auth_birth_date_placeholder".localized. Edit only, no new file.

> **Verifier correction:** Fix is sound and conventional (new key in en/ru/uz + call site, edit-only). Severity corrected from medium to low given the live auto-formatting and the fact that this is a format token rather than English prose.

> **Verifier correction:** Sound — one key across en/ru/uz plus the call site, edit-only, no new file, parity preserved. Leave the passport prompt 'AD1234567' alone as the finding says; it is a sample value, not prose.

#### [auth-onboarding] The +998 country prefix is hidden from VoiceOver and appears in no label, value or hint

`Features/Auth/AuthStep1PhoneView.swift:72`

**Impact.** A VoiceOver user on the first input of the app hears only 'Phone number, text field' and the placeholder. There is no way to learn that the app has already supplied +998 and expects the 9 remaining digits, so the natural move is to dictate or type the full 998... number. The normalizer happens to strip it, but the user gets no confirmation of that either - the field never announces the country context it is visibly showing to everyone else.

**Why wrong.** The prefix Text is explicitly accessibilityHidden(true) (a reasonable call, since it is decoration), but nothing re-introduces the information on the field itself: PhoneNumberTextField sets only accessibilityLabel and no accessibilityHint or value prefix.

**Fix.** Give PhoneNumberTextField an accessibilityHint carrying the prefix and expected length (a new key such as auth_phone_input_hint in en/ru/uz, e.g. 'Uzbekistan, plus 998. Enter the nine remaining digits.'), set on the UITextField in makeUIView next to the existing accessibilityLabel.

> **Verifier correction:** Fix is sound. Note the hint must be set in makeUIView AND kept in updateUIView if the language can change while the field is alive (the pre-sign-in AuthLanguageMenu is on this very screen, line 40) — otherwise the hint stays in the old language after a language switch, exactly the bug the localized label avoids by being re-passed. Severity corrected from medium to low because the input still succeeds.

> **Verifier correction:** Sound. Set it as an accessibilityHint on the UITextField in makeUIView beside line 166, with one new key in en/ru/uz and this call site. Do not fold '+998' into the accessibilityLabel — VoiceOver would then re-read it on every focus and on every value change, which is noisier than the gap being fixed.

#### [auth-onboarding] Two localized keys shipped in all three languages have no Swift call site

`Resources/en.lproj/Localizable.strings:41`

**Impact.** auth_otp_delivery_failed and auth_change_details are translated in en, ru and uz but referenced nowhere in Swift, so they cost translation review and imply behaviour the app does not have. auth_otp_delivery_failed is the interesting one: it was written for a code (auth.otp_delivery_failed) that exists only in the stale vendored backend/, not in the live wepay contract, so an SMS-send failure has no dedicated copy and falls through to the generic sentence.

**Why wrong.** The repo convention is that a key is not done until a call site references it, and orphan keys have shipped before. Verified by grepping every auth_* key in en.lproj against all .swift files in the repo - these two are the only ones with zero references.

**Fix.** Delete both from en/ru/uz, or wire auth_change_details into step 3's back affordance if that was the intent. Do not map auth_otp_delivery_failed in ErrorMessageResolver - the live backend never emits that code.

> **Verifier correction:** Fix is sound. Caution on execution: en and uz must stay key-for-key equal (1389 each), so both keys must be removed from all three files in one change, and the ru file must lose them too or the intentional 209-key gap becomes 207.

> **Verifier correction:** Sound. Deleting from all three files keeps the convention intact (en and uz stay equal at 1387 each; ru's intentional 209-key gap is unchanged). Agreed on not mapping auth.otp_delivery_failed — the live backend never emits it.

#### [error-surfacing] An expired session and a stale-session abort both resolve to "Check your connection", even though the app already ships the correct sentence for each

`Core/ErrorMessageResolver.swift:24`

**Impact.** When a token expires mid-action (401) the user briefly sees "Something went wrong. Check your connection and try again." before being bounced to the auth flow — so the sign-out looks like a network fault rather than an expired session, and there is no hint that re-verifying the phone is what's needed. `APIError.staleSession` (thrown when the token changed under an in-flight request) gets the same wrong sentence. Both correct strings already exist and are already wired into `errorDescription`: `session_expired` = "Your session expired. Verify your phone number to continue." and `error_try_again` = "Please try again." (Core/APIClient.swift:848-851).

**Why wrong.** The switch `break`s on these two cases and falls through to the shared `return fallbackMessage` at line 31, discarding copy the same file's sibling already resolves correctly. `readableMessage(for:)` and `APIError.errorDescription` therefore disagree about the same error, and every view model uses the former.

**Fix.** Replace the `break` with the two real returns, reusing keys that already exist in all three catalogs:
            case .unauthorized:
                return "session_expired".localized
            case .staleSession:
                return "error_try_again".localized
This brings `readableMessage(for:)` into agreement with `APIError.errorDescription` and needs no localization work at all.

> **Verifier correction:** Sound as written and needs zero localization work — `session_expired` (en:84) and `error_try_again` (en:930) both exist in all three catalogs and are already referenced from APIClient.swift:848, 850, so no orphan risk either way.

#### [error-surfacing] A local disk-write failure during CSV export tells the user to check their internet connection

`Features/Activity/ActivityViewModel.swift:504`

**Impact.** Exporting the ledger writes a file to the temporary directory. If that write fails — disk full is the realistic case — the alert at ActivityView.swift:192-198 says "Something went wrong. Check your connection and try again." No network was involved. The user frees nothing, retries, and fails identically. Every other branch in this same function got bespoke, honest copy (`activity_export_busy`, `activity_export_no_rows`), which makes the one that reaches for the network sentence stand out.

**Why wrong.** `Data.write(to:)` throws a `CocoaError`, which `ErrorMessageResolver` recognises as neither a `URLError` nor an `APIError` and therefore resolves to the connectivity-flavoured generic fallback (ErrorMessageResolver.swift:28-31). The resolver is the wrong tool for a filesystem error.

**Fix.** Give the file-write branch its own key, matching the two bespoke ones already in this function: `exportErrorMessage = "activity_export_write_failed".localized` with en "Couldn't save the file. Free up some space on your device and try again.", plus ru and uz. Leave `drainRemainingPagesForExport`'s network failure at line 483 going through the resolver, since that one really is a network failure.

> **Verifier correction:** If the reworded generic fallback from finding #1 lands ("Something went wrong. Please try again.", no connectivity claim), this branch stops lying on its own and needs no bespoke key. Do not add `activity_export_write_failed` to three catalogs for a disk-full-only path — that is three strings of translation cost and a fourth key in an already 1389-key catalog for a state essentially no user reaches.

#### [error-surfacing] Two alert titles say bare "Error" while five others use the app's own softer failure title

`Features/Pairs/PairChatView.swift:207`

**Impact.** The same class of event — an action that didn't go through — is titled two different ways depending on which screen the user is on. In-chat action failures (borrow decisions, cash confirm/dispute, consolidation decisions) and the balance-list alert are titled "Error"/"Ошибка"/"Xato", a blunt system word; Create Debt, Debt Detail, Add Members, Edit Name, Activity export and Bundle Detail are all titled `action_failed_title` = "That didn't go through"/"Amalga oshmadi", which is the voice the rest of the product uses. The chat one is the most emotionally loaded moment in the app (a cash handover dispute) and gets the coldest word.

**Why wrong.** Two competing title strings for one state, with the better-written one already used by the majority of alert sites. `"error".localized` is otherwise used only as a generic noun.

**Fix.** Change both `"error".localized` alert titles — here and at Features/Home/BalanceListView.swift:240 — to `"action_failed_title".localized`. The key already exists in all three catalogs (en:1022, ru:806, uz:1022), so this is two token edits and no localization work. Leave the `"error"` key itself in place; it is still used as a label elsewhere.

> **Verifier correction:** The mechanical fix is harmless and correct if someone is already in these files (`action_failed_title` exists in en:1022, ru:806, uz:1022, so it is two token edits with no catalog work). It just should not be reported as a defect or scheduled on its own.

#### [error-surfacing] Batch add-members prefixes a person's name onto the generic fallback, producing "Aziz: Something went wrong. Check your connection and try again."

`Features/Groups/AddMembersView.swift:481`

**Impact.** Adding five people to a group, one is refused with a code this build has no copy for. The alert reads "Aziz: Something went wrong. Check your connection and try again." — which asserts that Aziz specifically has a connection problem. In a five-line block where the other four lines are real reasons ("already a group member"), the one generic line reads as a per-person network fault rather than "we don't know why this one failed".

**Why wrong.** `readableMessage(forServerCode:)` returns the connectivity-flavoured fallback for any unmapped code, and this function then attributes that sentence to a named human. The name prefix is right (the comment explains why); the sentence it is attached to is not survivable as a per-row reason. GroupDetailViewModel.addMemberFailureMessage:105-114 has the same shape without the name prefix.

**Fix.** Use the nil-returning lookup rather than the fallback-returning one so this screen can say something honest per row. Expose the existing private mapper as `static func localizationKey(forServerCode:)` -> internal, or add `static func specificMessage(forServerCode code: String) -> String?` to ErrorMessageResolver alongside the existing `specificMessage(for:)`. Then here: `let reason = ErrorMessageResolver.specificMessage(forServerCode: failure.code) ?? "error_code_member_add_refused".localized` with en "couldn't be added", so the unmapped row reads "Aziz: couldn't be added" — short, true, and not a claim about anyone's network. Reword the generic fallback per finding #1 as well and this class of damage shrinks everywhere at once.

> **Verifier correction:** Sound; pick the second of the two options offered. `localizationKey(forServerCode:)` is declared `private` at ErrorMessageResolver.swift:120, and widening it would expose raw key strings to every caller; adding `static func specificMessage(forServerCode code: String) -> String?` next to the existing `specificMessage(for:)` (line 70) keeps the key table private and matches the file's existing nil-returning idiom.

> **Verifier correction:** Do not widen ErrorMessageResolver's API for this. The proposed `specificMessage(forServerCode:)` addition plus a new `error_code_member_add_refused` key in three catalogs is real surface area for a row nobody currently receives. Finding #1's reword of `unknown_error_message` already removes the false network claim from this composition at zero extra cost; that is the whole fix worth doing here.

#### [error-surfacing] Six error-family localization keys ship in all three catalogs with no Swift call site, including the stale review-expiry copy left behind by the backend sync

`Resources/en.lproj/Localizable.strings:931`

**Impact.** None directly — these are dead weight, and I am stating that explicitly rather than dressing them as user-visible bugs. They matter for two reasons. First, `payment_review_again` = "Payment details changed or the review expired. Review the payment again." is the residue of the removed `review_token`/`review_expires_at` contract: the sweep orphaned the copy instead of deleting or rewording it, so the next person to grep for pay-review copy will find a sentence describing a mechanism that no longer exists and may wire it back up. Second, `unknown_response` = "Unknown response" is raw developer diction that would leak if anyone reached for it. Full orphan set, each verified present in en/ru/uz and referenced from zero Swift files: `payment_review_again` (en:931), `unknown_response` (en:85), `auth_otp_delivery_failed` (en:41), `error_custom_shares_sum` (en:854, superseded by the wired-up `error_custom_shares_total`), `auth_change_details` (en:54), `payment_progress` (en:272, superseded by `payment_progress_format`).

**Why wrong.** The repo convention is that a key is not done until a Swift call site references it, and orphans have shipped before. These six are the inverse failure — copy that outlived its call site. Two of them (`error_custom_shares_sum`, `payment_progress`) are near-duplicates of keys that ARE wired, which is how a future edit lands on the dead one.

**Fix.** Delete all six from en, ru and uz. That keeps en/uz at parity (1389 -> 1383 each) and ru at its intentional 209-key deficit (1180 -> 1174). Do it as one commit so the parity assertion moves atomically. If `payment_review_again`'s wording is wanted for the "your review no longer matches the input" case that PayViewModel.swift:130 currently covers with `error_try_again`, rewire it there with the expiry clause removed — but do not leave it sitting unreferenced describing a field the backend no longer sends.

> **Verifier correction:** The deletion is correct and the parity arithmetic is right (en/uz 1389 to 1383, ru 1180 to 1174, gap preserved at 209), and doing it in one commit so the parity assertion moves atomically is the right instruction. One caution on the optional half: do not rewire `payment_review_again` at PayViewModel.swift:130. That site is the "the reviewed snapshot no longer matches the input" guard, and its sentence must not mention an expiry — the contract has no `review_expires_at`, and reintroducing that wording is the exact confusion the sweep was cleaning up. Delete the key; leave `error_try_again` where it is.

#### [accessibility] The compact currency-picker trigger is a 36pt tap target, below the 44pt minimum

`Core/CurrencySelectionSupport.swift:294`

**Impact.** In the pay sheet's currency section, the "Pay currency" and "Source currency" controls are 36pt tall. On a real device that is a routine mis-tap: the two rows sit one `Divider` apart, so a slightly low press on the pay-currency row lands on the source-currency row instead — and the two set different things (what the payer types in vs. what the obligation is denominated in). For a user with a motor impairment or a large finger, changing the currency a payment is booked in becomes a coin flip.

**Why wrong.** Apple's HIG minimum for any interactive control is 44×44pt. `CurrencyPickerTriggerLabel` is the tappable body of a `Button` and pins itself to 36pt whenever `isCompact` (i.e. `allowsSegmented == false`), and the enclosing `PayFlowMenuPreferenceRow` pins its own row to the same 36 (Features/Payments/PayFlowInputCards.swift:522, `.frame(minHeight: 36)`). This path is not theoretical: `CurrencyPickerPresentation.resolve` picks `.searchSheet` — the only branch that renders this trigger — once `rowCount > menuLimit (8)`, and the backend's `/enums` widens the currency list to 76 codes on the first capabilities fetch, so after any successful launch this is the control every payer sees. The design system supplies `appMinimumHitTarget(_:)` (Core/DesignSystem.swift:1044) for exactly this and it is used correctly elsewhere.

**Fix.** Change the compact branch to `.frame(minHeight: isCompact ? 44 : 48)` here, and raise `PayFlowMenuPreferenceRow`'s `.frame(minHeight: 36)` (Features/Payments/PayFlowInputCards.swift:522) to `44` so the row does not clamp the control back down. Nothing else reads 36 in that stack, and both rows already sit in a `VStack` with `AppSpacing.medium` spacing, so 8 extra points does not reflow the card.

> **Verifier correction:** Height alone is insufficient. In the compact branch the trigger has `.padding(.horizontal, 0)` and its width is just the footnote-sized code ("UZS"), so it stays a narrow target even at 44pt tall. Use `.appMinimumHitTarget(44)` (Core/DesignSystem.swift:1044, which adds `contentShape(Rectangle())`) on the Button rather than only bumping `minHeight`. Raising PayFlowMenuPreferenceRow:522 to 44 is safe — its only two call sites are the two currency rows (PayFlowInputCards.swift:299 and 320).

#### [accessibility] Debt detail's first load is a bare unlabeled spinner while every sibling detail screen ships a labeled skeleton

`Features/Debts/DebtDetailView.swift:35`

**Impact.** Opening a debt from Home, a chat or a notification gives a VoiceOver user a single unnamed element that announces only the generic system "In progress" — it never says what is loading, and when the content arrives nothing is spoken and focus does not move, so the user is left swiping to discover whether the screen changed. Sighted users get a bare centred spinner on an empty page, then a full-page layout jump when the hero and rows appear — while the expense, bundle, group and chat detail screens all fade a shaped skeleton into place with no jump.

**Why wrong.** Every other detail screen in the app resolved this exact problem and left the reasoning in the code: Features/Expenses/ExpenseDetailView.swift:250-255 says "A lone unlabeled spinner announced only 'In progress' to VoiceOver and gave the screen a second, silent loading language" and ships `ExpenseDetailLoadingSkeleton` with `.accessibilityElement(children: .ignore).accessibilityLabel("loading".localized)`. `BundleDetailLoadingSkeleton`, `GroupDetailLoadingSkeleton`, `MoneyChatLoadingSkeleton` and `ActivityLoadingSkeleton` all do the same. Debt detail — the screen the app's core object opens into — kept the pattern the others were written to replace.

**Fix.** Add a `DebtDetailLoadingSkeleton` to the existing Features/Debts/DebtDetailSections.swift (no new .swift file, so no project.pbxproj surgery), copying `BundleDetailLoadingSkeleton` shape-for-shape but sized to the debt hero: an `AppRadius.xLarge` block filled `AppColors.primary.opacity(0.88)` at ~260pt (this hero also carries the progress bar and two stats), then three `AppRadius.large` / 64pt row capsules on `palette.surfaceAlt`. Include the Reduce-Motion gating from finding #4 (`reduceMotion ? nil : …` plus `isDimmed = !reduceMotion`) so the new copy ships correct, and terminate it with `.accessibilityElement(children: .ignore).accessibilityLabel("loading".localized)` — key already present in all three catalogues. Swap it in at DebtDetailView.swift:34-36.

> **Verifier correction:** Fix is sound (new type inside the existing Features/Debts/DebtDetailSections.swift, no pbxproj surgery; ship it with the Reduce-Motion gating from finding 4). Given the corrected severity, the cheaper honest fix is also acceptable: label the existing spinner via `.accessibilityElement(children: .ignore).accessibilityLabel("loading".localized)` on the ProgressView, which removes the accessibility half of the defect in one line.

#### [accessibility] Person-pill initials sit in a frozen 20×20 well on every Home balance row

`Features/Home/BalanceListRowSections.swift:339`

**Impact.** On the Receive and Pay balance lists, each row's participant pills show two-letter initials inside a 20pt disc that never grows. One Dynamic Type step above default the letters already reach the rim; at accessibility sizes they render well outside the circle and collide with the name text sitting immediately to their right, so the pill reads as overlapping garbage rather than as a person tag.

**Why wrong.** `.caption2.bold()` is a scaling text style; the `.frame(width: 20, height: 20)` around it is not, and there is no `lineLimit`/`minimumScaleFactor` to absorb the difference. The near-identical component in chat solved this and documented why — `MoneyChatBubbleParticipantChip` (Features/Chats/MoneyConversationBubbleSections.swift:358-369) uses `@ScaledMetric(relativeTo: .caption2) private var diameter: CGFloat = 20` plus `.minimumScaleFactor(0.7).lineLimit(1)` with the comment "a frozen 15pt well clipped two characters at the first step". The Home row never picked that up.

**Fix.** Copy the chat chip's treatment into `BalancePersonPill`: add `@ScaledMetric(relativeTo: .caption2) private var diameter: CGFloat = 20`, frame at `diameter` instead of `20`, and add `.minimumScaleFactor(0.7).lineLimit(1)` to the initials `Text`. Same file, three lines. (If finding #3's `AppAvatar` fix lands first, the better move is to delete this hand-rolled well entirely and render `AppAvatar(name: tag.name, size: 20)`, which then scales on its own and is already `accessibilityHidden`.)

> **Verifier correction:** The primary fix (copy the chat chip's @ScaledMetric + minimumScaleFactor) is sound. The parenthetical alternative is not: `AppAvatar` picks `.subheadline.weight(.bold)` for any size below AppIconSize.large (Core/DesignSystem.swift:448), which is two steps larger than the `.caption2` this pill uses and already overflows a 20pt disc at the DEFAULT text size — so swapping in `AppAvatar(name:size:20)` would make the pill worse even after finding #3 lands. Drop that suggestion.

#### [accessibility] Debt detail hero's decorative banknote glyph is not hidden from VoiceOver

`Features/Debts/DebtDetailSections.swift:206`

**Impact.** Swiping through the debt hero, VoiceOver stops on a purely ornamental icon and announces its SF Symbol description — an English word with no meaning on this screen — wedged between the status pill and the debt title. It is a dead stop in the rotor on the app's most-visited detail screen, and it is the only unhidden decorative tile in a hero anywhere in the app.

**Why wrong.** An `Image(systemName:)` with no label is an accessibility element by default and speaks the symbol's description. The app's consistent rule is to hide these: the visually identical near-black glyph tile is `.accessibilityHidden(true)` in `BalanceListRowHeaderSection.directionGlyph` (Features/Home/BalanceListRowSections.swift:131), `HomeBalanceNavigationCard` (Features/Home/HomeViewSections.swift:594), `HomePendingCashConfirmationsRow` (:180), the Activity pending-cash hero (Features/Activity/ActivityViewSections.swift:101) and the Profile identity hero (Features/Profile/ProfileViewSections.swift:34). The bundle hero even spells the reason out — "The bundle mark is decoration, not a control" (Features/Bundles/BundleDetailSections.swift:144-149) — and hides its glyph. This one was missed.

**Fix.** Append `.accessibilityHidden(true)` to the `Image` chain, matching the five sibling heroes. One line in Features/Debts/DebtDetailSections.swift. While in the same block, note that `DebtDetailSummaryCard` has no `.accessibilityElement` grouping at all, so the hero is currently six stops (status, glyph, title, amount, progress bar, two stats); wrapping the status/title/amount cluster in `.accessibilityElement(children: .combine)` would bring it in line with `HomeHeroBalanceSection` (Features/Home/HomeViewSections.swift:88).

#### [accessibility] Chat bubble sender/timestamp caption lands at ~4.2:1 in light mode and silently defeats Increase Contrast

`Features/Chats/MoneyConversationBubbleSections.swift:28`

**Impact.** The "who wrote this and when" line that closes every money card in every chat thread is below the WCAG AA floor for normal-size text on the light theme. In sunlight or for a user with mild low vision it reads as a grey smudge — and turning on Settings > Accessibility > Increase Contrast, which visibly darkens every other secondary label in the app, does almost nothing here, because the 0.82 multiplier scales the high-contrast value down by the same amount it scales the normal one.

**Why wrong.** `AppColors.textSecondary` is 0x5F5E5A in light mode and measures 6.49:1 on the white bubble fill. Multiplying it by 0.82 composites it to roughly (124,123,120), which is 4.24:1 — under the 4.5:1 AA requirement for `.caption`-size text. Dark mode is fine (~5.6:1). Separately, `AppColors.dynamicColor` (Core/DesignSystem.swift:227-242) exists so that hierarchy-bearing tokens answer `accessibilityContrast == .high` — `textSecondary` ships `lightHighContrast: 0x3A3935` for precisely that — and wrapping the resolved colour in a fixed `.opacity(0.82)` re-dilutes the high-contrast branch, so this is the one ink in the app that opts out of the Increase Contrast contract the file documents.

**Fix.** Drop the multiplier: `var contentTertiary: Color { AppColors.textSecondary }`. The byline already sits below the amount, the title, the detail line and the meta line, so its position and `.caption` size carry the hierarchy step without needing a fourth ink — and `contentSecondary` (the meta line directly above it) is already `AppColors.textSecondary`, so if a genuine third step is wanted, add a proper `textTertiary` token to `AppColors` with its own `lightHighContrast`/`darkHighContrast` pair beside `textSecondary` (Core/DesignSystem.swift:261-268) rather than an alpha on top of an existing one. One-line change in Features/Chats/MoneyConversationBubbleSections.swift.

> **Verifier correction:** The fix (drop the multiplier) is sound, but the rationale overstates the Increase Contrast half. Multiplying the high-contrast value still lands ~6.6:1 (vs 11.5:1 undiluted), so Increase Contrast does help materially here — it is diluted, not defeated. The load-bearing claim is the 4.2:1 default-contrast AA failure; lead with that.

#### [accessibility] Money-flow timeline progress bar announces a bare "2 / 3" with no accessible name

`Features/Chats/MoneyConversationFlowComponents.swift:29`

**Impact.** VoiceOver reads this control as "2 slash 3" with nothing that says what is being counted — no "step", no "of", no name for the flow. In a screen whose whole purpose is telling the user where a multi-party money handshake has got to, the progress indicator conveys nothing to a blind user, and the slash is read as punctuation rather than as "of".

**Why wrong.** `.accessibilityValue` overrides the value but leaves the label empty, so the element has a value with no name. The string is also assembled with a raw `/` rather than a localized format, which is why it verbalizes as punctuation. The app formats every other counted pair through a `.strings` format (e.g. `payment_progress_format` in Features/Home/BalanceListRowSupport.swift:333, `home_receive_count`), and its own sibling `AppSectionHeader` exposes counts through a proper combined element (Core/DesignSystem.swift:488-495).

**Fix.** Give the bar a name and a spoken value, and fold the current step title into it: `.accessibilityLabel(currentStep?.title ?? "")` plus `.accessibilityValue(String(format: "flow_step_progress".localized, completedCount, steps.count))`, and mark the `Text(currentStep.title)` above it `.accessibilityHidden(true)` so the sentence is not read twice. Add `flow_step_progress` to all three catalogues (en "Step %d of %d", ru "Шаг %d из %d", uz "%d-qadam, jami %d"), keeping en/uz key-for-key; the Swift call site above is what makes the key non-orphan.

> **Verifier correction:** If touched at all, do it without a new key: `.accessibilityLabel(currentStep?.title ?? "")` on the ProgressView plus `.accessibilityHidden(true)` on the title Text costs nothing and removes the nameless-value shape. Do not add flow_step_progress — a new key for one bundle-detail bar is l10n weight for no user gain.

#### [accessibility] Pay-flow target skeleton uses untranslated placeholder copy and puts its loading label on a non-element container

`Features/Payments/PayFlowInputCards.swift:579`

**Impact.** While the pay sheet fetches what the payer can settle, the placeholder rows are built from the English literals "Placeholder title", "Placeholder subtitle" and "00 000", and the "Loading" label is attached to the containing stack rather than replacing it — so instead of one spoken "Loading payments", VoiceOver walks six placeholder elements. Any of that English that survives redaction is shown to a Russian or Uzbek payer inside the money sheet.

**Why wrong.** Two problems. `.accessibilityLabel` applied to a `VStack` that is not itself an accessibility element propagates the label to the contained elements instead of collapsing them, so it produces repetition rather than a single announcement — the fix the other five skeletons use is the pair `.accessibilityElement(children: .ignore)` + `.accessibilityLabel(...)` (see Features/Activity/ActivityViewSections.swift:438-439). And the placeholder text is hardcoded English in Swift, which the repo's own convention forbids; `ActivityLoadingSkeleton` builds the same shape out of `RoundedRectangle` fills and carries no copy at all.

**Fix.** Insert `.accessibilityElement(children: .ignore)` immediately before the existing `.accessibilityLabel("loading_pay".localized)` so the three rows collapse into one spoken "Loading payments" (key already present in all three catalogues). Then replace the three literals in `targetOptionSkeletonRow` (lines 579, 582, 589) with fixed-width `RoundedRectangle(cornerRadius: AppRadius.small).fill(palette.surfaceAlt)` bars — `.frame(maxWidth: 180, minHeight: 17)`, `.frame(maxWidth: 120, minHeight: 15)` and `.frame(width: 72, height: 15)` — matching `ActivityLoadingSkeleton`'s shape-only construction, so no English string can ever reach a ru/uz payer. Same file, no new keys.

> **Verifier correction:** Same correction as finding 9: redaction masks the glyphs, so no Uzbek or Russian payer ever sees this English inside the money sheet — drop that half of the impact claim. The two edits themselves are sound, cost no new keys, and stay in one existing file.

#### [design-consistency] The shared people-picker row hand-rolls a fixed 22pt selection mark instead of `AppSelectionGlyph`, so it does not scale with Dynamic Type

`Features/Groups/AddMembersView.swift:548`

**Impact.** At large text sizes the selection indicator on "Add members" and on the expense participant picker stays a 22pt dot while the name and phone beside it grow to AX sizes — the mark that says who is in the money split becomes a speck. Three other pickers in the app (bundle items, debt lender selection, pay target rows) use the scaling `AppSelectionGlyph` and morph circle→checkmark on iOS 17+, so the app teaches two different selection grammars for the same decision.

**Why wrong.** `AppSelectionGlyph` was added to Core/DesignSystem.swift specifically to end this, and its doc comment describes this exact row: "The mark has to grow with the row it sits beside; a frozen point size left a 22pt circle next to AX-sized labels." `MemberSelectRow` is the shared row for both the group member picker and (via `CreateExpenseMemberToggleRow`, Features/Expenses/CreateExpenseParticipantComponents.swift:15) the expense participant picker, so this is the one selection surface that most needed the fix and is the one that did not get it.

**Fix.** Replace the whole `ZStack { … }` at AddMembersView.swift:543-561 with `AppSelectionGlyph(isSelected: isSelected).accessibilityHidden(true)` — it already carries `@ScaledMetric(relativeTo: .body)`, the symbol-replace morph, Reduce-Motion gating and the `.isSelected` trait. If the 3:1 unselected-ring contrast the local comment worried about is a real concern, raise it once inside `AppSelectionGlyph` (its unselected state uses `AppColors.textSecondary`) so all four pickers benefit.

> **Verifier correction:** Sound, with one caveat the fix already half-anticipates: `AppSelectionGlyph`'s unselected state is a hierarchical `circle` in `AppColors.textSecondary`, which is a weaker mark than the current 2pt `Color.primary.opacity(0.45)` ring the local comment deliberately chose for 3:1 non-text contrast. Raise the unselected stroke inside `AppSelectionGlyph` in the SAME edit rather than as a follow-up, or this trades a scaling bug for a contrast regression across all four pickers. Keep the `.accessibilityHidden(true)` as proposed — the row already owns the `.isSelected` trait.

> **Verifier correction:** As proposed the swap is a net contrast REGRESSION for the unselected state — AppSelectionGlyph draws SF `circle` in `AppColors.textSecondary` with `.symbolRenderingMode(.hierarchical)`, which is thinner and lower-contrast than the 2pt ring the local comment was written to defend. If this is adopted, raise the unselected treatment inside AppSelectionGlyph FIRST and re-check the other three pickers, rather than landing the row swap and filing the contrast fix as follow-up.

#### [design-consistency] `BalancePersonPill`'s initials disc is filled with the same colour as the capsule it sits inside, so the avatar is invisible

`Features/Home/BalanceListRowSections.swift:342`

**Impact.** On every Receive/Pay balance row that lists participants, the person chips render as bold initials floating in a flat capsule with no visible avatar disc — the circle is drawn but is the same colour as its own background, in both light and dark mode. The chips read as run-together text ("JN Jamshid") instead of the avatar+name pairing every other people surface in the app uses.

**Why wrong.** Both the `Circle()` and the enclosing `Capsule()` are filled with `palette.surfaceAlt` (= `AppColors.surfaceHighlight`), giving roughly 1.04:1 in light mode and 1.09:1 in dark. The design system already solved this: `AppColors.avatarFill` exists with a documented reason — "`surfaceHighlight` sits only ~ΔL*4 off the card it lands on, so in dark mode the circle vanished and the initials floated free" — and `AppAvatar` is the app's declared "one avatar". This pill is a fourth hand-rolled avatar (alongside `AppAvatar`, `MoneyChatBubbleAvatar` at MoneyConversationBubbleSections.swift:40 which adds a border, and the Profile hero's 76pt squircle). The `lineWidth: 0.9` on the capsule stroke is also a magic number where every other stroke in the app uses `AppHairline.width(for:)`.

**Fix.** Replace the hand-rolled disc with `AppAvatar(name: tag.name, size: 20)` (it renders `avatarFill`, which is a real step off both `surface` and `surfaceHighlight`, and already sets `accessibilityHidden`). Change the capsule stroke on line 361 from `lineWidth: 0.9` to `lineWidth: AppHairline.width(for: colorScheme)` — the view already reads `@Environment(\.colorScheme)`.

> **Verifier correction:** `AppAvatar(name: tag.name, size: 20)` is NOT a drop-in. AppAvatar picks its font as `size >= AppIconSize.large ? .title3.bold : .subheadline.bold` (DesignSystem.swift:448) — at a 20pt circle that is ~15pt type for two characters, which will overflow the disc, where the current pill uses `.caption2.bold()`. It also recomputes initials from `name` via `AppAvatar.initials(from:)` rather than using the server-supplied `tag.initials`. Either add a small-size font branch to `AppAvatar` in the same edit, or simply change the disc fill on line 344 to `AppColors.avatarFill` and leave the rest of the pill alone — that alone fixes the reported defect. The `AppHairline.width(for: colorScheme)` swap on line 362 is correct as written.

> **Verifier correction:** `AppAvatar(name:size: 20)` will not drop in cleanly: AppAvatar (DesignSystem.swift:442-451) types its initials at `.subheadline.weight(.bold)` for any size below AppIconSize.large, which is heavier than the `.caption2.bold()` this 20pt chip uses and risks clipping two characters in a 20pt circle. Either add a small-size font branch inside AppAvatar or keep the local Text and change only the Circle fill to `AppColors.avatarFill`. The `lineWidth: 0.9` -> `AppHairline.width(for: colorScheme)` half of the fix is correct as written.

#### [design-consistency] Profile's settings section headers are auto-uppercased while the Contacts screen pushed from it explicitly is not

`Features/Profile/ProfileView.swift:86`

**Impact.** Profile shows "НАСТРОЙКИ" / "SOZLAMALAR" in shouting caps; tapping the Contacts row inside it pushes a screen whose headers render as normal sentence case. Two settings screens one tap apart, opposite header casing. Uppercasing localized ru/uz strings also mangles them — Cyrillic and Latin-with-diacritics headers lose their intended casing, and the same rule the app states elsewhere is being broken by the framework default.

**Why wrong.** `.listStyle(.insetGrouped)` applies `.textCase(.uppercase)` to `Section("…")` headers by default. Features/Profile/ContactsViewSections.swift deliberately cancels this on all six of its sections (lines 43, 196, 353, 451, 475, 545) with `.textCase(nil)`; ProfileView.swift's four string-header sections (86, 103, 111, 116) never do. The design system also states the rule the default violates — Core/DesignSystem.swift:161 on `AppStatusPill`: "Localized strings arrive fully cased; re-casing breaks ru/uz grammar." Separately, ContactsView.swift:208-209 tints its list separators with `palette.border` while ProfileView.swift sets no separator tint, so the hairlines are warm on one screen and system-gray on the other.

**Fix.** Add `.textCase(nil)` to the four `Section("…")` blocks at ProfileView.swift:86, 103, 111, 116 (or, since they already carry `.listRowBackground(...)`, hang it off the same chain). While there, add `.listSectionSeparatorTint(AppColors.border)` and `.listRowSeparatorTint(AppColors.border)` next to `.listStyle(.insetGrouped)` on line 134 to match ContactsView.swift:208-209.

> **Verifier correction:** Sound as written.

> **Verifier correction:** The fix picks the wrong direction by default. If one grammar is wanted, the cheaper and more native move is to DROP the six `.textCase(nil)` calls in ContactsViewSections.swift and let both screens use the platform default, rather than overriding four more sections. The separator-tint half of the fix is unrelated to the casing claim and should be judged separately.

#### [design-consistency] Three sheets bypass `appSheetChrome`, so sheets presented from the same screen have different corner radii and backgrounds

`Features/Bundles/BundleDetailView.swift:139`

**Impact.** On Bundle Detail, "Record payment" opens a sheet with a 34pt continuous corner and the warm app background, while "Add items" — presented from the same screen — opens with the system's device-matched corner and the system sheet background. The same mismatch exists between the money-chat item review sheet and every other sheet in that flow. In dark mode the missing `presentationBackground(AppColors.background)` also means the sheet's own fill is the system near-neutral rather than the app's warm 0x151311, so the layer edge reads differently.

**Why wrong.** `appSheetChrome` (Core/DesignSystem.swift:1205-1210 → `AppSheetChromeModifier`:1116-1134) is the app's one sheet dress: detents, grabber, `presentationBackground(AppColors.background)`, `presentationCornerRadius(AppRadius.xLarge)` and `presentationContentInteraction(.scrolls)`. Ten sheets use it; three hand-roll only the detents+grabber half — BundleDetailView.swift:139-140, Features/Groups/CreateGroupView.swift:206-207, and Features/Chats/MoneyConversationSummarySheet.swift:91-96, which even re-declares a private `SummarySheetContentInteractionModifier` that duplicates the modifier's `presentationContentInteraction` branch verbatim.

**Fix.** Replace each pair with `.appSheetChrome(detents: […])` — `[.medium, .large]` for CreateGroupView and MoneyConversationSummarySheet, `[.large, .medium]` here — and delete the now-dead `SummarySheetContentInteractionModifier` struct at MoneyConversationSummarySheet.swift:132-140.

> **Verifier correction:** Correct the rationale: this is a corner-radius + content-interaction consolidation and a dead-duplicate-modifier cleanup, not a background fix. Also note BundleAddItemsView chooses `AppColors.secondaryBackground` in dark mode (BundleAddItemsView.swift:55-57) rather than `AppColors.background` — adopting `appSheetChrome` will not change that, and if a single fill is the goal that line is the one to touch. Deleting `SummarySheetContentInteractionModifier` at :132-140 is correct and safe once `.appSheetChrome(detents:)` replaces :91-96.

> **Verifier correction:** Note that BundleAddItemsView deliberately steps its dark-mode fill up to `AppColors.secondaryBackground` (BundleAddItemsView.swift:53-57, 'the dark background is the same near-black as the scrim') — do not let 'adopt appSheetChrome' get read as a licence to force `AppColors.background` on that sheet's content.

#### [design-consistency] The pinned sheet CTA bar uses two different backgrounds: a system `.bar` material on two sheets, the warm opaque fill + hairline everywhere else

`Features/Profile/ContactsViewSections.swift:619`

**Impact.** On the two invite sheets the pinned action bar is a translucent system material that reads cool gray against the app's warm 0xF1F0ED page, with no top hairline. On the pay flow, the auth flow, Create Group, Create Bundle and Add Members the same bar is an opaque `AppColors.background` with a 1pt `AppColors.border` rule across the top. Consecutive modal tasks therefore have visibly different bottom chrome. These two sheets are also the only ones in the app built on `Form` + `.listStyle(.insetGrouped)` rather than the ScrollView + `appSurface` card layout every other create sheet uses, which is what makes them read as built by a different team.

**Why wrong.** There is an established pinned-bar recipe repeated verbatim in at least four places (Features/Payments/PayFlowActionComponents.swift:84-94 and :144-154, Features/Auth/AuthScaffold.swift:152-163): `palette.background` with a top `Rectangle().fill(palette.border.opacity(0.9)).frame(height: 1)` and `.ignoresSafeArea(.container, edges: .bottom)`. `SheetPrimaryActionButton` and Features/Chats/MoneyConversationSummarySheet.swift:68 use `.background(.bar)` instead.

**Fix.** Lift the repeated recipe into one modifier in Core/DesignSystem.swift — e.g. `func appPinnedBarBackground() -> some View` containing the `palette.background` + top-hairline + `ignoresSafeArea(.container, edges: .bottom)` block — and use it at ContactsViewSections.swift:619, MoneyConversationSummarySheet.swift:68 and the four existing hand-rolled sites. Same edit also lets `SheetPrimaryActionButton` drop to `.buttonStyle(.appPrimary(isLoading:))` per the previous finding.

> **Verifier correction:** Adjust the site list: the shared `appPinnedBarBackground()` modifier should also absorb AddMembersView.swift:409 and CreateBundleView.swift:201 (currently opaque-but-hairline-less), not just the three `.bar` sites and the four recipe sites. Those two are the ones a consolidation would visibly improve, since they lose the boundary rule entirely under scrolling content. Everything else in the fix is sound.

> **Verifier correction:** Extracting the recipe into a shared `appPinnedBarBackground()` in DesignSystem.swift is fine as housekeeping, but do not bundle it with the `.appPrimary` swap from finding 8 — both sites sit inside `safeAreaInset(edge: .bottom)` (ContactsViewSections.swift:494, :571), and changing the fill and the button height in one pass makes a keyboard-inset regression hard to attribute.

#### [design-consistency] Create sheets focus their first field at three different moments — instantly, after 250ms, or after 350ms

`Features/Groups/CreateGroupView.swift:219`

**Impact.** Opening "New debt" from a pair chat raises the keyboard as the sheet settles; opening "New group" or "New debt" from the group flow raises it a quarter-second later, so the sheet visibly finishes animating and then jumps as the keyboard shoves the content up; the invite sheets wait 350ms. On a busy first launch the fixed delays can also fire before the field is in the hierarchy and silently do nothing, leaving the user to tap the field manually.

**Why wrong.** `autoFocus(_:to:)` was added to Core/DesignSystem.swift:1243-1251 precisely for this, and its doc says so: "Presentation-safe autofocus: yields once so the field is in the hierarchy and the sheet has settled before focusing, replacing the fragile `asyncAfter` autofocus delays the create sheets use today." Only three sheets adopted it (CreatePairDebtView.swift:178, PairChatPresentations.swift:242, CreatePairExpenseView.swift:204); four sites still use `DispatchQueue.main.asyncAfter` — here, Features/Debts/CreateDebtView.swift:297, and Features/Profile/ContactsViewSections.swift:508 and :582.

**Fix.** Replace each `.onAppear { … asyncAfter … }` with the design-system modifier on the field or the scroll content, e.g. here: `.autoFocus($focusedField, to: .title)` guarded by `autoFocusTitleField` (mirror the guard style used at CreatePairDebtView.swift:178). Do the same at CreateDebtView.swift:296-299 and ContactsViewSections.swift:507-511 / 581-585.

> **Verifier correction:** The referenced template is wrong. CreatePairDebtView.swift:178 is an UNGUARDED `.autoFocus($focusedField, to: .title)` — there is no `autoFocusTitleField` guard there to mirror. The guarded pattern lives at CreateBundleView.swift:225-231. Since `autoFocus` takes no condition, either (a) gate the call site with `if autoFocusTitleField { ... }`/`.autoFocus` on a conditional branch, (b) copy CreateBundleView's inline guarded `.task`, or (c) add a `when: Bool = true` parameter to `autoFocus` in DesignSystem.swift so all five sites collapse onto one helper — (c) is the cleanest and still edit-only.

> **Verifier correction:** Do not blanket-swap. Replacing the asyncAfter delays with `.autoFocus` risks the keyboard not rising at all on exactly the sheets whose comments say it did not — a far worse outcome than a 250ms difference. If unification is wanted, first verify on device that `.autoFocus` actually raises the keyboard on a `.sheet`-presented Form (CreateGroupView is a Form, unlike the three ScrollView sheets that adopted it), and if it does not, fix the modifier to survive presentation before touching any call site.

#### [design-consistency] Toolbar Cancel/Close is styled three different ways across sheets, including one that is as loud as the navigation title

`Features/Payments/PayFlowSections.swift:235`

**Impact.** The pay sheet's "Cancel" inherits the app's global `.tint(AppColors.primary)` and renders in the same near-black weight as the navigation title — the loudest thing in the bar on a screen whose one dominant action is the pinned Pay button below. The seven create sheets render Cancel in secondary gray, and the two invite sheets render Close in `AppColors.textSecondary`. A user closing three sheets in a row sees three different-looking exits.

**Why wrong.** `MainTabView.swift:83` and `QarzQursApp.swift:240` both apply `.tint(AppColors.primary)` globally, so "the default bar tint" is the product's darkest ink, not a system blue. The comment at PayFlowSections.swift:233-234 states a convention ("the default bar tint in both cases") that the majority of the app does not follow: Features/Debts/CreateDebtView.swift:268, Features/Home/HomeViewSections.swift:463, Features/Groups/CreateGroupView.swift:190, Features/Pairs/CreatePairDebtView.swift:219, Features/Pairs/CreatePairExpenseView.swift:229, Features/Expenses/CreateExpenseView.swift:282 and Features/Bundles/CreateBundleView.swift:208 all use `.foregroundStyle(.secondary)`, while Features/Profile/ContactsViewSections.swift:491 and :568 use `.tint(AppColors.textSecondary)`.

**Fix.** Settle on the majority treatment — quiet secondary ink for the cancellation slot, product tint reserved for `.confirmationAction`. Add `.foregroundStyle(.secondary)` here and at PayFlowView.swift:366 and Features/Bundles/BundleAddItemsView.swift:160, and change ContactsViewSections.swift:491/:568 from `.tint(AppColors.textSecondary)` to the same `.foregroundStyle(.secondary)` so one grammar covers all of them.

> **Verifier correction:** One site in the fix list is already correct: BundleAddItemsView.swift:160 ALREADY carries `.foregroundStyle(palette.textSecondary)` (plus `.disabled(isSubmitting)` and `.opacity(isSubmitting ? 0.5 : 1)`), so it needs no change — touching it would only swap an equivalent token. The real work is PayFlowSections.swift:235, PayFlowView.swift:366, and normalising ContactsViewSections.swift:491/:568 from `.tint(...)` to `.foregroundStyle(...)`.

> **Verifier correction:** If it is unified at all, the proposal picks the less native option. `.foregroundStyle(.secondary)` on a toolbar button also suppresses the pressed/disabled tint states the system derives from the accent colour — the pay sheet in particular disables Cancel mid-flight in sibling flows, and a `.secondary` label gives that no visual delta. Prefer leaving the cancellation slot on the bar tint and removing the `.secondary`/`.tint(textSecondary)` overrides instead.

#### [design-consistency] Six design-system primitives have zero call sites, and the drift they were written to fix is still shipping

`Core/DesignSystem.swift:539`

**Impact.** The grouped-rows card the design system built to end a documented four-way inset/radius split was never adopted, so that split is still on screen: the same "stack of rows in a card" renders at `AppRadius.large` (28pt) on Home (HomeViewSections.swift:385, :507) and at `AppRadius.small` (16pt) in Add Members (AddMembersView.swift:340), with different inner insets. Users moving between the two see the same component at two densities and two corner sizes.

**Why wrong.** `AppListCard` (line 539) documents the exact problem it was meant to solve — "Six screens hand-rolled this container with four different inner insets (0 / 10 / 14 / 18), so the same semantic element read at four densities and two corner sizes" — and has no references anywhere outside its own declaration. The same is true of `liquidCardStyle` / `LiquidCardModifier` (983, 1065), `chatChipStyle` / `ChatChipModifier` (966, 1073), `AppSurfaceShadow.modal` (137), `AppPressButtonStyle` / `.appPress` (827, 837), and `AppPrimaryGlassButtonStyle` / `.appPrimaryGlass` (1331, 1354) — the last of which means the app's declared Liquid Glass CTA is unused while three screens hand-roll `glassEffect` calls (MoneyConversationComposer.swift:230-232, AuthScaffold.swift:217).

**Fix.** Either adopt or delete, but do not leave both. Concretely: settle the grouped-rows card on one radius (`AppRadius.large`, the value Home and the counterparty picker already use) and convert AddMembersView.swift:295-340 and HomeViewSections.swift:376-385 / :486-507 to `AppListCard`; route MoneyConversationComposer.swift's `MoneyChatActionPillBackground` prominent branch through `.buttonStyle(.appPrimaryGlass)`; and delete `liquidCardStyle`, `chatChipStyle`, `AppSurfaceShadow.modal` and `AppPressButtonStyle` if nothing claims them, so the file stops advertising API the app does not use.

> **Verifier correction:** The AppListCard conversion is not a drop-in and the fix should say so. `AppListCard` defaults to `cornerRadius: AppRadius.medium` (22 — a THIRD value, neither screen's) and renders through `chatCardStyle`, which carries no shadow, whereas both Home sites use `appSurface(shadow: .subtle)`. Converting them as written silently drops the card shadow and changes the radius twice. Either add a `shadow:` parameter to `AppListCard` and pass `cornerRadius: AppRadius.large` explicitly at every site, or leave Home alone and only pull AddMembersView up to the same radius. Also `.appPress` should not be deleted blindly — `appPressFeedback` (its body) is live at DesignSystem.swift:813/:1349 and ContactsViewSections.swift:74, so only the ButtonStyle wrapper at :827-838 is dead.

> **Verifier correction:** Deleting the six unused primitives is reasonable hygiene, but the AppListCard adoption half should be dropped: forcing AddMembersView's in-sheet picker to the 28pt feed-card radius would make a nested list read as a top-level card, and it is currently on a shared style (`chatCardStyle`) rather than hand-rolled. Also note `.appPrimaryGlass` being unused is not equivalent to the glassEffect call sites being wrong — MoneyConversationComposer and AuthScaffold apply glass to floating chrome, which is what the design system says glass is for.

#### [localization-integrity] 216 orphan localization keys ship in all three languages, including stale copy for the deleted review-token flow

`Resources/en.lproj/Localizable.strings:931`

**Impact.** No direct user-visible defect, but a live translation-integrity hazard the repo has been burned by before. 216 keys × 3 languages = ~640 translated strings are paid for, reviewed, and shipped with no Swift call site. Two of them are copy for backend concepts that no longer exist — `payment_review_again` ("Payment details changed or the review expired. Review the payment again.") is verbatim `review_token`/`review_expires_at` copy, and `missing_token` is auth-token copy — so a future engineer grepping the table for "how do we word an expired review?" will find a translated, apparently-blessed answer for a state the backend cannot produce. There is also a latent blank: `welcome_fallback_name` is `""` in ru (ru line 338) while en is "there" and uz is "Doʻstim"; because `LocalizationManager.localized` returns any non-key value, wiring that key up would render an empty Russian greeting. Two near-duplicate error strings coexist — the wired `error_custom_shares_total` ("…add up to the planned amount") and the orphan `error_custom_shares_sum` ("…add up to the total amount") — so the next author has a 50% chance of picking the dead one.

**Why wrong.** A key is not "done" until a Swift call site references it, and orphans have shipped in this repo before. Verified exhaustively: each of the 216 was grepped as a quoted literal across all 1603 Swift files in App/Core/Features/Models/QarzQursTests and appears in none of them (the only incidental hit was `payments`, inside a JSON fixture string in AppCapabilitiesTests.swift:29). Separately, 7 keys exist only in test assertions and 202 `ui_state_*` keys plus `menu_new_debt` exist only inside the DEBUG-only DebugUIStateCatalog.swift (guarded by `#if DEBUG` at line 2) — those 203 are correctly absent from ru and are NOT user-visible, but they still ship inside the release en/uz bundles.

**Fix.** Delete the 216 orphan keys from all three .strings files (value-only edits, no Swift or pbxproj change). Representative sample of the 216: payment_review_again, missing_token, error_custom_shares_sum, confirm_payment, pay_debt, pay_expense, pay_list, receive_list, payment_progress, payments, history_you_owe_person, history_person_owes_you, should_pay, should_receive, total_balance, home_balance_by_currency, home_balance_overall_converted, welcome_back, welcome_fallback_name, tab_groups, tab_settings, tab_stats, tab_ai_assistant, create_group, create_group_desc, groups_title, no_groups_yet, no_debts, no_expenses, no_bundles_found, synced_contacts_count, no_synced_contacts, sync_status_ready, sync_status_found, sync_status_no_new, debt_cancellation_reason, debt_cancellation_note_optional, debt_cancellation_note_placeholder, debt_cancellation_reason_required, debt_cancel_reason_user_request, debt_cancel_reason_duplicate, debt_cancel_reason_entered_by_mistake, debt_cancel_reason_owner_decision, menu_consolidate, title_consolidate_obligations, desc_consolidate_obligations, consolidation_document_hash, consolidation_obligation_count, plural_add_members_{one,few,many}, plural_bundles_{one,few,many}, plural_expenses_{one,few,many}, plural_members_in_group_{one,few,many}, plural_open_debts_{one,few,many} (all 15 superseded by Localizable.stringsdict), and 33 `label_*` / 12 `subtitle_*` / 11 `placeholder_*` / 9 `section_*` / 8 `row_*` keys. Note the 8 `debt_cancel*` keys describe a cancellation-reason picker that has no Swift implementation at all (`grep -rn 'cancelReason\|cancellationReason\|cancel_reason' Features Models Core` returns nothing) — decide whether to build it or delete the copy. Add a CI check comparing the key set against `"key".localized` occurrences to stop the next batch.

> **Verifier correction:** Bulk-deleting 216 keys is riskier than the finding implies and would violate the l10n parity convention if done unevenly: the grep evidence is a quoted-literal search, which misses any key composed at runtime (String(format:), key-prefix + suffix concatenation, or `\(base)_\(mode)` patterns), and the file already contains such derived families. Scope the deletion to the handful that are both verified orphan and actively misleading — payment_review_again (stale review-token copy) and error_custom_shares_sum (near-duplicate of the wired error_custom_shares_total) — delete them from all three files so the 1389/1389 en↔uz parity is preserved, and land the CI key-set check first so the rest can be retired safely.

> **Verifier correction:** Fix is sound. Two guardrails to add: (1) after deleting, re-verify en and uz still match key-for-key and that the ru gap stays at exactly 209, since the orphans are not evenly distributed across the three files (error_custom_shares_sum sits at en:854 but ru:640); (2) the 15 plural_* keys are superseded by Localizable.stringsdict — confirm the .stringsdict entries exist for each before deleting, or the plural call sites lose their fallback.

#### [localization-integrity] Hardcoded English placeholder strings in two shipping loading skeletons with no accessibility treatment

`Features/Chats/ChatsViewSections.swift:393`

**Impact.** `ChatsLoadingSkeletonRow` renders the literals "Conversation title" and "Balance summary line", and `targetOptionSkeletonRow` renders "Placeholder title" / "Placeholder subtitle". Both are non-DEBUG code on the chats list and the pay sheet. Sighted users see only the redaction bars, but the chats skeleton (ChatsViewSections.swift:379) applies `.redacted(reason: .placeholder)` and nothing else — no `.accessibilityHidden(true)`, no `.accessibilityElement(children: .ignore)` — so those four English strings are the only text in that subtree and the only thing a VoiceOver user could be handed while the list loads, regardless of app language. The pay-sheet skeleton is better off (`.accessibilityLabel("loading_pay".localized)` at PayFlowInputCards.swift:545) but still leaves untranslated literals in the tree.

**Why wrong.** Redaction is a visual treatment; it does not remove text from the accessibility tree, which is why Apple's guidance is to hide placeholder content explicitly. Independent of the VoiceOver question, these are user-facing English literals in shipping Swift with no localization key — the exact category the repo's own conventions forbid.

**Fix.** Two edits, no new keys. (1) ChatsViewSections.swift — add `.accessibilityHidden(true)` next to `.redacted(reason: .placeholder)` on `ChatsLoadingSkeleton` (line 379), and add `.accessibilityLabel("loading".localized)` on the enclosing container so VoiceOver announces the loading state once instead of three phantom rows. (2) Replace the four literals with `Text(verbatim: "\u{2007}\u{2007}\u{2007}\u{2007}\u{2007}")`-style width shims, or with an existing neutral key, so no English survives in the tree. Same treatment for PayFlowInputCards.swift:579/582, plus `.accessibilityElement(children: .ignore)` on the pay skeleton VStack so its `.accessibilityLabel` at line 545 replaces the children instead of being copied onto each of them.

> **Verifier correction:** Part (1) is right and is the whole fix — `.accessibilityHidden(true)` (or `.accessibilityElement(children: .ignore)` plus one localized label on the container) next to `.redacted(reason: .placeholder)` at ChatsViewSections.swift:379. Drop part (2)'s figure-space width shims: the placeholder bar width is derived from the string, so swapping in five U+2007 characters visibly shrinks the skeleton and breaks the deliberate "shaped like the rows it precedes" intent stated in the comment at line 357-359. If the concern is that a bare `Text("…")` literal is a LocalizedStringKey that silently attempts a table lookup, the correct minimal change is `Text(verbatim: "Conversation title")` — same layout, no key semantics, and hidden from VoiceOver anyway.

> **Verifier correction:** Part (1) is sound and sufficient. Part (2) is unnecessary once the subtree is hidden: replacing the literals with U+2007 figure-space shims would make the redaction bar widths depend on a hand-counted glyph run and drift under Dynamic Type, which is worse than keeping descriptive literals behind `.accessibilityHidden(true)`. If the goal is 'no English in shipping Swift', use `Text(verbatim:)` to make the non-localizable intent explicit and leave the widths alone.

#### [localization-integrity] Uzbek Face ID permission alert uses a typewriter apostrophe where the rest of the app uses the standard okina

`Resources/uz.lproj/InfoPlist.strings:3`

**Impact.** The first system dialog many Uzbek users see when enabling app lock reads "ma'lumotlaringizni" and "Face ID'dan" with an ASCII apostrophe, where correct Uzbek Latin orthography is "maʼlumotlaringizni". It looks like the sloppy transliteration users associate with untrustworthy apps, in a permission prompt about protecting their financial data — the worst possible place to erode confidence.

**Why wrong.** The repo has an explicit, documented convention for this: LocalizationManager.swift:70-72 comments that "Standard Uzbek Latin orthography uses the okina (U+02BB), not a typewriter apostrophe", and uz.lproj/Localizable.strings follows it in 884 places (809× U+02BB, 75× U+02BC) with the only 7 ASCII apostrophes confined to `/* comments */`. InfoPlist.strings was simply never brought in line — it contains 2 ASCII apostrophes and zero okinas. Compare uz Localizable.strings line 45/59, which already writes "maʼlumoti" correctly.

**Fix.** Value-only edit: `"NSFaceIDUsageDescription" = "Qarz-Qurs ilovadagi maʼlumotlaringizni himoya qilish uchun Face ID orqali foydalanadi.";` — U+02BC in "maʼlumotlaringizni" and drop the apostrophe on "ID'dan" entirely by rewording, since attaching a case suffix to a Latin acronym is awkward in Uzbek either way.

> **Verifier correction:** Use U+02BC in "maʼlumotlaringizni", but the proposed replacement clause is ungrammatical: foydalanmoq governs the ablative, so "Face ID orqali foydalanadi" has no object. Either keep the suffix with a proper okina — "Face IDʼdan foydalanadi" — or reword to avoid the verb entirely: "…himoya qilish uchun Face ID ishlatadi." Worth also fixing the same file's other two entries for consistency while it is open, since InfoPlist.strings is not covered by the en↔uz parity count.

> **Verifier correction:** Fix is sound. One clarification worth carrying: InfoPlist.strings is selected by the DEVICE language, not the in-app switcher, so this only reaches users whose iOS system language is Uzbek — it cannot be exercised by toggling the app's own language picker during QA.
