# Qarz-Qurs iOS implementation spec — road to ≥4.0

_2026-08-12 · target tree: HEAD `e1793bd`, 1.0.0 (build 50), iOS 16.0+ · companion doc: [backend implementation spec](2026-08-12-backend-implementation-spec.md) (**authoritative for every wire contract** — field tables repeated here are mirrors; on discrepancy the backend doc wins and this doc gets fixed) · source study: [road to 5★](2026-08-12-road-to-5-stars.md)_

## §0 Scope, goal, the standing gate

- Scope = the full iOS half of the road-to-5★ plan (Phase 0, Phase 1, sweeteners, Phase 2 minus
  Android). With both specs implemented end-to-end: **≈4.0 panel, ≈4.5–4.7 visible listing**.
- **The standing gate: no build is submitted before the backend §2.2 probe script passes on prod**,
  plus the two authenticated checks (one real `POST /pay`; one phone-only `GET /me/balances` → 200).
  The probe result is pasted into the submission checklist. No exceptions, including "it's just a
  metadata build".
- Rules of the house that apply to every section (learned the hard way, do not relearn):
  1. **New `.swift` files and folders are hand-added to `project.pbxproj`** — this project uses
     explicit `PBXFileReference`s (zero `PBXFileSystemSynchronizedRootGroup`). A new folder needs its
     own `PBXGroup` with `path = <dir>;` or files resolve one directory up.
  2. **Every new list decode uses `LenientArrayDecoding`** — one bad row must never kill a screen.
  3. **Unknown enum values decode to nil, never throw** (forward-compat rule; backend §1.5).
  4. `Idempotency-Key` is a HEADER on the cash-loan commands and on every NEW route backend §1.2
     lists (payload-fingerprinted, per-domain 409 codes). **`POST /pay` is the standing exception:
     it keeps `idempotency_key` in the BODY, exactly as shipped** — never migrate it under this spec.
  5. Attested/signed figures render with `MoneyCodec.exactCurrencyString`, never `currencyString`.
  6. Masking is ONE decode-time pass through the registry; any new masked surface projects from that
     same pass (the `summaryValues` pattern) — never a second masking implementation.
  7. Any new pushed screen with a `TextField` inside the tab shell owes keyboard-resign-on-pop; the
     four `MainTabView` roots' `.toolbar(.visible, for: .tabBar)` assertions stay.
  8. Test baseline is the full suite green (422 test methods at `e1793bd`). Simulator flake fix:
     `xcrun simctl shutdown all; xcrun simctl boot "iPhone 17 Pro"; sleep 8` then
     `TMPDIR=/tmp/qq_tmp xcodebuild test-without-building …`.
  9. A sheet's presentation state is never read as an outcome; bind success/failure to the actual
     response (`ExpenseReviewFlow.reminted` pattern). New flows in §4–§11 follow it.

## §1 M0 — Ship-right items in the client (week 1)

### §1.1 Stop promising reminders  _(P0.3)_

Delete (or reword to match reality) `auth_push_rationale_point_reminders` —
`Resources/en.lproj/Localizable.strings:1360`, `uz:1362`, `ru:1146` — and its rendering rows in
`App/PushPermissionPrimer.swift:25-29` and `Features/Auth/Step4ContactsSyncView.swift:336-340` (the
reminders row is `:339`).
The other two bullets (confirmations, requests) are true; keep them. When backend §5.1 ships,
restore the bullet — from the same commit that turns the feature on, not before.

### §1.2 Review prompt  _(P0.4 — the biggest visible-listing lever)_

New `Core/ReviewPromptCoordinator.swift` (hand-add to pbxproj): wraps SwiftUI
`@Environment(\.requestReview)` (iOS 16+; no `SKStoreReviewController` window plumbing).

Trigger ONLY on success branches of a **completed loop**:
1. receiver's cash-confirm succeeds — the `action == .confirm` arm of
   `performCashPaymentRequestAction` (`Features/Activity/ActivityViewModel.swift:564-620`; success
   branch `:605-614`). **The success branch is SHARED with `.dispute` and `.cancel` — the
   coordinator call MUST be gated on the action, not merely placed after `AppHaptics.success()`**,
   or the app prompts for a review after a dispute;
2. an agreement is signed (acceptance POST 2xx);
3. an expense review completes.

Guards (all enforced in the coordinator, persisted in `AppPreferences`): never within 10s of any
error banner this session; ≤1 prompt per version; ≤3 per 365 days (mirrors the OS cap); never during
onboarding; never on a screen with a presented sheet. Unit-test the guard logic (the OS decides
whether to actually show — the coordinator only decides eligibility).

### §1.3 Consent tick screen in uz/ru  _(P0.5)_

Bundled translations keyed by `content_hash`: when the served document's hash matches a known key,
render the bundled uz/ru translation (title, bullets, acceptance text, body) with the existing
English original one tap away; unknown hash → serve verbatim exactly as today. Touch points:
`MyIDLegalDocumentSummary` (`Features/Auth/AuthMyIDDetailsView.swift:390-460`), the welcome gate
reuse (`Features/Auth/AuthWelcomeConsent.swift:36`), and the offline fallback
(`Features/Auth/AuthLegalGate.swift:121-195`). The ENGLISH text remains what is hashed and accepted;
the translation is display-only and says so in one caption line. Translation content is a
deliverable from a qualified translator + legal sign-off — the mechanism ships behind their arrival.

## §2 M1 — Skip before the passport form + the read-tier app  _(P1.7 — iOS-only; the server half already exists)_

**Server facts this section builds on (verified):** phone-only sanctum tokens are real
(`VerifyPhoneOtpController.php:38`); all reads EXCEPT `/users` search and `/contacts*` are mounted
outside the MyID gate (`routes/api.php:202-288`; the anti-enumeration carve-out of backend §1.1
keeps `/users` and `/contacts*` inside it at `:297-304` — a phone-only session gets 403 on those
two READS, by design); `POST /legal/acceptances` accepts plain `auth:sanctum`
(`routes/api.php:173-174`) and the client already has the endpoint (`Core/APIEndpoints.swift:407`).

### §2.1 Move Skip to step 3

Today Skip renders only on step 4 (`Features/Auth/AuthViews.swift:56-65` hosts `onSkip` on
`VerifyOTPView`; `AuthVerifyOTPView.swift:197`) because `canSkipMyIDForNow`
(`Features/Auth/AuthViewModel.swift:489-491`) requires `hasServerRecordedLegalAcceptance` — or, its
second arm, an empty required-documents list with a local tick (`requiredLegalDocuments.isEmpty &&
acceptedLegalTerms`); the pre-session skip path and its tests must preserve that arm — set only
after `POST /auth/myid/session` returns 201 (`AuthViewModel.swift:1247-1260`) — i.e. after the
passport form. **Stale-comment trap:** the comment hosting step 3 at `AuthViews.swift:30-40`
documents the pre-ungate world (it cites `routes/api.php:163-165` inside `identity.verified` and
claims a step-3 skip strands the session) — it is FALSE against `origin/dev` `f7f1a1e` and MUST be
rewritten in the same commit that moves Skip, or the next reader will conclude this spec is wrong
and stall. Change: add a pre-session skip path — on step 3 (`AuthMyIDDetailsView`, hosted at
`AuthViews.swift:41-47`), Skip posts the `PreAuthLegalAcceptanceStore` documents on the phone-only
token via the existing endpoint, sets the flag on 2xx, then calls the existing `skipMyIDForNow()`
(`AuthViewModel.swift:1126`). On failure: show the error inline on step 3; do NOT fall through to a
dead session (the old ONB-4 class). The passport form fields become reachable-but-optional: filling
them still starts MyID; skipping never requires them.

### §2.2 Split the gate: read-tier vs write-tier

The wall is client-rendered off `identityAccessState == .required`
(`App/AppState.swift:259-276`) at 29 call sites; whole surfaces blank today: `HomeView.swift:120-142`,
`ChatsView.swift:77-105`, `PayFlowView.swift:429` (`PayFlowIdentityGateScreen`).

New rule, enforced by ONE new enum so 29 sites can't drift:
`IdentityTier { case full, readOnly }` derived in `AppState`. **Read-tier renders everything** —
balances, chats, history, agreements, activity — from the now-ungated reads. **Write-tier actions**
(create/accept/pay/forgive/report-… any `identityVerified` route) raise the MyID sheet at the tap,
and ALSO handle the server's 403 `identity.verification_required` reactively (belt and braces; the
DEBT-12 pattern). The three "verify" full-screen cards become a one-line banner above content.
§4's ledger Cut 1 (entries: create/settle/void/edit) is exempt from the write gate (phone-only by
backend §3.2); **Cut 2 claims are NOT** — `GET /me/ledger-claims` and accept/decline are
`identityVerified` (backend §3.3) and raise the MyID sheet like any other write. The counterparty
picker's contact/search rows (`/users`, `/contacts`) are gated for phone-only sessions; the §4
"Someone not on Qarz-Qurs yet" row is the ungated path and renders FIRST in that state.

**QA matrix (mandatory, new):** every tab, every push destination, every deep link exercised with a
phone-only session — no surface has ever rendered in that state. Add a UI test lane
`-ui-state-debug phone-only-session` to the existing debug-rig mechanism. The Activity tab's
gate-as-error presentation (`NEW-ACTIVITY-GATE-INCONSISTENT`) dies as part of this section.

## §3 M1 — Repeat / duplicate  _(P1.4 — a stated 5★ price)_

Every debt/expense detail and history row gets "Duplicate" (context menu + detail toolbar). It
opens the matching create form prefilled via the PROVEN mechanism — the `DebugSeed` init at
`Features/Debts/CreateDebtView.swift:158-187` maps seed → `State(initialValue:)`; extend the same
init pattern to `CreatePairDebtDraft` (`Features/Debts/CreateDebtSupport.swift:260+`) and the
expense twins (`Features/Expenses/CreateExpenseSupport.swift:19,227`). Prefill copies terms
(amount, currency, direction, mode, note, participants, split); it NEVER copies dates (due date
recomputes relative: same offset from today) and NEVER auto-submits. The "Period" label stays a
label (no scheduling in this spec).

## §4 M1 — Personal ledger client (Cut 1)  _(P1.1 — mirror of backend §3; backend doc authoritative)_

- **Entry point:** the counterparty picker gains a first-class row — "Someone not on Qarz-Qurs yet"
  — opening a one-sided form: name (required), phone (optional, **any valid E.164 from day one** —
  backend §3.1 normalizes it with the §11 `CounterpartyPhoneNormalizer`, which the ledger uses from
  day one; no client-side +998 restriction on this field, ever), direction toggle reusing the
  existing two-button direction control, amount, currency, due date, note. No draft/finalize/accept ceremony: Create writes immediately (`POST
  /me/ledger-entries`, Idempotency-Key).
- **Display:** ledger entries merge into Home and Activity lists client-side with an explicit
  "unconfirmed · faqat sizning daftaringizda" chip — visually distinct from two-sided obligations
  (no signed-document affordances, no agreement button). They do NOT enter any server-derived
  total; if a combined figure is shown, it is labeled "including unconfirmed". Detail screen offers:
  settle (partial or full, calling `/settle`), edit (status 1 only), void, duplicate (§3),
  attach photo (§8, when live).
- **Settle UX:** "Karim 200 000 berdi" — one field, defaults to remaining, writes `settled_minor`;
  full settle celebrates and archives to the settled view (§11.2).
- **Empty-state rewrite:** the zero-coverage user's first-run experience becomes "write your first
  entry" (name + amount), NOT "invite your counterparty". This is the sentence 46 personas rated 1★
  over; treat the empty state as part of this feature, not marketing copy.
- Cut 2 (claims): claim cards render ONLY behind the `ledger_claims` server flag; accepting drives
  the EXISTING pair-debt acceptance flow (no second acceptance UI); declining is one tap; every
  claim card carries Report/Block via the existing moderation menu. Never render an unclaimed
  assertion as an obligation anywhere in the claimant's UI.

## §5 M2 — "I received repayment"  _(P1.2 — mirror of backend §4)_

- **Creditor side:** on any balance row / pair detail where the actor is creditor: "Pul oldim" ("I
  received payment") → sheet mirroring the pay sheet's shape (amount, optional allocation preview
  via `POST /receipts/preview`), submits `POST /receipts` with Idempotency-Key fingerprinted on the
  same five-filter rule as pay (`ExecuteRequestFingerprint`, `v2` prefix discipline).
- **Payer side:** `receipt_recorded` push deep-links to a Confirm/Dispute card (reuse the cash-inbox
  card pattern; the inbox already lists server-listed requests). Dispute asks one optional note.
  Both timelines show PENDING (marker), CONFIRMED, DISPUTED, AUTO_FINALIZED states with the SF
  Symbol carrying state per the monochrome palette rule (hue only for error).
- **Balance honesty:** rows affected by a pending receipt show the `pending_receipt` marker from the
  wire — the client never invents provisional math locally.

## §6 M2 — Reminders client  _(P1.6)_

"Eslatish" (Remind) button on creditor-side detail screens → `POST /debts/{id}/remind`; 429
`reminder.too_soon` renders the `retry_at` plainly ("Ertaga yana eslatish mumkin"), not as an error.
Restore the §1.1 primer bullet in the SAME release. **Local-notification half (works at zero
coverage):** schedule local notifications for §4 ledger entries' due dates (due day 09:00 local +
overdue +3d); cancel on settle/void; cap at the OS's 64-pending limit with nearest-first priority.

## §7 M2 — Offline read cache  _(P1.3 — read slice; mirror of backend §8 for the queue later)_

New `Core/DiskSnapshotStore.swift` (actor; hand-add to pbxproj): JSON snapshots per user per
surface (balances, pairs list, pair history, groups, agreements list, ledger entries), written
behind the existing in-memory stores (`SessionScopedValueCache` `Core/SessionScopedValueCache.swift:3-41`,
`PairSnapshotRepository`'s 30s TTL, the `@Published` arrays in `HomeViewModel.swift:124-137` /
`ActivityViewModel` / `PairDetailViewModel`). Rules:
- File protection `.completeUntilFirstUserAuthentication`; store scoped by user id; **purged on
  logout and on account switch** (the Keychain-PII lesson: no data outlives its session's right to
  exist).
- Offline = render the snapshot with a persistent "offlayn — oxirgi holat" banner + timestamp. Never
  render cached data as live (no silent staleness).
- Reads only in this milestone. The write queue ships only after backend §8 lands, replays with the
  ORIGINAL Idempotency-Key per queued mutation, and surfaces per-item failure — never a silent drop.

## §8 M3 — Attachments client  _(P1.5 — mirror of backend §6)_

`APIClient` gains one multipart request path (`Core/APIClient.swift:71-93` is JSON-only today) —
one method, not a parallel client. PhotosPicker (iOS 16) on debt/expense/ledger/receipt detail;
client-side downscale to ≤2048px jpeg before upload; thumbnails in detail + full-screen viewer via
the signed-URL redirect; delete where backend allows. Attachment count renders on rows; content
loads lazily. VoiceOver labels: "Chek rasmi, 1 of 2".

## §9 M3 — Pair chat text  _(P1.8 — mirror of backend §7)_

Composer appears in the 1:1 money thread ONLY (no group composer). Messages interleave with money
events in the existing timeline; sent optimistically with retry-on-failure marker (Idempotency-Key
makes retry safe). Masking/moderation: messages decode through the SAME masking registry pass;
blocked-counterparty state disables the composer with the existing "blocked" affordance; every
message bubble carries the existing Report context menu. The pair thread's interactive-bubble gap
(`memory: the pair thread never renders the interactive bubble`) is closed as part of this work —
message and money bubbles share one renderer path.

## §10 M2 — Phase-0/1 polish that rides along

- **Push copy:** verify localized pushes (backend §5.3) render correctly with uz/ru device + app
  locale mixes; deep-link every new push type through the existing deferred-navigation path (the
  one-runloop `ChatsView.handlePendingNavigation` pattern — do not regress the tab-bar fix).
  **By milestone:** M2 wires `receipt_recorded`, `receipt_disputed`, `receipt_finalized` (the
  latter two deep-link to the receipt's timeline row), `due_today`, `due_overdue`,
  `manual_reminder`; M3 wires `message_received` (with §9) and `debt_void_requested` /
  `debt_void_resolved` (with §11.1); `ledger_match` and `ledger_claim_declined` ship with Cut 2
  behind the `ledger_claims` flag (scheduled with M4 per backend §16).
- **Agreement screen honesty:** until backend §10.1 is live on prod, the verification code renders
  text-only with no URL promise (current behavior — keep; the feasibility pass confirmed `/v/{code}`
  exists nowhere). When §10.1 deploys, the share sheet adds the link and the PDF gains the code.

## §11 M3 — Sweeteners client

### §11.1 Void / correct a live debt  _(EDIT-1)_
"Bekor qilish / toʻgʻrilash" on debt detail → explains the two-sided rule in one sentence, sends
`POST /debts/{debt}/void-request`, renders state from the debt payload's nullable
`void_request: {id, requested_by, status, created_at}` object (status ints per backend §9.1:
1 PENDING · 2 DECLINED · 3 CONFIRMED); handles 409 `debt.void_already_requested` and 409
`debt.not_voidable` inline; the counterparty gets an accept/decline card (same card pattern as §5)
off the `debt_void_requested` push, and the requester learns the outcome via `debt_void_resolved`. "Correct" = void-request + duplicate-with-prefill (§3) in one flow,
labeled "the old record is cancelled, a corrected one is created" — never an in-place edit of a
signed obligation.

### §11.2 Settled archive  _(ACT-2)_
Activity gains a "Yopilganlar" (Settled) segment backed by `GET /me/balances?state=settled` keyset
paging; settled §4 ledger entries appear in the same view (client-merged, chip-marked). Rows show
`settled_at` and link to the agreement where one exists (`/agreements` is the read path — never the
debt show payload).

### §11.3 Creditor-reshuffle honesty  _(NEW-CREDITOR-RESHUFFLE)_
Mirror backend §9.4: the group form's creditor picker visibly REMOVES the chosen creditor from the
debtor list (row animates out, caption "Kreditor qarzdorlarga kirmaydi"), per-head preview updates
with an explicit "N kishi boʻlinadi" line, and the 422 `debt.creditor_in_participants` renders
inline if it ever fires. No silent re-split, ever.

### §11.4 Group manage  _(GRP-1)_
Group profile gains Rename (owner/admin) and per-member Remove where backend §9.3 allows; the 409
`group.member_has_obligations` renders as the explanation it is ("Aktiv qarzlari bor — avval
yoping"), not a failure toast.

## §12 M4 — Phase 2 client bits

| Item | Work |
|---|---|
| **§12.1 Web-accept share** _(P2.1)_ | Creditor-side "Havolani yuborish" on debt/receipt detail: share sheet with the `/v/{token}` URL + a one-line uz/ru explainer. Render the counterparty's `channel: web_otp` signature honestly on the agreement screen ("web orqali OTP bilan tasdiqlagan") |
| **§12.2 Foreign numbers** _(P2.3)_ | `ContactPhoneNormalization.swift:36-7x` goes E.164 pass-through for counterparty entry (auth keeps +998); country-code prefix convenience UI on the §4 phone field (that field already accepts any E.164 since M1 — this is input ergonomics, not a validation change); remove the client-side +998 assumption from invite text |
| **§12.3 uz-Cyrl** _(P2.4)_ | Fourth language: `Resources/uz-Cyrl.lproj` (reviewed transliteration: 1454 keys at en/uz parity — ru currently has 1245 — plus the 3 `InfoPlist.strings` keys and `Localizable.stringsdict`), new `Language` case in `Core/LocalizationManager.swift:72-86` (rawValue `uz-Cyrl` works with the folder lookup as-is), locale `uz_Cyrl_UZ` at `:64-70`, fix `deviceDefaultLanguage` (`:53-56`) to map the device's `uz-Cyrl` script correctly, add to the switcher (`didSet` at `:10-19` already mirrors into `AppleLanguages`). Send `X-Locale: uz-Cyrl` (backend §12) |
| **§12.4 Witnesses** _(P2.5)_ | Two optional name+phone rows on both debt create forms (behind the same disclosure as the note field); rendered on the acceptance document card AND `AgreementDocumentCard` under "Guvohlar"; hashed-immutability means the fields lock after signing — communicate that in the form caption |
| **§12.5 Balances load-more** _(P2.6)_ | Thread `before_id` (backend §14) through the balances fetch; retire `meBalancesMaxLimit`'s single-page comment (`Core/APIEndpoints.swift:28, :183-206`); Home/Activity lists gain incremental load; the truncation banner survives only for the pre-deploy server |

## §13 QA, rollout, definition of done

**Per-milestone QA lanes:** (a) the phone-only matrix (§2.2) re-run every milestone; (b) offline
lane — airplane mode across every cached surface (§7); (c) moderation lane — blocked-user state
across chat/receipts/claims (§9, §5, §4); (d) accessibility spot-lane — Dynamic Type XXL + VoiceOver
on every NEW screen this spec adds (the A11Y-SIZE regression class); (e) the debug rig gains
`-ui-state-debug` states for: ledger entry (open/part-settled/settled), receipt (all 4 states),
claim card, offline banner, void flow.

**Release train:** M0 rides build 50's submission (§0 gate). M1 = build 51: §2 + §3 + §4 Cut 1.
M2 = build 52: §5 + §6 + §7 + §10's M2 push set. M3 = build 53: §8 + §9 + §11 + §10's M3 push set.
M4 = build 54: §12 + §4 Cut 2 claims (the `ledger_claims` flag flips with M4 per backend §16). Phased release
ON for every build; halt criteria = any spike of probe-class errors or a crash rate over baseline.
What's New notes in uz + ru name the fixes in reviewer vocabulary each release ("Endi pul
olganingizni oʻzingiz yozasiz") and the 84 bargaining reviews get developer replies as their price
ships (tracked from the sim's review wall as the proxy list for real launch reviews).

**Definition of done (iOS):**
1. Full suite green + new unit tests for: review-prompt guards, ledger merge ordering, receipt state
   machine rendering, fingerprint keys for `/receipts`, offline snapshot purge-on-logout.
2. The §2.2 phone-only matrix passes with zero blank surfaces and zero error-styled gates.
3. Every new mutating call sends `Idempotency-Key`; every new list decode is lenient; every new enum
   decode is nil-tolerant — verified by tests, not review.
4. A zero-coverage user (no counterparties installed) can: sign in with SMS only, skip at step 3
   without touching the passport form, write/settle/void ledger entries, attach a photo, get due-day
   local reminders, and read everything offline. That sentence is the 46-persona 1★ band's fix — it
   is the acceptance test that matters most.
5. No regression on the standing invariants: tab-bar visibility, keyboard-resign-on-pop, masking
   single-pass, exact-currency in attested figures.
