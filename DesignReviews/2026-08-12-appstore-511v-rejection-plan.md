# App Store rejection 5.1.1(v) — response plan

_2026-08-12 · Submission 3ce8dfee (1.0.0 build 50, reviewed on iPad Air 11" M3) rejected under
Guideline 5.1.1(v): "app requires users to provide personal information not directly relevant to
core functionality — Passport data, Date of birth" · every claim below verified against iOS
`da88462`, wepay `origin/dev` `02b4b6b`, and live prod probes run today · `b73a59c` (nine
notebook/idempotency defect fixes from a concurrent session) landed after the audit — it does not
touch the gate; build 51 must be cut from **≥ `b73a59c`**_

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

What a new user sees at HEAD: welcome + terms tick → phone → SMS OTP → step 3 shows the passport
form **with "Skip for now"** → skipping posts the legal acceptance on the phone-only token and
lands in the working app: private notebook (write a name and an amount), balances, chats, history,
activity — all read-tier, with a one-line banner "Verify with MyID to create, accept or pay."
MyID is raised post-login only at two-sided money writes (create/accept/pay/consolidate…), always
as a cancellable sheet (`App/QarzQursApp.swift:369-378`, no `interactiveDismissDisabled`;
cancel drops the parked action, `App/AppState.swift:528-534`). In-app account deletion exists and
is not identity-gated (`Features/Profile/ProfileView.swift:153-156`) — that matters because
5.1.1(v) is also the account-deletion clause.

## 3 · What blocks resubmission (in dependency order)

| # | Blocker | Evidence | Owner |
|---|---|---|---|
| B1 | **Prod runs the old wire.** Today's probes: `/api/agreements` 404, `forgive` 404, `close` 404, expense `review` 405, the four deleted scoped pay routes still answer **401** (old pay wire live — the exact wire behind all 57 build-50 review downgrades), and the read-tier ungate is **not** deployed. On stale prod, a skipped session's reads 403 → the reactive handler re-raises the MyID sheet on launch/refresh (`Core/APIClient.swift:370-377`) — a reviewer reads that as the same wall, and the rejection repeats. | prod probes 2026-08-12 | backend/ops |
| B2 | **The notebook backend does not exist anywhere.** `GET/POST /me/ledger-entries` (+ `/settle`, `/void`) — which iOS HEAD calls (`Core/APIEndpoints.swift:424-427`) — is absent from prod **and from `origin/dev` entirely** (zero grep hits). iOS degrades silently (`LedgerStore.swift:10-21` renders nothing), so without it the reviewer's skipped session is an *empty* app — "technically optional" instead of "obviously optional with real core functionality". Backend spec §3 M1 is the missing piece. | wepay `origin/dev` `02b4b6b` | backend |
| B3 | **The gate copy explains the *what*, not the legal *why*.** Step 3's rationale (en:872, composed at `AuthMyIDDetailsView.swift:100-106`) says data goes to MyID — nothing about the law. One added sentence turns the screen from "app demands passport" into "regulated feature explains itself". | iOS HEAD | iOS |
| B4 | **Review account env vars are an unconfirmed ops fact.** The mechanism is already in prod's code (since `94a45d0`): `AUTH_OTP_TEST_PHONES` + `AUTH_OTP_FIXED_CODE` (`config/auth.php` ~:136-147; `RequestPhoneOtpAction.php:19` skips the Eskiz send for test phones and applies the fixed code *only* to them). Whether prod's `.env` sets them must be confirmed with devops (`config:cache` after). | wepay code / prod `.env` | ops |

Also noted, not blocking: the LegalReacceptanceView docstring (`App/QarzQursApp.swift:653-655`)
still claims `POST /legal/acceptances` sits inside `identity.verified` — fix so the tree stops
arguing with itself; and if the step-3 terms fetch fails (offline after 4 retries), Skip is hidden
until Retry succeeds — acceptable, but keep the review window's backend healthy.

## 4 · The plan

### Phase A — backend (blocking, do first)

1. **Build spec §3 M1** (the notebook): `personal_ledger_entries` table + `GET/POST
   /me/ledger-entries`, `POST …/settle`, `POST …/void`, mounted on plain `auth:sanctum` +
   `account.active`, **outside** `identity.verified`.
2. **Deploy `origin/dev`** (≥ `02b4b6b`, re-verify head at deploy time) to prod. Exactly 4 new
   migrations (`2026_08_10_000100`, `2026_08_10_000200`, `2026_08_11_000100`, `2026_08_11_000200`;
   the two edited `2026_01_24` files are comment-only — must not re-run). `php artisan migrate` →
   `config:cache` → restart the scheduler worker (new hourly `expenses:purge-expired-expense-reviews`).
3. **Set the review account**: `AUTH_OTP_TEST_PHONES=<review number>` +
   `AUTH_OTP_FIXED_CODE=<code>` in prod `.env`, `config:cache`. This gives Apple a number that
   signs in on prod with a fixed code, no SMS, and receives a phone-only token — exactly the tier
   build 51 showcases.
4. **Run the standing gate**: `scripts/probe-prod.sh` (in repo since `02b4b6b`) must exit 0 — the
   negative fingerprint (four scoped pay routes flipping 401→404) is the proof the pay rewrite
   landed. Then the two authenticated checks: one real `POST /pay`; one phone-only
   `GET /me/balances` → **200** (not 403). Paste results into the submission checklist.
   **No probe pass, no submission — including this one.**

### Phase B — iOS build 51 (small)

1. **Add the legal-why line** to step 3 and to the write-moment sheet (en/uz/ru), e.g.:
   *"Verification is optional. It is required by Uzbek law only for legally binding agreements and
   payments (AML Law 660-II; Central Bank Reg. 3322). You can skip it and keep your private
   notebook without it."* — the sentence does double duty for the reviewer and for the 46 personas
   who rated the wall.
2. Fix the stale docstring at `App/QarzQursApp.swift:653-655`.
3. Cut build 51 from main at ≥ `b73a59c` (includes the nine notebook defect fixes — three of
   them money-losing). Full suite green (477 methods at `b73a59c`), TestFlight run against prod:
   skip flow end-to-end + one notebook write + one authenticated `POST /pay`.

### Phase C — the submission package

1. **Reply in the Resolution Center thread first** (same submission, same reviewer context,
   ~24h turnaround), then submit build 51 against it. Do **not** silently resubmit (the same
   template bounces it if the reviewer again meets an unexplained passport screen), and do **not**
   burn the one-shot App Review Board appeal — that's for arguing a rejection was wrong; we are
   *also* changing the app, which is the designed reply+new-build channel. Escalate to the Board
   only if build 51 is rejected again under 5.1.1(v).
2. **App Review notes** (draft §6) + demo account + **60–90s video** of the MyID flow (passport →
   face scan) as a supplement — a reviewer physically cannot pass MyID (Uzbek biometric passport +
   face scan), and the fake gateway hard-refuses production (`FakeIdentityVerificationGateway`
   `assertNotProduction()` throws 503), so the verified tier is shown by video. A pre-verified
   demo account would require a manual prod-DB tier flip; skip it unless Apple asks — the new
   positioning ("verification is optional") makes the phone-only account the honest demo.

## 5 · Draft — Resolution Center reply

> Hello, and thank you for the detailed review.
>
> You are right that build 50 required date of birth and passport data too early, and we have
> restructured the app so that no personal information beyond a phone number is required to use it.
> The new build (1.0.0 (51)) makes identity verification fully optional:
>
> 1. New users sign in with phone + SMS code only. The identity screen now offers a prominent
>    "Skip for now", and skipping drops the user into the fully functional app.
> 2. Core functionality requires no identity data: users keep a private debt notebook (record
>    debts and loans with names, amounts, due dates), see balances, history and chats, and get
>    due-date reminders — with neither passport data nor date of birth.
> 3. Date of birth and passport data are requested only when a user chooses to enter a legally
>    binding shared debt agreement or confirm a payment with another user — and that request can
>    be dismissed at any time; the user stays in the app.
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

## 7 · Submission checklist (the standing gate, extended)

- [ ] `scripts/probe-prod.sh` exit 0 — pasted output attached
- [ ] Phone-only `GET /me/balances` → 200 on prod (read ungate live)
- [ ] Phone-only `GET /me/ledger-entries` → 200 on prod (notebook live)
- [ ] One authenticated `POST /pay` (body contract) from TestFlight on prod
- [ ] `AUTH_OTP_TEST_PHONES` / `AUTH_OTP_FIXED_CODE` confirmed set on prod, sign-in tried once
- [ ] TestFlight walkthrough of the reviewer's exact path: fresh install → OTP → **Skip** →
      notebook write → banner → write-tap raises sheet → swipe-down dismisses
- [ ] Resolution Center reply posted, video + notes attached, THEN build 51 submitted
