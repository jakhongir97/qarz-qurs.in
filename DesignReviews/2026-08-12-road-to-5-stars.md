# Qarz-Qurs — the road to 5★

_2026-08-12 · built from the [222-persona App Store simulation](2026-08-12-222-appstore-rate-review.md) · per-persona projections mined from every review's own words ([plan/](2026-08-12-222-appstore-sim/plan/), integrity-checked and aggregated by [trajectory.py](2026-08-12-222-appstore-sim/plan/trajectory.py)) · every feasibility claim verified against iOS `e1793bd` and wepay `origin/dev` `f7f1a1e` with file:line receipts ([feasibility.json](2026-08-12-222-appstore-sim/plan/feasibility.json))_

## The target, honestly

222 personas were re-priced against this exact plan, movable **only by their own stated walls and
bargains** (84 personas named an explicit price for more stars). The trajectory, computed by script:

| | Panel mean | 5★ | 4★ | 3★ | 2★ | 1★ | ≥4★ |
|---|---:|---:|---:|---:|---:|---:|---:|
| Today (deploy gap live) | **1.86** | 2 | 6 | 36 | 92 | 86 | 3% |
| **Phase 0** — ship it right | **2.36** | 14 | 38 | 44 | 45 | 81 | 23% |
| **Phase 1** — the daftar unlock | **3.62** | 38 | 109 | 42 | 19 | 14 | 66% |
| **Phase 2** — everyone reachable | **3.99** | 67 | 109 | 29 | 11 | 6 | 79% |

**The visible App Store number will run *above* the panel mean once Phase 0's review prompt ships**,
because prompting after a completed loop samples the satisfied middle instead of today's anger-skewed
organic posting (47% of current organic posts are 1★). Heuristic, not script output: Phase 1 ≈
**4.2–4.5★ listing**, Phase 2 ≈ **4.5–4.7★**. A literal 5.0 does not exist: 6 personas stay 1★
through every phase (broken trust, "nobody writes down 20 000", the word *qarz* between spouses) and
46 stay ≤3★ — see §6 for what would move them. **4.6+ visible, with 5★ as the modal review, is the
real version of "5/5" — and this plan reaches it.**

Movers above today's rating: Phase 0 lifts 85 personas, Phase 1 lifts 197, Phase 2 lifts 209 of 222.

---

## Phase 0 — Ship it right (this week, before build 50 submits)

Phase 0 is pure restoration plus honesty: it moves the 85 personas the launch build itself demoted
and not one structural refuser. Family loans snaps 1.89→2.79 on P0.1 alone — Marina's *"fix it and I
will put five back"* is bought by a deploy.

| # | Item | Verdict | Effort | The work |
|---|---|---|---|---|
| P0.1 | **Deploy the backend, then gate submission on probes** | BACKEND | S | Prod re-probed today: `/api/agreements` 404, `forgive` 404, `close` 404, expense `review` 405 — and the deleted scoped pay routes still answer 401, proving the old wire is live. Deploy `origin/dev` @ `f7f1a1e`, run the 4 new migrations, `config:cache`, restart the scheduler. Then run the probe list in [feasibility.json](2026-08-12-222-appstore-sim/plan/feasibility.json): the *negative* fingerprint (`/api/pairs/1/pay` must flip 401→404) is what proves the pay rewrite landed. Plus one authenticated `POST /pay` from TestFlight — probes can't prove the body contract. |
| P0.2 | **ACT-1: dates on the ledger** | BACKEND | S | Confirmed two one-line insertions in `ListCurrentUserBalanceItemsAction.php` (add `o.created_at` to the selectRaw + item array). Client needs zero changes. 16 personas' binding wall; two runs unchanged. |
| P0.3 | **Stop promising reminders** | READY | S | Delete/reword `auth_push_rationale_point_reminders` (en:1360 / uz:1362 / ru:1146) rendered by `PushPermissionPrimer.swift:25-29`. Three cohorts read the current copy as a lie. Real reminders arrive in P1.6. |
| P0.4 | **Review prompt after the first completed loop** | iOS | S | Nothing exists (zero StoreKit hits). Use `@Environment(\.requestReview)` (iOS 16+). Fire on success branches only: receiver's cash-confirm (`ActivityViewModel.swift:605-614`), agreement signed, expense review completed. Guard: never after an error, ≤3/year. This flips *who posts* — the single biggest lever on the visible number. |
| P0.5 | **Consent tick screen in uz/ru** | iOS | M | Bundled translation keyed by `content_hash`, English stays the hashed original (fix-list ONB-5 mechanism confirmed against today's `AuthMyIDDetailsView.swift:390-460`). Needs a real translator + legal sign-off. |
| P0.6 | **Support page in Cyrillic** | BACKEND | S | One transliterated lang file + one line in `ShowSupportPageController`'s locale allowlist. The women who failed the MyID scan currently can't read the page that tells them what to do. |

**Do not promise the printed verification code yet**: `/v/{code}` exists *nowhere* on `origin/dev`
(admin lookup only) — the Agreement screen's code stays text-only until P2.1 builds the public page.

## Phase 1 — The daftar unlock (weeks 2–7; the product pivot)

This is where the panel crosses from 2.36 to 3.62 and ≥4★ goes 23%→66%. Doʻkon nasiya — the cohort
the product is named for, bottomed at 1.42 — moves to 3.42, because **P1.1+P1.2 is verbatim what its
churners asked for**: *"Even when I take the money I cannot record it, the customer has to."*

| # | Item | Verdict | Effort | The work |
|---|---|---|---|---|
| P1.1 | **Placeholder counterparty** ("Karim, +998 90…", no registration, no MyID, no acceptance) | BOTH | XL | Nothing reusable as a data slot — every party ref is a hard FK to `users` (`CreateDebtRequest.php:42,63,83`). Build `personal_ledger_entries` (owner, name, nullable normalized phone, direction, amount, due, note, status) mounted **outside** `identity.verified` — this reverses the stated KYC boundary at `routes/api.php:207-213` and needs an explicit product/legal sign-off (a one-sided note creates no obligation). **Stage it**: record+list+settle first — that alone is Aziza's stated five-star price; claim/merge second (phone re-issue means match-is-a-hint; claiming must be opt-in, never auto-convert, wired through the existing report/block routes — a fresh registrant seeing "you owe me 500k" is a harassment surface). Conversion to a real debt drives the *existing* CreatePairDebt + acceptance flow. |
| P1.2 | **Creditor records "I received repayment"** | BOTH | L | Pay is strictly payer-initiated (`BuildPaySelectionAction.php` constructs `PaySelection(payerId: $actorId)`). Add the receiver-initiated settlement command with flipped confirm authorization — the cash-loan 72h-confirm mechanic is the proven in-tree template. Serves every collector the July study said the product ignores. |
| P1.7 | **Skip before the passport form + a real ledger behind it** | iOS | L | **The big discovery: the server already did its half.** `VerifyPhoneOtpController.php:38` mints a real `phoneOnly` sanctum token, and `routes/api.php:202-288` puts *all* reads (balances, agreements, pair/group debts, history) outside the MyID gate — only writes sit behind `identity.verified`. The wall is the client: Skip renders only on step 4 because `canSkipMyIDForNow` requires a flag set by the passport-form request — but `POST /legal/acceptances` now sits on plain `auth:sanctum` and the client already has the endpoint, so a step-3 Skip is zero backend change. Then split the client gate (29 call sites off `identityAccessState`) into read-tier (render everything) and write-tier (MyID sheet on create/accept/pay taps). QA every surface phone-only — none has ever rendered in that state. |
| P1.3 | Offline read cache | BOTH | L | Zero ledger data on disk today (all stores in-memory, 30s TTLs). User-scoped disk snapshots + offline banner; write-queue needs backend `Idempotency-Key` on plain creates first. Read-cache alone kills NET-01 for reading — ship that slice first. |
| P1.4 | Repeat-last / duplicate | iOS | S | The group form already has a full prefill init (`CreateDebtView.swift:158-187` DebugSeed) — the mechanism is proven in-tree. Kamola's stated 5★ price. |
| P1.5 | Photo attachments | BOTH | L | No upload path in either tree (APIClient is JSON-only; MyID selfie is not prior art — it never touches our backend). Attachments table + multipart + picker. |
| P1.6 | Due-date reminders + "remind them" | BOTH | M | All raw material exists (due_date end-to-end, push pipeline live in prod); no scheduler command for it. Add the scheduled job + rate-limited remind endpoint; client adds the button. Free bonus: local notifications for P1.1 placeholder entries — works even for zero-coverage users. |
| P1.8 | Minimal 1:1 text chat | BOTH | L | No message entity anywhere on `origin/dev` — genuinely new both sides. Last in the phase; cut first if the schedule slips. |

## Phase 2 — Everyone can be reached (the quarter)

Panel 3.62→3.99; the network cohorts (migrant 3.26→3.58, friends 3.39→3.61) and the shop's two-sided
book move here.

| # | Item | Verdict | Effort | The work |
|---|---|---|---|---|
| P2.1 | **Web-accept links** (view + OTP-confirm in a browser, no app) | BOTH | L | More exists than expected: every agreement already mints a public 10-char token (`ResolveDocumentLinkAction.php:32-58`) and `AgreementHtmlRenderer` renders standalone HTML — but no route serves `/v/{token}`. Build the public page + a single-purpose accept-grant over the existing Eskiz OTP. Halves the iOS-only wall without an Android app; also lights up the printed verification code. Needs a KYC-exception sign-off. |
| P2.2 | **Android** | BUSINESS | XL | The API is second-client-ready (plain Sanctum, no Apple-only auth). Two concrete gaps: `RegisterDeviceController.php:19` hard-rejects `platform != ios`, and push is APNs-only (needs FCM). **Open question to resolve first: MyID's Android SDK availability.** |
| P2.3 | Non-+998 counterparties | BOTH | M | The constraint is named in both trees (`PhoneNormalizer.php:20-27` nulls anything non-998; `SyncContactsAction.php:43-62` *silently drops* foreign contacts; iOS `ContactPhoneNormalization.swift`). E.164 pass-through for counterparty paths; auth can stay +998. 17 personas' binding wall. |
| P2.4 | Cyrillic Uzbek + Karakalpak | BOTH | L | The in-app switcher already exists (`LocalizationManager.swift:10-19`); uz-Cyrl is a fourth `.lproj` + near-mechanical transliteration + review; Karakalpak is a real translation. Backend: X-Locale + acceptance docs + web pages. |
| P2.5 | Witness field → legal entity → staff role | BOTH | XL | Nothing exists for any of the three. Ship the witness slice first (two name+phone lines rendered on the agreement — the qori's Baqara 282 ask, S/M on its own); entity and staff are separate XL projects (staff = the only thing that ever serves the two-shift shop). |
| P2.6 | Balances past 200 | BOTH | M | Confirmed: `limit ≤ 200`, no cursor, `items_count` computed over the capped page. Keyset (`before_id`) pagination + true total; iOS threads the cursor (the 200-cap is hard-coded at `APIEndpoints.swift:28`). |

## Listing operations (continuous, costs almost nothing)

1. **Answer the 84 bargaining reviewers when their price ships.** The board is full of *"fix it and
   I put 5 back"* — a developer reply on the fixed build is the App Store's cheapest rating repair,
   and re-rating after a reply is a documented user behavior.
2. **What's New notes in uz + ru that name the fixes in the reviewers' own vocabulary** ("Endi pul
   olganingizni o'zingiz yozasiz" beats "bug fixes and improvements").
3. Phased release ON for every build after 50; halt on any spike of the probe-class errors.
4. Never submit a client ahead of the deploy again: **the probe script is a permanent submission
   gate** (this exact trap has now fired twice — build 40's auth, build 50's pay wire).

## §6 What this plan still does not fix — and what a real 5.0 would take

The extraction surfaced binding walls **no phase touches**. These cap 46 personas at ≤3★ even after
Phase 2 (top residuals: FIT-GATE-1 ×14, FIT-02 ×8, FIT-GATE-2 ×7, FIT-01 ×7, GRP-1 ×6, EDIT-1 ×6):

| Gap | Personas bound | What it is |
|---|---:|---|
| `FIT-02` | 15 | A kassa/pot object — target, contributions, payouts (gap treasurers, wedding funds). Five of workplace's 19 came *only* for this. |
| `EDIT-1` | 12 | No edit/void on a live debt. "A mistake cannot be fixed" is the *entirety* of one persona's churn — the plan's one truly unrecoverable user. |
| `GRP-1` family | 9 | Group rename, member removal, netting. The unremovable ex-flatmate holds two personas at 3★ forever. |
| `ACT-2` | — | Settled history vanishes — the proof-of-payment archive accountants need. |
| `PUSH-LANG` | — | Pushes arrive in English regardless of app language (holds two otherwise-5★ personas at 4). |
| `NEW-CREDITOR-RESHUFFLE` | — | Live defect on the new creditor picker; keeps a fully-served treasurer off 5. |
| Rails & register | — | No Click/Payme confirmation rails; card transfers recorded as "cash"; the word *qarz* between spouses. |

**Recommendation: add a Phase 1.5 "sweetener" batch** — EDIT/void flow, ACT-2 settled archive,
PUSH-LANG localization (S), the creditor-reshuffle bug (S), group rename/remove — these convert 4★
holders into the 5★ column, which is what the visible average feels most. FIT-02 (kassa) is the one
genuinely new product object worth scoping after Android; it binds 15 personas today and every
treasurer the app attracts tomorrow.

## Sequencing

**Week 1:** P0.1 deploy + probes → submit build 50 · P0.2 · P0.3 · P0.4 · P0.6 (P0.5 when the
translation lands). **Weeks 2–7:** P1.7 and P1.4 first (cheap, iOS-only, huge persona counts), P1.1
staged (record/list/settle → flag-gated claim), P1.2, P1.6, P1.3 read-slice; P1.5, P1.8 as capacity
allows. **The quarter:** P2.1 web-accept before P2.2 Android (it de-risks the same wall for a tenth
of the cost); P2.3/P2.4/P2.6 in parallel; witness slice of P2.5; Phase 1.5 sweeteners interleaved.
Listing ops from day one.

Every number above is script-computed from per-persona projections tied to the personas' own words;
every feasibility claim carries file:line receipts in [feasibility.json](2026-08-12-222-appstore-sim/plan/feasibility.json).
Synthetic caveat as always: these are simulated people — the plan's real test is the first thousand
Uzbeks.
