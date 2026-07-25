# Final verification of the Apple-native adaptation (2026-07-25)

A 6-dimension adversarial review (availability gating · glass placement & safe area · text-layout regressions ·
accessibility & Reduce Motion · localization integrity · behavioural regressions) ran over the
`native-uiux-adaptation` branch, then every candidate was independently re-checked by a verifier told to *refute* it.

**19 candidates → 16 confirmed → 12 fixed here, 4 left to their owner (below).**
Build green, tests green after the fixes.

## Fixed

| # | Sev | What was wrong |
|---|-----|----------------|
| 1 | med | **`receipt.fill` is an iOS 18.2 symbol** (verified against `CoreGlyphs`' `name_availability.plist`) but the deployment target is 16.0 — it rendered as an *empty tile* on iOS 16.0–18.1 in the expense row and the detail hero. Swapped to `cart.fill` (iOS 13), which the chat add-menus already use for the expense concept, so expenses now carry one glyph everywhere. Symbol names are runtime-resolved, so the compiler could never catch this. |
| 2 | high | **`MoneyInput.sanitize` promoted fraction digits to integers on zero-decimal currencies.** For UZS/JPY/KRW/VND the separator was skipped without setting `separatorSeen`, so `"12.34"` became **`1234`** — a hundredfold overstatement — directly contradicting the function's own doc comment ("any decimal separator and the digits behind it are dropped"). Now the separator is remembered even when not emitted, and trailing digits are dropped. |
| 3 | low | The **chat composer** still used the *proportional* fade that the two sibling bars had been fixed to drop; over a frame extended under the home indicator its 0.4 stop left the Add/Pay pills sitting in the see-through zone. Now the same fixed lead-in over a solid fill. |
| 4 | low | The new fixed fade is painted **outside** the bar's frame (over the scroll view) and could swallow taps meant for the card beneath it — `allowsHitTesting(false)` on the gradient only. |
| 5 | med | `ExpenseRow`'s amount had **no `lineLimit`/`minimumScaleFactor`** while the title column held `layoutPriority(1)`, so a long total could char-stack vertically. |
| 6 | med | `AppSelectionGlyph` used a **frozen 22pt** size — it no longer grew with Dynamic Type after the call sites moved off text-style fonts. Now `@ScaledMetric`. |
| 7 | med | The Profile account hero, moved into a `List`, was still a `NavigationLink` — the system added a **disclosure chevron on top of the pencil**. Now a state-driven `navigationDestination`. |
| 8 | med | PayFlow stage transitions became full-width horizontal slides with **no Reduce Motion gate**; they now cross-fade when it is on. |
| 9 | low | Several one-shot `symbolEffect(.bounce)` helpers were **ungated for Reduce Motion**. All now route through one shared `appSymbolBounce`, which gates both availability and Reduce Motion. |
| 10 | low | The contacts-sync glyph ran a **repeating** rotation for the whole sync with no Reduce Motion gate (a WCAG 2.3.3 concern) — now suppressed when the setting is on. |
| 11 | low | `.buttonStyle(.glass)` on the Activity export button — it lives in a navigation-bar `ToolbarItem`, which on iOS 26 **already renders on Liquid Glass**, so this stacked a second glass capsule inside the bar's own. Removed. |
| 12 | low | The jargon sweep renamed the obligation status to "Unpaid" but not the **Activity filter chip** that selects that exact status, so one screen showed both words. The chip now shares the status key, as `.settled` already did. Also normalised three Uzbek okina characters (U+2018 → U+02BB) to match the other 467 values. |

## NOT fixed — owned by the concurrent session

A second session was committing to this branch in parallel (33-persona audit remediation: debt-direction pickers,
text-scale, mute/archive, contacts invite). These four confirmed findings sit inside **its** in-flight features, so
changing them here risked clobbering work mid-flight:

- **`ErrorMessageResolver.readableServerMessage` now swallows unmapped server messages.** Previously an unknown
  server message passed through after its trailing `[code]` suffix was stripped; now every unmapped message is
  replaced by generic fallback copy, so backend-specific explanations never reach the user. *(Note the known trap
  here: stripping `[code]` **before** matching breaks two tests — strip only on passthrough.)*
- **Muted-conversation VoiceOver label uses an imperative action string as a state** — a muted row announces
  "Mute notifications" as though it were a status. Needs a state-shaped key (e.g. `chats_muted_indicator`) in all
  three catalogs.
- **Per-contact invite affordances ignore their contact** — the context-menu / swipe "invite" on an
  already-registered friend row opens an empty invite sheet. Inviting an existing user is meaningless; the
  affordance should be removed from those rows (keep the section-level invite).
- Anything touching **debt direction** — see `2026-07-25-debt-direction-mismatch.md`; that fix is owned there.
