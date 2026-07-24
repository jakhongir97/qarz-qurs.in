# Physical-device check — Qarz-Qurs (2026-07-24)

Everything in the remediation was verified by build + 74 unit tests + simulator screenshots.
These are the checks a simulator **cannot** settle. The app is already installed on
*Jakhongir Nematov's iPhone* (iPhone 15 Pro, iOS 26.5) as `uz.qarz-qrus.in`.

To reinstall after a change:

```bash
xcodebuild -project Qarz-Qurs.xcodeproj -scheme Qarz-Qurs -configuration Debug -destination 'platform=iOS,id=00008130-001A00E80C41001C' -derivedDataPath build/device-derived -allowProvisioningUpdates build
```

```bash
xcrun devicectl device install app --device E309A61D-4649-57F6-AA3B-8C9B3D113ECE build/device-derived/Build/Products/Debug-iphoneos/Qarz-Qurs.app
```

Note the two different identifiers: `xcodebuild` wants the hardware UDID
(`00008130-…`), `devicectl` wants its own UUID (`E309A61D-…`).

---

## A. Appendix C — the four findings only a device can resolve

These were flagged as *suspected* screenshot-harness artifacts. Each is either a real bug or
rig noise, and the answer changes whether we do more work.

| # | What to do | Real bug if… | Rig artifact if… |
|---|---|---|---|
| A1 | Open a pair chat, then a group chat. Look at the top edge behind the nav title while scrolling. | Content ghosts/collides with the nav title, or the transparent header shows a hard seam | Scroll-under is clean; the blur resolves normally |
| A2 | Same screens — look for faint "Review" text or a gray bar bleeding above the back chevron. | Any ghost content is visible | Nothing bleeds through |
| A3 | Run a real payment through to its outcome. | The hero eyebrow stays stuck on "REVIEW" after success/failure is known | The eyebrow updates to the outcome |
| A4 | Same payment — check the mid-card "Preview" heading after the outcome. | "Preview" persists once the result is in | It is replaced by the result |

## B. Things that were changed and need a *feel* check

| # | What changed | What to check |
|---|---|---|
| B1 | Launch animation cut from ~2.0s to ~0.9s; tap-to-skip added | Cold-launch a few times. Does it feel quick rather than ceremonial? Does tapping during it jump straight to the app without a visual snap-back? |
| B2 | Three decorative launch haptics **deleted** | Cold launch should be silent to the hand. If you still feel a buzz on open, something survived. |
| B3 | Face ID no longer waits for the animation | With app lock on, the Face ID prompt should appear *while* the animation plays, not after it. |
| B4 | Warmed dark ramp + real elevation step | In dark mode, cards should sit visibly above the page, and the whole thing should read warm-near-black, not blue-black. Check Home, a chat thread, and any create form. |
| B5 | `AppColors.error` moved off `systemRed` | An error banner in **light** mode should read comfortably, not glare. |
| B6 | Uzbek orthography → okina | Switch to Uzbek. Amounts should read `soʻm` (turned comma), and body copy `boʻlmadi`, `maʼlumot`. Nothing should show a straight `'`. |
| B7 | Russian plurals via `.stringsdict` | Switch to Russian, open a group with 1 / 2 / 5 expenses. Should read `1 расход`, `2 расхода`, `5 расходов` — never `1 расходы`. |

## C. Accessibility — simulator can't fully model these

| # | Setting | Where | Expected |
|---|---|---|---|
| C1 | Settings → Accessibility → Display & Text Size → **Increase Contrast** | Any list screen | Borders and secondary text visibly strengthen. Before this pass they did nothing at all. |
| C2 | **Reduce Motion** | Launch, Activity filter switch, chat transitions | No slide/scale; cross-fades only. |
| C3 | **Larger Text** at the top 2–3 accessibility sizes | Create Debt, Create Expense, Home hero, Activity rows | Nothing clips or truncates mid-word; amount fields still legible. |
| C4 | **VoiceOver** | Activity rows, OTP entry, member pickers | Each row is one stop, not five fragments; the OTP field is a single labelled+valued element; selected rows announce as selected. |
| C5 | Tap targets | Activity "Pay now", consolidation Reject/Accept, lock-screen "Log out" | All comfortably hittable — these were raised to ≥44pt. |

## D. Known-limited — confirm, don't chase

| # | Item | Status |
|---|---|---|
| D1 | MyID capture sheet is white in dark mode (**M211**) | Vendor-limited. `MyIdAppearance` in SDK 3.1.3 exposes only accent/button/outline colours — verified against the linked `.swiftinterface`. Confirm it still looks acceptable; the fix needs a vendor SDK update. |
| D2 | MyID "Stop waiting" escape (**M212**) | New. Start MyID, then let it hang ~20s without the sheet appearing. A "Stop waiting" control should appear and hand the screen back with a Retry. |

---

## Two decisions that are yours, not the code's

1. **M098** — Create Group is a *push* while every other create flow is a *sheet*. Making it a
   sheet is a small change; whether it should be is a product call.
2. **M195** — how far the empty Home should go in offering first-run CTAs ("record your first
   debt", "start a chat") versus staying quiet.

Tell me either answer and I'll implement it.
