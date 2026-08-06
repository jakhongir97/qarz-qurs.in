# Backend contract delta — iOS, 2026-08-06

Against the handoff written for `dev @ c78933b`, vendored here as
`DesignReviews/2026-08-06-mobile-integration-handoff.md` (and refreshed at
`backend/docs/startup-project-kit/12_MOBILE_INTEGRATION_HANDOFF.md`, which was
still carrying the pre-rewrite version describing the deleted borrow-request /
disbursement endpoints).

This document is the companion to `2026-08-05-backend-asks.md`. §0.0 of the new
handoff answers that note point for point; the table below records what the
client actually changed as a result, and what it deliberately did not.

**The headline:** most of this handoff was already shipped. The 2026-08-05
contract work (`32516b3`, `979bd03`) had already landed the `features` node, the
report/block surfaces, per-author masking and the rewritten cash-loan flow. What
remained was one genuinely new backend behaviour, four real defects, and a large
amount of contract prose that had gone stale — which in this codebase is a defect
in its own right, because the comments are where the contract is recorded.

---

## 1. The one genuinely new backend change

**MyID completion no longer calls the session-recovery endpoint.**

Completion used to call `GET /api/v1/sdk/sessions/{id}` before exchanging the
code. MyID documents that endpoint as session *recovery* — for when the code is
lost in transit — not as a step in the flow, and calling it was why every dev
completion failed with `400 identity.myid.request_failed` within 9–15 seconds of
the session being created. Completion now goes straight from the SDK code to
`GET /api/v1/sdk/data?code=`.

Two codes disappear with it, and the handoff says to drop any handling:

- `identity.verification.session_not_closed`
- `identity.myid.session_job_missing`

The client carried a purpose-built branch for the first. It kept the MyID session
alive on that code and told the user to wait, which was correct against the old
backend and is now unreachable. Removed, along with the resolver case and the
copy in all three languages.

The binding that lost call provided is **not** lost: `subject_mismatch` still
rejects a code minted by another user's session, by comparing the passport MyID
returns against the one the session was opened for.

> We had already reached the right answer on ask 8 ahead of the doc:
> `session_binding_missing` was mapped to `auth_myid_upstream_retry` and excluded
> from the spent-session family. §0.0 confirms that reading — the only reachable
> throw site is in the MyID gateway, firing on a malformed upstream response.

---

## 2. Answers to the 2026-08-05 asks, and what we deleted

| # | Ask | Answer | What changed here |
|---|---|---|---|
| 3 | `auth-otp` limiter dropped `Retry-After` | **Fixed**, and `moderation-reports` with it | The 60-second guess is no longer the normal path for any 429. It survives only as a floor for an answer that reached the app with the header *and* the body field stripped — a proxy, not the API. Every comment asserting a limiter sends no number is gone. |
| 4 | `/enums` published no `features` node | **Fixed** | Already decoded. What changed is precedence: the flag is now primary and the list 404 is a **veto**, which is the inverse of what shipped. See §3 below. |
| 6 | `/me/devices/register` behind `identity.verified` | **Fixed**, further than asked — now plain phone-authenticated | Already landed in `0f72ee7` / `055b1dd`. No further change. |
| 2 | Acceptance hash rotates at UTC midnight | **Not fixed** | Keeping refetch-and-retry on `409 obligation_acceptance.document_hash_mismatch`. |
| 1 | No `ru` acceptance document | **Open — product decision** | Keeping `X-Locale: en` for Russian users and the disclosure line on the signing sheet. No client change needed if a `ru` variant ever ships. |
| 5 | `cash_payment_requests.expires_at` never written | **Confirmed: indefinite is intended** | Our fix — treat PENDING as valid until acted on, honour `expires_at` only if populated — is correct and stays. |
| 7a | `idempotent_replay` placement asymmetric | **Confirmed, unchanged** | Still handling both placements. |
| 8 | Are `session_binding_missing` / `existing_pinfl_missing` reachable? | **Partly** | Copy already treats it as an upstream fault. No change. |

Two corrections §0.0 makes to what that note assumed, both of which the client
already had right: `moderation.objectionable_content` is only ever a field error
(the resolver deliberately omits it from the top-level table), and the terms
document's code is `qarz_qurs_terms` with type `public_offer`.

---

## 3. Defects found and fixed

An eight-dimension audit of the client against the full handoff produced 56
findings; 37 survived adversarial verification. Deduplicated, the real behaviour
defects were:

**Consolidation capability was read out of an error code.** `PairChatView` read
`isConsolidationAvailable ?? capabilities.obligationConsolidationEnabled` — the
404 probe first, the `features` flag only as a fallback. §15.1 says "Stop
inferring it from the 404." Two concrete consequences: a 200 kept the entry point
lit after an admin turned the feature off, and once a 404 latched the probe to
`false` the guard in `refreshConsolidationProposalsSnapshot()` stopped the route
ever being probed again, so an operator turning it back on could never reach that
screen. The flag is now primary, the 404 is a downward-only veto, and
`applyConsolidationCapability(_:)` lifts a latched veto when `/enums` reports the
feature back on. The unused `canProposeConsolidation` — the last `== true`-only
reading — is deleted.

**A symmetric block leaked acceptance-document text.** Blocking is symmetric, but
`GET /me/blocks` returns only the ids the *viewer* blocked. When the counterparty
is the one who blocked, the local set is empty and every client-side decision in
`ObligationAcceptanceDocument` answered "not blocked". The server's half of the
symmetry is `content_hidden` on the enclosing row — and it deliberately does not
reach inside `acceptance_document`, because `content_hash` covers that exact text
(§13.8.1, last paragraph). So the row masked and the sheet beneath it printed the
same words. The parent's signal is now carried into the nested decode.

Two traps worth recording, because the first version of the fix hit both:

- Passing `anyPartyBlocked` reintroduces the exact defect `979bd03` fixed — it is
  true whenever *any* named party is blocked, including when the words on the
  document are the reader's own.
- A consolidation's `content_hidden` can be raised by the **reviewer's**
  `rejection_reason` alone, so the row flag would blank the **requester's** title.
  That branch carries a requester-specific signal instead.

**The cash-payment-request `reason` had no screening.** §13.8.1 names it as the
only free-text field in the app with no server-side screening at all. It was
collected in a SwiftUI `alert`, which accepts only controls and a static message
and re-renders neither while presented — so a live advisory was unreachable, and
§13.8.2 forbids the alternative of gating submission on the client check. Both
the dispute and cancel prompts are now `CashRequestReasonSheet`, with the
advisory notice and the character counter the field never had. The modifiers'
signatures are unchanged, so all six mount points were untouched.

**Every terms acceptance was recorded with null evidence.** §1.1 is explicit that
`POST /legal/acceptances` ignores the `X-Device-ID` / `X-App-Version` headers and
reads only the body fields. `LegalAcceptanceRequest` carried one key. The
participant decisions already did this correctly; the legal route now matches.
§0.3 makes this the common path rather than a rare one — the terms version bumped
to `2026-08-05`, so every existing user re-accepts.

**Clearing a display name froze the legal name into it.** §5.5 now states that
`display_name: null` or `""` clears it. The client sent the legal name instead, on
a backend belief the new contract contradicts, which left `display_name`
permanently non-null holding a frozen copy of the MyID name — so §4's fallback
became unreachable for that account and a later legal-name change never reached
what contacts see.

Smaller ones: the borrow-request composer was the last create form with no
title/note clamp or counter (§0.3's 2000-character `note` cap); the
cash-request `reason` was cut with `prefix` (grapheme clusters) rather than
`ComposerTextClamp` (code points, what Laravel's `max:` counts);
`obligation_consolidation.principal_only_cash_loan_not_supported` had no
localized copy; and the pay button read "Record cash payment" against §19 rule 7,
which is emphatic that `POST /pay` records nothing.

---

## 4. Stale contract prose corrected

This codebase records the contract in its comments, so these were treated as
defects rather than cosmetics:

- Three sites claimed `/enums` publishes no top-level `features` node and that
  `obligationConsolidationEnabled` "cannot ever become true".
- Four sites claimed one or both throttle limiters send no `retry_after`, one of
  which was the stated justification for `ReportContentSheet` refusing to render
  a countdown.
- `AuthRetryAdvice` said `APIError.serverError` "does not carry `retry_after`
  yet" — a conformance that had already shipped.
- A doc block in `PairChatSections` still described the deleted disbursement flow
  (`APPROVED_AWAITING_DISBURSEMENT`, `FAILED_RETRYABLE`, a sweep into DISPUTED)
  and called DISPUTED terminal. §11.7 says the opposite: DISPUTED and
  EXPIRED_UNCONFIRMED are both still unresolved, and both buttons stay live.
- The borrow-request status map named status 4 `DISBURSEMENT_IN_PROGRESS`; §15.2
  says `AWAITING_BORROWER_RECEIPT`.
- `Contact.isVerified` was documented as a key the backend never emits. §13.1
  lists it. The decode still defaults to `true` on absence — failing open costs
  one refused tap, failing closed disabled the entire Friends list once before.

---

## 5. Raised, not acted on

Three findings were verified as real but are **not** ours to decide alone:

**The obligation acceptance document is rendered as client-authored translated
prose, not verbatim.** `displayAcceptanceText` / `displayLegalNote` /
`displayCheckboxLabel` substitute app-catalogue strings for the server's own
text on every debt and expense acceptance. §19 rule 6 says render verbatim. But
§18 records that the obligation acceptance document "is not localized at all —
every debt/expense is signed in English, for every user", which is why the
substitution exists: rendering verbatim shows Uzbek and Russian users an English
legal instrument they are about to sign. `content_hash` is echoed back untouched
either way, so no signature is affected. **This is a legal/product call**: ship a
localized document server-side (which removes the conflict entirely), or accept
that the displayed prose is a translation of the hashed text. Cash-loan documents
are unaffected — those are server-localized and already rendered verbatim.

**`DELETE /me` is unreachable from a phone-only session.** §2.8 requires it be
available "too — leaving must never be harder than joining". The only deletion
affordance lives in `ProfileView`, which is inside the main tabs, which require
`isOnboardingComplete`. A user sitting on the MyID step with a live phone token
has no route to it. This is a pre-existing gap rather than something this handoff
changed, and closing it means new UI in the auth flow — scoped separately.

**The `overdue` block is surfaced nowhere.** §7.4: "This is already in every
payload and is currently surfaced nowhere in the app." Still true.
`formal_notice_available` flips at 31 days and `evidence_package_recommended` at
90, and neither reaches a screen.

---

## 6. Still open on the backend

Unchanged from §18, and none of them client-fixable:

- `GET /activity/export.csv` does not exist, so the export button cannot work.
- The overdue acceptance hash still rotates at UTC midnight.
- No `ru` cash-loan acceptance document.
- The obligation acceptance document is not localized at all.
- No cancel/void for an **active** debt; `CANCELLED(4)` is never set.
- No creditor-side "record received".
- `cash_payment_requests.expires_at` is never written and nothing sweeps it.

## 7. A contradiction inside the handoff itself

§13.4 still says of `POST /me/devices/register`: "Register **after** MyID — this
endpoint is behind the gate." That contradicts §0.0 ask 6, §2.6 and §18, which
all state it is now plain phone-authenticated. We have followed the three
concurring sections. Worth a one-line fix in the next revision of the doc.
