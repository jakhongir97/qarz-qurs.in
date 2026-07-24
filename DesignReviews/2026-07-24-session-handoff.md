# Session handoff — UI/UX audit remediation (2026-07-24)

Paste-ready context for the next working session on Qarz-Qurs design work.

## Where things stand

- **Branch**: `ios-audit-remediation`, 16 commits (`11c29f9..a5bd372`), based on `088cc48` ("fix 33"). **Not pushed.**
- **`stash@{0}`** holds unrelated main-branch WIP (APIClient/AppLockManager/TokenManager/MoneyChatPaymentSupport from the 2026-07-23 code audit). Do not drop it; do not mix it into design commits.
- **Verification**: build green, **74/74 tests** at every commit checkpoint; post-fix screenshot catalogs in `DesignScreenshots/2026-07-24-postfix-light|dark` (git-ignored); dark-mode CTA blocker and Home-hero fixes verified against pixels.
- **Audit report**: `DesignReviews/2026-07-24-apple-designer-ui-ux-audit.md` — remediation log at top, full 566-finding inventory in Appendix A (`[C]` = verified, `[P]` = unverified lead), refuted rig artifacts in Appendix B.
- Machine-readable findings: `DesignScreenshots/2026-07-24-audit-findings.json`.

## What was shipped (16 commits)

All ten fix-first items from the audit, plus three follow-ups:
core primitives (AppHaptics / AppDateFormat / AppDueDateField / `ErrorMessageResolver.fallbackMessage`), dark-mode Start Chat blocker, silent-failure surfaces + destructive confirmations (bundles/groups/contacts/profile/debts), payment success card + outcome haptics, error/empty separation with in-place Retry everywhere, counterparty + direction on money surfaces, VoiceOver fixes (OTP ghost field, selection traits, spoken amounts), date pickers over free-text dates, device-language first launch + locale-aware dates, 157/162 Dynamic Type conversions, **OTP resend cooldown**, **archived-groups read-only state**, **per-person split preview**.

## Conventions established (reuse, don't reinvent)

- Failure surface: `viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage` → `.alert("action_failed_title", …)`; never dismiss on failure.
- Haptics: `AppHaptics.success()/.error()/.warning()` at the mutation resolution point.
- Empty vs error: when items are empty AND a load error exists, render a "…couldn't be loaded" state with `"retry".localized` — never the empty state.
- New strings go to **all three** catalogs (en/ru/uz) and must pass `plutil -lint`.
- Dates: `AppDateFormat.day/date`; wire format stays `en_US_POSIX yyyy-MM-dd`.

## Post-remediation ledger (verified by a 14-agent code pass)

Of the 135 blocker/high findings in the audit report's Appendix A (after the second fix wave, 12 commits `ebd495f..d257154`): **120 fixed, 13 partial, 2 open** — each entry there now carries a ✅/🟡/⭕ status line with a one-sentence code-level note. Read the ⭕ notes before picking work; they name the exact file/line still at fault.

## Next tasks, in order (updated after wave 2)

The wave-2 fleet also shipped the tab badge, welcome screen, chat-row amounts, bubble sender-alignment, consolidation-card cleanup and history reordering — so the old task list is stale. What actually remains:

1. The 2 ⭕ + 13 🟡 in Appendix A (biggest: settled/draft bubbles still shout as loudly as open ones; APIClient's raw "Request failed with status %d"; app-lock still defaults on and lock screen lacks an escape on incapable devices).
2. Component consolidation (shared AppAvatar/section-header/error-banner; delete dead TelegramUI kit).
3. Medium/low backlog: so'm/UZS unification, .stringsdict plurals, copy voice pass, dark-mode elevation.

## Old task list (superseded)

1. **Tab badge for pending cash confirmations** (the receiver currently gets no signal). Sketch: lightweight count on `AppState` (source: the cash-recovery feed `ActivityViewModel.refreshPendingCashPaymentRequests` uses), refreshed on foreground + after cash mutations; `.badge(count)` on the Activity tab in `Features/Main/MainTabView.swift`; clear on confirm/dispute/cancel.
2. **Component consolidation**: one `AppAvatar` (8 hand-rolled variants, 5 initials algorithms), one section-header style (4 variants), one primary-CTA rule (4 styles — `.appPrimary` is the survivor), one error-banner component (5 grammars); then delete the dead `Core/TelegramUI.swift` kit. Verify by recapturing catalogs.
3. **Backlog from Appendix A worth batching next**: so'm/UZS notation unification (route everything through `CurrencyDisplaySupport`), `.stringsdict` plurals (ru/uz rules; "(s)" hacks and "1 open debts"-class bugs), copy voice pass (robotic strings: "Receipt archived and timeline updated", "Cash (offline)", bare FX rate), dark-mode elevation pass (inverse hero loses dominance on near-black ground).

## Tooling cheatsheet

```bash
# build (isolated derived data)
xcodebuild -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs -configuration Debug \
  -destination 'platform=iOS Simulator,id=E61381E0-07B5-4D1E-8C96-F8F6878DE11A' \
  -derivedDataPath build/audit-derived build

# tests (74 expected)
… same, with `test`

# screenshot catalog (97 states; boot sim first, install app from build products)
python3 Scripts/capture_ui_state_screenshots.py --appearance light --output-dir DesignScreenshots/<date>-light
```

Rig gotchas (do not re-report as bugs): debug routes render without the tab shell; simulator hardware-keyboard hides the software keyboard in `-keyboard` captures; auth error fixtures self-wipe via `syncPhoneText` → errors look missing in captures but render in production; "Payment / Review" titles are catalog showcase titles; ru's "missing" keys are debug-only `ui_state_*` strings — user-facing ru parity is complete.
