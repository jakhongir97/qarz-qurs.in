# Remaining UI/UX work — handoff (2026-07-27)

Companion to `2026-07-27-post-sync-uiux-audit.md`, which holds the **full 201-finding ledger** with
evidence, proposed fixes and adversarial-verifier corrections for every item. This file is the short
version: what is already done, what is left, and the traps that cost time.

## State

- Branch `main`, build **1.0.0 (40)**, **171 tests / 0 failures**, `xcodebuild` exit 0.
- Audit: **201 findings** survived two adversarial verifiers (8 refuted) — 0 critical, 34 high,
  89 medium, 78 low.
- **10 of 34 highs closed.** 24 highs + 89 medium + 78 low remain.

### Closed so far
| Fix | Findings closed |
|---|---|
| Error resolver falls back on HTTP `status`, generic sentence no longer blames the network | 3 |
| `ObligationProjectionSupport` stops fabricating `created_at`; feed re-ordered by real recency | 2 |
| Pay flow's "nothing to pay" decided by machine `code`, not English prose | 2 |
| REPAY_EXACT direction line names both legs instead of rendering blank | 2 |
| Pair profile stops labelling FX-converted sums with the source currency symbol | 1 |

Plus five owner-reported items: profile hero double inset, Unlock button → Liquid Glass,
Activity tab skeleton replay, money truncating to `$…` in 7 rows, and the window background revealed
during an interactive pop.

## BLOCKER that is not a client bug — read before touching auth

Production **does not serve the phone-OTP routes**. Probed read-only on 2026-07-27:

| URL | Status |
|---|---|
| `https://qarz-qurs.uz/` | 200 |
| `https://qarz-qurs.uz/api/enums` | 401 (route exists) |
| `https://qarz-qurs.uz/api/me` | 401 (route exists) |
| `https://qarz-qurs.uz/api/auth/request-otp` | **404** |
| `https://qarz-qurs.uz/api/auth/verify-otp` | **404** |

Other routes answer 401, so routing and the base path are fine — only these two are absent. This is the
`dev`-is-27-commits-ahead-of-prod gap: the phone-OTP controllers shipped to `dev` only. **No client
change can fix sign-in.** Either deploy `dev` → prod, or point the build at dev. Do not "fix" it in Swift.

## The 24 open HIGH findings

Look each one up by title in `2026-07-27-post-sync-uiux-audit.md` for evidence + fix + verifier notes.

| # | File | Finding |
|---|---|---|
| 1 | `Features/Groups/GroupDetailChatSections.swift:187` | Group chat hides every load/refresh failure once the timeline has any content — stale money reads as current |
| 2 | `Features/Groups/GroupDetailChatView.swift:510` | A group cash handover exists nowhere on the group screen, and the same obligation still offers Pay after one is pending |
| 3 | `Features/Groups/AddMembersView.swift:298` | Member picker matches on the chosen name but prints the passport name, so results look unrelated to what was typed |
| 4 | `Features/Activity/ActivityViewSupport.swift:76` | The Settled filter can never match a row, and a fully-settled user is told "No activity yet" |
| 5 | `Features/Activity/ActivityView.swift:213` | The Activity ledger never refreshes itself, so it keeps offering "Pay Now" on debts already settled elsewhere in the app |
| 6 | `Features/Debts/DebtDetailSupport.swift:315` | REPAY_EXACT debt detail states "They owe me / You'll be collecting this money back" on the same screen whose CTA is "Record Repayment" |
| 7 | `Features/Debts/DebtDetailSupport.swift:213` | Debt detail progress card double-counts both REPAY_EXACT legs: a 100 000 so'm debt reads "Paid 100 000 / Remaining 100 000" |
| 8 | `Features/Debts/CreateDebtSections.swift:242` | The group create form calls the people who will OWE money "Lenders"/"Кредиторы"/"Kreditorlar", contradicting the direction line three rows below it |
| 9 | `Features/Expenses/ExpenseDetailView.swift:190` | A bundled expense's detail screen claims "Nothing unpaid for you" with a finished checkmark and never mentions the bundle it belongs to |
| 10 | `Features/Expenses/ExpenseDetailView.swift:60` | Rejecting an expense — irreversible — fires immediately with no confirmation, unlike the identical debt action |
| 11 | `Features/Bundles/BundleDetailSections.swift:30` | A failed bundle-obligations fetch is completely silent and leaves the payer told there is nothing to pay |
| 12 | `Features/Pairs/PairChatView.swift:642` | The pinned hero counts every history row as an "open item", so a fully settled pair reads "Everything is settled — 50 open items" |
| 13 | `Features/Pairs/PairChatSections.swift:745` | A draft pair debt shows NO amount at all in the chat — the number the user was forced to type disappears |
| 14 | `Features/Profile/ContactsViewSections.swift:463` | "Invite a friend" mints a dead link and offers a Share button, while the same screen's accept path admits invite codes don't work |
| 15 | `Features/ContactPhoneNormalization.swift:89` | Device-contact sync is silently truncated at 500 numbers, then reports "Your contacts are up to date" |
| 16 | `Features/Home/BalanceListViewModel.swift:17` | The Receive/Pay list silently truncates at 100 rows and understates its own total, contradicting the Home tile one tap earlier |
| 17 | `Features/Home/HomeViewModel.swift:311` | When one of the two balance directions fails to load, Home renders half a ledger as if it were complete |
| 18 | `Features/Home/HomeView.swift:139` | Home's "Needs your action" inbox can never appear for the person it exists for |
| 19 | `Features/Auth/AuthViews.swift:126` | Welcome screen: the passport/face-scan disclosure and the Privacy policy link are drawn in onPrimary ink outside the primary card, making them invisible in both light and dark mode |
| 20 | `Features/Auth/AuthVerifyOTPView.swift:280` | Every MyID SDK failure is rendered as the generic 'Something went wrong. Check your connection' because the bridge error is not an APIError |
| 21 | `Features/Auth/AuthVerifyOTPView.swift:280` | Every MyID SDK failure is laundered through a resolver that cannot see it, replacing 7 hand-written localized sentences with "Check your connection" at the app's mandatory identity gate |
| 22 | `Features/Pairs/CreatePairDebtView.swift:472` | The pair-debt amount field is the only money input in the app with no `MoneyInput.normalizedForDisplay` pass |
| 23 | `Features/Pairs/PairChatSections.swift:985` | Raw backend tokens are rendered to the user as Title-Cased English via `.replacingOccurrences(of: "_", with: " ").capitalized` |
| 24 | `Core/PushNotificationManager.swift:980` | Server-supplied push text is passed through verbatim, and the "is this generic filler?" guard can only recognize the filler in English |


## How to run the fix wave

Partition by **file ownership** — no file in two packets. The packet split that was prepared:

| Packet | Files |
|---|---|
| errors | `Core/ErrorMessageResolver.swift`, `Features/Auth/AuthVerifyOTPView.swift` |
| projection | `Core/ObligationProjectionSupport.swift` |
| debtdir | `Features/Debts/DebtDetailSupport.swift`, `Features/Debts/CreateDebtSections.swift`, `Features/Pairs/PairChatSections.swift` |
| home | `Features/Home/BalanceListViewModel.swift`, `HomeViewModel.swift`, `HomeView.swift` |
| groups | `Features/Groups/GroupDetailChatSections.swift`, `GroupDetailChatView.swift`, `AddMembersView.swift` |
| activity | `Features/Activity/ActivityViewSupport.swift`, `ActivityView.swift` |
| expenses | `Features/Expenses/ExpenseDetailView.swift`, `Features/Bundles/BundleDetailSections.swift` |
| pairs | `Features/Pairs/PairChatView.swift`, `CreatePairDebtView.swift` |
| profile | `Features/Profile/ContactsViewSections.swift`, `Features/ContactPhoneNormalization.swift`, `Core/PushNotificationManager.swift` |
| auth | `Features/Auth/AuthViews.swift` |

**Hard rules — each of these was learned from a real bug:**

1. **File ownership is absolute.** If a fix needs a file the packet does not own, report it, do not edit it.
2. **No agent edits `Resources/*.lproj/Localizable.strings`.** Agents *return* keys with en/ru/uz values;
   one serialized pass applies them. Concurrent edits to the same three files clobber each other.
3. **No new `.swift` files.** `project.pbxproj` lists sources explicitly (objectVersion 77, no
   synchronized groups), so a new file silently never compiles. Put new types in existing files.
4. **Grep every call site before changing a shared symbol's meaning**, and never shadow a property you
   also write to. Two past bugs survived a green build and green tests this way.
5. **Always run an adversarial review over the combined diff.** It caught all three previous escapes.

## Traps

- **`CODE_SIGNING_ALLOWED=NO` makes the test run exit 65 with ZERO tests executed.** It leaves
  `MyIdSDK.framework` unsigned, dyld refuses it, and the app aborts before the XCTest harness connects.
  Build *with* signing; simulator builds sign ad-hoc with no team.
- **A pipe eats the exit code.** `xcodebuild … | tail` reports *tail's* status. Capture `$?` first, or
  assert on the literal `** TEST SUCCEEDED **`.
- **Assert on `Executed N tests, with 0 failures`,** not a per-test grep: the line is
  `Test Case '-[…]' passed` with a quote *after* the `]`, which an obvious pattern misses and silently
  reports 0.
- **SourceKit lies constantly** here (`Cannot find type 'AppState'`, `No such module 'UIKit'`). Trust
  `xcodebuild` only.
- **A failed workflow can still have mutated the tree.** The fix wave died on a session limit with 0
  agents completing, yet one had already written `PairUserInfoView.swift`. `git status` after every run.
- **Never `git add -A`** — a second session has committed into this repo concurrently before.
- **`MeBalanceItem.asObligation` adds +500_000_000 to every *receive* id.** Sorting the merged feed on
  `obligation.id` blocks all receivables above all payables. Sort on the raw `item.obligationId`.
- **Localization invariant:** en and uz must stay **key-for-key identical** (1395 each). ru's gap is
  `ui_state_*` DEBUG keys **plus exactly 5 section headers** — check with
  `comm -23 <(...) <(...) | grep -vc '"ui_state_'`, which must stay at 5.
- **Status-tier error copy must be true on every screen.** Reusing `error_code_resource_gone` for any
  code-less 404 put "This item is no longer available. Refresh to see the latest." under the phone field
  on the sign-in screen. If a status has no context-free sentence, fall through to the generic one.

## Build & test

```
xcodebuild test -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs \
  -destination "id=<booted-udid>" -parallel-testing-enabled NO
```

Name the simulator by **UDID**; `name=iPhone 16 Pro` can fail to match even when booted. If it wedges
with `Failed to clone device … stuck in creation state`: `xcrun simctl delete unavailable`,
`pkill -9 -f CoreSimulatorService`, re-run.

Screens can be rendered without signing in via the DEBUG catalog (97 routes):
`xcrun simctl launch <udid> uz.qarz-qrus.in -ui-state-debug <route>` — e.g. `home-default`,
`activity-default`, `chat-thread`, `bundle-detail-default`.

## Commits

One-line imperative subject in the owner's voice. No body, no attribution, no Co-Authored-By.
