# App Store rejection 5.1.1(v) — response plan

_2026-08-12 · Submission 3ce8dfee (1.0.0 build 50, reviewed on iPad Air 11" M3) rejected under
Guideline 5.1.1(v): "app requires users to provide personal information not directly relevant to
core functionality — Passport data, Date of birth" · every claim below verified against iOS
`da88462`, wepay `origin/dev` `fe3e05a`, and live prod probes run today · **build 51 is shipped in
`c75f638`, `f3624f2`, `32f82bb` — see §2b for what changed and §4 for what is left**_

## 1 · What actually happened

Apple is right about the build they reviewed — and the fix already exists on main.

- **Build 50 was cut at `bc8393c`**, where onboarding step 3/6 (the passport + DOB form the
  reviewer screenshotted) had **no Skip by design** (the old comment says so verbatim: *"No skip on
  this step… The exit from step 3 stays what it was: start over from the number"*). The only Skip
  lived on step 4 — unreachable without first submitting passport + DOB. Even a step-4-skipped
  session then hit full-screen verify walls over Chats, contacts, and Pay. That is a textbook
  5.1.1(v) violation.
- **Every fix landed after build 50 was cut**: `63e7e3c` (Skip on step 3, consent recorded on the
  phone-only token), `c539e65` (read/write tier split — no more blank walls), `5611247` (phone-only
  private notebook, first-class), `1f9afeb` (local due-day reminders), `da88462` (offline
  last-known state).

## 2 · State of HEAD (adversarially verified — no hard wall remains)

An independent refutation pass hunted for any path that still hard-requires passport/DOB: deep
links (none exist — no `onOpenURL`, no URL types, no associated domains), push-notification taps
(land on read-tier surfaces only), invited counterparties (write-gated but via a cancellable
sheet), onboarding resume after process death (always normalizes back to step 3 *with* Skip),
sign-out/re-entry (step 3 with Skip), and iPad (`TARGETED_DEVICE_FAMILY = 1`, compatibility mode,
zero `fullScreenCover`, sheets keep swipe-down). **Verdict: no hard wall found.**

## 2b · What build 51 changed (shipped: `c75f638`, `f3624f2`, `32f82bb`)

A second audit — 6 dimensions, 62 findings, 26 adversarially verified — found that the state
described above was still not enough, because it was all true only in principle. Against the
backend that actually exists, a reviewer who took the Skip got: a notebook that rendered nothing
(the route 404s), a MyID passport sheet raised **unprompted** on the first Home load and again on
every refresh (every read 403s for a phone-only token), that sheet wearing a **"1 / 2"** progress
bar with no labelled way out, and a banner telling them MyID was needed to *create* anything.
That is the rejection restated. Build 51 closes each one:

| Was | Now |
|---|---|
| Notebook needs `/me/ledger-entries`, which exists on no branch → renders nothing | `LocalLedgerNotebook`: the notebook runs **entirely on-device** — create, settle, edit, void, reminders. Rows route by id (negative = local), so nothing breaks or duplicates when the backend does ship. **The reviewer's path no longer depends on any deploy.** |
| A background read's 403 auto-raised the passport sheet, repeatedly | Only a *parked user action* raises it (`AppState.handleServerIdentityVerificationRequired`). The read-only banner is the standing explanation. |
| Post-login sheet: "1 / 2" bar, no labelled exit | No step counter (it is not a step in anything), and "Skip for now" on **both** screens. |
| "Verify with MyID to create, accept or pay." | "Your notebook works without MyID. Verify only to agree or pay with someone else." |
| Step 3 explained *what* happens to the data | Also states it is **optional** and cites the law it is required by (660-II; CBU Reg. 3322) — in all three languages. |
| Skip vanished if `/legal/required` failed | Skip re-fetches from the tap; the way out never depends on a call that already failed. |
| Activity + Chats offered a phone-only session only MyID-gated actions | Both lead with the notebook, including *beside* an error banner (the branches were exclusive and the banner deleted the CTA). |
| Legal agreement rendered in English on a translated screen | Uzbek and Russian, pinned to the document's content hash; English stays the original and is what acceptance records. |

Verification: **509 tests green**. One test is skipped in this environment —
`testLimitedContactSyncAvoidsBlankSystemPickerAndOffersSettingsRecovery`, which reads app source
files off `~/Desktop` and blocks in `open()` on a macOS Desktop-access prompt inside the simulator.
It is an environment stall, not a failure; grant the Simulator Desktop access (or run the repo from
a non-protected path) to include it.

## 3 · What remains before resubmission

| # | Item | State | Owner |
|---|---|---|---|
| ~~B1~~ | **Prod runs the old wire** — `/api/agreements` 404, the four deleted scoped pay routes still answer 401, read-tier ungate not deployed. | **No longer blocks the rejection**: build 51 works on this exact backend. Still worth deploying — it is the cause of all 57 build-50 review downgrades, and the pay flow is what the 1.8★ listing is about. Not a 5.1.1(v) gate any more. | backend/ops |
| ~~B2~~ | **Notebook backend absent everywhere.** | **Neutralized.** The notebook is on-device; the server half is now an enhancement, not a prerequisite. | backend (later) |
| ~~B3~~ | **Gate copy lacked the legal why.** | **Done** — `auth_myid_details_rationale`, en/uz/ru. | — |
| B4 | **Review account env vars.** Mechanism is already in prod's code (`AUTH_OTP_TEST_PHONES` + `AUTH_OTP_FIXED_CODE`; `RequestPhoneOtpAction.php:19` skips the Eskiz send for test phones and applies the fixed code *only* to them). Whether prod's `.env` sets them is an ops fact the repo cannot prove. | **OPEN — the one true blocker.** Set them, `config:cache`, then sign in once to confirm. | ops |
| B5 | **Demo video** of the MyID flow (passport → face scan) for the review notes, since a reviewer cannot complete it (Uzbek biometric passport) and the fake gateway hard-refuses production. | OPEN | you |

## 4 · The plan

### Phase A — iOS build 51  ✅ DONE

Shipped in `c75f638`, `f3624f2`, `32f82bb`. See §2b. Build number is 51 in both configs; 509 tests
green. **Build 51 is ready to archive and upload today** — it needs no backend deploy to be a
working, guideline-compliant app.

### Phase B — before you press Submit  (ops, ~30 minutes)

1. **Set the review account on prod** — the only true blocker:
   `AUTH_OTP_TEST_PHONES=<review number>`, `AUTH_OTP_FIXED_CODE=<code>` in prod `.env`, then
   `php artisan config:cache`. Sign in once from TestFlight with that number to confirm it works
   and receives a phone-only token. Put the number and code in App Store Connect.
2. **Record the 60–90s MyID video** (passport entry → face scan → verified) for the review notes.
   A reviewer cannot complete MyID (it needs an Uzbek biometric passport), and the fake gateway
   refuses production by design, so the verified tier is shown rather than exercised.
3. **Walk the reviewer's own path once on TestFlight against prod**, on an iPad if you have one:
   fresh install → OTP with the review number → **Skip for now** → write a notebook entry → settle
   part of it → confirm no MyID sheet appears unless you tap a two-sided action, and that when it
   does, "Skip for now" dismisses it and it does not come back on refresh.

### Phase C — backend, no longer gating this submission

The prod deploy (`origin/dev` ≥ `02b4b6b`, 4 migrations, `config:cache`, scheduler restart) and the
notebook/receipts/attachments backends are now **product work, not rejection blockers**: build 51
works on the deployed backend as it stands. Do them for the 1.8★ listing — the stale pay wire is
what all 57 build-50 downgrades were about — but do not hold the resubmission for them. When the
notebook backend does land, on-device rows keep working and render alongside server rows; only a
sync path is left to write.

## 5 · Draft — Resolution Center reply

> Hello, and thank you for the detailed review.
>
> You are right that build 50 required date of birth and passport data too early, and we have
> restructured the app so that no personal information beyond a phone number is required to use it.
> The new build (1.0.0 (51)) makes identity verification fully optional:
>
> 1. New users sign in with phone + SMS code only. The identity screen now offers a prominent
>    "Skip for now", and skipping drops the user straight into the fully functional app.
> 2. Core functionality requires no identity data at all: users keep a private debt notebook —
>    recording debts and loans with names, amounts and due dates, settling them, editing and
>    cancelling them, and receiving due-date reminders — with neither passport data nor date of
>    birth, and with no verification prompt of any kind.
> 3. Date of birth and passport data are requested only when a user themselves chooses to enter a
>    legally binding shared agreement or confirm a payment with another person. That request is a
>    dismissible sheet with a "Skip for now" button; declining it returns the user to the app and
>    is remembered.
> 4. The identity screen itself now states, before any field, that verification is optional and
>    names the law that requires it for the regulated features.
>
> Why we request exactly these two fields at that moment: the shared tier of Qarz-Qurs creates
> written loan agreements that are legally enforceable in Uzbekistan and confirms money handovers
> between users. For that regulated functionality, identification is required by law:
>
> - Law of the Republic of Uzbekistan No. 660-II (26.08.2004), Art. 7 — mandatory customer
>   identification (AML/CFT) for organizations conducting operations with monetary funds;
> - Law No. ZRU-578 "On Payments and Payment Systems" (01.11.2019) — identification of payment
>   service users;
> - Central Bank Regulation No. 3322 (30.09.2021) — remote digital identification of clients,
>   implemented nationally through MyID, the state biometric eID used by every bank in Uzbekistan.
>   Passport series/number and date of birth are MyID's mandatory inputs — the government
>   gateway's minimum input set, not our choice;
> - Civil Code of Uzbekistan, Arts. 732–733 — written form for loan agreements, which presumes
>   identified parties.
>
> This is the same tiered, optional-KYC structure used by approved apps in our market that rely on
> MyID (e.g. Payme, Click, Uzum Bank). We believe the updated build satisfies both 5.1.1(v)
> exceptions — the data is requested only where it is directly relevant to the core functionality
> of that tier and required by law — and is otherwise never required.
>
> Demo access: the account in App Review Information ([number] / SMS code [code]) signs in on
> production without receiving a real SMS. You can skip the identity step and use the entire
> unverified tier. Because completing MyID verification requires a physical Uzbek biometric
> passport and a face scan, we attached a short video of the verified-tier flow.
>
> Happy to provide anything further.

## 6 · Draft — App Review Information notes (build 51)

> Qarz-Qurs is a debt/loan notebook for Uzbekistan. Sign-in: phone + SMS code. The demo number
> below receives no real SMS — use the fixed code.
>
> Demo account: +998 XX XXX XX XX · SMS code: XXXXXX
>
> Identity verification (date of birth + passport) is OPTIONAL — tap "Skip for now" on the
> verification screen. It unlocks only the legally regulated tier (binding loan agreements,
> payment confirmations) and is mandated by Uzbek law (AML Law 660-II Art. 7; Law ZRU-578; Central
> Bank Reg. 3322) through MyID, the state biometric eID. A reviewer cannot complete it (it needs an
> Uzbek biometric passport + face scan), so a demo video of that flow is attached. Everything else
> in the app works without it.

## 7 · Submission checklist

Build 51 does not depend on a backend deploy, so the old probe gate is no longer a precondition for
*this* submission (it still is for the pay flow's rating problem — §4 Phase C).

- [ ] `AUTH_OTP_TEST_PHONES` / `AUTH_OTP_FIXED_CODE` set on prod, `config:cache` run, sign-in tried
      once from TestFlight with the review number
- [ ] 60–90s MyID demo video recorded and attached to App Review notes
- [ ] Reviewer's path walked on TestFlight against prod, ideally on an iPad: fresh install → OTP →
      **Skip for now** → write a notebook entry → settle part of it → no MyID sheet appears
      unprompted, and the one raised by a two-sided action dismisses and stays dismissed
- [ ] Demo number + code entered in App Store Connect's App Review Information
- [ ] Resolution Center reply posted (§5), video + notes attached, **then** build 51 submitted
      against the same submission
- [ ] Archive cut from `32f82bb` or later — `CURRENT_PROJECT_VERSION = 51` in both configs

Not gating this submission, but do them next: deploy `origin/dev` to prod (kills the stale pay wire
behind all 57 build-50 downgrades), then the notebook/receipts/attachments backends.
