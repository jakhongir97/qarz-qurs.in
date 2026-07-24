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

Of the 135 blocker/high findings in the audit report's Appendix A (after three fix waves, 39 commits `11c29f9..93e6d35`): **124 fixed, 11 partial, 0 open** — each entry there now carries a ✅/🟡/⭕ status line with a one-sentence code-level note. Read the ⭕ notes before picking work; they name the exact file/line still at fault.

## Scope truth: only the blocker/high tier was worked

The report holds **566 findings**: 2 blocker, 133 high, 271 medium, 113 low, 47 polish. Only the **135 blocker+high** carry verified status stamps (124 fixed / 11 partial / 0 open). The **431 medium/low/polish findings were never verified or systematically worked** — many are certainly fixed as collateral from the Dynamic Type sweep, the component consolidation, and the locale/copy passes, but nobody measured which. Measuring them is the single highest-value next task; re-run the stamp workflow over that tier before assuming anything about it.

## What remains

Nothing is open. The 11 partials in Appendix A are scope-reduced remainders, each with a code-level note — the meaningful ones:

1. **Home/Activity obligation rows** are now pixel-identical but still two copies; extracting one shared `ObligationRow` into DesignSystem is the last consolidation step.
2. **App lock** still defaults on and locks the whole app when enabled (the escape hatch and capability gate landed); inline authentication would be the real fix.
3. **PayFlow pending rows** name the counterparty only for fixed-target flows — generic pay-all requests need the API to return payer/receiver names.
4. **Bundle obligations fetch failure** sets an error the loaded detail view never renders (the section just disappears).
5. **Unmapped server text** still passes through verbatim (machine codes and transport diction are now stripped/mapped).

Then the medium/low backlog: `.stringsdict` plurals, remaining copy-voice passes, dark-mode elevation refinements.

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
