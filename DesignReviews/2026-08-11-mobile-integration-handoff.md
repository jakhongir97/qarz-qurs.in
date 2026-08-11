# Mobile Integration Handoff (iOS)

**Backend:** `dev` · **Written against the code as of 2026-08-10**, including the
App Store Review 1.2 content-safety work (§0.3, §13.7, §13.8) and the contract
fixes answering the 2026-08-05 backend-asks note (§0.0).

**Read §0.0.10 – §0.0.14 before you write any code against this build.** Between
them they delete four endpoints, remove three request fields, renumber a
participant enum whose old numbers meant the *opposite* thing on the sibling
record, and change every `content_hash`. Two of them let you delete a workaround:

| | |
|---|---|
| §0.0.10 | Six pay endpoints became two. `counterparty_user_id` settles up with one person across every scope you share. |
| §0.0.11 | **`3` meant *accepted* on a debt and *rejected* on an expense.** One enum now. Fix your mapping first. |
| §0.0.12 | A settled debt can finally be closed. |
| §0.0.13 | `GET /agreements` — download the signed agreement between two people. |
| §0.0.14 | **Your ask #2 is fixed.** The acceptance hash no longer moves at midnight. Delete the refetch-and-retry. |
| §0.0.2b | **New.** Terms before the record on expenses: `POST …/expenses/review` → sign → create. |
| §0.0.2c | **Behaviour change.** Accepting after a bundle was finalized now creates the obligation it used to swallow. |
| §0.0.13 | **Updated.** `GET /agreements` now returns `verification` — the public code and URL for the QR. |

This replaces every earlier version of this file and every earlier handoff note.
Where this document and any older doc, Postman export or Slack message disagree,
**this one is correct**.

Read these even if you have integrated before:

- **§0.0** — the answers to your 2026-08-05 backend-asks note. Three of the
  eight are fixed and let you delete a workaround; the rest are answered so you
  can stop guessing. It also corrects two things that note assumed.
- **§0.1–0.5** — everything that changed since the 2026-07-27 handoff (`07549e8`).
- **§11 Cash loans** — this flow was **rewritten from scratch**. Nothing about the
  old borrow-request/disbursement endpoints survives. If you shipped against them,
  every call in that screen is now a 404 or a 422.
- **§13.8.1** — the four surfaces where blocked-user masking does **not** yet
  reach, including one that leaks the blocked user's name. Read it before you
  build the block UI: the conclusion is that you must keep a blocked-id set on
  the client and mask defensively, not trust `content_hidden` alone.

---

## Table of contents

| § | Topic |
|---|---|
| 0 | What changed since your last build |
| 1 | Conventions: base URL, headers, money, envelopes, errors |
| 2 | Auth and onboarding — the full flow |
| 3 | The two-tier permission model (phone token vs. verified token) |
| 4 | `GET /me` |
| 5 | Screen → API map |
| 6 | Pairs and the merged history timeline |
| 7 | Debts |
| 8 | Expenses and bundles |
| 9 | Groups |
| 10 | Payments — two-phase cash |
| 11 | **Cash loans (rewritten)** |
| 12 | Obligation consolidation |
| 13 | Contacts, invites, devices, legal, **reporting, blocking**, support & privacy |
| 14 | Realtime and push |
| 15 | Enums |
| 16 | Error-code catalogue |
| 17 | Testing against a local/dev backend |
| 18 | Known gaps |
| 19 | Contract rules |

---

## 0. What changed since your last build

### 0.0 New — answers to your 2026-08-05 backend-asks note

All additive. Nothing here breaks a client that ignores it, but each one lets
you delete a workaround.

| # | Ask | Answer | What you can now delete |
|---|---|---|---|
| **3** | `auth-otp` limiter dropped `Retry-After` | **Fixed.** Both that limiter and `moderation-reports` now return `Retry-After` and a `retry_after` body field. | The assumed 60-second cooldown. Read the value. |
| **4** | `/enums` published no `features` node | **Fixed.** New top-level `features` node — §15.1. | Inferring consolidation from a 404. |
| **6** | `/me/devices/register` behind `identity.verified` | **Fixed**, and further than asked: it is now plain phone-authenticated, not `identity.session`. `identity.session` would not have helped — it still requires a MyID-minted token. | Deferring push setup to the end of onboarding — §2.6. |
| **2** | Acceptance hash rotates at UTC midnight for overdue items | **Fixed** — §0.0.14. You diagnosed it exactly: `overdue` was inside the hashed payload and is computed against `now()`. It is out. | The refetch-and-retry on `409 obligation_acceptance.document_hash_mismatch`. |
| **1** | No `ru` acceptance document | **Open — product decision.** Keep sending `X-Locale: en` for Russian users and keep the disclosure line. | — |
| **5** | `cash_payment_requests.expires_at` never written | **Confirmed: indefinite is the current behaviour.** Nothing writes it and nothing sweeps it. Your fix — treat PENDING as valid until acted on, honour `expires_at` only if populated — is correct. Keep it. | — |
| **7a** | `idempotent_replay` placement asymmetric | **Confirmed, not changed.** Top-level on the cash-loan commands, inside `data` on `/pay`. Keep handling both. | — |
| **8** | Are `session_binding_missing` / `existing_pinfl_missing` reachable? | **Partly.** Two of the three throw sites are unreachable defensive guards. The reachable one is in the MyID gateway and fires on a **malformed upstream response**, not a token-binding problem. Keep the copy but treat it as an upstream fault — "try again", not "start a new session". | — |

### 0.0.1 Gating moved off the MyID boundary (2026-08-07)

Three route groups no longer require a verified identity. All are now plain
phone-authenticated, so a session that has only passed OTP can reach them.

| Route | Was | Now |
|---|---|---|
| `POST /legal/acceptances` | `identity.verified` | **phone-authenticated** |
| `GET /reports/reasons` · `POST /reports` | `identity.verified` | **phone-authenticated** |
| `GET /me/blocks` · `POST /me/blocks` · `DELETE /me/blocks/{user}` | `identity.verified` | **phone-authenticated** |

You accept terms in order to proceed *towards* MyID, not after it — the auth
flow already collects acceptances pre-MyID inside `POST /auth/myid/session`, so
gating the standalone route left a phone-only session looking at a terms screen
whose only control returned 403.

Reporting and blocking are the same shape of mistake, and worse: a phone-only
session already receives pushes carrying user-authored text, so it can be
harassed before it can verify. It follows that **the P1-3 push concern is
resolved** — an unverified session that receives UGC in a push can now act on
it, so there is no need to strip authored text from pushes.

Note this is *phone-authenticated*, not `identity.session`. `identity.session`
would not have helped: it still requires a token minted by a successful MyID
completion. Same correction as ask 6.

**Everything else stays gated.** UGC reads, money writes and `GET /users` still
require a verified identity, so a phone-only session sees an empty app.

**MyID completion was failing with `400 identity.myid.request_failed` on dev** — every attempt, within 9–15 seconds of the session being created, so not expiry. Cause: completion called `GET /api/v1/sdk/sessions/{id}` before exchanging the code, but MyID documents that endpoint as **session recovery** — for when the code is lost in transit — not as a step in the flow. Completion now goes straight from the SDK code to `GET /api/v1/sdk/data?code=`, which is the documented path.

Two error codes disappear as a result — see §2.5. The binding that call provided has not been lost: `subject_mismatch` still rejects a code minted by another user's session, by comparing the passport MyID returns against the one the session was opened for.

**Two corrections to what that note assumed:**

- The `moderation.objectionable_content` code is **only ever a field error**.
  There is no response whose top-level `code` is that string — the envelope is
  always `422 validation_error` with `errors.<field>[0]`. Do not branch on the
  top-level code.
- The terms document's `code` is **`qarz_qurs_terms`** and its type is
  `public_offer` — not `terms_of_use` / `terms`. Key off what `/legal/required`
  returns, never off the names in the remediation spec.

### 0.0.2 New — `finalize: true` collapses create + finalize (2026-08-07)

`POST` on debts and expenses, in both scopes, now accepts an optional
`"finalize": true`. When set, the record is created **and** finalized in the
one request, and the counterparty can sign it immediately.

```
POST /pairs/{pair}/expenses   { "title": "...", "amount": "30000.00", "finalize": true }
POST /pairs/{pair}/debts      { ..., "mode": 1, "direction": "they_owe_me", "finalize": true }
POST /groups/{group}/expenses { ..., "finalize": true }
POST /groups/{group}/debts    { ..., "finalize": true }
```

The response keeps the same shape either way — only `status`, `finalized_at`
and `finalized_amount` differ. Omit the flag and you get today's behaviour
exactly, so nothing you already ship changes.

**Why it exists.** The draft step was never a build-up phase: there is no
update endpoint on a debt or an expense, so the record arrives fully formed and
`finalize` only moves `DRAFT → APPROVAL_PENDING`. For a pair — two
participants, one split, all supplied at create — the second round trip bought
nothing.

**When to keep the two-step form.** A draft is the only undo in the system:
`DELETE` works on a draft and returns `409` on anything finalized, and there is
still no cancel for an active record. So if your UI has a review-before-send
step, keep creating drafts. If the user has already confirmed, send
`finalize: true`.

Expense **bundles** are unchanged — `expense-bundles/{bundle}/items` genuinely
accumulates over time, so the draft state earns its place there.

### 0.0.2b New — terms before the record on expenses (2026-08-10)

Expenses can now show the agreement **before** anything is written, the way
cash loans do (§11.4). Two calls:

```
POST /groups/{group}/expenses/review   → review_token (15 min) + acceptance_document
POST /pairs/{pair}/expenses/review     → same
POST …/expenses  { …, "review_token": "<uuid>",
                       "accepted_terms": true,
                       "accepted_document_hash": "<acceptance_document.content_hash>" }
```

The review body is the create body for that scope — same fields, same
validation — minus `finalize` and minus the three review fields themselves.
Nothing is persisted. Send it when the user taps **Create**, not on every
keystroke (it is throttled; see below).

```json
{ "data": {
  "review_token": "…", "review_expires_at": "…",
  "normalized_terms": {
    "planned_amount": "300.00", "currency_code": "UZS", "split_type": 1,
    "paid_by_user_id": 1, "due_date": null, "title": "…", "note": null, "period": null,
    "participants": [
      { "user_id": 1, "full_name": "…", "share_amount": "100.00",
        "share_amount_minor": 10000, "is_payer": true }, … ] },
  "acceptance_document": { …, "content_hash": "…" } } }
```

**Render `acceptance_document` verbatim and keep its `content_hash`** — same
rule as everywhere else. Send `X-Locale: uz|ru|en` on the **review** call; the
document is collapsed onto that one language before it is hashed, so each
language hashes differently and the hash proves the words that were on screen.
`X-Locale` on the *create* call does not affect the check — the hash was fixed
at review time. If the user switches language on the terms screen, call review
again and use the new token.

`acceptance_document` in full:

```
document_type      "expense_creation_review"
version            "2026-08-11"   (do not pin; render whatever arrives)
review_token       the token this document is bound to
scope_type         1 = group, 2 = pair          scope_id
creator_id         paid_by_user_id
planned_amount     "300000.00"                  planned_amount_minor  30000000
currency_code      "UZS"                        split_type  1 = equal, 2 = custom
due_date           "2026-09-01" | null          bundle_id   int | null
participants[]     { user_id, full_name, share_amount, share_amount_minor, is_payer }
summary            { title, note, period, payer_name }
display_locale     "uz" | "ru" | "en"
title              acceptance_text   checkbox_label   legal_note
content_hash
```

⚠️ **`title` is the DOCUMENT title** — "Xarajatni tasdiqlash" — not the expense
title. The expense title the user typed is `summary.title`. Same shape as the
participant document in §7.3; the trap is easy to fall into on a screen that
shows both.

Render `title` as the sheet heading, `acceptance_text` as the body, the split
table from `participants`, `checkbox_label` next to the checkbox, and
`legal_note` as the footnote. Do not reword, reorder or localise any of it
yourself — the hash covers those exact bytes.

`bundle_id` is signed along with the rest, because a bundled expense settles
through the bundle's netted obligations instead of its own. If it is non-null,
say so on the terms screen — the prose does not mention bundling, so that line
is yours to write.

**Show `normalized_terms.participants`.** This is the first point the user can
see that **the payer is in the split**: create appends `paid_by_user_id` to the
participants when it was not listed, so "300.00 with two friends" is 100.00 each
and not 150.00. Previously that only became visible after the record existed.

**On create, the review wins.** The body still has to be a valid create body,
but when `review_token` is present the expense is built from the *reviewed*
terms and the body's own terms are ignored. That is what makes the signature
worth anything — otherwise a client could be shown one split, sign it, and post
a different one.

Combines with `finalize: true`. Both optional: omit all three review fields and
you get today's behaviour exactly, so nothing you already ship changes.
`"review_token": null` is treated as absent, so a client that always sends the
key is fine.

Optional evidence fields on the create call, recorded against the signature:
`device_id` (≤255), `app_version` (≤50), `locale` (≤12). Same three the
participant-decision endpoints take (§7.3).

| Code | HTTP | Meaning |
|---|---|---|
| `expense.review_not_found` | 404 | Bad token, or not yours, or wrong scope |
| `expense.review_expired` | 409 | Older than 15 min → redo the review call |
| `expense.review_already_used` | 409 | Token already redeemed |
| `expense.review_document_hash_mismatch` | 409 | `accepted_document_hash` is not the reviewed document |
| `expense.review_integrity_failed` | 409 | Stored review evidence failed its own check |
| `expense_bundle.not_editable` | 409 | The bundle was finalized while you were reading — redo the review without it |
| `expense.review_rate_limited` | 429 | More than 20 review calls a minute |

The review endpoint is throttled at **20/minute per user**. Do not call it on
every keystroke — call it when the user hits Create, and show the returned
terms. An abandoned review is dropped 24h after it expires; a redeemed one is
kept, because it holds the signature.

**What to do on each error.** `review_expired` and `review_already_used` mean
the token is dead: silently re-POST `/review` with the same body and show the
fresh document — do not retry create with the old token. `not_editable` means
the bundle closed underneath you; drop `bundle_id` and re-review.
`review_document_hash_mismatch` means you sent a hash that is not the one you
were given — a client bug, not a user-recoverable state. Nothing is written on
any of these, and the token survives everything except a successful create.

Debts are unchanged — they still show the document to each **participant** at
accept time (§7.3), and the creator signs nothing.

### 0.0.2c Fixed — accepting after the bundle was finalized now charges you (2026-08-11)

A participant who was still `PENDING` when an expense bundle was finalized, and
accepted afterwards, used to get `200 OK`, a recorded signature, and **no
obligation**. Their share was silently absorbed by whoever paid. Nothing told
either side.

Bundle finalize nets only the participants who have accepted, and a bundled
expense never mints its own per-expense obligations — the share fell between the
two rules. It now creates the missing obligation against the **bundle**
(`source_type: 3`), for that participant's share alone.

What changes for you: `POST …/participant-decision` on a bundled expense whose
bundle is already finalized returns a **non-empty** `obligations` block where it
previously returned `created_count: 0`. If you rendered "nothing owed" from that
response, re-check it. Everywhere else is unaffected.

The existing rows are not regenerated — they may already carry payments, and the
other participants signed for the amounts they show. The late acceptance adds its
own row rather than rewriting anyone else's, so a bundle can hold more than one
obligation between the same two people.

### 0.0.3 Fixed — a rejected record is no longer a dead end (2026-08-07)

Finalizing has never bound the other side: they can still **reject**, and when
they do no obligation is created and nobody owes anything. But `DELETE` required
`DRAFT` and `close` requires `SETTLED`, so a rejected debt or expense could be
neither — it sat in the timeline forever, owed by nobody and removable by no one.

`DELETE` is now gated on the money truth alone: **whether an obligation exists**.

| Situation | `DELETE` |
|---|---|
| Draft, nobody has decided | ✅ allowed |
| Finalized, counterparty has not decided yet | ✅ allowed |
| Counterparty **rejected** — no obligation created | ✅ allowed |
| Counterparty **accepted** — obligation exists | ❌ `409 <debt\|expense>.delete_has_obligations` |

So the creator gets a real undo window, and nothing anyone agreed to can be
erased — acceptance is precisely what creates the obligation.

Debts and expenses behave identically here, in both scopes.

`<debt|expense>.not_draft` is **no longer emitted**; the 409 you may still get is
`delete_has_obligations`. If your UI only offers delete on a draft, you can widen
it — offer it until the counterparty accepts.

### 0.0.4 Fixed — a rejection can be taken back (2026-08-07)

Rejecting a debt or expense used to be permanent. There was no way back for the
participant, and once anybody else had accepted the creator could not delete the
record either — so one mistaken tap stranded it for everyone.

**`REJECTED → ACCEPTED` is now allowed. `ACCEPTED → anything` is still refused**
with `409 <debt|expense>.participant_decision_locked`. Accepting is a signature
on a hashed document and creates an obligation the other side relies on;
rejecting signs nothing and creates nothing.

`acceptance_document` is therefore now returned to a **REJECTED** participant as
well as a PENDING one — they need the `content_hash` to accept. Previously it was
`null` for them, which would have made the reversal impossible.

**Client change:** if your UI hides the accept control once a participant has
rejected, show it again. A rejected participant with a non-null
`acceptance_document` can still accept.

### 0.0.5 Fixed — `period` masking, and the absorbed rejected share (2026-08-07)

**`period` is now masked** for a blocked user, alongside `title` and `note`, on
every debt and expense list and show in both scopes. It is user-authored free
text screened by the same rule as the other two, and it was rendering verbatim.
It also appears in `masked_fields` when it is replaced.

**Expense show now carries `rejected_amount` and `absorbed_by_user_id`.** When a
participant rejects, their share is *not* redistributed — redistributing would
raise what the other participants already signed for, invalidating their
acceptance — so it falls on whoever paid. Until now nothing said so.

```json
{ "planned_amount": "90.00", "rejected_amount": "30.00",
  "absorbed_by_user_id": 12, "remaining_amount": "30.00" }
```

Render it: *"Bobur declined 30 000 — you are covering it."* Otherwise the payer
is quietly 60 000 down instead of 30 000 and finds out never.

### 0.0.6 New — the creditor can forgive an obligation (2026-08-07)

```
POST /obligations/{obligation}/forgive
```

Until now an accepted obligation had exactly one exit: payment. If the debtor
never paid, the record was permanent — the expense or debt could not be closed
(close needs SETTLED) and could not be deleted (an obligation exists).

**Creditor only.** The debtor gets `403 obligation.only_creditor_allowed` —
writing off someone else's money is not theirs to do. Waiving is unilateral and
needs no signed document, because it costs the debtor nothing.

| | |
|---|---|
| Not the creditor | `403 obligation.only_creditor_allowed` |
| Already settled or closed | `409 obligation.not_open` |
| A cash-loan obligation | `422 obligation.forgive_not_supported` — cash loans have their own signed lifecycle |

Response carries `forgiven_amount`, which is the **remaining** amount: a
part-paid obligation forgives only its remainder and existing allocations are
untouched.

The obligation moves to `CLOSED(3)`, not deleted — the amount stays as evidence
of what was waived — and `settled_at` stays `null`, because no money moved. Its
parent expense or debt then settles if nothing else about it is open, so the
creator can finally close it.

Realtime: `obligation.forgiven`, carrying `forgiven_amount` and `currency_code`.

A block does not prevent this. Forgiving is settlement, and a block never stops
settlement.

### 0.0.7 Legal — acceptance documents are now localized (2026-08-07)

**Obligation documents were English-only, for every user.** Every debt and
expense in the app was signed in hard-coded English prose — in a market where
roughly half read Russian first and the storefront is Uzbek. People agreed to
text they may not have understood, and the hash proved they had agreed to the
English.

Debt and expense acceptance documents now carry **`uz`, `ru` and `en`**, and the
cash-loan document gains the **`ru`** variant it was missing (`X-Locale: ru` used
to fold silently onto Uzbek).

The document is collapsed onto ONE language *before* it is hashed, exactly as
cash loans already worked:

- The response carries `display_locale` and no `presentation` key. The unseen
  languages never travel with it — a hash covering all three would prove only
  that the server held three.
- **Each language hashes differently.** That is the point: `content_hash`
  identifies which words were in front of the signer.
- **You must send the same `X-Locale` on the GET and on the
  participant-decision POST.** Different locales produce different hashes and
  the acceptance is refused. Pin one locale per signing round-trip, the same
  rule §11 already states for cash loans.
- Locale comes from `X-Locale`, falling back to a `locale` body field.
- Anything outside `uz`/`ru`/`en` falls back to **`uz`**, not English — falling
  back to the language a user is least likely to read would recreate the bug.

`version` on the obligation document moves to **`2026-08-07`**.

This closes the open legal item in the standing list. iOS can drop the
workaround of sending `en` for Russian users.

### 0.0.8 Removed — five things you no longer have to send or model (2026-08-07)

Each of these was a field or value that carried no information. Breaking, but in
the direction of less work: delete the handling, do not replace it.

| Gone | Was |
|---|---|
| `borrower_id` on every debt payload | A duplicate of `creditor_id`, emitted in **9 places**. Use `creditor_id`. |
| `borrower_id` as a create **input** | An alias for `creditor_id`. Send `creditor_id`. |
| `DebtStatusEnum::CANCELLED (4)` | A status no code path could ever set. `4` is now unused; do not map it. |
| `DebtParticipantStatusEnum::FULFILLED (2)` | Never assigned, and its one reader treated it as a synonym for `ACCEPTED`. `2` is now unused. |
| `payment_method` being **required** | Now optional and defaults to `cash` — the only method this product has. An unknown value is still refused, so this is optional, not unvalidated. |

Note the remaining debt status and participant-status numbers are **unchanged**.
Only the two dead values are gone, leaving gaps at `4` and `2`. Renumbering would
have changed values already on the wire for no gain.

**Also, and this costs you nothing:** `accepted_obligation_terms` is validated
nowhere and read nowhere. It has never done anything. Stop sending it.
`accepted_obligation_document_hash` is the field that matters.

### 0.0.9 Fixed — three ways debts and expenses disagreed about money (2026-08-07)

They are siblings and you model them together, so every difference between them
was either a bug or something you had to remember. These three were bugs.

**1. A draft debt had no amount.** A debt's amount lived only in its
participants' shares until finalize wrote `finalized_amount`, so a freshly
created debt carried no money field at all and you needed a second call to
render it. Every debt payload now also carries **`planned_amount`** — the sum of
the participant shares, same decimal-string shape as `finalized_amount`.

In the pair timeline, a debt row's `amount` now falls back to that planned total
instead of being `null`, so **`amount` means the same thing on a debt row as it
already did on an expense row**.

**2. Expenses accepted UZS sub-units.** `"60000.55"` was rejected by the debt
endpoints with `422 amount.sub_unit_not_allowed` and silently stored by both
expense endpoints — while §1.2 told you it was rejected everywhere. Both expense
create paths now pass the currency into the conversion, so the rule is the same
on all four. A currency that genuinely has sub-units (USD) is unaffected.

**3. `total_paid` could disagree with itself.** The list and show paths compute
it from the allocation ledger; five write and close responses read a
denormalized column that nothing syncs on close. A close response could report a
stale total for the expense a `GET` rendered correctly a second later. All five
now read the ledger.

### 0.0.10 Breaking — six pay endpoints became two, and you can settle up with a person (2026-08-10)

**Read this one before you ship.** It deletes four endpoints you may be calling
and removes two request fields. Full detail in §10.

**Gone — these four now 404:**

```
POST /pairs/{pair}/pay            POST /pairs/{pair}/pay/preview
POST /groups/{group}/pay          POST /groups/{group}/pay/preview
```

They were never a different feature. Each was a wrapper that hardcoded one scope
and called the same core as `POST /pay`, which meant four extra validation lists
drifting out of step with the one that mattered. **`POST /pay` and
`POST /pay/preview` are now the only way to pay.** Move the scope out of the URL
and into the body.

**Gone — two request fields:**

| Field | Replacement |
|---|---|
| `mode` (`"all"` \| `"target"`) | Nothing. It only said whether `target` was meant to be read, which the presence of `source_type` now says by itself. |
| `target: {source_type, source_id}` | Top-level `source_type` + `source_id`. |

Both are **rejected with a 422**, not ignored. That is deliberate: `mode: "all"`
sent alongside a `target` used to drop the target silently and pay *everything*
the user owed in that scope. A loud failure is better than an overpayment.

**Changed — `scope_type` is now the integer, not the string.** It was `"pair"` /
`"group"` on the old unified endpoint and is now `2` / `1`, matching
`ScopeTypeEnum` and matching `GET /me/balances`.

**New — `counterparty_user_id`, and everything is optional.**

The body is now a set of filters over one fixed set: the open obligations *you*
owe. Send none of them and you settle everything you owe anybody. Send
`counterparty_user_id` and you settle up with one person — **including across a
pair and a group at once**, which previously took two calls because the only way
to say "pay" was to name a scope in the URL.

| Field | Meaning |
|---|---|
| `scope_type` + `scope_id` | Only debts in this pair/group. Both or neither (422). |
| `counterparty_user_id` | Only debts owed to this person. |
| `source_type` + `source_id` | Only this one debt/expense/bundle. Both or neither (422). |
| `amount` | **Now optional.** Omit it to settle all of what the filters selected. |

The five filters — `scope_type`, `scope_id`, `counterparty_user_id`,
`source_type`, `source_id` — carry the same names and the same types `GET
/me/balances` already gives them, so
**the parameters that produced a figure on screen are the parameters that pay
it**:

```
GET  /me/balances?type=pay&counterparty_user_id=45   →  "you owe Bekzod 80 000"
POST /pay  { "counterparty_user_id": 45 }            →  pays exactly that
```

Two things to model:

1. **A cross-scope settle produces one cash request per scope.** Owing the same
   person in a pair and a group gives you two entries in
   `cash_payment_requests[]`, and the receiver confirms each one. Each scope's
   ledger records its own settlement; there is no single cross-scope receipt.
2. **A response now echoes `data.selection`** — the filters that were applied,
   with `null` for each one you omitted. Use it to confirm the call did what the
   screen said it would.

**Also:** `/pay` now rejects a sub-unit amount in a currency that has none
(`"1000.55"` in UZS → `422 amount.sub_unit_not_allowed`), which is what the debt
and expense endpoints already did — see §0.0.9. And `payments.mode` is gone from
`GET /enums`.

**Authorization, precisely:** naming a scope is an assertion that you are in it,
and an outsider naming a pair still gets `403 pair.not_member`. Omitting the
scope asserts nothing — the selection cannot reach past your own debts — so an
outsider with no scope simply selects nothing and gets
`409 payment.no_open_obligations`.

One consequence you can use: **a user who has left or been removed from a group
still owes what they owed**, and a scoped call for that group now 403s on the
group policy (it requires ACTIVE membership). Dropping `scope_type`/`scope_id`
and paying by `counterparty_user_id` still settles it, because your own debts
never stop being yours. Fall back to the unscoped call rather than showing a
dead end.

### 0.0.11 Breaking — `3` meant *accepted* on a debt and *rejected* on an expense (2026-08-10)

**Fix your participant-status mapping before anything else in this release.**

Debts and expenses ask their participants the same question and accept the same
three answers. They stored them under different numbers:

| | PENDING | ACCEPTED | REJECTED |
|---|---|---|---|
| debt participant (**was**) | 1 | **3** | **4** |
| expense participant (was, and still is) | 1 | **2** | **3** |

So `3` was *accepted* on a debt and *rejected* on an expense — the two opposite
answers to the question that decides whether anybody owes anything. A client
sharing one decoder across the two, which is how the app models them, read a
refusal as a consent.

**There is now one enum for both**, on the expense numbers:

```
PENDING = 1   ACCEPTED = 2   REJECTED = 3
```

In `GET /enums` it is published at **`shared.participant_status`**.
`debts.participant_status` and `expenses.participant_status` are gone — they were
two names for one thing, and having two is what let them drift.

**Record status is also one enum now**, at **`shared.record_status`**
(`debts.status` and `expenses.status` are gone). The values are unchanged from
the old expense numbering, and debts gain the one value they were missing:

```
1 DRAFT   2 ACTIVE   3 SETTLED   4 CLOSED
5 PARTIALLY_ACCEPTED   6 APPROVAL_PENDING   7 REJECTED
```

A debt could not previously be `CLOSED`, so a debt everybody had paid stayed
`SETTLED` for ever while the identical expense could be filed away. That was not
a rule, it was a missing endpoint — see §0.0.12.

### 0.0.12 New — a settled debt can be closed (2026-08-10)

```
POST /pairs/{pair}/debts/{debt}/close
POST /groups/{group}/debts/{debt}/close
```

Additive. The exact counterpart of the expense close you already call, with the
same rules: **creator only**, and only once the debt is `SETTLED`. It moves no
money and settles nothing — it is filing, and it is refused on a live debt so it
can never be used to make one disappear from a screen.

Calling it on an already-closed debt is a 200, not an error. Errors:
`403 debt.only_creator_allowed` · `409 debt.not_settled` · `404 debt.not_in_scope`.

The response is the debt in the shape §7 documents, with
`status: 4` (`CLOSED`).

### 0.0.13 New — download the agreement between two people (2026-08-10)

```
GET /agreements?source_type={1 debt | 2 expense}&source_id={id}
                [&participant_user_id={id}][&format=html|json]
```

Additive. Gives either side a **file they can keep** of what the two of them
agreed over one debt or one expense share — the terms, both signatures, and the
content hash that ties the two together.

**One endpoint, not four.** The record is addressed the way obligations are
addressed everywhere else, by `source_type` + `source_id`, so there is no
`/pairs/…/agreement` and no `/groups/…/agreement`. Same reasoning as `/pay`.

**Who may call it.** Only the two people the agreement is between. A debtor gets
their own copy without passing `participant_user_id`, and passing somebody else's
is `403 agreement.not_a_party`. A creditor with more than one debtor must say
which agreement they mean, or it is `422 agreement.participant_required`.

**What you get back.** `format=html` (the default) returns a **self-contained
HTML file** with `Content-Disposition: attachment` — every style inline, nothing
fetched from anywhere, so it renders offline years from now. On iOS, load it into
a `WKWebView` and print to PDF for the share sheet. `format=json` returns the
same agreement as data if you would rather lay it out natively.

**It is the document that was signed, not a fresh one.** Where a signature
exists, the text comes back from the acceptance snapshot verbatim. Rebuilding the
prose would produce a document that no longer matched its own hash the moment
anything about the record or the wording changed — so what you download is what
the signer actually read.

**Language.** The whole page follows the signed document's language, labels and
status included, so a Russian signer never gets a Russian agreement inside an
English form. `X-Locale` selects it for an unsigned draft; a signed one keeps
whatever the signer read.

**Unsigned records are downloadable too**, and say so in a banner: `signed:
false`, and the debtor signature block is empty. Do not present that as an
agreement.

The JSON shape:

```json
{ "data": {
  "source_type": 1, "source_type_label": "Debt", "source_id": 27,
  "verification": { "code": "8FQ2K7M4XV",
                    "url": "https://qarz-qurs.uz/v/8FQ2K7M4XV",
                    "revoked": false },
  "creditor_id": 11, "debtor_id": 12,
  "signed": true,
  "record_status": 3, "record_status_label": "Settled",
  "agreed_at": "…", "settled_at": "…",
  "content_hash": "a0266a7b…",
  "document": { …the signed acceptance document… },
  "signatures": {
    "creditor": { "user_id": 11, "name": "…", "agreed_at": "…",
                  "method": "finalized_the_record",
                  "document_version": null, "document_hash": null, "locale": null },
    "debtor":   { "user_id": 12, "name": "…", "agreed_at": "…",
                  "method": "accepted_the_document",
                  "document_version": "2026-08-07", "locale": "uz" } } } }
```

**Read `signatures.creditor.method`; do not assume it.** It has two values:

| `method` | Meaning | Extra fields |
|---|---|---|
| `finalized_the_record` | The creditor consented by finalizing — the moment the terms stopped being editable and were put to the other side. There is no document they signed. | `document_version`, `document_hash`, `locale` are all `null` |
| `signed_the_terms` | **New (2026-08-11).** An expense created through the pre-create review (§0.0.2b): the creditor signed a hashed document, in a language on record, before the expense existed. | all three populated; `agreed_at` is when they signed, not when the record was finalized |

The three extra fields are always present on the creditor object now, null in the
first case. Render the second case as a real signature — it is one.

The downloadable HTML says the same: *shartlarni imzoladi* / *подписал условия* /
*signed the terms*, instead of *hujjat yakunladi* / *finalized the record*.

**`verification` — new (2026-08-11).** The public handle for this agreement: a
stable, opaque code and the URL it resolves to. It rides on this response rather
than a separate endpoint because you already fetch this to render or print the
document, and the QR belongs on the same paper.

- **Render the QR yourself** from `verification.url`, or print `verification.code`
  as text beside it. The code is deliberately readable aloud and typeable — the
  alphabet leaves out I, L, O, U, 0 and 1 — for when a camera will not focus.
- **The code is stable.** Re-fetch the agreement and you get the same one. Do not
  cache it as if it might rotate, and do not generate your own.
- **`revoked: true` means the paper is stale** — the record was deleted or
  disputed after the copy was printed. Do not print a QR for a revoked link.
- **The `/v/{code}` page is not live yet.** The value is real and stable, so you
  can store and display it, but do not ship a scannable QR to users until that
  route exists — it will 404 today.

Errors: `403 agreement.not_a_party` · `404 agreement.not_found` ·
`404 agreement.participant_not_found` · `422 agreement.participant_required`.

Deliberately **not** behind the MyID gate: somebody who has to produce evidence of
a debt should not be blocked by an unfinished KYC.

### 0.0.14 Fixed — the acceptance hash no longer changes with the calendar (2026-08-10)

**This is your ask #2, and you had the diagnosis right.**

The acceptance document carried `overdue`, which is computed against `now()`.
Its `days_overdue` ticked over at UTC midnight, so **the `content_hash` of every
past-due debt and expense changed overnight** — and that hash is the whole
mechanism, the thing a signer echoes back to prove they saw this text.

Two live consequences, both of which you were working around:

- fetch the document one evening, accept the next morning →
  `409 obligation_acceptance.document_hash_mismatch`
- re-send an identical acceptance on a later day →
  `409 obligation_acceptance.document_already_accepted`, defeating the
  re-decision no-op that is supposed to make a repeated ACCEPT harmless

Both were the document moving, not the user. **You can delete the
refetch-and-retry.**

**Three keys have left the acceptance document:**

| Gone from `acceptance_document` | Why |
|---|---|
| `overdue` | Time-derived. `due_date` is still there; compute it client-side if you show it. |
| `legalization_requested` | Always `true` — it stopped being a choice when the DB default flipped. |
| `legal_evidence_eligible` | A verbatim copy of the field above. Nothing ever read it. |

`overdue` is **unchanged** everywhere else — debt and expense payloads, the pair
timeline, balances. It only left the *hashed* document. `legalization_requested`
also stays on the debt and expense payloads themselves; it is only the copy
inside the document that is gone.

**`version` is now `2026-08-10`,** and **every `content_hash` changes.** Nothing
in flight survives: a document fetched before this deploy will be rejected after
it. Refetch before signing, once, on first launch against the new build — which
is what the retry you are deleting already did.

### 0.1 Breaking — cash loans (the big one)

The entire borrow-request / disbursement flow was replaced in commit `f851728`
and hardened in `0dd936c`. Full detail in **§11**; here is what breaks.

| # | Change | What breaks |
|---|---|---|
| **C1** | **These endpoints no longer exist.** `POST /pairs/{pair}/borrow-requests/{id}/decision`, `.../disbursements`, `.../disbursements/{id}/cancel`, `.../disbursements/{id}/confirm`, `.../disbursements/{id}/dispute`, `POST .../mark-cash-handed-over` | 404. Replace per §11. |
| **C2** | **`Idempotency-Key` header is now REQUIRED on every cash-loan command** and must be a UUID. | Missing/invalid → `422 validation_error` with `errors._idempotency_key`. |
| **C3** | **`POST /pairs/{pair}/borrow-requests` changed shape.** `currency_code` is now **required and must be `UZS`**; a `repayment` object is required; `due_date`, `interest`, `interest_rate`, `apr`, `fee`, `penalty` at top level are **prohibited** (sending them is a 422). | Request body rewrite. |
| **C4** | **Lender acceptance is now a signed document.** `POST /loan-requests/{id}/handover` requires `accepted_terms: true` **and** `accepted_document_hash` (sha256 of the exact document the server rendered for you). | You must GET the request, render `action_document`, and echo its `content_hash`. |
| **C5** | **Borrower receipt is a signed document too.** `POST /cash-handovers/{id}/confirm-receipt` requires the same two fields. | Same pattern. |
| **C6** | **`dispute` and `withdraw` now require a `reason_code`** from a fixed list. Free-text `reason` is only allowed (and required) when `reason_code = other`. | Add a reason picker. |
| **C7** | **New lender-initiated flow: two calls, not one.** `POST /pairs/{pair}/cash-loan-records/review` → `POST /pairs/{pair}/cash-loan-records`. The review token lives **15 minutes**. | New screen flow. |
| **C8** | **`X-Locale` must be consistent.** The acceptance document is rendered in exactly one language and its `content_hash` covers that language. If the `X-Locale` on the POST differs from the one on the GET that produced the hash, you get `409 cash_loan.document_hash_mismatch`. Only `uz` and `en` are recognised; anything else silently becomes `uz`. | Pin one locale per acceptance round-trip. |
| **C9** | Cash-loan responses now carry `idempotent_replay: bool` at the top level, and creates return **`201`** on first write, **`200`** on replay. | Do not treat 200 on create as an error. |

### 0.2 Breaking — auth and session (commits `b98c278`, `0dd936c`)

| # | Change | What breaks |
|---|---|---|
| **A1** | **Tokens now carry abilities.** OTP mints a `phone-authenticated` token. MyID completion mints a **new** `phone-authenticated + identity-verified` token and **deletes the OTP token**. Sanctum's legacy `*` ability is explicitly rejected. | If you keep using the pre-MyID token after completing MyID you get `401`. Swap it immediately. |
| **A2** | **MyID completion is bound to the exact token that opened the session.** The verification stores the token id. Completing with a different token 404s (deliberately indistinguishable from an unknown verification id), or 409s `identity.verification.session_binding_missing`. | Never re-login mid-MyID. If the token changes, start a new MyID session. |
| **A3** | **Passport expiry drives re-verification.** `identification.passport_expires_on` is now populated from MyID. Once it is in the past, `requires_identification` flips back to `true` and every gated endpoint returns `403 identity.verification_required` — even with a valid token. | Warn before the date; handle the flip. |
| **A4** | **`GET /me` on a phone-only session is redacted**, and `balance` is now **`null`** (not an object). All identity fields are `null`. | Guard your decoder. |
| **A5** | **OTP is per-phone throttled and attempt-capped**, plus a per-IP cap of 20/min on the OTP routes. | Handle 4 distinct throttle codes — see §2.1/§2.2. |
| **A6** | **Token lifetime is 1 year**, floored — a shorter `SANCTUM_TOKEN_TTL_MINUTES` is raised to 525600. | No change needed; do not build a short-refresh loop. |

### 0.3 New — content safety (App Store Review 1.2)

Build 47 was rejected under guideline 1.2. The backend half is deployed; §13.7
and §13.8 are the endpoints you need to wire.

> **Read §13.8.1 before you build the block UI.** Masking a blocked user's text
> is complete on the main obligation surfaces but has four known holes, one of
> which leaks the blocked user's *name*. The conclusion is that the client must
> hold its own blocked-id set and mask defensively at the presentation layer —
> which is what the remediation spec asks for anyway, and what makes suppression
> instant rather than waiting on a refetch.

| # | What | Endpoint |
|---|---|---|
| S1 | **Report content** | `POST /reports` · `GET /reports/reasons` |
| S2 | **Block / unblock a user** | `POST /me/blocks` · `GET /me/blocks` · `DELETE /me/blocks/{user}` |
| S3 | **Zero-tolerance EULA** | already in `GET /legal/required?context=auth`; the terms version is now **`2026-08-05`** |
| S4 | **Public EULA URL** | `https://qarz-qurs.uz/terms/{en\|ru\|uz}` — for the App Store listing's EULA field |
| S5 | **Server-side profanity filter** | every free-text field **except cash-payment-request `reason`** (§13.8.1); rejected with `errors.<field>[0] = "moderation.objectionable_content"` |

**Two behaviours that will change what you already ship:**

- **The terms version bumped**, so every existing user gets
  `legal.acceptance_required: true` on their next `/me`. Your existing
  re-acceptance gate handles this — just do not assume it will be rare.
- **`note` is now capped at 2000 characters** on every create endpoint. It was
  previously unbounded.

### 0.4 Additive (safe, but you probably want them)

- `GET /me/cash-payment-requests` — the pending cash-confirmation inbox. **Implemented.**
- `GET /loan-requests/{id}/agreements` — signed bilateral cash-loan evidence.
- Every error response now carries a stable machine `code` (commit `9a35155`).
- Every response carries an `X-Correlation-ID` header — log it, quote it in bug reports.
- Support & privacy pages are localized `en` / `ru` / `uz` and serve JSON.
- Borrow-request payloads now advertise `available_actions[]` and `action_document`
  — the server tells you which buttons to show. **Use them instead of deriving state.**
- Realtime broadcasts are queued and never block a money write; broadcasts to
  non-ACTIVE users are skipped.

### 0.5 Still true from the previous handoff

- `verify-otp` signs you in; MyID is the permission to act, not the door.
- UZS carries no tiyin — `"50000.55"` → `422 amount.sub_unit_not_allowed`.
- Amount ceiling `9999999999.99` → `422 amount.exceeds_max`.
- `legalization_requested` is ignored on input; every record is legal.
- `GET /users` requires `search`.
- Pair debts take an explicit `direction`.
- `POST /pay` does not move money.

---

## 1. Conventions

**Base URL:** `{APP_URL}/api` — production `https://qarz-qurs.uz/api`.
The privacy and support pages are the only endpoints **without** the `/api` prefix.

### 1.1 Headers

| Header | When | Notes |
|---|---|---|
| `Accept: application/json` | always | Also what makes `/privacy` and `/support` return JSON instead of HTML. |
| `Content-Type: application/json` | on writes | |
| `Authorization: Bearer <token>` | everything except `/auth/request-otp`, `/auth/verify-otp`, `/legal/required`, `/invites/accept` | `/legal/required` is *token-aware*: send it if you have one. |
| `Idempotency-Key: <uuid>` | **required** on every cash-loan command (§11) | UUID v4. Lower-cased server-side. |
| `X-Locale: uz\|en` | required in practice for §11 | Defaults to `uz`. Anything not `uz`/`en` normalises to `uz`. |
| `X-Device-ID`, `X-App-Version` | optional | **Read as headers only by the three cash-loan commands** (`cash-loan-records`, `handover`, `confirm-receipt`), which record them into acceptance evidence. Everywhere else — MyID session start, `POST /legal/acceptances`, and all four debt/expense participant decisions — the headers are **ignored** and only the body fields `device_id` / `app_version` are read. **Send both**, on every request that has evidence value. |
| `X-Platform`, `X-App-Build`, `X-OS-Version` | optional | Logged only. |

Every response carries `X-Correlation-ID`. Persist it with your crash/analytics
events — backend logs are keyed on it.

### 1.2 Money

- **Always a decimal string with exactly 2 places**, in both directions:
  `"50000.00"`, `"12.55"`. Never a float, never an integer, never `"50000"`.
- **UZS must be whole som.** `"50000.00"` ✅ · `"50000.55"` ❌ → `422 amount.sub_unit_not_allowed`.
  Same for JPY, KRW, VND, ISK. USD/EUR accept 2 decimals.
- Ceiling: `9999999999.99` → `422 amount.exceeds_max`.
- Currency codes are uppercase ISO-4217; the server upper-cases what you send.
  Authoritative list: `GET /enums` → `shared.currency_code` (75 codes).
- Some payloads also expose `*_minor` integers (minor units, **always ×100 even
  for UZS** — that is the storage convention, not the display convention).

### 1.3 Envelopes

Most endpoints wrap in `data`. The exceptions you must special-case:

| Endpoint | Shape |
|---|---|
| `POST /auth/verify-otp` | `token`, `user` at top level |
| `POST /auth/myid/verifications/{id}/complete` | `token`, `user`, `verification` at top level |
| `GET /pairs/{pair}/history` | `pair`, `due`, `data`, `pagination` at top level |
| `GET /pairs/{pair}` · `POST /pairs/with/{user}` | `pair` at top level |
| `GET /contacts` | `data`, `total` |
| `GET /users` | `data`, `total`, `meta` |
| `GET /pairs` · `GET /me/cash-payment-requests` | `data`, `pagination` (length-aware paginator) |
| `GET /groups/{group}/expenses/{expense}` | `data` **plus** the same keys duplicated at top level (deprecated alias — migrate to `data`) |
| All cash-loan commands (§11) | `data`, `idempotent_replay` |
| `DELETE /me` | `204`, no body |

Length-aware pagination block:

```json
{ "pagination": { "current_page": 1, "per_page": 20, "last_page": 3,
                  "total": 47, "from": 1, "to": 20, "has_more_pages": true } }
```

Cursor pagination (`/pairs/{pair}/history` only):

```json
{ "pagination": { "limit": 50, "next_cursor": "MDAwMD…", "has_more": true, "total": 128 } }
```

`next_cursor` is opaque — send it back verbatim as `?cursor=`.

### 1.4 Errors

Every error carries a stable machine `code`. **Localize off `code`, never off
`message`** — `message` is English and may change without notice.

```json
{ "message": "Human readable English.", "code": "pair.not_member" }
```

Validation errors add `errors`:

```json
{ "message": "Validation error.", "code": "validation_error",
  "errors": { "amount": ["…"] } }
```

Throttle errors add `retry_after` (seconds) and a `Retry-After` header.

Generic codes, used when no domain code applies:
`validation_error` · `unauthenticated` · `forbidden` · `resource_not_found` ·
`http_error` · `server_error`.

| Status | Meaning | Client action |
|---|---|---|
| 401 `unauthenticated` | Token missing/expired/revoked | Drop the token, restart auth |
| 403 | Not allowed, or MyID required | Show error; do **not** retry |
| 404 | Not found, or not in this scope | Refresh the list |
| 409 | Valid request, wrong state | Refetch and re-render the current state |
| 422 | Validation or business rule | Show field/action error |
| 429 | Rate limited (`retry_after`) | Count down, then allow retry |
| 502 | Upstream (MyID) misbehaved | Offer retry / support |
| 503 | Integration disabled | Retry screen |

Full catalogue in **§16**.

### 1.5 Enums

Never hardcode. `GET /enums` is authoritative. §15 is a snapshot for reference only.

---

## 2. Auth and onboarding — the full flow

**Phone proves control of the number. MyID unlocks the right to act.**

```
POST /auth/request-otp
      │  (SMS)
POST /auth/verify-otp ──────────► PHONE TOKEN  (ability: phone-authenticated)
      │                             can: GET /me, GET /enums, POST /logout,
      │                                  DELETE /me, start + complete MyID
      │
GET  /legal/required?context=auth   (render terms; keep code+version+content_hash)
      │
POST /auth/myid/session  ────────► verification_id + sdk{…}
      │
   [native MyID SDK] ────────────► one-time code
      │
POST /auth/myid/verifications/{verification_id}/complete
      │
      └──────────────────────────► VERIFIED TOKEN (phone-authenticated + identity-verified)
                                    the PHONE TOKEN is deleted server-side
      │
GET  /me → GET /enums → POST /me/devices/register → app
```

### 2.1 `POST /auth/request-otp`

Alias: `POST /auth/phone/otp` (identical).

```json
{ "phone": "998901234567" }
```

→ **201**

```json
{ "data": { "phone": "998901234567", "expires_at": "2026-08-05T10:12:00+00:00" } }
```

The phone is normalized server-side (`998XXXXXXXXX`, `+998…` and bare 9-digit
forms all work). Invalid → `422 auth.phone_invalid`.

Code TTL: **10 minutes** (`AUTH_OTP_TTL_MINUTES`).

**Four distinct throttles — handle all of them:**

| Code | Status | Meaning | UI |
|---|---|---|---|
| `auth.otp_resend_cooldown` | 429 | Another code was sent < 60 s ago | Count down `retry_after` |
| `auth.otp_resend_limit` | 429 | > 5 codes for this number in the last hour | Count down `retry_after` (up to 3600) |
| `auth.rate_limited` | 429 | Per-IP backstop, 20 requests/min on the OTP routes | Count down `retry_after` |
| `auth.otp_delivery_failed` / `auth.otp_delivery_unconfigured` / `auth.sms_not_configured` / `auth.sms_driver_unsafe` | 4xx/5xx | SMS provider refused or is misconfigured | "Couldn't send the code" + retry |

> The SMS send happens **inside** the same transaction that creates the challenge.
> If the provider refuses, the challenge is rolled back — so a failed send does
> **not** put the user in cooldown. A retry is legitimate here.

Never auto-retry on a 429. Always render the countdown.

**Every 429 in the API now carries `Retry-After` and a `retry_after` body
field**, including `auth.rate_limited` and `moderation.report_rate_limited`.
Both of those limiters previously dropped the header, which is why the client
had to assume a 60-second cooldown. Stop guessing — read the value.

### 2.2 `POST /auth/verify-otp`

Alias: `POST /auth/phone/verify`.

```json
{ "phone": "998901234567", "code": "111111" }
```

`otp` is accepted as a synonym for `code`. Exactly 6 characters, one of the two
is required.

→ **200**, top level (no `data`):

```json
{
  "token": "<bearer token>",
  "user": {
    "id": 1, "phone": "998901234567", "role": "user", "status": 1,
    "identification_status": 1, "requires_identification": true
  }
}
```

- The user row is **created on first successful verify** — there is no separate
  registration call.
- `requires_identification` is **always `true`** at this step, even for a
  returning, already-KYC'd account. It reflects *this session*, not the account.
- A `BLOCKED` or `DELETED` account → `403 auth.user_inactive`. A `SUSPENDED`
  account **can** sign in (so it can retrieve its signed cash-loan evidence) but
  is denied everything else.

**Wrong codes are capped at 5.** On the 5th failure the challenge is burned —
even the correct code stops working:

```json
{ "message": "Too many invalid OTP attempts. Request a new code.",
  "code": "auth.otp_attempts_exceeded", "retry_after": 42 }
```

Handle this **differently from a plain wrong code** (`422 auth.otp_invalid`):
the user must request a brand-new OTP, and `retry_after` is how long until they
may.

### 2.3 `GET /legal/required?context=auth` (public, token-aware)

`context` is `auth` (default) or `app`.

Returns `data.acceptance_required` and `data.required_documents[]`, each with
`code`, `version`, `content_hash`, `title`, `body` (markdown), `acceptance_text`.

Render `acceptance_text` next to the checkbox, open `body` behind the link, and
**keep all three of `code`, `version`, `content_hash`** — you echo them back.

> Send the bearer token if you have one. With a token, a user who already
> accepted gets `acceptance_required: false`. Without a token it always reports
> `true`, which used to trap clients in a loop.

### 2.4 `POST /auth/myid/session` — **requires the phone token**

```json
{
  "pass_data": "AD1234567",
  "birth_date": "1990-01-01",
  "accepted_legal_documents": [
    { "code": "qarz_qurs_terms", "version": "2026-05-02", "content_hash": "<sha256>" }
  ]
}
```

Optional: `device_id`, `app_version`, `locale`, `is_resident` (default `true`),
`threshold` (0.60–0.99).

- The phone comes from the signed-in account — **do not send it**.
- `pass_data` is **exactly** two uppercase Latin letters + seven digits.
- `passport_series`, `passport_number` and `pinfl` are **prohibited** → 422.

→ **201**

```json
{ "data": {
    "correlation_id": "…", "verification_id": "<uuid>", "provider": "myid",
    "status": 1, "requested_at": "…",
    "legal": { "accepted_documents": [ … ] },
    "sdk": { "provider": "myid", "flow": "mobile_sdk", "session_id": "…",
             "client_hash_id": "…", "client_hash": "…",
             "environment": "debug", "expires_in_seconds": 600 } } }
```

Feed `session_id`, `client_hash_id`, `client_hash`, `environment` into the MyID SDK.

The session is bound to the **exact token** you called with. If the SDK fails you
may simply start another session with the same token; if the token changes for
any reason, discard `verification_id` and start over.

`503 identity.disabled` means the integration is off in that environment.

### 2.5 `POST /auth/myid/verifications/{verification_id}/complete` — **requires the same phone token**

```json
{ "code": "<one-time code from the MyID SDK>" }
```

→ **200**, top level:

```json
{
  "token": "<NEW bearer token>",
  "user": { "id": 1, "phone": "…", "role": "user", "status": 1,
            "identification_status": 2, "requires_identification": false },
  "verification": {
    "id": "<uuid>", "provider": "myid", "status": 2, "result_code": "SUCCESS",
    "comparison_value": "0.9950", "completed_at": "…", "consent_at": "…",
    "legal": { "accepted_documents": [ … ] } }
}
```

**The token in this response replaces the one you signed in with.** The old
token is deleted server-side the moment this succeeds. Swap it atomically; a
request in flight on the old token will 401.

Only *this* login's token is revoked — the user's other devices keep working.

**There is no 200-with-only-`verification` failure shape.** Earlier versions of
this document described one; it does not exist and never did. Every failure
path exits by throwing, so a failed completion is always a **non-2xx** carrying
a `code` from the table below. The `FAILED` and `CANCELLED` verification
statuses are declared in the enum but are never assigned anywhere in `app/`, so
they never appear on the wire either. Do not write a success-shaped branch for
this — if you get a 2xx from this endpoint, the user is verified.

After a failure the user stays phone-authenticated and may retry with a **new**
MyID session.

Failure codes to handle:

| Code | Status | Meaning | Action |
|---|---|---|---|
| `identity.verification.already_completed` | 409 | This verification is finished | Refetch `/me` |
| `identity.verification.code_already_used` | 409 | SDK code already exchanged | New session |
| `identity.verification.subject_mismatch` | 409 | Result belongs to a different document — **this is now the guard that catches a code from someone else's session** | New session |
| `identity.verification.session_mismatch` | 409 | Wrong login/session | New session with the current token |
| ~~`identity.verification.session_not_closed`~~ | — | **No longer emitted.** It came from MyID's session-recovery endpoint, which completion no longer calls. Drop any handling. | — |
| `identity.verification.session_not_found` | 409 | Session expired at the provider | New session |
| `identity.verification.session_binding_missing` | 409 | Verification has no token binding | New session |
| `identity.profile.pinfl_conflict` | 409 | This phone belongs to an account already verified as a **different person** (recycled number) | **Do not retry** → support |
| `identity.profile.pinfl_already_linked` | 409 | This passport is on another account | Support |
| `identity.profile.existing_pinfl_missing` | 409 | Legacy verified account with no trusted PINFL | Support |
| `identity.profile.pinfl_required` | 422 | Provider returned no PINFL | Retry / support |
| `identity.myid.inconsistent_profile` | 502 | MyID returned conflicting identity fields | Retry / support |
| `identity.myid.invalid_pinfl` / `invalid_document` / `subject_missing` / `job_missing` / `invalid_*_response` | 502 | Upstream returned garbage | Retry / support |
| ~~`identity.myid.session_job_missing`~~ | — | **No longer emitted** — same reason as `session_not_closed`. | — |
| `identity.myid.connection_failed` / `request_failed` / `not_configured` | 502/503 | Upstream unreachable or unconfigured | Retry screen |
| `auth.user_inactive` | 403 | Account blocked/deleted | Sign out |

### 2.6 Immediately after you hold the verified token

1. `GET /me`
2. `GET /enums`

**`POST /me/devices/register` no longer belongs here.** It is now plain
phone-authenticated — the MyID gate came off — so you can register a device (and
therefore raise the iOS push-permission prompt) as soon as `verify-otp` returns
a token, at whatever moment in onboarding makes sense to the user. A device
token is not a money fact and nothing downstream of it reads identity.

This existed because the old gate forced push setup to the end of onboarding,
which put the system permission prompt over a restored MyID screen with no
rationale — and iOS asks once per install, so a reflexive "Don't Allow" there
killed push for the life of the install. Pick a better moment.

If `/me` returns `legal.acceptance_required: true`, block on a terms screen and
`POST /legal/acceptances` with the same `{code, version, content_hash}` shape,
then refetch `/me`.

### 2.7 Logout

`POST /me/devices/unregister` (with the APNs token), then `POST /logout`.
Logout deletes **only the current token**; other devices stay signed in.

### 2.8 Account deletion

`DELETE /me` → **204**. Available to a **phone-only** session too — leaving must
never be harder than joining. It is refused while money is outstanding:

- `409 user.delete_has_open_obligations`
- `409 user.delete_has_pending_financial_approvals`

---

## 3. The two-tier permission model

| State | Token ability | Can do |
|---|---|---|
| **Phone authenticated** | `phone-authenticated` | `GET /me` (redacted), `GET /enums`, `POST /logout`, `DELETE /me`, start & complete MyID |
| **Identity verified** | `phone-authenticated` + `identity-verified` | Everything |

`GET /me` → `identification.requires_identification` tells you which one you are
in. **Gate the UI on that field. Do not discover the gate by trial.**

Anything gated returns:

```json
{ "message": "Verify your identity with MyID for this session before using this feature.",
  "code": "identity.verification_required" }
```

→ HTTP **403**.

This gate is evaluated on **every request** and requires *all* of:

1. the token carries the `identity-verified` ability, **and**
2. the account is `ACTIVE`, **and**
3. `identification_status == VERIFIED`, **and**
4. `passport_expires_on` is not in the past.

So the gate can close mid-session — on the passport expiry date, or if an admin
suspends the account. Treat a 403 `identity.verification_required` on a
previously working screen as "re-run MyID", not as a bug.

**One narrower gate exists:** `GET /loan-requests/{id}/agreements` requires only
condition 1 (a MyID-minted token). That is deliberate — a participant must be
able to read immutable signed evidence even after a later KYC reset or
suspension. Everything else stays closed for those accounts.

**The counterparty must be verified too.** You cannot record anything against a
phone-only account, because that account cannot accept. `GET /contacts` returns
`is_verified` per row — badge the unverified ones so the user does not tap into
a dead end.

---

## 4. `GET /me`

**Verified session:**

```json
{
  "id": 44,
  "phone": "998971000001",
  "first_name": "TEST",
  "last_name": "USER0640",
  "middle_name": "FAKE",
  "display_name": null,
  "role": "user",
  "status": 1,
  "identification": {
    "status": 2,
    "provider": "myid",
    "pinfl": "35801180720640",
    "date_of_birth": "1990-01-01",
    "gender": "1",
    "identified_at": "2026-07-27T…",
    "passport_expires_on": "2030-05-04",
    "requires_identification": false
  },
  "legal": {
    "acceptance_required": false,
    "required_documents": [],
    "current_required_documents": [ /* full docs incl. body + content_hash */ ]
  },
  "balance": {
    "selected_currency_code": "UZS",
    "totals_by_view_currency": { "UZS": {"pay":"…","receive":"…","balance":"…"}, "USD": {…} },
    "balances_by_currency": [ {"currency_code":"UZS","pay":"…","receive":"…","balance":"…"}, … ]
  }
}
```

**Phone-only session — everything personal is `null` and `balance` is `null`:**

```json
{
  "id": 44, "phone": "998971000001",
  "first_name": null, "last_name": null, "middle_name": null, "display_name": null,
  "role": "user", "status": 1,
  "identification": { "status": 1, "provider": null, "pinfl": null,
                      "date_of_birth": null, "gender": null, "identified_at": null,
                      "passport_expires_on": null, "requires_identification": true },
  "legal": { … },
  "balance": null
}
```

Notes:

- `display_name` is what contacts see. `first_name`/`last_name` are the **MyID
  legal name** and are immutable once verified. Render `display_name` when set,
  otherwise the legal name.
- `gender` is a provider string code (`"1"` / `"2"`), not a boolean.
- `passport_expires_on` may be `null` — that means "no known expiry", **not**
  expired. Warn the user *before* the date, not on it.
- `balances_by_currency` always contains at least UZS and USD rows, then any
  other currency the user has activity in, sorted UZS → USD → alphabetical.
  It is **never** cross-converted. `totals_by_view_currency` **is**.
- `balance = receive − pay`. Positive → the user is owed.

---

## 5. Screen → API map

### 5.1 Home
`GET /me` · `GET /me/balances?type=pay` · `GET /me/balances?type=receive` ·
`GET /pairs` · `GET /me/cash-payment-requests`

### 5.2 Balance list
`GET /me/balances?type=pay|receive`

Optional filters: `scope_type` (1 group, 2 pair), `scope_id`, `source_type`,
`source_id`, `counterparty_user_id`, `limit` (1–200).

Returns `data.type`, `data.items_count`, `data.items[]`, and `data.totals` with
`selected_currency_code`, `totals_by_view_currency`, `balances_by_currency`,
`global_totals_by_view_currency`, `global_balances_by_currency`.

`totals_by_view_currency` / `balances_by_currency` reflect the **filtered** set;
the `global_*` pair always reflects the whole account, so you can show "of which"
without a second call.

Each `items[]` row:

```json
{
  "obligation_id": 27, "type": "pay",
  "title": "Rent top-up",
  "amount": "500000.00", "currency_code": "UZS",
  "due_date": "2026-09-30",
  "overdue": { …§7.4… },
  "scope":  { "type": 2, "id": 9,  "title": "Aziza Karimova" },
  "source": { "type": 4, "id": 31, "title": "Rent top-up" },
  "counterparty": { "user_id": 45, "full_name": "Aziza Karimova" },
  "amounts": { "total": "500000.00", "paid": "0.00", "remaining": "500000.00" }
}
```

- `scope.type` and `source.type` are **integers** (`scope_type` / `source_type`
  enums), not strings.
- `scope.title` for a pair is the **counterparty's name**; for a group it is the
  group title.
- `counterparty.full_name` falls back to `"User #45"` when the name is empty.
- `amount` is the **remaining** amount (same as `amounts.remaining`).
- `type` on the row echoes the requested `pay` / `receive`.

### 5.3 Contacts / start a pair
`POST /contacts/sync` · `GET /contacts` · `POST /contacts/invite` ·
`POST /pairs/with/{user}`

`POST /pairs/with/{user}` returns `{ "pair": {…} }` only. It is a **resolver**,
not the chat payload — navigate, then load history.

### 5.4 Pair chat
`GET /pairs/{pair}/history` — the merged timeline. **Do not** call every list
endpoint and merge client-side.

### 5.5 Profile setup (onboarding "how contacts see you")
`PUT /me/name`

```json
{ "first_name": "Aziza", "last_name": "Karimova" }
```

This step runs **after** MyID, so the legal name is locked. The backend applies
first+last to `display_name` instead of rejecting:

```json
{ "data": { "id": 43, "first_name": "TEST", "last_name": "USER2557",
            "display_name": "Aziza Karimova", "phone": "…", "role": "user", "status": 1 } }
```

**Preferred going forward: send `display_name` explicitly.**
Sending `first_name`/`last_name` **together with** `display_name` still returns
`409 identity.name_locked` — that reads as an explicit attempt to change the
legal name. Sending `display_name: null` or `""` clears it.

### 5.6 Cash-confirmation inbox / Activity
`GET /me/cash-payment-requests?page=1&per_page=20`

Every **PENDING** request where the user is payer **or** receiver, newest first,
in the standard length-aware paginator envelope with `CashPaymentRequestFormatter`
rows (§10.3). Elapsed-but-PENDING rows stay visible — nothing sweeps expiry yet,
and hiding one would remove the only confirm/cancel/dispute path.

### 5.7 Settle up
`POST /pay/preview` → show → `POST /pay` (§10).

Two endpoints, whatever the screen. The scoped `/pairs/…/pay` and `/groups/…/pay`
routes were deleted (§0.0.10).

| Screen | Body |
|---|---|
| "Settle up with Bekzod" | `{ "counterparty_user_id": 45 }` — **every scope you share, one call** |
| Settle one group | `{ "scope_type": 1, "scope_id": 7 }` |
| Pay one debt/expense | `{ "source_type": 1, "source_id": 27 }` |
| Pay everything you owe | `{}` |

Add `"amount"` to pay part of it; omit it to settle all of the selection. The
filter names are `GET /me/balances`'s, so the query behind the figure on screen
is the body that pays it.

### 5.8 Record detail — the agreement
`GET /agreements?source_type=1|2&source_id={id}` (§0.0.13).

A file either side can keep of what the two of them agreed: the terms, both
signatures, and the hash tying them together. HTML by default — load it into a
`WKWebView` and print to PDF for the share sheet — or `format=json` to lay it out
natively. Offer it on any finalized debt or expense; it downloads for unsigned
ones too and says so.

### 5.9 Filing a finished record away
`POST …/debts/{debt}/close` (§0.0.12) · `POST …/expenses/{expense}/close`

Creator only, and only once the record is `SETTLED(3)`. Debts could not be closed
at all before 2026-08-10.

---

## 6. Pairs and the merged history timeline

### 6.1 `GET /pairs` (paginated, `per_page` 1–100, default 20)

### 6.2 `GET /pairs/{pair}` → `{ "pair": { … } }`

```json
{ "pair": {
    "id": 9,
    "balances_currency_code": "UZS",
    "current_user_owes_sum": "50000.00",
    "current_user_takes_sum": "0.00",
    "current_user_owes_by_currency": { "UZS": "50000.00" },
    "current_user_takes_by_currency": {},
    "users": [ {"id": 44, "full_name": "…"}, {"id": 45, "full_name": "…"} ],
    "created_at": "…", "updated_at": "…" } }
```

`*_sum` are cross-converted into `balances_currency_code`. `*_by_currency` are not.

### 6.3 `GET /pairs/{pair}/due` → `{ "data": { pair_id, actor_id, other_user_id,
currency_code, total_due, total_due_by_currency } }`

`total_due` is what **the caller owes** in this pair.

### 6.4 `GET /pairs/{pair}/history?limit=50&cursor=…`

**Top level, not wrapped:**

```json
{
  "pair": { …§6.2… },
  "due":  { …§6.3… },
  "data": [
    { "type": "cash_payment_request", "id": 16, "pair_id": 9,
      "event_at": "2026-08-04T…", "detail_url": null,
      "amount": "50000.00", "status": 1,
      "status_label": "Pending receiver confirmation", "…": "…" }
  ],
  "pagination": { "limit": 50, "next_cursor": null, "has_more": false, "total": 2 }
}
```

- `data[].type` ∈ `expense` · `debt` · `borrow_request` · `obligation_consolidation` · `cash_payment_request`
- Rows are the **full** entity payload for that type, plus `type`, `pair_id`,
  `event_at`, `detail_url`.
- `borrow_request` rows are the *summary* shape (no `cash_handover`,
  `available_actions`, `obligation`) — open `detail_url` for those.
- `event_at` is `updated_at ?? created_at`, so rows re-sort when they change.
- `detail_url` is `null` for `cash_payment_request` (no detail endpoint).
- `limit` 1–100, default 50. `next_cursor` is opaque — send it back verbatim.
- `total` is the total across all pages, not the page size.

---

## 7. Debts

### 7.1 Direction — read this before building the form

`POST /pairs/{pair}/debts` takes an optional `direction`, **relative to the caller**:

| `direction` | Meaning | Who must accept |
|---|---|---|
| `they_owe_me` (default) | Partner is the debtor | Partner |
| `i_owe_them` | **You** are the debtor | **You** |

Direction is independent of `mode`. Do not derive one from the other.
Invalid value → 422.

**Request:**

```json
{ "title": "Doc sample", "amount": "50000.00", "mode": 1,
  "direction": "they_owe_me", "currency_code": "UZS",
  "note": null, "period": null, "due_date": "2026-09-01" }
```

`mode` is required: `1` COLLECT_ONLY, `2` REPAY_EXACT.
`currency_code` optional (defaults UZS). `period` free text ≤255.
`due_date` `YYYY-MM-DD`, optional.

**Response — 201:**

```json
{ "data": { "id": 18, "scope_type": 2, "scope_id": 9,
    "creator_id": 44,
    "creditor_id": 44, "debtor_id": 45, "direction": "they_owe_me",
    "title": "Doc sample", "note": null, "period": null,
    "due_date": "2026-09-01", "overdue": { … }, "legalization_requested": true,
    "mode": 1, "currency_code": "UZS", "split_type": 2,
    "status": 1, "status_label": "Draft",
    "planned_amount": "50000.00",
    "finalized_amount": null, "finalized_at": null,
    "settled_at": null, "created_at": "…", "updated_at": "…",
    "participants": [ { "user_id": 45, "full_name": "…",
        "planned_amount": "50000.00", "status": 1, "status_label": "Pending" } ] } }
```

- **`creditor_id` / `debtor_id` are absolute.** `direction` is **viewer-relative** —
  the same debt reads `they_owe_me` for one user and `i_owe_them` for the other.
  **Render from `direction`; never from `creator_id`.**
- **`debtor_id` and `direction` are `null` when there is no single answer.** A
  group debt with three participants has no one debtor, and a group member
  reading a debt between two *others* is a bystander — `i_owe_them` would be a
  lie. Read `participants` in that case. On a pair debt both are always present.
- **`planned_amount` is the sum of the participant shares** and exists from
  creation; `finalized_amount` is the agreed figure and is `null` until finalize.
  Both keys are always present — see §0.0.9.
- `legalization_requested` is ignored on input and always `true` on output.
- **`borrower_id` is gone** (§0.0.8) — it was a duplicate of `creditor_id`, on
  both input and output. It still exists on *borrow requests* (§11.8), where it
  means what it says.

**Group debts** use `creditor_id` (the user the participants owe) plus
`split_type` and `participants` instead of `direction`.
`split_type: 1` EQUAL needs `per_member_amount` + `participants: [ids]`;
`split_type: 2` CUSTOM needs `participants: [{user_id, planned_amount}]`.
Mixing the two shapes is a 422 (`prohibited` rules).

### 7.2 Lifecycle

```
create → DRAFT(1)
  → POST …/finalize        → APPROVAL_PENDING(6)
  → each participant POSTs …/participant-decision
  → PARTIALLY_ACCEPTED(5) / ACTIVE(2) / REJECTED(7)
  → payments (§10)         → SETTLED(3)
```

**Obligations are created per participant, on accept — not on finalize.**
A rejected participant no longer freezes the record.

`DELETE /pairs/{pair}/debts/{debt}` only works on an un-finalized draft you
created and that has no obligations (`debt.not_draft`,
`debt.only_creator_allowed`, `debt.delete_has_obligations`).

### 7.3 The acceptance document — mandatory before Accept

`GET /pairs/{pair}/debts/{debt}` (or the group equivalent). If the **current
user** has a `PENDING` participant row, the response carries
`data.acceptance_document`:

```
acceptance_text · checkbox_label · legal_note
amount · amount_minor · currency_code · due_date · overdue
creditor_id · debtor_id · content_hash · version
summary { title, note, period, creditor_name, debtor_name }
```

Accept:

```json
{ "decision": "accept",
  "accepted_obligation_terms": true,
  "accepted_obligation_document_hash": "<acceptance_document.content_hash>" }
```

Reject:

```json
{ "decision": "reject" }
```

Optional on both: `device_id`, `app_version`, `locale` (recorded into the
evidence snapshot).

A stale hash → `409 obligation_acceptance.document_hash_mismatch` — refetch and
retry. **Always send the hash from the response you actually displayed to the
user**, never a cached one: the accepted payload is hashed into a permanent
legal snapshot.

Other codes: `obligation_acceptance.document_already_accepted`,
`debt.participant_decision_closed`, `debt.participant_decision_locked`,
`debt.participant_not_found`.

### 7.4 Overdue

Every debt/expense (and every history row) carries:

```json
{ "overdue": { "due_date": "2026-09-01", "days_overdue": 0, "bucket": "current",
               "label": "Current", "formal_notice_available": false,
               "evidence_package_recommended": false } }
```

Buckets: `settled` · `current` · `1_30` · `31_60` · `61_90` · `90_plus` ·
`unpaid_no_due_date`. `formal_notice_available` flips at 31 days,
`evidence_package_recommended` at 90. **This is already in every payload and is
currently surfaced nowhere in the app.**

---

## 8. Expenses and bundles

Same lifecycle and acceptance-document pattern as debts. **Pair expenses are
also draft + acceptance-gated** — an older doc claimed they commit instantly;
that is wrong.

`paid_by_user_id` is optional and defaults to the creator. `creator_id` = who
entered it; `paid_by_user_id` = who paid up front and gets reimbursed.
`total_paid` reflects money **actually paid** (it used to report the full planned
amount the instant you finalized).

**The two create payloads are NOT the same. Do not share a model between them.**

`POST /pairs/{pair}/expenses`

```json
{ "title": "Taxi", "amount": "60000.00", "currency_code": "UZS",
  "split_type": 2,
  "participants": [ { "user_id": 44, "share_amount": "30000.00" },
                    { "user_id": 45, "share_amount": "30000.00" } ],
  "note": null, "period": null, "due_date": null, "paid_by_user_id": 44 }
```

- Field is **`amount`**. `split_type` is **optional**, defaults to `1` EQUAL.
- `participants` is required **only** for `split_type: 2`, and must contain
  **exactly 2** entries, each with `share_amount`.

`POST /groups/{group}/expenses`

```json
{ "title": "Dinner", "planned_amount": "240000.00", "currency_code": "UZS",
  "split_type": 2,
  "participants": [ { "user_id": 44, "share_amount": "120000.00" },
                    { "user_id": 45, "share_amount": "120000.00" } ],
  "paid_by_user_id": 44, "bundle_id": null }
```

- Field is **`planned_amount`**, not `amount`.
- `split_type` is **required**. `participants` is **always required** (min 1):
  `[1,2,3]` for EQUAL, `[{user_id, share_amount}]` for CUSTOM.
- **Custom shares must sum exactly to `planned_amount`** — otherwise a validation
  error on `participants`.
- Optional `bundle_id` attaches the expense to an existing bundle at creation.

Both endpoints take **decimal strings** for money, as everywhere else.
- `POST …/finalize` → APPROVAL_PENDING, then `POST …/participant-decision`
  (identical body to §7.3).
- `POST …/close` manually closes an expense → status `4` CLOSED.
- `GET …/expenses/{expense}/payments` lists payments against it.

> `GET /groups/{group}/expenses/{expense}` and the group finalize response return
> a `data` envelope **and** duplicate the same keys at top level as a deprecated
> alias. Read `data`.

### 8.1 Bundles (group only)

```
POST /groups/{group}/expense-bundles          → DRAFT(1)
POST /groups/{group}/expense-bundles/{b}/items
POST /groups/{group}/expense-bundles/{b}/finalize → ACTIVE(2) → SETTLED(3)
GET  /groups/{group}/expense-bundles/{b}/obligations
```

Bundled expenses are **no longer charged twice** — the bundle supersedes the
member expenses' own obligations.

| Code | Status | Meaning |
|---|---|---|
| `expense_bundle.expense_already_bundled` | 409 | An expense belongs to at most one bundle |
| `expense_bundle.expense_obligations_already_paid` | 409 | Its obligations already have payments, so the bundle cannot supersede them |
| `expense_bundle.expense_not_finalized` | 409 | Only finalized expenses can be bundled |
| `expense_bundle.not_editable` | 409 | Bundle is past DRAFT |
| `expense_bundle.only_creator_can_finalize` | 403 | |
| `expense_bundle.scope_not_supported` | 422 | Pairs have no bundles |

---

## 9. Groups

```
POST   /groups                     { title, description? }   → 201
GET    /groups
GET    /groups/{group}
POST   /groups/{group}/members     { user_ids: [int, …] }    ← OWNER only, ACTIVE group only
GET    /groups/{group}/members
POST   /groups/{group}/leave
POST   /groups/{group}/archive                               ← OWNER only, ACTIVE group only
```

**Adding members is owner-only** and requires the group to still be `ACTIVE` — it
shares the same policy as archive. An admin or member gets `403 forbidden`.
`user_ids` must be distinct.

Leaving is refused with open money:
`group.leave_has_open_obligations`, `group.leave_has_pending_financial_approvals`,
`group.owner_cannot_leave`.

There are **no group invites** in the MVP — the owner/admin adds members by user id.

---

## 10. Payments — two-phase cash

**Qarz-Qurs never moves money.** `POST /pay` does **not** touch the ledger. It
creates pending cash requests. **Only the receiver confirming writes the ledger.**

Label the button accordingly ("Request confirmation", not "Pay").

If `PAYMENTS_DIRECT_ENABLED` is off, both preview and execute return
`payments.direct.disabled`. `GET /enums` → `payments.features.direct_enabled`
tells you up front — hide the button rather than failing on tap.

### 10.0 Choosing what to pay

There are **two** pay endpoints — `POST /pay/preview` and `POST /pay` — and they
take the same body. The scoped `/pairs/{pair}/pay` and `/groups/{group}/pay`
routes were deleted (§0.0.10); they now 404.

Every field is a filter over one fixed set: **the open obligations you owe**.
Each one narrows; none can widen. Send nothing and you settle everything you owe
anyone.

| Field | Type | Meaning |
|---|---|---|
| `scope_type` | `1` group / `2` pair | Only debts in this scope. Requires `scope_id`. |
| `scope_id` | int | Requires `scope_type`. |
| `counterparty_user_id` | int | Only debts owed **to this person**. |
| `source_type` | int (`ObligationSourceTypeEnum`) | Only this one source. Requires `source_id`. |
| `source_id` | int | Requires `source_type`. |
| `amount` | decimal string | Optional — **omit to settle all of the above**. |
| `pay_currency_code` | string | What the payer is handing over. |
| `source_currency_code` | string | Narrow to obligations held in this currency. |

Half of a pair — `scope_id` without `scope_type`, `source_id` without
`source_type` — is a 422 rather than a half-applied filter.

The five filters above — `scope_type`, `scope_id`, `counterparty_user_id`,
`source_type`, `source_id` — are named and typed exactly as `GET /me/balances`
names and types them, on purpose: take the query that rendered the figure, change
the verb, and you pay that figure. The rest of each body differs — balances also
takes `type` and `limit`, `/pay` also takes the two currency fields and
`payment_method` — so carry the five across, not the whole query string.

One caveat on "that exact figure": a **pending cash request already reserves**
part of what you owe, and a reserved amount is not selectable again. So if a
previous settle is still awaiting the receiver's confirmation, `/pay` will
allocate less than `/me/balances` displays. Preview first and show
`total_allocated`, which is always the truth.

```
GET  /me/balances?type=pay&counterparty_user_id=45   →  "you owe Bekzod 80 000"
POST /pay  { "counterparty_user_id": 45 }            →  pays exactly that
```

**Settling up with one person can span scopes.** If you owe Bekzod in a pair
*and* in a group, `{ "counterparty_user_id": 45 }` covers both in one call — and
returns **one cash payment request per scope**, because each scope's ledger
records its own settlement. Expect `cash_payment_requests[]` to have more than
one entry and the receiver to confirm each.

If the selection spans two currencies, the call is refused with
`409 payment.multi_currency_not_supported` — narrow it with
`source_currency_code`.

### 10.1 Preview

`POST /pay/preview`

```json
{ "counterparty_user_id": 45 }
```

```json
{ "data": {
  "selection": { "scope_type": null, "scope_id": null,
      "counterparty_user_id": 45, "source_type": null, "source_id": null },
  "allocations": [ { "obligation_id": 26,
      "scope_type": 2, "scope_id": 12, "source_type": 1, "source_id": 20,
      "creditor_id": 45, "currency_code": "UZS",
      "remaining_before": "50000.00", "allocate_amount": "50000.00",
      "remaining_after": "0.00" } ],
  "total_allocated": "50000.00",
  "amount_left": "0.00",
  "requested_amount": "50000.00",
  "requested_pay_amount": "50000.00",
  "total_allocated_pay_amount": "50000.00",
  "amount_left_pay_amount": "0.00",
  "source_currency_code": "UZS",
  "source_currency_code_filter": null,
  "pay_currency_code": "UZS",
  "fx_rate": null } }
```

- **`selection` echoes the filters that were applied**, `null` for each one you
  omitted. Check it against what the screen promised.
- Each allocation row now carries **`scope_type` and `scope_id`**, so you can tell
  which pair or group a line came from in a cross-scope settle.
- `fx_rate` is non-null only when pay currency ≠ obligation currency.
- **`amount_left` is the part of what the user typed that could not be allocated**
  (i.e. overpayment) — *not* the remaining balance of the debt. Do not label both
  "Left". It is `"0.00"` whenever `amount` was omitted.
- **Cash loans must be repaid in their original currency.** A cross-currency
  attempt → `422 cash_loan.cross_currency_payment_not_allowed`.
- Too small after conversion → `422 payment.amount_too_small_after_conversion`.
- A sub-unit amount in a currency without sub-units (`"1000.55"` UZS) →
  `422 amount.sub_unit_not_allowed`, as on debts and expenses.

### 10.2 Execute

`POST /pay`

```json
{ "payment_method": "cash", "counterparty_user_id": 45,
  "idempotency_key": "<uuid>" }
```

Same filters as the preview, plus:

`idempotency_key` is optional but **must be a UUID** if sent
(`payment.idempotency_key_invalid` / 422). Always send one. **The key is now
looked up per payer, not per scope** — necessary, because one call can create
requests in several scopes and a retry that searched only one would have found
half its own earlier attempt and duplicated the other half.

The consequence: a key now identifies a *request*, globally, for that payer.
Reusing one for a **different** selection replays the original instead of
creating anything — it will not pay the new selection, and the response says
`idempotent_replay: true`. Generate a fresh UUID per user action, not per screen.

`payment_method` currently accepts only `"cash"`, and defaults to it.

Nothing selected → `409 payment.no_open_obligations`.

`data` carries:

```
success · status · message · payment_method · settlement_type
ledger_status · money_movement_status · qarz_qurs_initiated_money_movement
selection · requested_amount · total_allocated · amount_left
source_currency_code · allocations · executed · cash_payment_requests[]
idempotent_replay (only present when true)
```

For a fresh cash request: `status: "pending_receiver_confirmation"`,
`settlement_type: "manual_cash"`, `ledger_status: "pending_receiver_confirmation"`,
`money_movement_status: "not_initiated_by_qarz_qurs"`,
`qarz_qurs_initiated_money_movement: false`, `executed: []`.

`status` may also be `confirmed` · `cancelled` · `disputed` · `expired` · `mixed`
(when replaying, or when the requests resolved between calls).

### 10.3 The cash payment request

One is created **per receiver, per scope** — so a settle that spans a pair and a
group with the same person yields two, each carrying its own `scope_type` /
`scope_id`, each confirmed separately:

```json
{
  "id": 16, "scope_type": 2, "scope_id": 12,
  "payer_id": 51, "receiver_id": 50,
  "amount": "50000.00",
  "requested_amount": "50000.00",
  "shortfall_amount": "0.00",
  "currency_code": "UZS",
  "status": 1, "status_label": "Pending receiver confirmation",
  "idempotency_key": null, "confirmed_payment_id": null, "failure_reason": null,
  "requested_at": "…", "confirmed_at": null, "cancelled_at": null,
  "disputed_at": null, "expires_at": null,
  "allocations": [ { "obligation_id": 27, "source_type": 1, "source_id": 21,
      "creditor_id": 50, "debtor_id": 51, "amount": "50000.00",
      "currency_code": "UZS" } ]
}
```

### 10.4 Resolve

| Call | Who | Effect |
|---|---|---|
| `POST /cash-payment-requests/{id}/confirm` | **receiver only** | **Writes the ledger** |
| `POST /cash-payment-requests/{id}/cancel` | **payer only** | No ledger write |
| `POST /cash-payment-requests/{id}/dispute` | **receiver only** | No ledger write |

All three take no body and return `{ "data": { …the request… } }`.
Wrong actor → 403 (`cash_payment.confirm.forbidden`, `.cancel.forbidden`,
`.dispute.forbidden`). Wrong state → 409 (`…invalid_state`).

> **`shortfall_amount`.** If the obligation shrank while the request was pending
> (netting, consolidation, another payment), **confirm still succeeds** and
> reports the part that could not be applied. `confirmed_payment_id` can be
> `null` when nothing could be applied at all
> (`cash_payment.confirm.no_allocations`). **Surface a non-zero shortfall to the
> receiver** — otherwise they think they were paid in full.

---

## 11. Cash loans — **rewritten, read in full**

Interest-free, principal-only, **UZS only**, cash handed over **outside the app**.
The app records two statements — the lender's and the borrower's — and only
creates a debt when both exist.

**The obligation (`borrower owes lender`) is created by exactly one event: the
borrower confirming receipt.** Not on request, not on acceptance, not on
handover, not on silence, not on expiry.

### 11.1 The two entry paths

```
A) BORROWER ASKS
   borrower  POST /pairs/{pair}/borrow-requests            → PENDING(1)
   lender    GET  the request → renders `action_document`
   lender    POST /loan-requests/{id}/handover             → AWAITING_BORROWER_RECEIPT(4)
                (accepts terms AND declares the cash was handed over, atomically)
   borrower  GET  the request → renders `action_document`
   borrower  POST /cash-handovers/{h}/confirm-receipt      → FUNDED(6) + obligation
   repayment via §10 in UZS                                → SETTLED(7)

B) LENDER RECORDS A LOAN ALREADY GIVEN
   lender    POST /pairs/{pair}/cash-loan-records/review   → review_token (15 min)
   lender    POST /pairs/{pair}/cash-loan-records          → AWAITING_BORROWER_RECEIPT(4)
   borrower  POST /cash-handovers/{h}/confirm-receipt      → FUNDED(6) + obligation
```

### 11.2 Non-negotiable request rules

**Every command below requires `Idempotency-Key: <uuid>`.** The review call
(11.4) is the only exception. Missing or non-UUID → `422 validation_error` with
`errors._idempotency_key`. Reusing a key for a *different* payload →
`409 cash_loan.idempotency_key_reused`. Reusing it for the *same* payload
replays the original result with `idempotent_replay: true` and HTTP 200.

**Send `X-Locale: uz` or `X-Locale: en`** on both the GET that renders the
document and the POST that accepts it. The hash covers exactly one language.

**Never derive available actions yourself.** Every detail response carries
`available_actions[]` and, when an acceptance is due, `action_document`.

### 11.3 `POST /pairs/{pair}/borrow-requests` — borrower asks

```json
{
  "title": "Rent top-up",
  "amount": "500000.00",
  "currency_code": "UZS",
  "note": "optional",
  "repayment": { "type": "fixed_date", "due_date": "2026-09-30" }
}
```

- `currency_code` **required**, must be `UZS`.
- `repayment.type` ∈ `on_demand` | `fixed_date`.
- `repayment.due_date` is **required** for `fixed_date`, **prohibited** for
  `on_demand`, `YYYY-MM-DD`, `>= today`.
- Top-level `due_date`, `interest`, `interest_rate`, `apr`, `fee`, `penalty` are
  **prohibited** → 422.

→ **201** (200 on replay): `{ "data": {…§11.8…}, "idempotent_replay": false }`

### 11.4 `POST /pairs/{pair}/cash-loan-records/review` — lender pre-contract

**No `Idempotency-Key` needed.** This creates nothing durable but a 15-minute
review token.

```json
{
  "principal_amount": "500000.00",
  "currency_code": "UZS",
  "cash_handed_over_on": "2026-08-04",
  "repayment": { "type": "on_demand" },
  "title": "Cash loan",
  "note": "optional"
}
```

- `cash_handed_over_on` must be `<= today`.
- `repayment.due_date` (when `fixed_date`) must be `>= cash_handed_over_on`.
- Interest/fee/penalty fields prohibited.

→ **201**

```json
{ "data": {
  "review_token": "<uuid>",
  "review_expires_at": "2026-08-05T10:15:00+00:00",
  "normalized_terms": {
    "principal_amount": "500000.00", "currency_code": "UZS",
    "cash_handed_over_on": "2026-08-04",
    "repayment": { "type": "on_demand", "due_date": null } },
  "acceptance_document": { …§11.9… }
} }
```

**Render `acceptance_document` verbatim** and keep its `content_hash`.

### 11.5 `POST /pairs/{pair}/cash-loan-records` — lender commits

```json
{
  "review_token": "<uuid from 11.4>",
  "accepted_terms": true,
  "accepted_document_hash": "<acceptance_document.content_hash>"
}
```

`accepted_document_hash` must be 64 lowercase hex chars. Optional:
`device_id`, `app_version`, `locale` (headers preferred).

→ **201** (200 on replay), status becomes `AWAITING_BORROWER_RECEIPT(4)` with a
`cash_handover` in `CASH_HANDED_OVER(2)`.

| Code | Status | Meaning |
|---|---|---|
| `cash_loan.review_not_found` | 404 | Bad token, or not yours |
| `cash_loan.review_expired` | 409 | Older than 15 min → redo 11.4 |
| `cash_loan.review_already_used` | 409 | Token consumed |
| `cash_loan.document_hash_mismatch` | 409 | Wrong hash / wrong locale → redo 11.4 |
| `cash_loan.borrower_ineligible` | 409 | Counterparty not ACTIVE + VERIFIED |
| `identity.verification_required` | 403 | **You** are not verified |

### 11.6 `POST /loan-requests/{borrowRequest}/handover` — lender accepts + declares cash

**Lender only. PENDING requests only.** This is one atomic command: accepting the
exact server document *and* declaring the cash was handed over.

```json
{ "accepted_terms": true,
  "accepted_document_hash": "<action_document.content_hash>" }
```

→ **200**, status `AWAITING_BORROWER_RECEIPT(4)`.

The receipt window opens now: `cash_handover.receipt_confirmation_expires_at`
= handover + `BORROW_REQUEST_CASH_HANDOVER_TIMEOUT_HOURS` (**default 72 h**).

### 11.7 The three commands on a `cash_handover`

| Endpoint | Actor | Body | Result |
|---|---|---|---|
| `POST /cash-handovers/{h}/confirm-receipt` | **borrower** | `accepted_terms`, `accepted_document_hash` | `FUNDED(6)` + **obligation created** |
| `POST /cash-handovers/{h}/dispute` | **borrower** | `reason_code`, `reason?` | `DISPUTED(9)` / handover `DISPUTED(6)` |
| `POST /cash-handovers/{h}/withdraw` | **lender** | `reason_code`, `reason?` | `WITHDRAWN_BY_LENDER(11)` / handover `(8)` |

`dispute.reason_code` ∈ `cash_not_received` · `amount_wrong` · `other`
`withdraw.reason_code` ∈ `recorded_in_error` · `cash_not_handed_over` ·
`wrong_terms` · `duplicate_record` · `other`

`reason` (≤1000 chars) is **required when `reason_code = other`**, otherwise optional.

And on the request itself:

| Endpoint | Actor | Body | Precondition | Result |
|---|---|---|---|---|
| `POST /loan-requests/{id}/decline` | **lender** | `reason?` (≤1000) | `status = PENDING(1)` **and** `kind = borrow_request` | `DECLINED(2)` |
| `POST /loan-requests/{id}/cancel` | **borrower who is also the creator** | `reason?` (≤1000) | `status = PENDING(1)` **and** `kind = borrow_request` | `CANCELLED(8)` |

A `cash_loan_record` (lender-initiated, §11.5) has no decline/cancel — it is
already past PENDING. Its only exits are borrower confirm, borrower dispute, or
lender withdraw.

**A dispute is not the end.** `DISPUTED` and `EXPIRED_UNCONFIRMED` are both still
"unresolved": the borrower can *still* confirm receipt, and the lender can *still*
withdraw. Keep both buttons live in those states — and the server tells you so via
`available_actions`.

**Expiry is not a dispute.** A scheduled job runs every 15 minutes and moves
unconfirmed handovers past the deadline to `EXPIRED_UNCONFIRMED(10)`. **No
obligation is created.** The record stays confirmable and disputable. A late
confirm still works and is flagged `late_confirmation: true` in the broadcast
payload and the audit trail.

### 11.8 Borrow-request payload (detail shape)

```json
{
  "id": 31, "pair_id": 9,
  "creator_id": 44, "borrower_id": 44, "lender_id": 45,
  "title": "Rent top-up", "note": null,
  "amount": "500000.00", "currency_code": "UZS",

  "status": 4,
  "state": "awaiting_borrower_receipt",
  "kind": "borrow_request",
  "initiation_type": 1,
  "loan_terms_type": 1,

  "repayment": { "type": "fixed_date", "due_date": "2026-09-30" },
  "terms": { "principal_only": true, "interest_free": true, "fees": false,
             "penalties": false, "late_increase_allowed": false },

  "accepted_at": "…", "declined_at": null, "funded_at": null, "settled_at": null,
  "created_at": "…", "updated_at": "…",

  "borrower": { "id": 44, "full_name": "…" },
  "lender":   { "id": 45, "full_name": "…" },

  "cash_handover": {
    "id": 12, "status": 2, "failure_reason": null,
    "handed_over_at": "2026-08-04T…",
    "declared_handover_on": "2026-08-04",
    "receipt_confirmation_expires_at": "2026-08-07T…",
    "completed_at": null, "failed_at": null, "withdrawn_at": null
  },

  "available_actions": [
    { "code": "confirm_cash_receipt", "method": "POST",
      "href": "/api/cash-handovers/12/confirm-receipt" },
    { "code": "dispute_cash_receipt", "method": "POST",
      "href": "/api/cash-handovers/12/dispute" }
  ],
  "action_document": { …§11.9… },
  "agreement_evidence_href": "/api/loan-requests/31/agreements",

  "obligation": {
    "id": 40, "creditor_id": 45, "debtor_id": 44,
    "amount": "500000.00", "amount_paid": "0.00", "remaining_amount": "500000.00",
    "status": 1, "settled_at": null
  }
}
```

Field notes:

- `state` is a **string** meant for the UI. Values: `requested` · `declined` ·
  `awaiting_borrower_receipt` · `receipt_confirmation_expired` · `active` ·
  `settled` · `cancelled` · `disputed` · `expired_unconfirmed` ·
  `withdrawn_by_lender`. Note `receipt_confirmation_expired` is a *derived*
  state — it appears while the record is still formally
  `AWAITING_BORROWER_RECEIPT` but the deadline has passed and the sweep has not
  run yet. Prefer `state` over `status` for copy; use `status` for logic.
- `kind` ∈ `borrow_request` (borrower asked) | `cash_loan_record` (lender recorded).
- `cash_handover` is a **single object or `null`** — never a list.
- `available_actions` and `action_document` are **viewer-relative** and only
  present on detail responses (`includeDetails`), not on history rows.
- `agreement_evidence_href` is `null` until there is signed evidence to read.
- `obligation` is `null` until the borrower confirms receipt.

### 11.9 The acceptance document

```json
{
  "document_type": "cash_loan_borrower_receipt_confirmation",
  "version": "2026-07-30",
  "source_type": 4, "source_id": 31,
  "scope_type": 2, "scope_id": 9,
  "participant_user_id": 44, "accepted_role": "borrower",
  "display_locale": "uz",

  "agreement_hash": "<sha256 of the binding terms>",
  "lender_document_hash": "<sha256>",

  "loan_terms": {
    "lender":   { "user_id": 45, "verified_name": "…" },
    "borrower": { "user_id": 44, "verified_name": "…" },
    "principal": { "amount": "500000.00", "amount_minor": 50000000,
                   "currency_code": "UZS", "currency_decimals": 0,
                   "storage_scale": 2, "whole_som_only": true },
    "repayment": { "type": "fixed_date", "due_date": "2026-09-30" },
    "economic_terms": { "principal_only": true, "interest_free": true,
                        "interest_rate": "0", "fees": "0", "penalties": "0",
                        "late_increase_allowed": false, "indexation_allowed": false }
  },

  "memo": { "title": "Rent top-up", "note": null,
            "binding": false, "may_modify_economic_terms": false },

  "cash_handover": { "id": 12, "method": "cash",
                     "declared_handover_on": "2026-08-04",
                     "reported_at": "…", "reported_by_user_id": 45,
                     "platform_transferred_funds": false,
                     "platform_verified_handover": false },

  "activation_rule": "Confirming receipt creates one principal-only obligation for the exact stated amount.",

  "title": "Naqd pulni olish va qarzni tasdiqlash",
  "acceptance_text": "…",
  "checkbox_label": "…",
  "legal_note": "…",
  "content_hash": "<sha256 — this is what you POST back>"
}
```

`document_type` is one of:
`borrow_request_lender_handover_declaration` ·
`cash_loan_lender_handover_declaration` ·
`cash_loan_borrower_receipt_confirmation`.

**Rules you must not break:**

1. Render `title`, `acceptance_text`, `checkbox_label`, `legal_note` **verbatim**.
   Do not translate them yourself — the server already localized them and the
   hash covers that text.
2. `memo.title` / `memo.note` are **non-binding** free text. Show them as such;
   never present them as terms.
3. POST back **`content_hash`** — not `agreement_hash`, not a hash you compute.
4. Keep `X-Locale` identical between the render and the POST.

### 11.10 `GET /loan-requests/{borrowRequest}/agreements`

Signed evidence, for both parties, in a narrower gate (`identity.session`) that
survives a later KYC reset or suspension.

Available once the request is `AWAITING_BORROWER_RECEIPT`, `FUNDED`, `SETTLED`,
`DISPUTED`, `EXPIRED_UNCONFIRMED` or `WITHDRAWN_BY_LENDER`. Before that:
`409 cash_loan.agreements_not_available`.

```json
{ "data": {
  "borrow_request_id": 31, "status": 6,
  "agreements": [
    { "role": "lender", "participant_user_id": 45, "version": "2026-07-30",
      "document_hash": "…", "document_payload": { … }, "accepted_at": "…",
      "locale": "uz" },
    { "role": "borrower", "participant_user_id": 44, "…": "…" }
  ] } }
```

Only the lender agreement is present until the borrower confirms; then both.
The server re-verifies both hashes on read — a mismatch is
`cash_loan.agreements_integrity_failed`, not a silent truncation.

Non-participants get **404**, not 403.

### 11.11 Cash-loan error codes

| Code | Status | Meaning |
|---|---|---|
| `cash_loan.handover_forbidden` | 403 | You are not the lender |
| `cash_loan.receipt_forbidden` | 403 | You are not the borrower |
| `cash_loan.dispute_forbidden` / `withdrawal_forbidden` / `decline_forbidden` / `cancel_forbidden` | 403 | Wrong actor |
| `cash_loan.invalid_state` | 409 | Not in a state that allows this |
| `cash_loan.already_resolved` | 409 | Already confirmed/resolved under another key |
| `cash_loan.handover_already_recorded` | 409 | Second handover attempt |
| `cash_loan.idempotency_key_reused` | 409 | Same key, different payload |
| `cash_loan.document_hash_mismatch` | 409 | Stale/wrong-locale hash → refetch |
| `cash_loan.document_integrity_failed` | 409 | Stored document failed its own hash check |
| `cash_loan.agreement_terms_changed` | 409 | Lender and borrower documents disagree |
| `cash_loan.lender_acceptance_missing` | 409 | No lender declaration on file |
| `cash_loan.party_ineligible` / `lender_ineligible` / `borrower_ineligible` | 409 | A party is not ACTIVE + VERIFIED |
| `cash_loan.repayment_terms_expired` | 409 | Terms no longer valid |
| `cash_loan.obligation_conflict` | 409 | An obligation already exists |
| `cash_loan.currency_unsupported` | 422 | Not UZS |
| `cash_loan.principal_invalid` / `borrow_request.amount_invalid` | 422 | Bad amount |
| `cash_loan.due_date_required` / `due_date_not_allowed` / `due_date_past` / `due_date_before_handover` | 422 | Repayment-term rules |
| `cash_loan.handover_date_future` | 422 | `cash_handed_over_on` in the future |
| `cash_loan.dispute_reason_required` | 422 | `reason_code = other` without `reason` |
| `cash_loan.review_not_found` / `review_expired` / `review_already_used` / `reviewed_document_missing` | 404/409 | Review token lifecycle |
| `cash_loan.agreements_not_available` / `agreements_incomplete` / `agreements_integrity_failed` | 409 | Evidence endpoint |
| `cash_loan.cross_currency_payment_not_allowed` | 422 | Repay in the original currency |
| `pair.borrow_request_not_found` | 404 | Request belongs to another pair |

---

## 12. Obligation consolidation

**Disabled by default** (`OBLIGATION_CONSOLIDATION_ENABLED=false`). When off,
every endpoint here returns `obligation_consolidation.disabled`. Check before
showing the entry point.

```
GET  /pairs/{pair}/obligation-consolidations
POST /pairs/{pair}/obligation-consolidations/preview   { target_currency_code, obligation_ids?, title?, due_date? }
POST /pairs/{pair}/obligation-consolidations           (same body) → 201, PENDING
GET  /pairs/{pair}/obligation-consolidations/{proposal}
POST /pairs/{pair}/obligation-consolidations/{proposal}/decision
```

Decision body (mirrors §7.3, different field names):

```json
{ "decision": "accept",
  "accepted_consolidation_terms": true,
  "accepted_consolidation_document_hash": "<content_hash>" }
```

or `{ "decision": "reject", "rejection_reason": "optional ≤1000" }`.

Only the **reviewer** may decide (`obligation_consolidation.only_reviewer_can_decide`).
Notable refusals: `principal_only_cash_loan_not_supported`,
`repay_exact_not_supported`, `pending_cash_payment_exists`, `pending_exists`,
`source_changed`, `no_open_obligations`.

---

## 13. Contacts, invites, devices, legal, support & privacy

### 13.1 Contacts

```
POST /contacts/sync     { "phones": ["998901234567", …] }   → { "status": "ok" }
GET  /contacts                                              → { "data": [...], "total": n }
POST /contacts/invite   { "phone": "998901234567" }         → { "invite_link": "…" }
```

`GET /contacts` rows: `id`, `first_name`, `last_name`, `display_name`, `phone`,
**`is_verified`**. Only a verified contact can be a counterparty.

`POST /contacts/invite` accepts `998XXXXXXXXX`, `+998XXXXXXXXX` or a bare
9-digit number. Already-registered → `contact.user_already_registered`.

### 13.2 Invite acceptance (public)

`POST /invites/accept` `{ "token": "…" }` → `{ "status": "ok", "inviter_id": n }`.
Bad token → `invites.token_invalid`.

### 13.3 User search

`GET /users?search=…&page=&per_page=` — `search` is **required**, min 3 chars.
A numeric search needs **≥ 7 digits** (anti-enumeration); a text search matches
`first_name` / `last_name` / `display_name` **prefixes** only.
Returns `data`, `total`, `meta`. Contacts are the primary discovery path; this
is the fallback.

### 13.4 Devices (APNs)

```
POST /me/devices/register    { "device_token": "…", "platform": "ios", "app_env": "production" }
POST /me/devices/unregister  { "device_token": "…" }
```

`device_token` 16–255 chars. `platform` currently only `ios`.
`app_env` ∈ `production` | `sandbox` (default `production`).
Register **whenever suits your permission prompt** — this endpoint is *not*
behind the MyID gate. It is plain phone-authenticated (§0.0 ask 6, §2.6). An
earlier revision of this line said the opposite; the line was wrong, the other
three sections were right.

### 13.5 Legal acceptance

`POST /legal/acceptances`

```json
{ "context": "app",
  "accepted_legal_documents": [
    { "code": "qarz_qurs_terms", "version": "2026-05-02", "content_hash": "<sha256>" } ],
  "device_id": "…", "app_version": "…", "locale": "uz" }
```

→ **201** `{ "data": { "accepted_documents": [...], "legal": {...} } }`

Failures: `legal.document_version_stale`, `legal.document_hash_mismatch`,
`legal.document_version_content_changed`, `legal.current_version_required`,
`legal.active_terms_required`. All of them mean **refetch and re-render** — never
retry with the cached document.

### 13.6 Privacy & support pages (public, **no `/api` prefix**)

```
GET https://qarz-qurs.uz/privacy/{locale?}
GET https://qarz-qurs.uz/support/{locale?}
```

`locale` ∈ `en` | `ru` | `uz`; omitted = `en`; anything else = **404**.

In a browser both render the HTML pages the app stores require. With
`Accept: application/json`:

- **privacy** → `data.locale`, `data.title`, `data.updated_at`,
  `data.contact_email`, `data.sections[]` (each `heading`, `paragraphs[]`, `items[]`)
- **support** → `data.locale`, `data.title`, `data.intro`, `data.contact_email`,
  `data.reply_note`, `data.faq[]` (`question`/`answer`), `data.privacy_note`,
  `data.privacy_url`

---

### 13.7 Reporting content (App Store Review 1.2)

`GET /reports/reasons` — populate the picker from this, never hardcode:

```json
{ "data": {
  "reasons": [ { "value": "spam", "key": "SPAM", "label": "Spam or unwanted content" }, … ],
  "reportable_types": [ { "value": "debt", "key": "DEBT", "label": "Debt" }, … ],
  "details_required_for": ["other"],
  "review_sla_hours": 24 } }
```

`POST /reports`

```json
{ "reportable_type": "debt", "reportable_id": 18,
  "reason": "harassment", "details": null, "context": "pair" }
```

- `reportable_type` ∈ `debt` · `expense` · `expense_bundle` · `borrow_request` · `group` · `user`
- `reason` ∈ `spam` · `harassment` · `hate_speech` · `sexual_content` · `violence` · `fraud` · `other`
- **`details` is required when `reason = other`** (≤2000 chars).
- `context` ∈ `pair` · `group` · `profile`, default `pair`.

→ **201** `{ "data": { "id", "status", "status_label", "reason",
"reportable_type", "reportable_id", "created_at", "review_sla_hours": 24 } }`

**Surface `review_sla_hours` in the confirmation.** It is the same 24 hours the
terms promise — the two must not disagree.

| Code | Status | Meaning |
|---|---|---|
| `resource_not_found` | 404 | Not found **or** you cannot see it — deliberately indistinguishable, so the endpoint cannot be used to enumerate other people's records |
| `moderation.report_already_submitted` | 409 | You already reported this item. Show "already reported", not an error |
| `moderation.report_rate_limited` | 429 | 10/hour per user, 10/min per IP |

The server snapshots the offending text at report time, so a later edit or block
does not blind the moderator.

### 13.8 Blocking users (App Store Review 1.2)

```
GET    /me/blocks
POST   /me/blocks           { "user_id": 45, "reason": "harassment" }
DELETE /me/blocks/{user}
```

`POST` → **201**:

```json
{ "data": {
  "user_id": 45, "reason": "harassment", "blocked_at": "…",
  "effects": { "hides_authored_text": true, "hides_conversation": true,
               "prevents_new_obligations": true, "changes_balances": false } } }
```

**Render the confirmation dialog from `effects`.** The last one is the promise
that matters: blocking someone you owe money to does not erase the debt.

**What a block actually does, server-side:**

| Surface | Behaviour |
|---|---|
| **Every endpoint that renders an obligation** — `/pairs/{pair}/history`, pair and group debt list + show, pair and group expense list + show, expense bundles list + show, consolidations list + show, and **`GET /me/balances`** | Text authored by the blocked user (`title`, `note`) becomes the sentinel `"[content_hidden_blocked]"` and the payload gains **`content_hidden: true`**. Amounts, dates, statuses, currencies and balances are untouched. |
| `GET /me/balances` specifically | `title`, `source.title` and `counterparty.full_name` are all masked. The **totals do not change** — they are computed before masking. |
| `GET /pairs` | The row gains **`is_blocked: true`** and `other.full_name` becomes the sentinel. **The row is NOT removed** — otherwise an outstanding obligation would be unreachable and unsettleable. Move it into a collapsed "Blocked" section. |
| `GET /contacts` | Blocked contacts are **dropped** from the list. |
| `GET /users` | Blocked users are **not findable**. |
| `POST /pairs/with/{user}` and every create endpoint | `422 moderation.user_blocked` — including consolidation create **and preview**, and group debt / expense create. |
| Deciding an existing consolidation proposal | **Still works.** Refusing it would strand a live proposal with no way to clear it. The reviewer's `rejection_reason` is masked on read instead. |
| Payments on existing obligations | **Still work.** A block never blocks settlement. |

**Masking is per-author, not per-row.** A row can carry text from both parties —
a consolidation's `title` is the requester's and its `rejection_reason` is the
reviewer's — and each field is masked against whoever wrote it.
`acceptance_text`, `checkbox_label` and `legal_note` are server-generated
boilerplate and are never masked.

**Every masked payload now carries `masked_fields`**, listing exactly which keys
were replaced with the sentinel:

```json
{ "title": "[content_hidden_blocked]", "note": null,
  "masked_fields": ["title"], "content_hidden": true }
```

`content_hidden` is derived from it — true if and only if `masked_fields` is
non-empty. **Prefer `masked_fields`**; it is the shape that stays correct on
rows mixing two authors, and `content_hidden` is retained for older clients.

This corrects a real defect: the flag used to rise whenever the author was
blocked *even when every listed key was null*, so a blocked reviewer with no
`rejection_reason` still flagged the row — which told the client to hide the
requester's own title from the requester. If build 48 works around that by
ignoring the row flag on consolidation rows, that workaround can come out.
A null field is absent content, not withheld content, and is never masked.

- **Render `content_hidden` when you see it**; treat `"[content_hidden_blocked]"`
  as a fallback sentinel for clients that do not know the flag. Localize it —
  do not print the literal string.

#### 13.8.1 Where masking does NOT yet reach — read before you build the block UI

An adversarial audit of the masking work confirmed four surfaces that still
return a blocked user's text verbatim. **They are being fixed, but assume they
are live until this list is empty.** Two of them are what an App Review tester
following a block script would most plausibly hit.

| Surface | What leaks | What you should do |
|---|---|---|
| `GET /pairs/{pair}/borrow-requests` and `.../borrow-requests/{id}` | `title`, `note` **and the blocked user's name** — completely unmasked, no `content_hidden` flag at all | Mask client-side from your local blocked-id set. This is the worst of the four: it leaks the name, not just the text. |
| Cash-payment-request `reason` (dispute/cancel), which surfaces in the pair timeline | Free text, **neither profanity-screened nor block-masked** | Screen it in your composer before submit, and mask it on render. It is the only free-text field in the app with no server-side screening. |
| `period` on every debt/expense list and show endpoint | User-authored free text, masked **only** on `/pairs/{pair}/history` | Mask alongside `title`/`note`. |
| Consolidation `items[].title` and `acceptance_document.source_items[].title` | Source titles authored by the blocked user | Mask on render. |

`acceptance_document.summary` is a deliberate exception rather than a bug: its
`content_hash` is computed over that exact text, so masking it server-side would
invalidate every signature the client echoes back. **Never render
`acceptance_document.summary` directly.** Use the masked fields from the
enclosing payload for display, and treat the document blob purely as something
you hash and return.

The practical consequence: **keep the blocked-id set on the client and mask
defensively at the presentation layer**, rather than trusting `content_hidden`
alone. Doing that in `MoneyChatPresentationSupport.itemPresentation` covers every
bubble, summary sheet and share receipt from one place, and it stays correct as
the server-side gaps close.

#### 13.8.2 If you build the client-side profanity pre-check

The remediation spec calls this optional-but-recommended, and it is worth doing
so the user sees the error before a round trip. If you mirror the server
wordlist, mirror the **matching rules** too — they were rewritten after an audit
found the first version rejecting ordinary Uzbek:

- **Every match is anchored to a word boundary.** Never search the
  space-stripped string. `kishi` ("person") is the unit an Uzbek bill is split
  by and `-si` is a productive possessive, so `Taksi kishi boshiga` — "taxi, per
  person" — spells an obscenity once the space is removed. An unanchored search
  rejects it.
- **Stems match as a prefix of a token**, not as a substring anywhere.
- **Numbers are never screened.** The leet map rewrites digits to letters to
  catch `s3x`, which turns the bare amount `3847` into a Russian obscenity.
- **The Uzbek turned comma (`oʻ`, `gʻ`) is folded away**, so any term whose only
  distinguishing mark is that comma is unusable: `o'lasan` ("you will die")
  collapses onto `olasan` ("you take"), which is one of the commonest verb forms
  in a debt app. Such threats are matched as multi-word phrases instead.

A false positive here is worse than a miss: a missed slur is caught by the
report queue, a rejected note is a user who cannot record real money. **When in
doubt, let it through and let the server decide** — and never block submission
on the client check alone.
- **Blocking is symmetric.** Either side's block suppresses both directions and
  stops new records both ways.
- `POST` is idempotent — blocking twice returns 201 and creates one row.
- `DELETE /me/blocks/{user}` on someone you never blocked → `404 moderation.block_not_found`.
- Blocking yourself → `422 moderation.block_self`.
- **Unblock must exist in the UI.** Put a "Blocked users" row in Profile backed
  by `GET /me/blocks`.

## 14. Realtime and push

### 14.1 Realtime

Private channel `App.Models.User.{id}`, event **`scope.updated`**.
Channel authorization goes through `/api/broadcasting/auth` and is behind the
**verified** gate — a phone-only session cannot subscribe.

```json
{ "type": "cash_payment.requested",
  "scope_type": "pair", "scope_type_value": 2, "scope_id": 10,
  "actor_id": 5,
  "entity_type": "cash_payment_request", "entity_id": 22,
  "payload": { … },
  "at": "2026-08-05T09:00:00+00:00" }
```

Broadcasts are **queued and fire after the DB transaction commits**, so a realtime
outage can never block or fail a money write — but it does mean the event can
arrive slightly after your own HTTP response. Broadcasts to non-ACTIVE recipients
are skipped entirely.

### 14.2 Event types

```
group.member_added
debt.created              debt.finalized              debt.deleted
expense.created           expense.finalized           expense.deleted
expense_bundle.created    expense_bundle.items_added  expense_bundle.finalized
borrow_request.created    borrow_request.accepted     borrow_request.declined
borrow_request.cancelled  borrow_request.funded
borrow_request.cash_handed_over
borrow_request.cash_receipt_disputed
borrow_request.cash_receipt_expired_unconfirmed
borrow_request.cash_handover_withdrawn
cash_loan_record.created
cash_payment.requested    cash_payment.confirmed
cash_payment.cancelled    cash_payment.disputed
payment.executed
```

### 14.3 Push

APNs payload mirrors the realtime event under `data`, with a generic `title`
(`"Qarz Qurs"`) and a short `body`. **All cash-loan events deliberately use the
neutral body "You have a private account update."** — amounts and counterparties
never appear on a lock screen. Do not "improve" this by rendering `payload` into
a local notification.

Push is only dispatched when `PUSH_DRIVER != null` and never to the actor who
caused the event.

### 14.4 The rule

**Treat every event and push as a refresh trigger only.** Always refetch server
state. Never rely on local optimistic state for money, and never render an
amount straight out of a broadcast payload.

---

## 15. Enums (reference — `GET /enums` is authoritative)

### 15.1 The `features` node

`GET /enums` now carries a **top-level `features` node** with every capability
that an operator can toggle at runtime. Read it on every launch and hide the
entry points it turns off.

```json
{
  "features": {
    "payments": { "direct_enabled": true },
    "obligation_consolidation": { "enabled": false }
  }
}
```

These are admin-flippable, so you cannot decide them at build time. Before this
node existed the only consolidation signal on the wire was whether
`GET /pairs/{id}/obligation-consolidations` answered `200` or `404
obligation_consolidation.disabled` — a capability read out of an error code, and
only after the first refresh had completed. **Stop inferring it from the 404.**

`payments.features.direct_enabled` still exists at its old path and still
carries the same value. It is a deprecated alias; migrate to
`features.payments.direct_enabled`. Any capability added later will appear
under `features` and nowhere else.

### 15.2 Values

```
borrow_requests.status          1=PENDING 2=DECLINED 4=AWAITING_BORROWER_RECEIPT
                                6=FUNDED 7=SETTLED 8=CANCELLED 9=DISPUTED
                                10=EXPIRED_UNCONFIRMED 11=WITHDRAWN_BY_LENDER
borrow_requests.cash_handover_status
                                2=CASH_HANDED_OVER 3=RECEIPT_CONFIRMED 6=DISPUTED
                                7=EXPIRED_UNCONFIRMED 8=WITHDRAWN_BY_LENDER

debts.mode                      1=COLLECT_ONLY 2=REPAY_EXACT
expense_bundles.status          1=DRAFT 2=ACTIVE 3=SETTLED

shared.split_type               1=EQUAL 2=CUSTOM
                                ↓ one enum for debts AND expenses (§0.0.11)
shared.record_status            1=DRAFT 2=ACTIVE 3=SETTLED 4=CLOSED
                                5=PARTIALLY_ACCEPTED 6=APPROVAL_PENDING 7=REJECTED
shared.participant_status       1=PENDING 2=ACCEPTED 3=REJECTED
shared.obligations.source_type  1=DEBT 2=EXPENSE 3=EXPENSE_BUNDLE
                                4=BORROW_REQUEST 5=CONSOLIDATION
shared.obligations.status       1=OPEN 2=SETTLED 3=CLOSED
shared.obligation_consolidations.status
                                1=PENDING 2=ACCEPTED 3=REJECTED 4=CANCELLED 5=EXPIRED

payments.method                 cash
payments.cash_request_status    1=PENDING 2=CONFIRMED 3=CANCELLED 4=DISPUTED 5=EXPIRED
payments.features.direct_enabled  bool   ← deprecated alias; see `features` below

features.payments.direct_enabled              bool
features.obligation_consolidation.enabled     bool

groups.status                   1=ACTIVE 2=ARCHIVED
groups.member_role              1=OWNER 2=ADMIN 3=MEMBER
groups.member_status            1=INVITED 2=ACTIVE 3=LEFT 4=REMOVED

users.status                    1=ACTIVE 2=BLOCKED 3=SUSPENDED 4=DELETED
users.identification_status     1=UNVERIFIED 2=VERIFIED

scope_type                      1=GROUP 2=PAIR
```

Not in `GET /enums` but present in payloads:

```
debts.direction                 they_owe_me | i_owe_them            (viewer-relative)
borrow_requests.kind            borrow_request | cash_loan_record
borrow_requests.initiation_type 1=BORROWER_REQUEST 2=LENDER_RECORDED_CASH
borrow_requests.loan_terms_type 1=INTEREST_FREE_PRINCIPAL_ONLY
borrow_requests.repayment.type  on_demand | fixed_date
identity verification status    1=PENDING 2=SUCCEEDED 3=FAILED 4=CANCELLED
overdue.bucket                  settled | current | 1_30 | 31_60 | 61_90
                                | 90_plus | unpaid_no_due_date
```

Moderation enums come from `GET /reports/reasons`, not `GET /enums`:

```
reports.reason          spam | harassment | hate_speech | sexual_content
                        | violence | fraud | other
reports.reportable_type debt | expense | expense_bundle | borrow_request
                        | group | user
reports.context         pair | group | profile
```

`shared.currency_code` carries 75 codes. **Zero-decimal:** UZS, JPY, KRW, VND, ISK.

---

## 16. Error-code catalogue

Localize off these. Grouped by prefix; statuses are the common case.

**Generic** — `validation_error`(422) · `unauthenticated`(401) · `forbidden`(403) ·
`resource_not_found`(404) · `http_error` · `server_error`(500)

**auth** — `phone_invalid`(422) · `otp_invalid`(422) · `otp_attempts_exceeded`(429) ·
`otp_resend_cooldown`(429) · `otp_resend_limit`(429) · `rate_limited`(429) ·
`user_inactive`(403) · `otp_delivery_failed` · `otp_delivery_unconfigured` ·
`sms_not_configured` · `sms_driver_unsafe`

**identity** — `verification_required`(403) · `name_locked`(409) · `disabled`(503) ·
`verification.already_completed` · `.code_already_used` · `.subject_mismatch` ·
`.session_mismatch` · `.session_not_found` ·
`.session_binding_missing` (all 409) ·
`profile.pinfl_conflict` · `.pinfl_already_linked` · `.existing_pinfl_missing` (409) ·
`profile.pinfl_required`(422) ·
`myid.inconsistent_profile` · `.invalid_pinfl` · `.invalid_document` ·
`.subject_missing` · `.job_missing` ·
`.invalid_data_response` · `.invalid_json_response` · `.invalid_session_response` ·
`.invalid_token_response` · `.connection_failed` · `.request_failed` (502) ·
`myid.not_configured`(503) · `fake.forbidden_in_production` · `fake.invalid_pinfl`

**amount / currency** — `amount.sub_unit_not_allowed`(422) · `amount.exceeds_max`(422) ·
`currency.amount_negative` · `currency.rate_invalid` · `currency.rate_not_available`

**pair** — `not_member`(403) · `access_denied`(403) · `debt_not_found`(404) ·
`expense_not_found`(404) · `borrow_request_not_found`(404) ·
`debt.invalid_amount` · `debt.invalid_users` · `debt.same_user` ·
`debt_already_finalized` · `expense.custom_*` · `expense.paid_by_not_member`

**debt** — `not_draft` · `not_finalized` · `invalid_state` · `only_creator_allowed` ·
`delete_has_obligations` · `obligations_locked_by_payments` ·
`participants_required` · `participants_duplicate` · `participants_include_creditor` ·
`creditor_in_participants` · `participant_not_found` · `participant_decision_closed` ·
`participant_decision_locked` · `participant_decision_invalid` ·
`participant_amount_invalid` · `participant_planned_amount_invalid` ·
`per_member_amount_invalid` · `split_type_invalid` · `finalized_amount_required` ·
`not_in_group` · `not_in_scope`

**expense** — `not_draft` · `not_finalized` · `not_settled` · `only_creator_allowed` ·
`delete_has_obligations` · `obligations_locked_by_payments` ·
`custom_share_required` · `custom_share_negative` · `custom_shares_incomplete` ·
`custom_shares_sum_mismatch` · `custom_shares_sum_mismatch_planned` ·
`paid_by_user_invalid` · `paid_by_required_for_custom_split` ·
`planned_amount_required` · `planned_amount_invalid` · `share_amount_invalid` ·
`shares_not_finalized` · `participants_*` · `participant_*` ·
`invalid_scope_type` · `not_in_group` · `not_in_scope`

**expense_bundle** — `expense_already_bundled` · `expense_obligations_already_paid` ·
`expense_not_finalized` · `expense_missing_share_amount` ·
`expense_missing_payment_data` · `expenses_not_found` · `no_expenses` ·
`no_expense_ids` · `not_editable` · `not_found` · `not_in_group` ·
`obligations_already_paid` · `only_creator_can_finalize` · `scope_not_supported`

**group** — `not_member` · `only_owner_allowed` · `owner_required` ·
`owner_cannot_leave` · `member_not_found` · `member_not_active` ·
`already_archived` · `title_required` · `user_ids_required` ·
`leave_has_open_obligations` · `leave_has_pending_financial_approvals`

**payment / obligation** — `payments.direct.disabled` ·
`payment.amount_invalid` · `payment.amount_too_small_after_conversion` ·
`payment.currency_not_supported` · `payment.multi_currency_not_supported` ·
`payment.method_unsupported` ·
`payment.idempotency_key_invalid` · `payment.no_open_obligations` ·
`amount.sub_unit_not_allowed` ·
`obligation.already_settled` · `obligation.not_payable` · `obligation.not_in_scope` ·
`obligation.idempotency_key_reused` · `obligation.payment_amount_invalid` ·
`obligation.payment_exceeds_remaining` · `obligation.payment_allocation_exceeds_payment` ·
`obligation.payment_not_in_scope`

**agreement** — `agreement.not_a_party` · `agreement.not_found` ·
`agreement.participant_not_found` · `agreement.participant_required`

**debt (close)** — `debt.only_creator_allowed` · `debt.not_settled` ·
`debt.not_in_scope`

**agreement** — `agreement.not_a_party` · `agreement.not_found` ·
`agreement.participant_not_found` · `agreement.participant_required`

**debt (close)** — `debt.only_creator_allowed` · `debt.not_settled` ·
`debt.not_in_scope`

**cash_payment** — `confirm.forbidden` · `confirm.invalid_state` ·
`confirm.no_allocations` · `cancel.forbidden` · `cancel.invalid_state` ·
`dispute.forbidden` · `dispute.invalid_state`

**obligation_acceptance** — `document_hash_required` · `document_hash_missing` ·
`document_hash_mismatch` · `document_already_accepted` · `source_missing`

**cash_loan** — see §11.11 (39 codes)

**obligation_consolidation** — `disabled` · `not_found` · `not_in_pair` ·
`not_pending` · `only_reviewer_can_decide` · `decision_invalid` ·
`document_hash_required` · `document_hash_mismatch` · `pending_exists` ·
`pending_cash_payment_exists` · `no_open_obligations` · `obligations_required` ·
`obligations_invalid` · `items_missing` · `amount_invalid` ·
`currency_not_supported` · `source_changed` · `source_missing` ·
`source_not_eligible` · `principal_only_cash_loan_not_supported` ·
`repay_exact_not_supported`

**moderation** — `objectionable_content`(422, arrives as a **field** error inside
`errors.<field>[0]`, not as the top-level code) · `user_blocked`(422) ·
`block_self`(422) · `block_not_found`(404) · `report_already_submitted`(409) ·
`report_rate_limited`(429)

**legal** — `acceptance_required` · `active_terms_required` · `context_invalid` ·
`current_version_required` · `document_config_invalid` · `document_hash_failed` ·
`document_hash_mismatch` · `document_version_content_changed` · `document_version_stale`

**contact / invites / user** — `contact.phone_invalid` ·
`contact.user_already_registered` · `invites.token_invalid` ·
`user.delete_has_open_obligations` · `user.delete_has_pending_financial_approvals`

---

## 17. Testing against a local/dev backend

MyID cannot run in the simulator, so the backend ships a fake driver.

Ask backend to set, in the server `.env`:

```
MYID_DRIVER=fake
AUTH_OTP_TEST_PHONES=998900000001,<your test number>
SMS_DRIVER=log          # or eskiz for a real SMS
```

Then the normal flow works end to end:

1. `POST /auth/request-otp` with an allow-listed number → **no SMS is sent**.
2. `POST /auth/verify-otp` with `111111`.
3. `POST /auth/myid/session` with any valid-shaped `pass_data` (e.g. `AD1234567`).
4. `POST …/complete` with **any string** as `code` — each distinct code yields a
   distinct verified identity, so you can mint as many test users as you need.
   Prefix it `pinfl:12345678901234` to pin an exact PINFL.

The fake driver returns `passport_expires_on: 2035-01-01` by default and
**refuses to run in production**.

Numbers **not** on the allow-list get a real SMS in dev and staging.

Postman collections: `postman/Qarz-Qurs_All_Flows.postman_collection.json` and
`postman/Qarz-Qurs_MyID_Debug.postman_collection.json`.
Flow diagrams: `docs/flow_images/` — one SVG per scenario plus
`full-journey.svg`. They encode the rule the whole API is built on: **the person
who starts a money fact never finishes it.**

---

## 18. Known gaps

| Endpoint / feature | Status |
|---|---|
| `GET /me/cash-payment-requests` | ✅ Implemented |
| `GET /activity/export.csv` | ❌ Still missing — the export button cannot work |
| Downloadable proof of one agreement | ✅ **New** — `GET /agreements`, §0.0.13. Not a CSV export; it is the signed document for one debt or expense share. |
| Report / block (App Review 1.2) | ✅ Implemented — §13.7, §13.8 |
| **Blocked-text masking — four known leaks** | ❌ See §13.8.1. Until those rows clear, **do not assume a payload that lacks `content_hidden` is clean.** |
| Retry hints on 429 (`auth.rate_limited`, `moderation.report_rate_limited`) | ✅ Fixed — §1.4 |
| Runtime feature flags on `/enums` | ✅ Fixed — §15.1 |
| `POST /me/devices/register` behind the MyID gate | ✅ Fixed — now phone-authenticated, §2.6 |
| `POST /legal/acceptances`, `/reports*`, `/me/blocks*` behind the MyID gate | ✅ Fixed — all phone-authenticated, §0.0.1 |
| `content_hidden` raised on rows where nothing was masked | ✅ Fixed — `masked_fields` added, §13.8 |
| Push carries UGC to sessions that cannot report it | ✅ Resolved by §0.0.1 — an unverified session can now report and block |
| A reviewer with no Uzbek passport cannot reach any UGC surface | ❌ Open — the 1.2 controls are reachable now, but UGC reads still require MyID, so a reviewer sees an empty app. Needs a review-scoped identity bypass; **not shipped, it is your call** |
| Overdue acceptance hash rotating at UTC midnight | ✅ **Fixed** — §0.0.14. `overdue` is out of the hashed document. Delete the refetch-and-retry. |
| `ru` cash-loan acceptance document | ✅ **Fixed** — `uz`, `ru` and `en`. Anything else still normalises to `uz`. |
| Localized **obligation** acceptance document | ✅ **Fixed** — §0.0.7. `uz`, `ru`, `en`, selected by `X-Locale`. The signature covers the language actually shown. |
| Cancel/void an **active** debt | ❌ Still no cancel. `CANCELLED(4)` is gone from the enum (§0.0.8) — `4` is now `CLOSED`, which files a **settled** debt away and is not a cancel. Delete still only works on an un-finalized draft you created. A creditor who wants to release a live debt has `POST /obligations/{obligation}/forgive` (§0.0.6). |
| A `DISPUTED` participant state on debts/expenses | ❌ Not modelled |
| Creditor-side "record received" | ❌ Only the debtor can initiate a payment |
| Name-only / offline participants | ❌ Every counterparty must be a registered, MyID-verified user |
| Deferred-identity / guest tier | ❌ Not planned for MVP |
| Cash-payment-request expiry sweep | ❌ `expires_at` is never set and nothing sweeps it. PENDING rows stay PENDING. |
| Non-UZS cash loans | ❌ UZS only, by design |
| Interest / fees / penalties on loans | ❌ Prohibited by design; the fields are rejected |

---

## 19. Contract rules

1. **Never hardcode enum values.** Read `GET /enums`.
2. **Localize off `code`, never off `message`.**
3. **Money is always a decimal string with 2 places.** UZS is whole som.
4. **Render debt direction from `direction`**, never from `creator_id` — and
   handle `direction: null`, which means the debt has no single counterparty
   from where you are standing. Read `participants` then.
5. **Send the acceptance hash from the response you actually displayed** — never
   a cached one, and never one rendered under a different `X-Locale`.
6. **Render acceptance document text verbatim.** Do not translate it yourself.
7. **`POST /pay` is not a payment.** It requests a confirmation. Label the button so.
   Its filters are `GET /me/balances`'s five, so build the body from the query
   that produced the figure on screen rather than assembling it by hand — and
   show `total_allocated` from the preview, not the balance, because a pending
   cash request may already have reserved part of it.
8. **Every cash-loan command needs a fresh `Idempotency-Key` UUID** — and a retry
   of the *same* logical action must reuse the *same* key.
9. **Drive cash-loan UI from `available_actions` / `action_document` / `state`**,
   not from your own state machine.
10. **Swap the token the instant MyID completes.** The old one is already dead.
11. **Refetch after every realtime event and every push.** Never render money
    from a broadcast payload.
12. **Gate the UI on `identification.requires_identification`**, and handle it
    flipping back to `true` mid-session (passport expiry, suspension).
13. **Never print `"[content_hidden_blocked]"`.** Render `content_hidden` /
    `is_blocked` through a localized string.
14. **A block hides words, never money.** Keep blocked pair rows reachable so
    outstanding obligations can still be settled.
15. **One decoder for debts and expenses.** They share `shared.record_status` and
    `shared.participant_status` now. They did not always — see §0.0.11 for the
    number that meant *accepted* on one and *rejected* on the other.
