# Remediation spec — rejection of 2026-08-04 (build 47)

Submission ID `c9f0e241-e1a0-4c67-96ad-210ecc7db443`. Two guidelines cited:
**2.3.6** (age rating) and **1.2** (user-generated content).

This document is the build plan. Every file path is real and was checked against
the current tree; every backend path is in `~/Desktop/wepay` (the real backend —
the vendored `backend/` sketch in this repo is not authoritative).

---

## 0. Read this first: do not contest the UGC finding

Qarz Qurs has no free-text messaging. The "chat" is a timeline of financial
events. That distinction will not survive review, because:

- the tab is labelled **Chats**, renders bubbles, and carries an unread badge;
- users type free text that another user reads — obligation `title`, obligation
  `note`, group `title`, and their own display name;
- the moment you set **Messaging and Chat → Yes** to clear 2.3.6, you have
  conceded that the app has messaging, which is what makes 1.2 apply.

The two rejections are consistent with each other. Arguing either one costs
review cycles and loses. Build the five precautions.

---

## Part A — Guideline 2.3.6, age rating

**No code. No build. App Store Connect only.**

App Store Connect → Qarz Qurs → App Information → Age Rating → Edit → set
**"Messaging and Chat"** to **Yes**.

Consequence to expect: the computed rating rises (13+ or higher). Uzbekistan is
the only storefront, and the app is Finance-category, so the commercial impact is
nil — but the rating change is visible on the product page.

This can be saved without a new binary and should be done immediately, before the
1.2 work lands, so that half of the rejection is provably cleared.

---

## Part B — Guideline 1.2, the five precautions

Apple's list, verbatim, mapped to current state:

| # | Apple's requirement | State today |
|---|---|---|
| B1 | Terms (EULA) agreed to, with no tolerance for objectionable content or abusive users | Missing — see below |
| B2 | A method for filtering objectionable content | Missing entirely |
| B3 | A mechanism for users to flag objectionable content | Missing entirely |
| B4 | A mechanism to block abusive users, notifying the developer and removing content from the feed instantly | Missing entirely |
| B5 | Developer acts on reports within 24 hours | No queue, no process |

### What already exists and can be reused

The legal subsystem in wepay is complete and good. `app/Domain/Legal/` holds
`LegalDocument`, `LegalDocumentVersion`, `LegalAcceptance` models plus
`RecordLegalAcceptancesAction`, `ListRequiredLegalDocumentsAction`,
`GetUserLegalStatusAction`, `EnsureRequiredLegalDocumentsAcceptedAction`.

Two facts make B1 cheap:

1. **`GET /legal/required` is public.** `routes/api.php:95` registers it outside
   the `auth:sanctum` group, and
   `ListRequiredLegalDocumentsController` resolves the bearer token by hand
   specifically so the endpoint works with no token at all. A pre-login screen
   can fetch the document.
2. **`legal_acceptances.user_id` is nullable** and the table also carries
   `user_identity_verification_id`. Acceptance can be recorded before a user row
   exists.

The iOS side already renders legal documents: `LegalReacceptanceView`
([App/QarzQursApp.swift:489](../App/QarzQursApp.swift#L489)) and
`LegalDocumentReviewCard` ([App/QarzQursApp.swift:569](../App/QarzQursApp.swift#L569)),
driven by `AppState.requiredLegalDocuments`
([App/AppState.swift:284](../App/AppState.swift#L284)) and
`acceptRequiredLegalDocuments()` ([App/AppState.swift:482](../App/AppState.swift#L482)).

**The gap is purely that this gate runs after authentication.** It is reached
from the authed root, keyed on `currentUser?.legal?.acceptanceRequired`
([App/AppState.swift:290](../App/AppState.swift#L290)). Apple asked for the EULA
"presented to users **before** registering or logging in".

---

## Can this be done on iOS alone?

**To pass review — almost. To honour what the EULA promises — no.** The split:

| Precaution | Client-only viable? | Why |
|---|---|---|
| B1 EULA gate | **Yes** | Bundle the terms, show a checkbox, persist locally. The reviewer only ever sees UI. Backend recording is an audit-trail upgrade, not a review requirement. |
| B2 Filter | **Yes** | Filter on **write** (before POST) *and* on **render** (mask incoming text). Render-side filtering is what covers content authored by an old or patched client, and it is invisible to Apple either way. |
| B3 Report | **Weakly** | The report must reach a human. `MFMailComposeViewController` technically does this, but breaks with no Mail account configured and leaks the reporter's address. One endpoint is the honest answer. |
| B4 Block | **Yes, for Apple** | A local blocked-id set removes content from the feed instantly — literally what Apple asks. Two real gaps: the list dies on reinstall/new device, and a blocked user can still open **new financial obligations** against you. |
| B5 Act in 24h | **No** | You cannot remove content from other people's devices, or eject an account, from a client. This is irreducibly server-side. |

So B5 is the hard floor. Except — see B5 below — **ejection is already built and shipped**: `UserStatusEnum::SUSPENDED`, the admin status route, and login enforcement all exist today. That collapses the mandatory backend down to:

1. one terms document row (data, not code);
2. one reports table + endpoint + a Slack alert on the already-configured channel;
3. a way for a moderator to blank an offending `title`/`note`.

Everything else can ship from the client. Recommended split is in **Build order** at the end: iOS carries B1, B2 and the instant half of B4; the backend carries B3, moderation, and block persistence.

**Do not ship a Report button that POSTs to a 404.** Build 40 died precisely
that way. Either the endpoint is deployed to prod before build 48 is uploaded,
or the report path falls back to mail compose in that build.

---

## B1 — EULA before sign-in

### B1.1 Backend: publish a terms document with the zero-tolerance clause

Create a `legal_documents` row, `type = terms`, `code = terms_of_use`, and a
current `legal_document_versions` row whose `body` contains the clause below.
Whatever mechanism you use elsewhere to seed documents (there is a
`SyncLegalDocumentsFromConfigAction`) is fine; the requirement is only that the
document is returned by `GET /legal/required?context=auth`.

`acceptance_text` is what the checkbox label renders, so keep it short.

Required clause — Apple looks for exactly this shape of language, so do not
soften it. Store all three languages (`en`, `ru`, `uz`); the app ships
`Resources/{en,ru,uz}.lproj`.

> **Objectionable content and abusive behaviour**
>
> Qarz Qurs has zero tolerance for objectionable content and for abusive users.
> You agree not to submit, transmit, or display any content that is offensive,
> obscene, hateful, threatening, harassing, defamatory, sexually explicit, or
> that promotes violence or discrimination, and not to harass, threaten, or
> abuse any other user through this application — including in obligation
> titles, notes, group names, and your own display name.
>
> Any user may report content and may block another user. Reported content is
> reviewed and, where it breaches these terms, removed within 24 hours, and the
> account responsible for it is suspended or terminated. We may remove content
> and terminate accounts for a breach of this section without notice and at our
> sole discretion.

Also verify the document is reachable at a public URL, alongside
`https://qarz-qurs.uz/privacy`, since the App Store listing needs an EULA URL if
you are not using Apple's standard EULA.

### B1.2 iOS: gate the welcome screen

Target: `AuthWelcomeView` in
[Features/Auth/AuthViews.swift](../Features/Auth/AuthViews.swift) — it currently
renders a bare `Link` to the privacy policy around line 195, with an always-enabled
`AuthPrimaryButton` in the bottom `safeAreaInset`.

Change to:

1. On appear, fetch `GET /legal/required?context=auth` unauthenticated. Add
   the call through a small `AuthLegalGateViewModel`; the `legalRequired(context:)`
   path already exists in
   [Core/APIEndpoints.swift:125](../Core/APIEndpoints.swift#L125).
2. Render a **checkbox row** above the primary button:
   `[ ] I have read and agree to the Terms of Use and Privacy Policy`, with both
   names as inline links that open the full document **in-app** (reuse
   `LegalDocumentReviewCard`, which already renders `body` — do not send the
   reviewer to Safari, they want to see it inside the app).
3. `AuthPrimaryButton.isEnabled` becomes `hasAgreed && !isLoading`. Today it is
   hard-coded `true`.
4. Hold the accepted `content_hash` and `legal_document_version_id` in
   `AuthViewModel`. After `verify-otp` returns a token, POST them to
   `/legal/acceptances` with `context: "auth"`. `AppState.acceptRequiredLegalDocuments()`
   ([App/AppState.swift:482](../App/AppState.swift#L482)) already builds this
   request shape — extract the body construction so both call sites share it.
5. If the network fetch fails, fall back to a **bundled copy** of the terms and
   still require the checkbox. The gate must never be skippable because the
   backend is unreachable — a reviewer on a bad hotel network who gets past the
   gate is an automatic re-rejection.

Failure mode to avoid: a passive "by continuing you agree" footnote. Apple's
letter says the agreement must be *presented*. An explicit affirmative control
is what passes.

### B1.3 Keep the post-login gate

Do not delete `LegalReacceptanceView`. It still handles version bumps for
existing users. The two gates coexist: pre-auth for first agreement, post-auth
for re-acceptance.

---

## B2 — Filtering objectionable content

Filter server-side. A client-only filter is defeated by a patched client, and
the reviewer cannot see it either way — but the App Review reply will claim it
exists, so it must actually exist.

### B2.1 Every free-text field that reaches another user

Verified list of validation sites in wepay:

| Field | Controller |
|---|---|
| `title`, `note` | `Api/Pairs/Debts/CreatePairDebtController.php:54` |
| `title`, `note` | `Api/Pairs/Expenses/CreatePairExpenseController.php:39` |
| `title`, `note` | `Api/Pairs/BorrowRequests/CreatePairBorrowRequestController.php:32` |
| `title`, `note` | `Api/Groups/Expenses/CreateExpenseController.php` |
| `title`, `note` | `Api/Groups/ExpenseBundles/CreateExpenseBundleController.php` |
| `title` | `Api/Pairs/ObligationConsolidations/CreatePairObligationConsolidationController.php` |
| `title` | `Api/Pairs/ObligationConsolidations/PreviewPairObligationConsolidationController.php:28` |
| `full_name` / `first_name` / `last_name` | `Api/User/UpdateUserNameController.php` |
| group `title`, `description` | group create/update |

**Side finding worth fixing while you are here:** `note` is validated as
`['nullable', 'string']` with **no `max:`** in every controller above, while
`title` is capped at 255. An unbounded note is both a UGC surface and a payload
risk. Cap it — `max:2000`.

### B2.2 Implementation

New domain `app/Domain/Moderation/`, matching the existing layout
(`Models/`, `Actions/`, `Enums/`, `Exceptions/`):

- `Actions/ScreenTextAction.php` — takes a string and a field label, returns a
  verdict (`clean` / `blocked`).
- `Enums/ModerationVerdictEnum.php`.
- `Exceptions/ObjectionableContentException.php` → renders HTTP 422 with error
  code `moderation.objectionable_content`.
- A wordlist in `config/moderation.php` or a `moderation_terms` table, covering
  **Uzbek (Latin + Cyrillic), Russian, and English** profanity, slurs, and
  threats. Normalise before matching: lowercase, strip diacritics, collapse
  repeated characters, and map common leet substitutions — otherwise `s3x` and
  `sssex` walk straight through.
- A `ValidationRule` wrapper so the rule reads inline:
  `'title' => ['required', 'string', 'max:255', new NotObjectionable]`.

Add the corresponding code to
[Core/ErrorMessageResolver.swift](../Core/ErrorMessageResolver.swift) — it maps
server error codes to localized keys, and there is a `case "legal.acceptance_required"`
at line 311 to copy the shape from. Without it the user gets the generic
fallback and will not know which field was rejected.

Optional but recommended: a client-side pre-check on the same wordlist so the
user sees the error before a round trip. Never rely on it alone.

---

## B3 — Flagging objectionable content

### B3.1 Backend

Migration `create_content_reports_table`:

```
id
reporter_user_id      → users, cascadeOnDelete
reported_user_id      → users, nullable, nullOnDelete
reportable_type       string(64)   // obligation | expense | debt | borrow_request | group | user
reportable_id         unsignedBigInteger
context               string(32)   // pair | group | profile
reason                string(64)   // enum below
details               text nullable
status                string(32)   // pending | reviewing | actioned | dismissed
snapshot              json         // the offending text AT REPORT TIME
reviewed_by_admin_id  nullable
reviewed_at           timestamp nullable
resolution_note       text nullable
timestamps
unique(reporter_user_id, reportable_type, reportable_id)
index(status, created_at)
```

`snapshot` matters: if the reporter blocks the author and the content is hidden,
or the author edits it, the moderator must still see what was reported.

Reason enum: `spam`, `harassment`, `hate_speech`, `sexual_content`, `violence`,
`fraud`, `other`.

Routes, inside the `auth:sanctum` group in `routes/api.php`:

```
POST /reports              StoreContentReportController      name: reports.store
GET  /reports/reasons      ListReportReasonsController       name: reports.reasons
```

Throttle `POST /reports` — reuse the `throttle:` middleware pattern already used
for `auth-otp` at `routes/api.php:97`. A report endpoint is an abuse vector in
its own right.

On store: persist, then **notify the developer**. Apple requires this. Route it
through `app/Domain/Notifications/` to an email/Telegram sink that a human
actually watches.

### B3.2 iOS

- Add `case reports` and `case reportReasons` to the `Path` enum in
  [Core/APIEndpoints.swift](../Core/APIEndpoints.swift) plus their arms in the
  `path` switch (~line 246 onward).
- Add `Report` to the shared long-press menu:
  `appMoneyContextMenu` at
  [Core/DesignSystem.swift:1388](../Core/DesignSystem.swift#L1388). It already
  takes optional handlers and shows each verb only when supplied, so add
  `onReport: (() -> Void)? = nil` and a `Label("menu_report".localized, systemImage: "flag")`
  in `.destructive` role. Every bubble in
  [Features/Chats/MoneyConversationBubble.swift](../Features/Chats/MoneyConversationBubble.swift)
  picks it up — `MoneyChatInteractiveBubble` calls this modifier on both
  branches of its body, so one change covers pair and group timelines.
- Also surface it in `ChatItemSummaryActionsSection`
  ([Features/Chats/MoneyConversationSummarySections.swift:71](../Features/Chats/MoneyConversationSummarySections.swift#L71))
  — a context menu alone is discoverable to you but not to a reviewer following
  a script. **Put a visible Report control in the detail sheet.** This is the one
  they will film.
- New `ReportContentSheet`: reason picker, optional details field, submit,
  confirmation.

---

## B4 — Blocking abusive users

Apple's wording is specific: blocking "should also notify the developer of the
inappropriate content and should remove it from the user's feed **instantly**."

### B4.1 Backend

Migration `create_user_blocks_table`:

```
id
blocker_user_id  → users, cascadeOnDelete
blocked_user_id  → users, cascadeOnDelete
reason           string(64) nullable
created_at
unique(blocker_user_id, blocked_user_id)
index(blocked_user_id)
```

Routes in the `auth:sanctum` group:

```
GET    /me/blocks              ListUserBlocksController
POST   /me/blocks              StoreUserBlockController      body: { user_id, reason? }
DELETE /me/blocks/{user}       DestroyUserBlockController
```

`app/Domain/Moderation/Actions/BlockUserAction.php` must, in one transaction:

1. insert the block;
2. hide that user's content from the blocker's feeds;
3. notify the developer sink (Apple asks for this on block, not only on report).

**The hard part is (2), and it collides with the domain.** Qarz Qurs is a debt
ledger. You cannot make a ₩1,000,000 obligation disappear because someone was
rude — that would be a financial-integrity bug far worse than the rejection.

The rule that satisfies both:

- **Suppress the user-authored text**, not the money. A blocked counterparty's
  `title` and `note` render as a neutral placeholder
  (`"content_hidden_blocked".localized` → "Content from a blocked user").
  Amounts, dates, status, and balances stay exactly as they are.
- **Hide the conversation from the Chats list** — the pair thread drops out of
  `ChatsView`, which is the "feed" a reviewer will look at.
- **Block new interaction**: reject `POST` create-obligation calls between a
  blocked pair with `moderation.user_blocked` (422).
- **Do not** alter balances, and **do not** silently delete obligations.

Document this in the App Review reply so the reviewer understands why the row
still exists with the text removed.

Existing list endpoints must filter: `/users`, `/contacts`, `/pairs`. A blocked
user should not be findable to start a new pair with.

### B4.2 iOS

- `Path` cases: `blocks`, `createBlock`, `deleteBlock(userId:)`.
- **Block entry point:**
  [Features/Pairs/PairUserInfoView.swift](../Features/Pairs/PairUserInfoView.swift)
  — it is the counterparty profile sheet and has no destructive section yet. Add
  one at the bottom: **Block user** (destructive, with confirmation alert
  explaining that history is preserved but text is hidden), and **Report user**.
- Add `Block user` to the bubble context menu too, via the same
  `appMoneyContextMenu` extension.
- Hold blocked ids in `AppState` so suppression is instant and local — do not
  wait for a refetch. `SessionScopedValueCache`
  ([Core/SessionScopedValueCache.swift](../Core/SessionScopedValueCache.swift))
  is the right home for the set.
- Apply suppression where text is turned into presentation:
  `MoneyChatPresentationSupport.itemPresentation` and its callers in
  [Features/Chats/MoneyChatPresentationSupport.swift](../Features/Chats/MoneyChatPresentationSupport.swift).
  Swapping `title` there covers every bubble, summary sheet, and share receipt in
  one place.
- Filter the thread list in
  [Features/Chats/ChatsViewSupport.swift](../Features/Chats/ChatsViewSupport.swift).
- **Unblock** must exist — put it in Profile under a new "Blocked users" row in
  [Features/Profile/ProfileViewSections.swift](../Features/Profile/ProfileViewSections.swift),
  near the existing legal links (~line 451).

---

## B5 — 24-hour moderation

The commitment is operational; the tooling makes it real.

- Admin queue: `routes/admin.php` follows a `can:` ability pattern (see the
  legal-documents block at lines 53–67). Add
  `admin.content_reports.view` / `.action` abilities and:
  `GET /admin/content-reports`, `PUT /admin/content-reports/{report}/action`
  (remove content + suspend author), `PUT /admin/content-reports/{report}/dismiss`.
  The panel is Inertia (`inertiajs/inertia-laravel` in `composer.json`), so add
  a page component alongside the existing admin views.
- **Ejecting a user is already fully built — write nothing.** `UserStatusEnum`
  (`app/Domain/Users/Enums/UserStatusEnum.php`) has `BLOCKED = 2` and
  `SUSPENDED = 3`; `PUT /admin/users/{user}/status` is already routed with the
  `admin.users.status.update` ability (`routes/admin.php:75`); and login already
  refuses any non-`ACTIVE` user in two places —
  `Domain/Auth/Actions/VerifyPhoneOtpAction.php:89` and
  `Domain/Auth/Actions/ResolveConfirmedPhoneAction.php:45`. Setting the status
  ejects the account and leaves their obligations intact, which is exactly the
  required behaviour.
- **The developer-notification transport already exists too**: `config/services.php`
  is wired for Slack (`slack.notifications.bot_user_oauth_token` + `channel`) and
  SES. Point new-report alerts at the Slack channel; no new transport to build.
- Alerting: any new `pending` report pages a human. An SLA nobody is paged for
  is not an SLA.
- Keep a log. If a future rejection questions the process, timestamps in
  `content_reports.reviewed_at` are the evidence.

---

## Build order

### Phase 0 — today, no code (30 min)

1. App Store Connect → set **Messaging and Chat = Yes**. Clears 2.3.6 outright.
2. Seed the `terms_of_use` legal document with the §B1.1 clause, in `en`/`ru`/`uz`.
   Data entry through the existing admin legal-documents screens — no code.
3. Publish the terms at a public URL next to `/privacy`, and put that URL in the
   App Store listing's EULA field.

### Phase 1 — backend, small and mostly assembly (~1 day)

Everything here is additive; nothing existing changes behaviour.

| Task | New code |
|---|---|
| `content_reports` table + `POST /reports` + `GET /reports/reasons` | 1 migration, 2 controllers, 1 action |
| Slack alert on new report | ~20 lines against the configured channel |
| `user_blocks` table + `GET/POST/DELETE /me/blocks` | 1 migration, 3 controllers, 1 action |
| Block filtering in `/users`, `/contacts`, `/pairs` | query scopes |
| `NotObjectionable` validation rule + wordlist | 1 rule, 1 config file |
| `max:2000` on every `note` | one-line edits |
| Admin: report queue + "blank this text" + dismiss | Inertia page + 3 routes |
| Eject a user | **nothing — already shipped** |

Deploy to prod **before** build 48 is uploaded. The reviewer hits prod.

### Phase 2 — iOS (~2–3 days)

1. B1 welcome-screen gate, with the bundled-terms fallback so it cannot be
   skipped when the network fails.
2. B2 filter on write and on render.
3. B4 block: local set for instant suppression, synced to `/me/blocks`.
   Suppression lands in `MoneyChatPresentationSupport.itemPresentation` so every
   bubble, summary sheet and share receipt inherits it.
4. B3 report sheet — context menu **and** a visible control in the detail sheet.
5. Unblock list in Profile.
6. Error codes `moderation.objectionable_content` and `moderation.user_blocked`
   in `ErrorMessageResolver`.
7. Localize every new string into `Resources/{en,ru,uz}/Localizable.strings` —
   all three, not just English; the reviewer runs the Uzbek storefront build.
8. Bump `CURRENT_PROJECT_VERSION` to 48 (`Qarz-Qurs.xcodeproj/project.pbxproj`,
   two places).

### Phase 3 — before upload

Record the physical-device video (EULA → flag → block), paste it into App Review
Information → Notes, and reply to the rejection message describing each fix.

### If you must ship iOS-only

Drop Phase 1, and in Phase 2 replace the report POST with `MFMailComposeViewController`
to a monitored address, and keep blocks device-local. This will most likely pass
review. It leaves you unable to remove content from other users' devices, and
leaves blocks dying on reinstall — so treat it as a bridge, with Phase 1 landing
in build 49, not as the destination.

## Test coverage to add

`QarzQursTests/` already asserts legal URLs (`AppCapabilitiesTests.swift:1647`).
Mirror that discipline:

- welcome-screen CTA stays disabled until agreement is recorded;
- the agreed `content_hash` is the one POSTed after OTP;
- a blocked user's `title` resolves to the placeholder, and the **amount does
  not change**;
- blocked threads are absent from the Chats list;
- `moderation.objectionable_content` and `moderation.user_blocked` resolve to
  real localized strings, in all three languages, not the fallback.

## Before resubmitting

Apple also asked for a screen recording captured **on a physical device**
showing the EULA, the flag mechanism, and the block mechanism, placed in the
Notes field of App Review Information. Code alone will not clear this rejection.
