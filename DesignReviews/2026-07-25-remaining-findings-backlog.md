# Remaining findings backlog (2026-07-25)

> **Status after the adaptation branch (`native-uiux-adaptation`).** Since this backlog was first written, the
> copy sweep (A), the Home "Needs your action" inbox (B2), the in-chat instrument-menu collapse (B4) and the
> `ProfileView`→native `Form` rebuild (part of B5) have all **shipped** — see the struck-through items below.
> A separate concurrent session is implementing the **debt-direction** fix (C), so it is no longer unowned.
> Everything still listed as open needs either a product decision, a backend change, or a structural refactor
> that wants review — none of it is mechanical polish.

Result of the "handle every finding" pass over the 338 audit findings (UI + product + craft):

- **106 applied** this pass (on top of Waves 1–2), **79 confirmed already done**, **76 documented here** —
  every finding is now either shipped or has an owner + reason.
- Build green, tests green.

The 76 documented items were **deliberately not auto-applied** because each changes money/legal/backend behavior,
restructures navigation/IA, or is a product-terminology choice. They are grouped below by what unblocks them.
None are "forgotten" — they need a decision or a backend change, not a mechanical edit.

---

## A. Copy / terminology — **FIRST PASS DONE** (`7ce47ec`)

The plain-language sweep landed in en/ru/uz for the highest-traffic jargon: **obligation→debt / долг / qarz**,
**Open→Unpaid / Не оплачено / Toʻlanmagan**, **"Your Position"→"Your share" / «Ваша доля» / "Sizning ulushingiz"**,
plus the sentence copy in the activity header/empty/loading states. Placeholders were preserved; the
debt-direction and legal/contract strings were deliberately left untouched.

Still needing a product wording decision (unchanged below): the **Consolidation / Expense Bundle / Borrow-request**
naming, and the borrow-request state taxonomy.

### Original glossary (remaining items in bold)

The product audit's #1 finding: internal modeling vocabulary leaks to the surface. Recommended plain words
(apply the chosen column across en/ru/uz; **do not** touch the debt-direction strings — see the separate
`2026-07-25-debt-direction-mismatch.md`):

| Surface term (keys) | Recommended plain word |
|---|---|
| `obligation(s)` in sentences (`activity_header_subtitle`, `no_activity_desc`, `loading_obligations`, `latest_obligations`) | *debts* / *activity* |
| `label_obligation`, `section_obligations`, `obligations` | *Debt* / *Debts* / "Who owes what" |
| `label_consolidation` / `title_consolidate_obligations` / "Combine What You Owe" | one name — *Combined debt* (unify menu ↔ screen ↔ history) |
| `obligation_type_bundle` / `menu_new_bundle` ("Expense Bundle") | *Combined bill* |
| `section_your_position` ("Your Position") | *Your share* / *What you owe* |
| `obligation_status_open` ("Open") | *Unpaid* |
| Borrow-request status/disbursement taxonomy (`borrow_status_*`, `borrow_action_*`) | 3 human states: *Requested → Cash given → Received/Disputed* |

Also needs **new** keys (blocking a couple of applied-elsewhere context menus): `action_copy_number`, `action_call`,
`chat_mute` — for the phone-row Call/Copy menu (Pairs, Auth) and the conversation-row mute menu.

## B. iOS-only IA / structural (no backend needed, but they change navigation/behavior — want your review)

Ready to implement on your go, one at a time with screenshot verification:

1. ~~**Group "Settle up" / Balances view**~~ — **VERIFIED BACKEND-BLOCKED (moved to C):** `GroupMember`
   (`Models/Group.swift:102`) carries only userId/name/role/status — no per-member balance. Only the *current
   user's* net is in the payload (already rendered by `GroupDetailSupport`). A group-wide "who owes whom" view
   needs a new per-member-balances endpoint. → see C.
2. ~~**Home "Needs your action" inbox**~~ — **DONE** (`a72c036`): pending cash confirmations now pin as a counted
   "Needs your action" section ABOVE the hero with a reduce-motion-gated slide, and disappear when empty. Incoming
   debt/expense acceptances are NOT included — that needs an "awaiting my acceptance" query that does not exist yet.
   Original text: pin pending cash confirmations + incoming acceptances at the top of Home
   (they exist as `pendingCashPaymentRequestCount`); demote the triplicated count.
3. **Home vs Chats role split** — Home = net position; Chats = the only per-relationship list (segmented
   All/They-owe/You-owe, `.searchable`); delete the duplicate `BalanceListView`.
4. ~~**Collapse the in-chat instrument menu**~~ — **DONE** (`a72c036`): the add menu now leads with the one everyday
   act per thread (record a debt in a 1:1, a shared cost in a group) and nests the specialist instruments behind a
   single "More ways to record…" row. Same actions/handlers; only the menu shape changed. Device-verified.
   Still open from the original finding: making the create form itself *amount-first*.
5. **Native structural rebuilds** — `ProfileView` **DONE** (`7ce47ec`, rebuilt as an inset-grouped `List` with native
   Sections/Picker/Toggle rows and role-based logout/delete; screenshot-verified). Still open:
   `PairUserInfoView`→`List`;
   `CreatePairDebtView`/`CreateDebtView`→SwiftUI `Form`; Activity/BalanceList `LazyVStack`→`List` (unlocks
   `.swipeActions`, but re-does the onAppear pagination — do carefully).
6. **Native detail sheets** for transient tasks now pushed (PairUserInfo, consolidation detail, group info,
   summary-sheet Pay→pushed PayFlow).
7. **iOS-18 zoom card→detail transitions** — primitives `appZoomSource`/`appZoomDestination` are built and used on
   Home's bento; thread a shared `@Namespace` through the chat bubble → detail navigations to extend it.

## C. Backend- / legal- / money-logic-coupled (must NOT be changed in an iOS-only pass)

Document + coordinate with backend/product; do not force in iOS:

- **Remove draft→finalize second commit** (create = commit) — commit semantics, backend.
- **Defer MyID KYC** out of onboarding to a just-in-time gate — legal + backend (token is issued only after the scan).
- **Debt direction** — see `2026-07-25-debt-direction-mismatch.md`.
- **Remove the debt Mode picker / default REPAY_EXACT** — money settlement logic.
- **PayFlow: drop the Type taxonomy; hide currency unless it differs** — pay-target + FX logic.
- **Auto-finalize a bundle's draft expenses on bundle finalize** — commit state machine + `BundleFinalizeRule`.
- **Remove standalone "New Bundle"** → multi-select "Combine into one bill" — eligibility rework.
- **Group "Settle up" / Balances view** — needs a per-member-balances endpoint (`GroupMember` has no balance
  field today; only the current user's net ships). Once the payload carries every member's net, the iOS view is
  small: a `List` section of signed balance rows + a "Settle up" button into PayFlow.
- **Group member remove**, **conversation mute / mark-read** — no API exists yet.
- **Birth-date `DatePicker`**, **verbatim name storage** — feed the MyID/updateName pipeline (backend payload).

---

## Recommended sequence
1. Product signs off the **copy glossary (A)** → one `.strings` sweep (fast, high-impact, low-risk).
2. Implement **B1–B4** (group settle-up, Home inbox, Home/Chats split, instrument collapse) — the biggest
   product-simplification wins, iOS-only, verifiable.
3. **B5–B7** structural rebuilds + transitions.
4. Backend/product tackle **C** on their side; adjust the iOS surface after each is decided.
