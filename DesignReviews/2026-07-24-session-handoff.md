# Session handoff — UI/UX audit remediation (2026-07-24)

Paste-ready context for the next working session on Qarz-Qurs design work.

## Where things stand

- **Branch**: `main`, clean tree. The design work is seven commits, `5581921..2b51215`:
  measurement, wave 0 (core), wave 1 (features), wave 2 (remnants), two doc passes, and
  waves 3+4 (the final sweep). **Not pushed** — pushing is the owner's call.
- **`stash@{0}`** still holds the unrelated main-branch WIP from the 2026-07-23 code audit
  (APIClient/AppLockManager/TokenManager/MoneyChatPaymentSupport). Do not drop it.
- **Verification**: build green and **74/74 tests** at every commit
  (iPhone 17 Pro `E61381E0-07B5-4D1E-8C96-F8F6878DE11A`, `-derivedDataPath build/audit-derived`).
- **Audit report**: `DesignReviews/2026-07-24-apple-designer-ui-ux-audit.md` — two remediation
  logs at the top, all 566 findings stamped in Appendix A.
- Machine-readable: `DesignReviews/2026-07-24-audit-findings.json` — carries `measuredStatus`,
  `measuredNote`, `fixEffort` and `fixHint` per finding. It lives here rather than under
  `DesignScreenshots/` because that whole directory is git-ignored.
- Screenshot catalogs (git-ignored, regenerate as needed):
  `DesignScreenshots/2026-07-24-final-light` / `-dark`, 97 states each.

## The ledger — all 566 findings now carry a verified stamp

| Tier | Fixed | Partial | Open | Not a defect | Total |
|---|---:|---:|---:|---:|---:|
| Blocker + High | 124 | 11 | 0 | — | 135 |
| Medium | 265 | 0 | 0 | 6 | 271 |
| Low | 113 | 0 | 0 | 0 | 113 |
| Polish | 47 | 0 | 0 | 0 | 47 |
| **All** | **549** | **11** | **0** | **6** | **566** |

The medium/low/polish tier went from **81 fixed to 425 fixed** in this session — nothing in it
is left open. The 11 remaining partials are all in the blocker/high tier and are scope-reduced
remainders documented per entry in Appendix A.

## What the previous handoff got wrong (don't repeat it)

It assumed the medium/low/polish tier was "certainly" mostly fixed as collateral. Measured, it
was **19% fixed**. The lesson is the one that keeps paying: *stamp before you assume*. A
107-agent measurement pass with an adversarial re-check of every "fixed" claim cost far less
than the wasted work of trusting the guess — and the skeptic pass alone overturned 16 verdicts,
almost all "fixed with an unfixed sibling call site".

## The pattern that worked (five times now, zero merge conflicts)

One agent per feature directory with **strictly disjoint file ownership**. Agents never touch
`Resources/`, `Core/`, `Models/`, `App/`, the `.xcodeproj`, or another agent's directory.
New user-facing text is returned as structured data (`key` + en/ru/uz) and merged centrally
afterwards, then `plutil -lint`. Wave 1 changed 88 files across 12 concurrent agents and built
green on the first try.

Two refinements worth keeping:
1. **Sequence core before features.** Wave 0 lands the shared primitives; the feature wave then
   adopts them. 69 of 314 feature findings needed a Core symbol that did not exist yet.
2. **Route the remnants by owner, not by origin.** Agents reliably report "I fixed my half, the
   rest is in *that* file". Wave 2 re-packeted those remnants to whoever owns the offending file
   and closed 34 more; wave 4 did the same again and closed 26.
3. **Credit the code, not the bookkeeping.** The ledger only counted a fix when a wave agent
   reported one, so everything done centrally — `Resources/`, the `.stringsdict`, the project
   file — looked outstanding. Wave 3 re-verified against the code and moved 22 findings without
   writing a line. Re-measure before you plan more work.

## Conventions in force (reuse, don't reinvent)

- Failure: `viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage` → `.alert("action_failed_title", …)`; never dismiss on failure.
- Empty vs error: never co-render; show "couldn't be loaded" + `"retry".localized`.
- Haptics at the mutation resolution point: `AppHaptics.success()/.error()/.warning()`.
- Dynamic Type text styles only; tap targets ≥44pt.
- Dates via `AppDateFormat`; wire format stays `en_US_POSIX yyyy-MM-dd`.
- New strings go to **all three** catalogs and must pass `plutil -lint`.
- **Plurals go in `Localizable.stringsdict`**, never a hand-rolled `count == 1` ternary and never
  by injecting a separately-pluralized noun — that cannot agree in Russian.

### Primitives (Core/DesignSystem.swift, Core/Extensions.swift)

`AppAvatar` · `AppSectionHeader` (`.screen` / `.eyebrow`) · `AppErrorBanner` · `AppEmptyState` ·
`AppRowSeparator` · `AppListCard` · `AppStatusPill` · `AppHaptics` · `AppMotion` ·
`AppSpacing.screenGutter` + `.appScreenGutter()` · `AppHairline.width(for:)` ·
`AppColors` (incl. `surfaceInset`, `avatarFill`, Increase-Contrast aware) ·
`.buttonStyle(.appPrimary(isLoading:))` / `.appPress` · `MoneyCodec` · `AppDateFormat` · `AppDueDateField`.

## What is actually left

Nothing in the medium/low/polish tier. What remains is not code work:

1. **A physical-device pass** — see `DesignReviews/2026-07-24-device-check.md`. The app is
   already installed on *Jakhongir Nematov's iPhone*. Four Appendix C findings are explicitly
   unresolvable without a device, and the launch-timing, haptic, Increase-Contrast and
   Reduce-Motion changes need real hardware to judge.
2. **Two owner design calls**, deliberately not guessed: whether Create Group becomes a sheet
   like every other create flow (M098), and how far the empty Home should go in offering
   first-run CTAs (M195).
3. **Vendor-limited, documented not fixed** — the MyID SDK's `MyIdAppearance` exposes only
   accent/button/outline colours, so its capture sheet stays white in dark mode (M211; verified
   against the linked `.swiftinterface`). Mitigated with a "Stop waiting" escape after 20s.
4. **One rig-timing artifact** — the MyID readiness pair is captured at different moments in
   light vs dark (P039); the fix is a per-route delay in `Scripts/capture_ui_state_screenshots.py`.
5. **The 11 blocker/high partials** — scope-reduced remainders, each with a note in Appendix A.
   The meaningful ones: app lock still locks the whole app rather than authenticating inline,
   and PayFlow pending rows name the counterparty only for fixed-target flows because the API
   does not return payer/receiver names for generic pay-all.

## Tooling cheatsheet

```bash
# build + tests, with a trustworthy exit status (a bare pipe to `tail` masks xcodebuild's rc)
xcodebuild -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs -configuration Debug \
  -destination 'platform=iOS Simulator,id=E61381E0-07B5-4D1E-8C96-F8F6878DE11A' \
  -derivedDataPath build/audit-derived test
```

```bash
python3 Scripts/capture_ui_state_screenshots.py --appearance light --output-dir DesignScreenshots/<date>-light
```

**Host gotcha that will bite you.** Large agent fan-outs drive this Mac into memory pressure
(load average hit 180 with 112 MB free), and CoreSimulator's XPC services then die with
`Mach error -308 (ipc/mig) server died` or `Timed out trying to boot simulator`. That is *not* a
code failure. Prove it the cheap way: `git stash` your changes and re-run the known-green
baseline — if it fails too, it is the machine. Then `xcrun simctl shutdown all`, wait for load to
drop, and `xcrun simctl bootstatus <udid> -b` before re-running.

Rig artifacts (do not re-report as bugs): debug routes render without the tab shell; the
simulator hardware keyboard hides the software keyboard in `-keyboard` captures; auth error
fixtures self-wipe via `syncPhoneText`; "Payment / Review" titles are catalog showcase titles;
ru's "missing" keys are debug-only `ui_state_*` strings — user-facing ru parity is complete and
en/uz are at exact key parity.
