# Qarz-Qurs — Apple-Native Adaptation Plan (2026-07-25)

Goal (user brief): audit the UI/UX deeper and **adapt the app toward best-in-class Apple-native feel** —
more sheets, advanced Liquid Glass, proper context menus, animated transitions, a simpler & more
readable chat, and bringing under-touched secondary detail views up to par. Overriding steer:
**understand what the app actually does and make it simpler for users using proper native elements**,
and **treat "native" as including the minor details done in an advanced way** (the craft layer).

Constraints locked with the user:
- **Liquid Glass is iOS 26 only.** Gate `.glassEffect` behind `#available(iOS 26, *)`; below 26 just keep
  the existing opaque surface. Do **not** invest in a Material fake for older OSes.
- Keep the deployment target at iOS 16 (all users retained).
- Keep the restrained **warm-monochrome** aesthetic. This is refinement, not redecoration.

This plan synthesizes three parallel audit passes (raw results archived in the session task outputs):
1. **UI-pattern audit** — 12 areas × 6 vectors, 145 findings → 6 shared primitives + 4 waves.
2. **Product-simplification pass** — 6 journey/IA readers → product model, IA, jargon glossary, 20 ranked simplifications.
3. **Craft micro-detail punch-list** — 10 categories, 144 findings → 9 systemic patterns + quick wins.

---

## 1. What the app actually is (the mental model to teach)

Qarz-Qurs is a **shared ledger for informal money between people you already know** — no bank rails, just a
running tally two people (or a group) both trust. **Each person or group you deal with is one "money chat."**
The chat header always states the single balance you can settle ("they owe you" / "you owe them" / "settled").
Home just sums every chat into one number and surfaces anything **waiting on you**. Inside a chat you only ever
do two things: **record what someone owes**, or **pay / settle up**. Everything else — splitting, combining,
currency, acceptance — is a detail the app should fill in, not a product the user must choose up front.

The app is genuinely good; the chat metaphor makes the headline balance readable. The problem is that a layer of
**internal modeling vocabulary leaks onto the surface** — obligation, consolidation, bundle, draft/finalize,
collect-only vs repay-exact, disbursement states — and the app never propagated its own best patterns
(it ships `numericText` on exactly one number, one `contextMenu`, zero glass, zero swipe actions).

---

## 2. The leverage layer — shared primitives in `Core/DesignSystem.swift`

The single biggest lever: ~90% of the "native + crafted" feel comes from a small set of shared components that
propagate app-wide in one line each. Build these first.

| Primitive | Purpose |
|---|---|
| `appGlassBar()` | Real `.glassEffect` (iOS 26) for the ~24 floating-chrome surfaces (chat composers, pinned CTA/action bars, FABs, filter bars). Plain existing surface below 26. Repurposes the misnamed `LiquidCardModifier`. |
| `appSheetChrome(detents:showsDrag:)` | One modifier applying `presentationDetents` + `dragIndicator` + `presentationBackground` + `presentationCornerRadius` + `presentationContentInteraction`. Routes all 26 sheets. |
| `AppMoneyText` / `.numericMoney()` | Monospaced rolling money counter: `.monospacedDigit()` + `.contentTransition(.numericText())` + reduceMotion-gated animation. The app proves this stack once (Home total) and hard-cuts every other figure. Retrofit onto 60+ money sites. |
| `appMoneyContextMenu(...)` | Shared long-press vocabulary (Pay / View details / Copy amount / Share / destructive) with a lift `preview:`. The app has exactly one `contextMenu` today. |
| `AppList` | List-based sibling of the VStack `AppListCard`, unlocking `.swipeActions` (structurally impossible today → 0 app-wide). For actionable collections (debts, pairs, expenses, activity, contacts). |
| `AppHaptics.selection()` / `.impact(_:)` | Extends the 3-case notification vocabulary so every selection/toggle/filter/tab can tick, wired via `.sensoryFeedback(.selection, trigger:)` (iOS 17) with a fallback. |
| `AppSelectionGlyph` | One checkmark/radio component carrying `.contentTransition(.symbolEffect(.replace))` — unifies 3 hand-rolled selection shapes AND becomes the settle-checkmark morph (the app's signature satisfying moment). |
| `ObligationSourceType.symbolName` + money-direction glyph constants | One glyph per concept. Today debt/expense/bundle/borrow render different symbols on Home vs Activity vs Chat, and "money in" is a down-left arrow on Home but down-right in chat (3 drifted switch statements). |
| `AppEmptyState` → `ContentUnavailableView`-backed | Wrap the from-scratch empty state in `ContentUnavailableView` on iOS 17+ (keep the tinted-circle VStack as the iOS 16 fallback); adopt `.search(text:)` for no-results. Same call signature. |
| `.autoFocus($field)` | Race-free focus helper (Task.yield) replacing six fragile `DispatchQueue.asyncAfter(0.25/0.35)` autofocus delays. |
| `appZoomSource/Destination` | iOS 18 `.navigationTransition(.zoom)` for card→detail continuity (0 matchedGeometry today). |
| Micro-tokens | Disclosure-chevron modifier, eyebrow-tracking token, named amount `minimumScaleFactor` floors, `AppHairline` everywhere — kill per-site drift. |

Plus one mechanical sweep: `ScrollView(showsIndicators:false)` → `.scrollIndicators(.hidden)` + `.scrollBounceBehavior(.basedOnSize)` on ~20 sites, and reduceMotion-gate the 4 looping detail skeletons.

---

## 3. Tier A — native craft + safe simplifications (no backend/legal risk; implement now)

Everything here is presentation-layer only: it changes how things look/feel/read, never money math, commit
semantics, legal gating, or navigation structure.

**A1 — Leverage layer** (Section 2): build every shared primitive + the mechanical sweeps.

**A2 — Chat readability rework** (the "let the audit decide" item — see Section 6):
collapse the 8-row `MoneyChatBubbleCard` to 3–4 rows, one dominant amount, grouped same-sender bubbles,
folded timestamp, glass composer + FAB, context menus on bubbles, `numericText` amounts, insertion transitions.

**A3 — Native money grammar across the ledger:** context menus on every money/person row; all sheets through
`appSheetChrome`; `AppMoneyText` on every balance/total/row-amount/count; `AppSelectionGlyph` on every checklist;
`swipeActions` where collections migrate to `AppList`.

**A4 — Native secondary detail views:** rebuild `ProfileView` settings as a native `Form`/`Section` (deletes ~250 LOC
of hand-rolled rows/separators); rebuild `PairUserInfoView` as an inset-grouped List; move stray inline destructive
actions (cancel draft, delete, logout) into toolbar overflow menus with `role:.destructive` + `.confirmationDialog`.

**A5 — Plain-language & status vocabulary (copy/presentation only):** map the 7 backend statuses to a 3–4 state
display vocabulary ("Waiting for {name}" / "Owing" / "Settled" / muted "Declined") via a computed display enum;
purge leaked "obligation"/"Consolidation"/"Bundle"/"Your Position" surface strings to one plain name per concept
(glossary in Section 5). The enums stay; only rendered copy changes.

**A6 — Progressive disclosure & teaching states (still presentation-layer):** hide split/mode controls on a 1:1
debt (reveal only when participants > 1); hide the currency card unless currencies differ; give Home & empty pair
chats a real teaching empty state (`ContentUnavailableView` + a primary button) instead of a dead-end card.

**A7 — Motion polish (lands last, low-risk):** `symbolEffect(.replace/.bounce)` on status glyphs; insertion
transitions on chat ForEaches; iOS 18 `.navigationTransition(.zoom)` card→detail; the full haptic wiring.

**A8 — Craft micro-details:** the 144-finding punch-list — keyboard/focus/`submitLabel`/`textContentType`,
`scrollDismissesKeyboard`, `symbolRenderingMode(.hierarchical)`, `.continuous` corners, hairline consistency,
amount scale floors, sheet grabbers/detents on the small sheets, and the quick-win list.

---

## 4. Tier B — bigger product / IA / behavior changes (need your decision; some need backend)

These are high-value simplifications the product pass surfaced, but they change **behavior, navigation, or legal
gating** — so they are **not** things I'll do without an explicit yes, and several can't be finished in iOS alone.

- **B1 — "Needs your action" Home inbox.** Pinned top-of-Home section for pending cash confirmations + incoming
  acceptances, with `swipeActions` (Confirm / Dispute). The most time-sensitive action is currently the tail of the
  Activity tab. *(iOS-only; safe-ish but restructures Home.)*
- **B2 — Home vs Chats role split.** Home = one net-position answer; Chats = the only per-relationship list
  (segmented All / They owe you / You owe, `.searchable`); **delete the standalone BalanceList screen.** *(iOS-only; larger.)*
- **B3 — Collapse the in-chat "instrument zoo."** The + menu shows 5–6 money products; reduce to two the user thinks
  in (Owe / Pay) with the rest behind "More ways to record…". *(iOS-only; changes the create entry point.)*
- **B4 — Group balances / "Settle up" view.** Add the group-wide who-owes-whom + Settle-up section. *(iOS-only; new view.)*
- **B5 — Remove the draft→finalize second commit** from the everyday path (create = commit in one step). *(Likely
  backend-coupled; changes commit semantics — needs verification.)*
- **B6 — Defer MyID KYC out of onboarding** to a just-in-time gate before money movement. *(Legal-sensitive +
  backend-coupled: today the auth token is only issued after the scan. Needs product/legal sign-off.)*
- **B7 — Direction toggle for debts** ("I lent / I borrowed" as an explicit choice). See Tier C first.

---

## 5. Jargon → plain language (Tier A5 copy source-of-truth)

obligation → *debt* · Consolidation / "Combine What You Owe" → *Combined debt* · Expense Bundle / New Bundle →
*Combined bill* · Borrow Request → *Ask to borrow cash* · Finalize → *Send* (remove from happy path) ·
Collect Only / Repay Exact → remove (infer) · Equal / Custom Split → *Split: Equally / By amount* ·
Open → *Unpaid* · Approval pending / Partially accepted → *Waiting for {name}* · Active → *Owing* ·
Settled / Closed → *Settled* · Your Position → *Your share* · Participants → *Who's splitting this* ·
disbursement states → *Waiting* · Start/Mark Cash Handover → *I gave the cash* · Dispute Receipt → *I didn't get it*.

---

## 6. The chat rework (what the audit "decided")

Per the readability finding: the money bubble stacks up to 8 near-equal-weight rows and duplicates labels
(type caption + status pill naming one fact). The rework: **establish one dominant datum (the amount, `.title2`
rounded), demote the title to secondary, fold the timestamp into the chip row, drop the redundant type caption
where an icon/badge already encodes it, and group consecutive same-sender bubbles (suppress repeated avatar/name).
Target 3–4 visible rows.** It removes competing weights, not data. This is a focused readability rework of the
existing bubble structure — not a re-architecture of the money-conversation model.

---

## 7. Tier C — flagged correctness item (verify before any change)

**C1 — Debt direction.** The product pass flagged that the create form frames the creator as the borrower while
the backend may hardcode the creator as the creditor (→ wrong balances). Verified so far: the iOS create-debt flow
is *intentionally* a "I borrowed" flow (creator picks "lenders" they owe; copy `debt_direction_borrow`). Whether
that produces a correct record depends on backend `creditor_id`/`debtor_id` semantics. **Do not change money-direction
logic until verified against the backend action.** Treat as a bug investigation, separate from the UI work.

---

## 8. Sequencing

1. **Wave 1** — Leverage layer (Sec. 2) + chat readability rework (A2) + glass on the always-floating composers/FABs.
2. **Wave 2** — Native money grammar (A3) + native detail screens (A4) across Home/Activity/Debts/Expenses/Bundles/Payments/Profile.
3. **Wave 3** — Plain-language/status vocabulary (A5) + progressive disclosure/teaching states (A6) + motion polish (A7).
4. **Wave 4** — Craft micro-detail punch-list (A8) + long-tail secondary detail.
5. Tier B items folded in per the user's scope decision; Tier C verified independently.

Every wave: build green (`xcodebuild`), run the test suite, and capture before/after light+dark screenshots on an
iOS 26 simulator to verify glass/motion. Baseline build is currently green.
