# Qarz-Qurs — backend implementation contract, complete

_2026-08-12 · supersedes `2026-08-12-backend-implementation-spec.md`, which was incomplete — that is why endpoints iOS calls were never built. Produced by auditing **every** endpoint in `Core/APIEndpoints.swift` against wepay `origin/dev` `fe3e05a`, then fingerprinting all 124 (verb, path) combinations live on dev and prod. Every claim below carries a file:line receipt on one side or the other._

## How to read this

**121 endpoints** the iOS client can call. Of those:

| | count | meaning |
|---|---:|---|
| ✅ exists | **84** | route registered, contract matches what iOS sends |
| ⚠️ partial | **15** | route exists but the contract differs — wrong verb, wrong tier, missing field, different shape |
| ❌ missing | **22** | 404 today, with a shipped iOS screen behind it |

- **Part A** — the 22 that do not exist, grouped by feature, each with the full contract.
- **Part B** — the 15 that exist but do not match, each with exactly what to change.
- **Appendix A** — the complete 121-row inventory.
- **Appendix B** — cross-cutting notes per domain (state machines, shared shapes, ordering constraints).

Read Part A top to bottom in order: it is sorted so that the first thing you build is the thing that is most broken.

## Two facts that changed today, before you start

**1. Prod is no longer behind dev.** Verified 2026-08-12 by probing all 124 combinations against both hosts: **124/124 status codes match**. `GET /agreements` → 401 on both (it 404'd on prod this morning), and the deleted scoped route `POST /pairs/{id}/pay` → 404 on both, which is the positive proof the pay rewrite is deployed. Nothing on this list is waiting for a deploy. Every gap is a gap in the code.

**2. iOS build 51 stopped waiting for the notebook.** `POST /me/ledger-entries` 404ing is what the App Store rejection was ultimately about — a user who declined identity verification reached an app where nothing worked. Build 51 therefore runs the private notebook **entirely on-device** (`Features/Ledger/LocalLedgerNotebook.swift`). That has one consequence you must design for: **when you ship the server notebook, it will not be the only writer.** On-device rows carry **negative ids**; server rows are positive. iOS routes each write by the row's own id, so both sets coexist in one list. See A1 for what the server needs so those local rows can be uploaded later.

## §0 — Conventions that apply to every endpoint

These are not preferences. iOS already decodes exactly this way, and a deviation is a bug on the client that nobody will see until a user hits it.

**Auth tiers.** Sanctum bearer tokens, two tiers:
- **phone-only** — minted by `POST /auth/verify-otp` before MyID. Ability `phoneOnly`.
- **identity-verified** — after MyID completes.

`routes/api.php` expresses this positionally: the `auth:sanctum` + `account.active` group opens at **:127**, and the `identity.verified` sub-group opens at **:291** and runs to the end of the file. Anything between 127 and 290 accepts a phone-only token; anything after 291 rejects it with **403 `identity.verification_required`**.

> **This placement is a product decision, not a routing detail.** A phone-only user must be able to run their own private notebook and read what already exists. Putting a notebook route after :291 would restore the exact condition Apple rejected the app for. Every endpoint below states its tier and why.

**Money.** New routes use **integer minor units** (`amount_minor`) — 90000 means 900.00 for a 2-decimal currency. `POST /pay` is the one grandfathered exception: it keeps a major-unit decimal **string** and its `idempotency_key` in the **body**. Do not migrate it and do not copy it.

**Idempotency.** Every new write takes `Idempotency-Key` as a **header** (a UUID the client mints per user intent). Same key + same payload → replay the stored response. Same key + different payload → **409** with a per-domain code (`ledger.idempotency_key_reused`, `receipt.idempotency_key_reused`, …). iOS spends the key on a terminal refusal (403/404/409/422) and keeps it on a timeout/429/5xx so a retry replays instead of double-writing.

**Pagination.** Keyset, not offset: `?limit={int}&before_id={int}`. Respond `{"items": [...], "has_more": bool, "total_count": int}`. `has_more` must be true whenever a further page exists — iOS uses it as the only cursor-advance signal.

**Envelope.** Single resources are wrapped: `{"data": {...}}`. Lists use the keyset shape above. **Exception:** `POST /auth/verify-otp` answers a bare object. That asymmetry is deliberate and iOS depends on it.

**Errors.** Always `{"code": "<stable_machine_code>", "message": "<English, diagnostics only>"}`. The `code` is the only thing iOS switches on, and `Core/ErrorMessageResolver.swift` is the definitive list of codes it already localises into en/uz/ru. **Inventing a code that file does not know renders as a generic "something went wrong".** If you need a new one, add it there in the same PR.

**Unknown values must not break a screen.** iOS decodes every list leniently (one bad row drops itself, not the list) and decodes unknown enum integers to nil rather than throwing. You may add fields and enum values freely; you may not change the type or the meaning of an existing one.

**Headers on every request:** `X-Locale` (`uz`|`ru`|`en`, decides response language), `X-Correlation-ID` (client-minted `corr_ios_<uuid>` — prefer the inbound value and echo it back; it is the join key in your logs), plus `X-Platform`, `X-Device-ID`, `X-App-Version`, `X-App-Build`, `X-OS-Version`.

**429s** must carry both the `Retry-After` header and a body `retry_after` integer in seconds. iOS prefers the body and drives its countdown from it.

## §0.1 — Suggested order of work

Ordered by what is most broken for a real user, not by size.

| Order | Feature | Endpoints | Why first |
|---|---|---|---|
| 1 | **Private notebook** | 5 | The one feature a no-MyID user has. Also the App Store fix; until it ships, every notebook row lives only on one phone and is lost with the device. |
| 2 | **Pair chat messages** | 2 | Two shipped screens (composer + thread) currently render nothing on a real server. |
| 3 | **Cash receipts** | 5 | "Pul oldim" — the confirm/dispute inbox is dead without it. |
| 4 | **Debt nudge & mutual void** | 4 | Four buttons on the debt detail screen that cannot work. |
| 5 | **Attachments** | 4 | Receipt photos; the gallery is inert. |
| 6 | **Group roster & rename** | 2 | Currently withdrawn client-side in build 51 (one constant flips them back on). |
| 7 | **Part B fixes** | 15 | Contract mismatches on routes that already exist. `PATCH /groups/{id}` is a live 405. |

---

# Part A — Endpoints that do not exist (22)

Each of these answers **404 on dev and on prod today**. Every one has a shipped iOS screen behind it.


## 1. Private notebook (daftar)


### A1 · `GET /me/ledger-entries?status={csv-of-ints}&limit={int}&before_id={int}`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ MUST be mounted OUTSIDE identity.verified. This is the whole point of the feature: a one-sided note creates no obligation for anybody, so it is the user's private notebook, and it is the ONLY thing a phone-only, zero-coverage user can do in the app. Gating it behind MyID reproduces App Store rejection 5.1.1(v) against build 50 — a signed-in user with no passport reaching an app in which nothing works. LedgerStore documents the tier at Features/Ledger/LedgerStore.swift:7-9; spec §3.2 requires the product+legal sign-off sentence 'an unclaimed ledger entry is not an obligation and creates no liability for the named party.'

**Called by (iOS):** Features/Ledger/LedgerStore.swift:156-158 (loadInitial, limit=50) and :202-204 (loadMore, limit=50 + before_id = last SERVER row's id, never a local negative id — see :193-198). Driven from Features/Home/HomeView.swift:562, Features/Activity/ActivityView.swift:345. Query built at Core/APIEndpoints.swift:654-668.

#### Request

No body. Query (all optional):
- `status`: CSV of ints, e.g. `1,4`. Built at APIEndpoints.swift:656-661. **No shipped call site sets it** — every caller passes nil — so it may be implemented last, but the parameter must not 422 if a future build sends it.
- `limit`: int 1..100, clamped client-side to ≤100 (APIEndpoints.swift:662-664). iOS always sends 50.
- `before_id`: int > 0, exclusive keyset cursor (APIEndpoints.swift:665-667).
Note: `before_id` is only ever a POSITIVE server id. LedgerStore deliberately pages from `serverEntries.last` rather than `entries.last` so a locally-held negative id can never become a cursor (LedgerStore.swift:193-198).

#### Response

HTTP 200, BARE keyset page — `struct PersonalLedgerEntriesPage` (Models/PersonalLedgerEntry.swift:129-149):
{ "items": [entry], "has_more": bool, "total_count": int }
`data` is accepted as an alias for `items` (:143-145). `has_more` absent → false (:146). `total_count` optional, decoded but unused.

Each entry — `struct PersonalLedgerEntry` (Models/PersonalLedgerEntry.swift:25-124). **`id` is the ONLY hard-required field**; every other one decodes with `try?` so a wrong type costs the field, not the row (:81-95):
{
  "id": int REQUIRED — must be POSITIVE (see implementation notes),
  "counterparty_name": string|null,
  "counterparty_phone": string|null (E.164, e.g. "+998901234567"),
  "direction": int|null — 1 THEY_OWE_ME, 2 I_OWE_THEM,
  "amount_minor": int|null — INTEGER MINOR UNITS. **Not a decimal string.** A string here decodes to nil and the row renders as 0,
  "currency": string|null — ISO-4217, e.g. "UZS",
  "settled_minor": int|null — integer minor units, 0 ≤ settled_minor ≤ amount_minor,
  "due_date": string|null — "yyyy-MM-dd" exactly (Core/Extensions.swift:768-774),
  "note": string|null,
  "status": int|null — 1 UNCONFIRMED · 2 CLAIM_PENDING · 3 CONVERTED · 4 SETTLED · 5 VOID. 2 and 3 belong to Cut 2 and MUST NOT be emitted before it ships; iOS decodes them but treats anything other than 1 as not-actionable (PersonalLedgerEntry.swift:55-60),
  "created_at": string|null — ISO-8601,
  "updated_at": string|null — ISO-8601
}
Ordering MUST be `id DESC` (the keyset cursor and the de-dupe at LedgerStore.swift:204-205 both assume it).

#### Errors

**404 or 405 (any code) is not an error**: iOS latches `isUnavailable`, keeps the on-device notebook on screen, and shows NO banner (LedgerStore.swift:171-179, 522-527). 405 counts alongside 404 because a deploy that mounts the collection path for some other verb is the same absence. Otherwise 401 unauthenticated; a transport failure falls back to the disk snapshot with a timestamp banner (:180-186). No ledger.* code is expected on the read path.

#### What to build

Table `personal_ledger_entries`: id bigint pk (AUTOINCREMENT, ALWAYS POSITIVE — see below), owner_id fk users indexed, counterparty_name string(120) not null (trimmed, non-empty), counterparty_phone string(20) nullable (E.164-normalised at write; **never validated against users** and never used to notify anyone), direction tinyint (1|2), amount_minor bigint > 0, currency char(3) (same allowlist as debts — the client offers whatever /enums advertises, seeded UZS+USD, Core/AppPreferences.swift:38), settled_minor bigint ≥ 0 default 0 with settled_minor ≤ amount_minor, due_date date nullable, note string(500) nullable, status tinyint, converted_obligation_ref string nullable (Cut 2 only), created_at/updated_at.

Authorization on EVERY route in this family: `owner_id == actor`, else **404, not 403** — entries are private and their existence must not be confirmable.

Cut 1 has NO push to anyone, NO visibility to the named party, NO phone matching. The named party never learns the entry exists.

**ID SPACE IS CONTRACT.** iOS build 51 runs this notebook entirely on-device when the route 404s (Features/Ledger/LocalLedgerNotebook.swift), and those rows carry NEGATIVE ids allocated from −1 downwards (LocalLedgerNotebook.swift:31-34). LedgerStore routes every write by the row's own id — `id < 0` means 'served locally' (LedgerStore.swift:508) — and renders both sets in one list (:499-501). So the server MUST never emit id ≤ 0, and must not assume it is the only writer: a device can hold rows the server has never seen while simultaneously showing server rows.

_Backend state today:_ Nothing named `ledger` exists anywhere on wepay origin/dev @ fe3e05a: `git show origin/dev:routes/api.php | grep -n ledger` → no match; same for routes/web.php, routes/admin.php, routes/console.php; `git ls-tree -r --name-only origin/dev | grep -i ledger` → no match. Live probe 2026-08-12: GET https://dev.qarz-qurs.uz/api/me/ledger-entries → 404 {"message":"Resource not found.","code":"resource_not_found"}; identical on https://qarz-qurs.uz/api.


### A2 · `POST /me/ledger-entries`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ Same as GET /me/ledger-entries — mounted OUTSIDE identity.verified. LedgerEntryDetailView and LedgerEntryFormView carry NO identity gate at all (the form calls store.create directly, LedgerEntryFormView.swift:341), because writing a private note is the one capability a no-MyID user must have.

**Called by (iOS):** Features/Ledger/LedgerStore.swift:274-282 (create). Called from Features/Ledger/LedgerEntryFormView.swift:341-350 (the create/duplicate form's submit). This is the payload in the bug report: {"amount_minor":90000,"counterparty_name":"Ahad","counterparty_phone":"…","currency":"USD","direction":1}.

#### Request

Content-Type: application/json. **Idempotency-Key: <uuid> HEADER, REQUIRED** (LedgerStore.swift:279; lowercase UUID from CashLoanIdempotencyStore.key, Core/APIClientHeaders.swift:133-146, persisted in UserDefaults across relaunch).

Body from `struct CreateLedgerEntryRequest` (Models/PersonalLedgerEntry.swift:154-172). Synthesized encoder → nil optionals are OMITTED, not nulled:
{
  "counterparty_name": string REQUIRED — trimmed non-empty (LedgerEntryFormView.swift:15-17, 39). **No client-side length clamp exists** — the TextField at LedgerEntryFormView.swift:201 is unbounded — so a `max:120` will 422 with `errors: {"counterparty_name": [...]}` and iOS will render 'check the details' plus the field name (ErrorMessageResolver.swift:73-100),
  "counterparty_phone": string|OMITTED — E.164 with a leading '+', 6..15 digits, separators already stripped client-side; ANY country code, never restricted to +998 (LedgerEntryFormView.swift:26-36),
  "direction": int REQUIRED — 1 or 2,
  "amount_minor": int REQUIRED — INTEGER MINOR UNITS, > 0 (LedgerEntryFormView.swift:19-24). **Never a decimal string.**,
  "currency": string REQUIRED — uppercase ISO-4217, defaulted to "UZS" if normalisation fails (LedgerEntryFormView.swift:346),
  "due_date": string|OMITTED — "yyyy-MM-dd",
  "note": string|OMITTED — trimmed; empty becomes omitted (LedgerEntryFormView.swift:336, 348). **No client-side clamp** (LedgerEntryFormView.swift:291), same 422 caveat as the name
}

#### Response

HTTP 201 (any 2xx accepted), envelope `{"data": {…entry…}}` — REQUIRED (`APIResponse<PersonalLedgerEntry>`, LedgerStore.swift:275). The FULL entry, same field-by-field shape as the list row, with settled_minor = 0 and status = 1. iOS inserts it at the head of the server list (LedgerStore.swift:281, :476-485) and re-schedules the local due-date reminder from `due_date` (:363, :131-133).

#### Errors

**404 or 405 here is not a failure**: iOS latches isUnavailable and re-writes the entry to the on-device notebook instead, keeping what the user typed (LedgerStore.swift:283-292). 409 `ledger.idempotency_key_reused` → key is spent, retry mints a new one (LedgerStore.swift:512-514). 422 validation_error (field map rendered by name). 401 unauthenticated. Localised ledger.* codes iOS already owns: ledger.not_editable, ledger.not_voidable, ledger.settle_exceeds_amount, ledger.entry_terminal (ErrorMessageResolver.swift:262-270; strings at Resources/en.lproj/Localizable.strings:1229-1232).

#### What to build

Writes IMMEDIATELY — no draft, no finalize, no acceptance ceremony, no counterparty involvement. status starts at 1, settled_minor at 0.

Idempotency: header, payload-fingerprinted, per-user. Same key + same payload → replay the original 201 body (200 acceptable); same key + DIFFERENT payload → 409 `ledger.idempotency_key_reused`. The client's intent string is 'ledger-create|v2|<formToken>|name|phone|direction|amount|currency|dueDate|note' (LedgerStore.swift:266-272) — the formToken scopes it to ONE sheet opening, so two deliberately identical entries typed in two separate sheets are two different keys and MUST both be written. Retain keys ≥30 days.

**THE SYNC STORY — what the server must do for on-device rows to be uploadable later.** iOS already holds rows the server has never seen (LocalLedgerNotebook, negative ids, per-user file at Application Support/LocalNotebook/<userId>/entries.json, surviving logout and removed only on account deletion). A future build will replay each of those as an ordinary POST here. For that to work the server must:
  1. **Never emit id ≤ 0.** `id < 0` is the client's only test for 'this row lives only on this phone'.
  2. **Be additive.** Do not treat an empty server-side notebook as authoritative and do not delete/reconcile anything the client did not send. The two id spaces coexist in one rendered list.
  3. **Accept two optional create fields so history survives the upload:**
     - `client_created_at`: ISO-8601|null — the moment the user actually wrote the row. Store it and emit it back as `created_at`. Without this, a note written three months ago surfaces as 'today' and the notebook's chronology is destroyed on migration.
     - `client_ref`: opaque string ≤64 chars|null — echo it back in the entry payload. This lets the client mark the local row as uploaded even when the response is lost, without depending on the idempotency store surviving a reinstall.
  4. **Accept `settled_minor` (int ≥0, ≤ amount_minor) and `status` (1|4|5) on create, but ONLY when `client_created_at` is present.** A locally-settled or locally-voided row otherwise needs three keyed calls (create → settle → void) to round-trip, tripling the failure surface of a migration that runs unattended.
  5. **Order by `id DESC` regardless.** Uploaded rows get fresh high ids and will sort to the top even though they are old; that is why (3) matters for display and why the client already merges local-first (LedgerStore.republish, LedgerStore.swift:499-501).
  6. **Still no push, no matching, no counterparty visibility** on any uploaded row.

_Backend state today:_ Same receipts as GET /me/ledger-entries: no route, controller, model, migration or test on wepay origin/dev @ fe3e05a. Live probe: POST https://dev.qarz-qurs.uz/api/me/ledger-entries → 404 {"code":"resource_not_found"} (this is the failure quoted in the task).


### A3 · `PATCH /me/ledger-entries/{id}`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ Same family, same tier — correcting a private note cannot require a passport. The edit form carries no identity gate.

**Called by (iOS):** Features/Ledger/LedgerStore.swift:368-372 (update). Called from Features/Ledger/LedgerEntryFormView.swift:352-363 (the edit form's submit; mode .edit).

#### Request

Content-Type: application/json. **NO Idempotency-Key** — this is the one write in the family that does not carry one (LedgerStore.swift:368-372, explained at :377-379). Body from `struct UpdateLedgerEntryRequest` with a HAND-WRITTEN encoder (Models/PersonalLedgerEntry.swift:183-227). Two classes of field, and the difference is contract:

Omitted-when-absent (encodeIfPresent, :205-208) — in practice the form always sends all four:
  "counterparty_name": string, "direction": int, "amount_minor": int (MINOR UNITS), "currency": string

Always present, EXPLICIT JSON null when cleared (encodeNil, :211-225):
  "counterparty_phone": string|null, "due_date": string|null, "note": string|null

**The server MUST read an explicit null as 'clear this column', not as 'not supplied'.** Treating null as absent is the exact bug this encoder was written to fix: clearing a due date silently kept the old value and the local reminder kept firing for a date the user had just deleted (PersonalLedgerEntry.swift:177-182). Use `nullable` + `present` semantics for these three, not `sometimes`.

#### Response

HTTP 200, `{"data": {…entry…}}` — envelope REQUIRED. The full updated entry; iOS upserts it, re-schedules reminders and re-writes the offline snapshot (LedgerStore.swift:373-380).

#### Errors

409 `ledger.not_editable` — allowed ONLY while status == 1 (localised, ErrorMessageResolver.swift:264-265, en string 'This entry can no longer be edited.') · 422 `ledger.settle_exceeds_amount` when the new amount_minor is below the already-recorded settled_minor (the on-device notebook raises exactly this, LocalLedgerNotebook.swift:156-159) · 404 when owner_id ≠ actor or the id does not exist · 422 validation_error.

#### What to build

Writable fields are exactly the seven above. Refuse with 409 `ledger.not_editable` unless status == 1. Refuse with 422 `ledger.settle_exceeds_amount` if the new amount_minor < settled_minor. Re-normalise counterparty_phone to E.164 on write. Bump updated_at. No idempotency key is sent, so make the operation naturally idempotent (last write wins on a full-record PATCH — which is what the form always sends).

NOTE: `GET /me/ledger-entries/{id}` is declared in the client enum (Core/APIEndpoints.swift:225, :479) and specified in §3.2, but **no shipped iOS call site issues a GET against it** — `.meLedgerEntry(id:)` is used only for this PATCH (LedgerStore.swift:369). Implement the GET for completeness, but nothing on iOS depends on it today.

_Backend state today:_ Absent from wepay origin/dev. Live probe: GET https://dev.qarz-qurs.uz/api/me/ledger-entries/1 → 404 resource_not_found; same on prod.


### A4 · `POST /me/ledger-entries/{id}/settle`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ Same family. Recording that a private note was partly repaid is not a KYC event, and the settle card on LedgerEntryDetailView has no identity gate.

**Called by (iOS):** Features/Ledger/LedgerStore.swift:322-329 (settle). Called from Features/Ledger/LedgerEntryDetailView.swift:327 ('Karim 200 000 berdi' — the settle card on the entry detail sheet).

#### Request

Content-Type: application/json. **Idempotency-Key: <uuid> HEADER, REQUIRED** (LedgerStore.swift:328). Body from `struct SettleLedgerEntryRequest` (Models/PersonalLedgerEntry.swift:231-237), synthesized encoder → nil is OMITTED:
{ "amount_minor": int|OMITTED }
- Present: an INTEGER MINOR-UNIT partial settlement, > 0 and ≤ the remaining (amount_minor − settled_minor).
- **Omitted means 'settle the whole remainder'** — that is the server's documented default and the client relies on it (LedgerStore.swift:294-296; the on-device mirror does the same at LocalLedgerNotebook.swift:122).

The client's idempotency intent is 'ledger-settle|v2|<entryId>|<settledSoFar>|<amount or "remaining">' (LedgerStore.swift:311-314). `settledSoFar` is in the key on purpose: two EQUAL instalments on the same entry — the normal repayment pattern — are two different acts, and keying only on (entry, amount) made the second replay the first, reporting success while recording nothing.

#### Response

HTTP 200, `{"data": {…entry…}}` — envelope REQUIRED. The full entry with `settled_minor` incremented and `status` flipped to 4 SETTLED exactly when settled_minor == amount_minor (LocalLedgerNotebook.swift:127-132 mirrors this rule). iOS upserts it and cancels the due-date reminder for a now-terminal row (LedgerStore.swift:320, :363).

#### Errors

422 `ledger.settle_exceeds_amount` — amount_minor > remaining, or ≤ 0 (localised: 'That is more than what is left on this entry.') · 409 `ledger.not_editable` when the entry is no longer status 1 (this is what the on-device mirror raises, LocalLedgerNotebook.swift:120) · 409 `ledger.entry_terminal` is also localised and available for the same situation (ErrorMessageResolver.swift:268-270) — pick ONE and use it consistently · 409 `ledger.idempotency_key_reused` · 404 when owner_id ≠ actor.

#### What to build

Row-lock the entry, then: applied = amount_minor ?? (amount_minor_total − settled_minor); reject applied ≤ 0 or applied > remaining with 422 `ledger.settle_exceeds_amount`; settled_minor += applied; if settled_minor ≥ amount_minor then status = 4. Allowed only from status 1.

Idempotency: header, payload-fingerprinted per §1.2. Same key + same payload → replay the stored response; different payload → 409 `ledger.idempotency_key_reused`. **The fingerprint must include the entry's settled_minor at the time of the call**, or the client's own key discipline (which does) will disagree with the server's on the second equal instalment.

No notification of any kind — the named counterparty must never learn a settlement was recorded.

_Backend state today:_ Absent from wepay origin/dev. Live probe: GET https://dev.qarz-qurs.uz/api/me/ledger-entries/1/settle → 404 resource_not_found; same on prod.


### A5 · `POST /me/ledger-entries/{id}/void`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ Same family. Cancelling one's own private note is the least consequential write in the app.

**Called by (iOS):** Features/Ledger/LedgerStore.swift:345-350 (void). Called from Features/Ledger/LedgerEntryDetailView.swift:344 (the cancel action in the entry's action list).

#### Request

Content-Type: application/json. **Idempotency-Key: <uuid> HEADER, REQUIRED** (LedgerStore.swift:349). **No body at all** — LedgerStore.swift:346-350 passes no `body:` argument, so the request carries an empty entity. The route must tolerate that. Intent key is 'ledger-void|v1|<entryId>' (LedgerStore.swift:343).

#### Response

HTTP 200, `{"data": {…entry…}}` — envelope REQUIRED. The full entry with status 5 VOID. **The row is not deleted** — it stays in the notebook as cancelled, which is what the confirmation copy promises (LocalLedgerNotebook.swift:136-137).

#### Errors

409 `ledger.not_voidable` — the entry is not status 1 (localised: 'This entry can no longer be cancelled.', ErrorMessageResolver.swift:266-267; the on-device mirror raises exactly this at LocalLedgerNotebook.swift:140) · 409 `ledger.idempotency_key_reused` · 404 when owner_id ≠ actor.

#### What to build

status 1 → 5 only; anything else → 409 `ledger.not_voidable`. Never delete the row. Bump updated_at. Cancel nothing server-side (there are no server reminders in Cut 1 — the due-date reminder is a LOCAL notification the client re-schedules off the returned row, LedgerStore.swift:363). No push, no counterparty visibility. Idempotency as above; a replay must return the already-VOID row rather than 409.

_Backend state today:_ Absent from wepay origin/dev. Live probe: GET https://dev.qarz-qurs.uz/api/me/ledger-entries/1/void → 404 resource_not_found; same on prod.


## 2. Cash receipts ("Pul oldim")


### A6 · `POST /receipts`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ This creates a real allocation against real obligations and immediately moves the payer's visible balance, so it is a money write on the same footing as /pay. Spec §4.2 states tier identityVerified, and iOS agrees: the 'Pul oldim' button is wrapped in appState.performAfterIdentityVerification (PairChatView.swift:372-374).

**Called by (iOS):** Features/Payments/CashReceiptsStore.swift:113-121 (record). Called from Features/Payments/ReceiveCashSheet.swift:264 (the 'Pul oldim' submit). Sheet presented at Features/Pairs/PairChatPresentations.swift:86-97 with scope_type hardcoded 2 (pair); entry point gated at Features/Pairs/PairChatView.swift:371-375.

#### Request

Content-Type: application/json. **Idempotency-Key: <uuid> HEADER, REQUIRED** (CashReceiptsStore.swift:119; header name Core/APIClientHeaders.swift:19; key minted per intent by CashLoanIdempotencyStore.key, APIClientHeaders.swift:133-146 — lowercase UUID, persisted in UserDefaults across relaunch).

Body from `struct CreateCashReceiptRequest` (Models/CashReceipt.swift:220-252):
{
  "counterparty_user_id": int  — REQUIRED, the debtor/payer,
  "amount_minor": int          — REQUIRED, INTEGER MINOR UNITS, > 0. **Deliberate divergence from /pay: never a decimal string. Do not copy PayRequest's amount rules.**,
  "scope_type": int|OMITTED    — 1=group, 2=pair,
  "scope_id": int|OMITTED,
  "source_type": int|OMITTED,
  "source_id": int|OMITTED
}
iOS never sends a currency: the sheet documents that the SERVER names the allocation currency and the client is not entitled to state one (ReceiveCashSheet.swift:53-68). The sheet only ever populates counterparty_user_id + amount_minor + scope_type/scope_id (ReceiveCashSheet.swift:78-85); source_type/source_id exist on the struct but no shipped call site sets them.
Same both-or-neither rule as /pay for the two pairs.

#### Response

HTTP 201 (any 2xx accepted), envelope `{"data": {…}}` — REQUIRED, decoded by `APIResponse<CashReceipt>` (CashReceiptsStore.swift:115). Object shape from `struct CashReceipt` (Models/CashReceipt.swift:13-123); only `id` is hard-required, everything else degrades to nil:
{ id:int REQUIRED, receiver_id:int|null, payer_id:int|null, amount_minor:INT MINOR UNITS|null, currency:string|null, status:int|null (1 PENDING·2 CONFIRMED·3 DISPUTED·4 AUTO_FINALIZED — **these integers deliberately do NOT match CashPaymentRequest's; never share the enum**), expires_at:string|null (ISO-8601, created+72h), created_at:string|null, receiver_name:string|null, payer_name:string|null, note:string|null }
iOS masks receiver_name/payer_name/note at decode time for blocked authors (CashReceipt.swift:84-95), so the server should emit them plainly.

#### Errors

iOS handles by NAME only: `receipt.idempotency_key_reused` (409 — spends the stored key, CashReceiptsStore.swift:208) and `receipt.already_resolved` (409 — triggers a forced refetch, CashReceiptsStore.swift:186). **All other receipt.* codes fall through to the status-based sentence** because Core/ErrorMessageResolver.swift has no `receipt.` arm at all (verified: grep finds none). So statuses must be right even if the codes are new: 403 receipt.not_payer → 'no access'; 409 receipt.already_resolved; 422 receipt.nothing_to_allocate → 'check the details' plus any named fields; 403 identity.verification_required; 404 while the feature is undeployed. Also expected: 422 amount.sub_unit_not_allowed, 422 amount.exceeds_max, 409 payment.multi_currency_not_supported (all already localised).

#### What to build

Table `cash_receipt_requests` — the mirror of `cash_payment_requests` with the roles flipped: id, receiver_id (fk users, = the actor/creditor), payer_id (fk users, = the debtor), amount_minor bigint > 0, currency char(3), status tinyint (1 PENDING·2 CONFIRMED·3 DISPUTED·4 AUTO_FINALIZED — a NEW enum, never CashPaymentRequestStatusEnum's values), scope_type/scope_id nullable, note string nullable, expires_at = created_at + 72h, confirmed_at/disputed_at nullable, idempotency_key + payload fingerprint, created_at/updated_at. Plus `cash_receipt_allocations` (receipt_id, obligation_id, amount_minor) built by the same allocation mechanics as ExecutePayCoreAction.php:228-241.

Authorization: the actor is the receiver by construction (receiver_id = auth id); the allocation may only touch obligations where creditor_id == actor and debtor_id == counterparty_user_id, so no filter combination can reach past what the actor is owed. Reject counterparty_user_id == actor.

Side effects on create: apply the allocation to VISIBLE balances IMMEDIATELY, marking affected rows `pending_receipt: true` — the iOS client deliberately invents no provisional math locally (ReceiveCashSheet.swift:5-8, CashReceiptsStore.swift:107-110). Push `receipt_recorded` to the payer with Confirm/Dispute actions. Expiry worker (hourly): PENDING past expires_at → 4 AUTO_FINALIZED with the allocation STANDING (a receipt only reduces the payer's debt, so silence is safe to finalize — the exact inverse of /pay).

Idempotency: header-based, per-user global, payload-fingerprinted. Same key + same payload → replay the original 201 body (200 is fine); same key + DIFFERENT payload → 409 `receipt.idempotency_key_reused`. iOS keys the intent on (formToken, counterparty, amount, the four filters) with a versioned prefix (Models/CashReceipt.swift:242-251), so two deliberate identical recordings from two sheet openings are two different keys and MUST both be written.

Envelope: `{"data": {…}}` is mandatory here — unlike /receipts/preview, this decoder does not tolerate a bare object.

_Backend state today:_ No route, controller, model, migration or test named `receipt` exists on wepay origin/dev @ fe3e05a: `git show origin/dev:routes/api.php | grep -n receipt` returns only line 434 (`cash-handovers/{cashHandover}/confirm-receipt`), and `git ls-tree -r --name-only origin/dev | grep -i receipt` returns only ConfirmCashHandoverReceiptAction/Controller. routes/web.php, routes/admin.php, routes/console.php: none. Live probe 2026-08-12: GET https://dev.qarz-qurs.uz/api/receipts → 404 {"code":"resource_not_found"}; same on prod.


### A7 · `GET /me/receipts?limit={int}&before_id={int}`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ Spec §4.2 puts the whole receipts family at identityVerified. Argued rather than assumed: unlike /me/cash-payment-requests (which a phone-only user must be able to read because someone else can name them), a receipt only ever exists between two parties who both already hold obligations, and obligations cannot be created without MyID. There is therefore no phone-only user who can be a party to a receipt. If that changes, this route — and ONLY this route, not confirm/dispute — should move outside the gate, since the 404/403 on it is what latches the entire client-side feature dark (CashReceiptsStore.swift:66-70).

**Called by (iOS):** Features/Payments/CashReceiptsStore.swift:58-60 (loadInitial, limit=50) and :82-84 (loadMore, limit=50 + before_id = last row's id). Triggered from Features/Activity/ActivityView.swift:348, :369, :376, :381 and Features/Pairs/PairChatView.swift:416. Query built at Core/APIEndpoints.swift:645-653 (limit clamped to ≤100 client-side, before_id only when > 0).

#### Request

No body. Query only: `limit` int 1..100 (server default 50), `before_id` int > 0 (keyset cursor, exclusive). Must return BOTH roles' receipts — the ones where the caller is receiver and the ones where they are payer (iOS partitions them locally at Features/Payments/ReceiptSections.swift:17-28 and CashReceiptsStore.swift:43-46).

#### Response

HTTP 200, BARE keyset page (no `data` wrapper needed, though `data` is tolerated as an alias for `items`). `struct CashReceiptsPage` (Models/CashReceipt.swift:126-146):
{ "items": [CashReceipt], "has_more": bool, "total_count": int }
- `items` (or `data`) — decoded leniently row by row: one malformed row is dropped, the list survives.
- `has_more` — absent/unreadable defaults to false, which stops paging.
- `total_count` — optional; decoded and currently unused.
Ordering MUST be `id DESC`, because loadMore feeds `receipts.last.id` back as `before_id` (CashReceiptsStore.swift:78-84) and de-duplicates by id (:85-86).
Element shape: see POST /receipts.

#### Errors

404 (any code) is special: it latches `isUnavailable` for the session and every receipt affordance disappears silently — no error banner (CashReceiptsStore.swift:66-70, 217-220). Note this is 404 ONLY here, unlike the ledger which also treats 405 that way. Otherwise: 401 unauthenticated, 403 identity.verification_required.

#### What to build

Query: `where receiver_id = actor or payer_id = actor`, `order by id desc`, `limit`, `id < before_id` when supplied. `has_more` = (a row exists past the page). `total_count` = the unfiltered count for the actor when it is cheap; omit it rather than run an expensive count — the client tolerates its absence.

This is the FEATURE PROBE for the whole receipts client. Until it answers 2xx, ReceiveCashSheet can never be opened (PairChatView.swift:1066-1071) and ActivityReceiptsSection renders nothing (ReceiptSections.swift:32). So it must ship in the SAME deploy as POST /receipts, /receipts/{id}/confirm and /receipts/{id}/dispute — shipping it alone lights up a feature whose actions 404.

_Backend state today:_ Absent from wepay origin/dev routes/api.php. Live probe: GET https://dev.qarz-qurs.uz/api/me/receipts → 404 {"code":"resource_not_found"}; same on prod.


### A8 · `POST /receipts/{id}/confirm`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ Spec §4.2. The payer confirming clears the `pending_receipt` marker and makes the allocation permanent — a money write. iOS wraps the button in the identity gate (ActivityView.swift:215) and documents the tier at ReceiptSections.swift:12-13.

**Called by (iOS):** Features/Payments/CashReceiptsStore.swift:136 (confirm) → resolve at :168-191. Called from Features/Activity/ActivityView.swift:218, wrapped in appState.performAfterIdentityVerification (:215-217).

#### Request

Content-Type: application/json. **No body** (CashReceiptsStore.swift:136 passes body:nil) and **no Idempotency-Key** — the route must tolerate an absent/empty body. Authorization is positional: only the receipt's `payer_id` may call it.

#### Response

HTTP 200, `{"data": {…CashReceipt…}}` — the envelope is REQUIRED (`APIResponse<CashReceipt>`, CashReceiptsStore.swift:175). The returned row must carry status 2 CONFIRMED; iOS upserts it straight into the list (CashReceiptsStore.swift:180, :193-199).

#### Errors

403 receipt.not_payer · 409 receipt.already_resolved — **iOS matches this code by name and force-refetches the list** (CashReceiptsStore.swift:186-188), so the exact string matters even though it has no localisation of its own · 403 identity.verification_required · 404 resource_not_found. Everything except `receipt.already_resolved` resolves through the status-based sentence, since ErrorMessageResolver has no receipt.* arm.

#### What to build

State machine: 1 PENDING → 2 CONFIRMED only. Any other current status → 409 `receipt.already_resolved`. Set confirmed_at. Clear the `pending_receipt: true` marker on every affected balance row; the allocation itself STAYS (it was already applied on create). Push `receipt_finalized`/confirmation to the receiver. Row-lock the receipt (SELECT … FOR UPDATE) exactly as ConfirmCashPaymentRequestAction.php:41-44 does, so two taps cannot both pass the state check. No idempotency key is sent, so idempotency must come from the state machine: a second confirm of an already-CONFIRMED receipt should be a 409, not a second write.

_Backend state today:_ Absent from wepay origin/dev routes/api.php. Live probe: GET https://dev.qarz-qurs.uz/api/receipts/1/confirm → 404 resource_not_found (a route that existed for POST would answer 405, as /pay does); same on prod.


### A9 · `POST /receipts/{id}/dispute`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ Spec §4.2. Disputing ROLLS BACK a live allocation and restores the payer's balance — the highest-consequence write in the receipts family.

**Called by (iOS):** Features/Payments/CashReceiptsStore.swift:139-146 (dispute) → resolve at :168-191. Called from Features/Activity/ActivityView.swift:398, behind the identity gate at :227-229; the note is typed in the alert at ActivityView.swift:394.

#### Request

Content-Type: application/json. **No Idempotency-Key.** Body from `struct DisputeCashReceiptRequest` (Models/CashReceipt.swift:255-257) — note it has NO CodingKeys, so the wire key is exactly `note`:
{ "note": string|null }
iOS trims it and sends `null` when empty (CashReceiptsStore.swift:140-145). **The key is always present** — this struct's synthesized encoder writes an explicit `"note": null` rather than omitting it, so the rule must be `nullable`, not `sometimes`. There is NO client-side length clamp on this field: the alert's TextField is unbounded (ActivityView.swift:394), so pick a generous limit (≥500) or expect 422s the user cannot interpret.

#### Response

HTTP 200, `{"data": {…CashReceipt…}}` (envelope REQUIRED) with status 3 DISPUTED. iOS upserts it in place.

#### Errors

403 receipt.not_payer · 409 receipt.already_resolved (force-refetches, CashReceiptsStore.swift:186) · 403 identity.verification_required · 404 resource_not_found · 422 validation_error if a `note` limit is enforced.

#### What to build

State machine: 1 PENDING → 3 DISPUTED only; anything else → 409 `receipt.already_resolved`. Side effects, in one transaction: ROLL BACK the allocation to the exact prior balance (reverse every cash_receipt_allocation row, clear the `pending_receipt` marker), set disputed_at, store the note. Notify BOTH parties (`receipt_disputed`). The receipt stays visible in both timelines as disputed — it is never deleted (iOS keeps rendering it under `isTerminal`, Models/CashReceipt.swift:46-53). Screen the note with the same `NotObjectionable` rule the cash-loan reasons use: the receiver reads it, so it is a UGC surface, and iOS already knows how to render the resulting field-error map.

_Backend state today:_ Absent from wepay origin/dev routes/api.php. Live probe: GET https://dev.qarz-qurs.uz/api/receipts/1/dispute → 404; same on prod.


### A10 · `POST /receipts/preview`

**Severity** medium · **Auth tier** `identity-verified`

_Why that tier:_ Reached only from inside the ReceiveCashSheet, which is already behind the identity gate (PairChatView.swift:372-374). Same tier as POST /receipts so the preview and the write cannot disagree about who may act. Spec §4.2.

**Called by (iOS):** Features/Payments/CashReceiptsStore.swift:98 (preview). Called from Features/Payments/ReceiveCashSheet.swift:244 on a debounced keystroke.

#### Request

Identical body to POST /receipts — the same `CreateCashReceiptRequest` instance is used for both (ReceiveCashSheet.swift:78-85, then :244 and :264). **No Idempotency-Key** and no side effects whatsoever.

#### Response

HTTP 200. Decoded by `struct CashReceiptPreview` (Models/CashReceipt.swift:187-211), which tolerates BOTH `{"data":{…}}` and a bare object (CashReceipt.swift:199-202):
{ amount_minor: INT MINOR UNITS|null, currency: string|null, allocations: [ { obligation_id:int|null, source_type:int|null, source_id:int|null, title:string|null, amount_minor:INT MINOR UNITS|null } ]|null }
`currency` is load-bearing beyond display: the sheet LATCHES it as the currency the server allocates in and re-sanitises the amount field against it (ReceiveCashSheet.swift:22-31, 53-68). Wholly lenient — an unreadable preview costs the breakdown, never the sheet.

#### Errors

None reach the user: CashReceiptsStore.preview swallows every error and returns nil (CashReceiptsStore.swift:99-104), rendering no breakdown. Statuses still matter for the 404 latch that hides the whole feature. Use the same codes as POST /receipts.

#### What to build

Same request validation, same allocation computation, ZERO writes — no row, no balance marker, no push, no idempotency record. It must compute the allocation against the SAME ordering the create will use (oldest-due first) or the preview lies. Emit `currency` even when `allocations` is empty: it is the only channel through which the client learns which currency the amount field is denominated in, and the client explicitly refuses to guess.

_Backend state today:_ Absent from wepay origin/dev routes/api.php (no `receipts` route of any kind). Live probe: POST-shaped path GET https://dev.qarz-qurs.uz/api/receipts/preview → 404 resource_not_found; same on prod.


## 3. Attachments


### A11 · `POST /attachments`

**Severity** high · **Auth tier** `phone-only-ok`

_Why that tier:_ BODY-DEPENDENT — mount the route OUTSIDE identity.verified and enforce the tier in-action. `attachable_type == ledger_entry` must be phone-only end to end (it is a photo pinned to a private note, and the phone-only user is exactly who needs it); `debt` and `expense` must require MyID, checked in the controller with the same IdentitySessionAccess::allowsVerifiedAccess predicate EnsureIdentityVerified.php:26 uses, answering 403 identity.verification_required. iOS mirrors this exactly: the ledger screen passes `performWrite: { work in work() }` (LedgerEntryDetailView.swift:60) while debt/expense pass `appState.performAfterIdentityVerification` (DebtDetailView.swift:300, ExpenseDetailView.swift:153).

**Called by (iOS):** Features/Ledger/AttachmentsSection.swift:82-92 (upload, via apiClient.uploadMultipart). Reached from the PhotosPicker in RecordAttachmentsSection (AttachmentsSection.swift:236-260) on three screens: Features/Ledger/LedgerEntryDetailView.swift:58-61 (attachable_type=ledger_entry, NO identity gate), Features/Debts/DebtDetailView.swift:298-302 (debt, gated), Features/Expenses/ExpenseDetailView.swift:151-155 (expense, gated).

#### Request

**multipart/form-data** (boundary `qq-<uuid>`), built at Core/APIClient.swift:139-186. Standing headers + Authorization ride along unchanged; `Content-Type` is replaced with the multipart type AFTER the caller's headers are applied, so the key survives.

**Idempotency-Key: <uuid> HEADER, REQUIRED** (AttachmentsSection.swift:91). The intent is keyed on the image BYTES: 'attachment-upload|v1|<attachable_type>|<attachable_id>|<sha256[0..8]>' (AttachmentsSection.swift:75-78) — so a timeout retried with the same picked photo replays server-side, while a different photo is a new intent.

Parts, in this wire order (fields sorted by name, then the file):
- `attachable_id`: text, the record id as a decimal string
- `attachable_type`: text, one of `debt` | `expense` | `ledger_entry` (raw values at Models/RecordAttachment.swift:8-13; `receipt` is declared in the enum but no shipped call site uses it)
- `file`: binary, filename `photo.jpg`, Content-Type `image/jpeg`

The client always sends JPEG: it downscales to ≤2048px on the long edge and re-encodes at quality 0.85 BEFORE upload (AttachmentsSection.swift:130-152). Accept jpeg/png/heic anyway (transcode heic to jpeg server-side).

#### Response

HTTP 201 (any 2xx), envelope `{"data": {…}}` — REQUIRED (`APIResponse<RecordAttachment>`, AttachmentsSection.swift:83). Object from `struct RecordAttachment` (Models/RecordAttachment.swift:6-65); only `id` is hard-required:
{ "id": int REQUIRED, "owner_id": int|null, "attachable_type": string|null, "attachable_id": int|null, "mime": string|null, "bytes": int|null, "created_at": string|null }
**Never any URL or content here** — content is only ever reachable through GET /attachments/{id}.

#### Errors

iOS has NO `attachment.*` arm in ErrorMessageResolver (verified by grep), so these resolve through the status-based sentence — which makes the STATUS the contract: 413 `attachment.too_large` (> 5 MB) · 422 `attachment.limit_reached` (> 3 per record) · 403 identity.verification_required (for debt/expense on a phone-only token) · 403 for a non-party uploader · 409 idempotency key reused · 404/405 → **latches the whole attachments feature dark for the session** (AttachmentsSection.swift:96-99). iOS spends the idempotency key on 403/404/409/413/422 and keeps it on everything else (AttachmentsSection.swift:100-108) — note 413 is in that list precisely because this route can answer it.

#### What to build

Table `attachments`: id, owner_id (fk users), attachable_type enum(debt, expense, ledger_entry, receipt), attachable_id, path, mime, bytes, created_at.

Authorization: the uploader must be a PARTY to the record — for `ledger_entry`, that means `owner_id == actor` on the entry (and a non-owner gets 404, matching the notebook's privacy rule); for `debt`/`expense`, the same party check the existing show routes use.

Limits: ≤ 5 MB → 413 `attachment.too_large`; ≤ 3 per (attachable_type, attachable_id) → 422 `attachment.limit_reached`. The client hides its add button at 3 (AttachmentsSection.swift:15, :196) but the server is the authority.

Ingest: strip EXIF GPS. Store on Storage::disk('s3'|'local') behind config. Never serve bytes from this route.

Idempotency: header, fingerprinted on the file bytes + attachable pair. Same key + same photo → replay the original row; same key + different photo → 409.

_Backend state today:_ Nothing named `attachment` exists on wepay origin/dev @ fe3e05a: `git show origin/dev:routes/api.php | grep -n attachment` → no match (routes/web.php, admin.php, console.php likewise); `git ls-tree -r --name-only origin/dev | grep -i attachment` → no match. Live probe 2026-08-12: GET https://dev.qarz-qurs.uz/api/attachments → 404 resource_not_found; same on prod.


### A12 · `GET /attachments?attachable_type={string}&attachable_id={int}`

**Severity** high · **Auth tier** `phone-only-ok`

_Why that tier:_ Must be phone-only and party-scoped. The list load runs with NO identity gate on the client for every attachable type including `debt` and `expense` (AttachmentsSection.swift:232 has no wrapper), so putting the READ behind identity.verified would make the section throw 403 on a phone-only session and — because iOS only latches on 404/405 — surface as a silent dead section rather than a clean 'verify to see photos'. Reads are party-scoped already, so the gate buys nothing.

**Called by (iOS):** Features/Ledger/AttachmentsSection.swift:45-52 (loadInitial — issued with the default GET method, no `method:` argument). Runs unconditionally via `.task { await model.loadInitial() }` (AttachmentsSection.swift:232) on all three detail screens. Query built at Core/APIEndpoints.swift:640-644; path resolves to "/attachments" (APIEndpoints.swift:476).

#### Request

No body. Query, both REQUIRED:
- `attachable_type`: string — `debt` | `expense` | `ledger_entry`
- `attachable_id`: int
No pagination is sent or expected (the per-record cap is 3).

#### Response

HTTP 200. `struct RecordAttachmentsPage` (Models/RecordAttachment.swift:68-82): `{"items": [attachment]}`, with `data` accepted as an alias for `items`. Rows decode leniently — a bad row is dropped, the list survives. Element shape is exactly the POST response object: { id (REQUIRED), owner_id, attachable_type, attachable_id, mime, bytes, created_at }. **Ids and metadata only, never content.**

#### Errors

404 or 405 latches `isUnavailable` and hides the ENTIRE attachments section for the session, on every screen (AttachmentsSection.swift:56-65) · every other failure renders nothing at all, deliberately — no banner on a screen about something else (AttachmentsSection.swift:66-67). 403 for a non-party.

#### What to build

**This route is load-bearing and must ship in the same deploy as POST /attachments.** It is the only way any client can LEARN an attachment id, so shipping §6 without it strands every uploaded photo permanently invisible — and worse, the iOS model refuses to accept uploads when it cannot read the list back (AttachmentsSection.swift:57-64), so a list-less deploy makes the upload button disappear too.

Same party-scoping as GET /attachments/{id}. Order by id ASC or created_at ASC (the client renders them in received order). A record with no attachments must answer 200 with `{"items": []}`, never 404 — a 404 here would be read as 'the feature does not exist' and would kill the section globally.

_Backend state today:_ Absent from wepay origin/dev (see POST /attachments receipts). Live probe: GET https://dev.qarz-qurs.uz/api/attachments → 404 resource_not_found; same on prod.


### A13 · `GET /attachments/{id}`

**Severity** high · **Auth tier** `phone-only-ok`

_Why that tier:_ Party-scoped read. Both parties of the record may fetch. Must be phone-only for the same reason as the list route: thumbnails load with no client-side gate, so a 403 here would render as permanently blank images.

**Called by (iOS):** Features/Ledger/AttachmentsSection.swift:131 (loadImageData → apiClient.requestData, default GET). Called lazily per thumbnail and by the full-screen viewer.

#### Request

No body, no query. NOTE: iOS sends `Accept: application/json` on this call (it goes through the same prepareRequest as every JSON request, Core/APIClient.swift:232-233) and CANNOT be changed per call site. **The route must still answer the 302 regardless of the Accept header** — content-negotiating it into a JSON error would break every thumbnail.

#### Response

HTTP 302 to a short-lived signed URL. URLSession follows the redirect transparently and iOS reads the raw bytes from the final response (Core/APIClient.swift:337-355 returns Data; AttachmentsSection.swift:126-132). Any 2xx with the image bytes also works, but the 302 is the specified shape.

Two constraints on the signed URL: (1) it must be **self-authenticating** — the signature carries the authorisation, because a cross-origin redirect may arrive without the Authorization header, and it must not REJECT the request if the header is forwarded on a same-host redirect; (2) it must be **https** in production — App Transport Security blocks plain http in Release builds (Core/APIEndpoints.swift:31-37: `allowsInsecureNetworking` is DEBUG-only). Do not put any personal data in the query string beyond the opaque signature.

#### Errors

None are surfaced: loadImageData is `try?` and a failure simply renders no image (AttachmentsSection.swift:131). Correct statuses still matter for logs: 403 non-party, 404 unknown id or deleted, 410 expired signature.

#### What to build

Resolve the attachment, check the caller is a party to the parent record (for ledger_entry: owner_id == actor; a non-owner gets 404, not 403), then redirect to a signed URL with a short TTL (minutes, not hours). The signature must be bound to the attachment id so one signed URL cannot be walked to another. Never inline the bytes in a JSON envelope.

_Backend state today:_ Absent from wepay origin/dev. Live probe: GET https://dev.qarz-qurs.uz/api/attachments/1 → 404 resource_not_found; same on prod.


### A14 · `DELETE /attachments/{id}`

**Severity** medium · **Auth tier** `phone-only-ok`

_Why that tier:_ Same body-dependent rule as POST: mounted outside identity.verified, with the in-action MyID check applied for `debt`/`expense` parents and skipped for `ledger_entry`. The client's gate follows the parent screen (`performWrite` is identity-gated on DebtDetailView/ExpenseDetailView, pass-through on LedgerEntryDetailView).

**Called by (iOS):** Features/Ledger/AttachmentsSection.swift:119 (delete, via apiClient.requestVoid with an explicit method: "DELETE" — note requestVoid's default would otherwise be POST, Core/APIClient.swift:112-118). Reached from the viewer's confirmation dialog at AttachmentsSection.swift:335-338, wrapped in the caller's `performWrite` gate.

#### Request

No body, no Idempotency-Key. Method DELETE.

#### Response

Any 2xx, body ignored entirely — the client discards it (requestVoid → performRequestData, Core/APIClient.swift:322-335). 204 No Content is the natural choice.

#### Errors

Surfaced through the status-based sentence (no attachment.* arm in ErrorMessageResolver): 403 uploader-only or record-not-editable · 404 unknown id · 409 parent record closed. iOS shows the resolved message in the section's error line (AttachmentsSection.swift:121-123).

#### What to build

Uploader only (`owner_id == actor`), and only while the parent record is open/editable — for a ledger entry that means status 1; for a debt/expense the same 'still editable' rule those domains already use. Delete the stored object as well as the row, or mark it for reaping. A second DELETE of an already-deleted id should answer 404 (the client has already removed it from its list, AttachmentsSection.swift:120).

_Backend state today:_ Absent from wepay origin/dev. Live probe: the collection path GET /api/attachments → 404 on dev and prod, so no verb exists on /attachments/{id} either.


## 4. Debt nudge & mutual void


### A15 · `POST /debts/{debt}/void-request`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ Asking to void a signed obligation mutates shared financial state and starts a two-sided consent flow whose other half is a signature. iOS wraps it in appState.performAfterIdentityVerification (DebtDetailView.swift:103). Mount inside `identity.verified`.

**Called by (iOS):** Features/Debts/DebtDetailSupport.swift:1154-1156 (DebtVoidCenter.requestVoid) → :1176-1203 (perform), request at :1183 `apiClient.requestVoid(endpoint, method: "POST")`. UI: Features/Debts/DebtDetailView.swift:102-135 (performVoidRequest), invoked from the confirmation dialogs at :471-491, gated by `canOfferVoid` at :91-100. Path at Core/APIEndpoints.swift:469, case at :239-241.

#### Request

NO BODY. No Idempotency-Key. Top-level, debt id only, no scope segment — the controller must resolve scope and membership itself.

#### Response

Any 2xx, body discarded (requestVoid). On success iOS immediately re-reads the debt detail (DebtDetailView.swift:107-108) and expects the refreshed payload to carry `void_request` with status 1 (pending) and `requested_by` = the caller. 201 Created with `{"data": {id, debt_id, requested_by, status, created_at}}` is recommended, but only the subsequent GET show matters to the UI.

#### Errors

409 debt.void_already_requested → error_code_void_already_requested (Core/ErrorMessageResolver.swift:258-259), when a PENDING request already exists on this debt.\n409 debt.not_voidable → error_code_debt_not_voidable (:260-261), when the debt is not in a voidable state.\n409 debt.obligations_locked_by_payments → error_code_obligations_locked_by_payments (:555-559), when any obligation from this debt already has a payment allocation. Prefer this over debt.not_voidable for that specific case: it names the actual blocker.\n403 forbidden / 403 pair.not_member / 403 group.not_member for a non-party (bystanders in a group must be refused — iOS already hides the control from them via `isPartyToThisDebt`, DebtDetailView.swift:62-67).\n403 identity.verification_required. 404 resource_not_found for an unknown debt.\nNOTE: a 404 latches the ENTIRE void feature off for 7 days per host and renders nothing at all (DebtDetailSupport.swift:1191-1195, 937-959). Never return 404 to mean 'this debt is gone' on this route.

#### What to build

NEW TABLE `debt_void_requests`: id; debt_id (FK→debts, cascade delete); requested_by_user_id (FK→users); status unsignedTinyInteger (1=PENDING, 2=DECLINED, 3=CONFIRMED — these exact integers, see Models/Obligation.swift:78-82); decided_by_user_id (nullable FK→users); decided_at (nullable timestamp); timestamps. Add a UNIQUE index that permits at most one PENDING row per debt (e.g. a generated column `pending_debt_id` = debt_id when status=1 else NULL, unique) so a double POST cannot create two.\n\nAUTHORIZATION: either party may ask — the creditor (`debts.recipient_id`) OR any participant of the debt. Group bystanders are refused.\n\nSTATE GATE: only RecordStatusEnum ACTIVE (2) and PARTIALLY_ACCEPTED (5) (DebtDetailView.swift:95-99). Also refuse when any obligation of this debt has a payment allocation.\n\nRE-REQUEST AFTER DECLINE: a DECLINED request must not block a new one — iOS renders the section as `offerable(wasDeclined: true)` and re-offers the button (DebtDetailView.swift:768-776). So the uniqueness constraint applies to PENDING only, and the GET show should surface the MOST RECENT request row.\n\nADDITIVE PAYLOAD (required, or the feature is invisible): the debt SHOW responses (`GET /groups/{group}/debts/{debt}` and `GET /pairs/{pair}/debts/{debt}`) must gain a nullable `void_request` object: `{"id": int|null, "requested_by": int|null, "status": int|null, "created_at": string|null}` — decoder at Models/Obligation.swift:77-114, every field decoded with `try?` + decodeIfPresent so it is fully tolerant. `requested_by` is compared against the viewer's own id to decide whether the card says 'waiting on them' or 'they are asking you' (DebtDetailView.swift:752-754, 765-777), so it must be the ASKER's user id, not the decider's. Absence of the key is a valid state and means 'no request' — that is how the pre-deploy server behaves and iOS handles it.\n\nNOTIFICATION: broadcast `debt.void_requested` through BroadcastScopeUpdateAction so the counterparty is told there is a decision waiting.\n\nNO IDEMPOTENCY KEY. The PENDING uniqueness constraint plus the 409 is the whole idempotency story.

_Backend state today:_ ABSENT EVERYWHERE. `git show origin/dev:routes/api.php` contains no `void` route (grep across routes/api.php, web.php, admin.php, console.php → no match). `git grep -l -i 'void_request|voidRequest|not_voidable' origin/dev -- app/ database/` → zero files. No `debt_void_requests` migration exists (database/migrations contains only create_debts_table, create_debt_participants_table, rename_debts_borrower_id_to_recipient_id, align_debt_participant_status_with_expenses). Live: GET https://dev.qarz-qurs.uz/api/debts/1/void-request → 404 resource_not_found; same on prod.


### A16 · `POST /debts/{debt}/void-confirm`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ Confirming a void extinguishes a signed obligation and removes money from both parties' balances. It is the mirror image of the acceptance signature and belongs on the same side of the KYC line. iOS wraps it in performAfterIdentityVerification (DebtDetailView.swift:137).

**Called by (iOS):** Features/Debts/DebtDetailSupport.swift:1158-1160 (DebtVoidCenter.confirmVoid) → :1176-1203, request at :1183. UI: Features/Debts/DebtDetailView.swift:136-155 (performVoidDecision(confirm: true)), reached from :159-170 (confirmVoidIfStillAsked, which refuses to fire unless the request is still PENDING and was NOT made by the caller). Path at Core/APIEndpoints.swift:470, case at :242.

#### Request

NO BODY. No Idempotency-Key. Debt id only.

#### Response

Any 2xx, discarded. iOS re-reads the detail (DebtDetailView.swift:144) and expects `void_request.status == 3` (confirmed), which also clears its local 'correction awaiting void' memory (DebtDetailView.swift:547-550).

#### Errors

409 debt.void_already_requested (→ error_code_void_already_requested) or 409 debt.not_voidable (→ error_code_debt_not_voidable) when the request has already been decided — iOS anticipates exactly these two on the race where a background refresh decided it while the dialog was open (DebtDetailView.swift:157-163).\n403 forbidden when the caller is the REQUESTER rather than the counterparty.\n409 debt.obligations_locked_by_payments if a payment landed between the ask and the confirm.\n403 identity.verification_required. 404 resource_not_found. Same 404-latches-the-feature-off rule as void-request.

#### What to build

AUTHORIZATION: the COUNTERPARTY only — the party who did NOT create the pending request. iOS enforces this client-side (`guard !isMine`, DebtDetailView.swift:165-169), but the server must too, or a requester could self-approve their own void.\n\nEFFECT, in one transaction with row locks on the debt and its obligations: (1) set void_request.status = 3, decided_by/decided_at; (2) close every OPEN obligation whose source_type=DEBT and source_id=this debt — status → ObligationStatusEnum::CLOSED (3), `settled_at` left NULL because no money moved (follow the exact convention ForgiveObligationAction.php:92-94 and the consolidation path already use); (3) set the debt's own status to RecordStatusEnum::CLOSED (4). DO NOT invent a new 'VOIDED' RecordStatus integer: iOS's DebtStatus is a fixed 1..7 set (Models/Enums.swift:385-392) and an unknown value decodes to nil, which silently removes the status pill from the screen (Models/Obligation.swift:320). If a distinct void state is genuinely wanted it must ship in `GET /enums`, in DebtStatus, and in the iOS localisation table first. (4) Re-run the balance sync the payment path uses (SyncUserBalanceTotalsAction, invoked from CreateObligationFromDebtAction) so `/me/balances` stops counting the voided legs.\n\nREFUSE if any obligation of this debt has a payment allocation — a void is not a refund and must never silently erase received money.\n\nNOTIFICATION: broadcast `debt.void_confirmed`.\n\nIDEMPOTENCY: a second confirm on an already-CONFIRMED request must answer 409 debt.not_voidable, not 200 — iOS uses the refusal to re-sync the card. Nothing may be closed twice.

_Backend state today:_ ABSENT. No route, no controller, no action, no migration (see the void-request receipts). Live: GET https://dev.qarz-qurs.uz/api/debts/1/void-confirm → 404 resource_not_found.


### A17 · `POST /debts/{debt}/void-decline`

**Severity** high · **Auth tier** `identity-verified`

_Why that tier:_ Same flow, same gate as void-confirm — it is the other half of a two-sided decision on a signed obligation. iOS wraps it in performAfterIdentityVerification (DebtDetailView.swift:137).

**Called by (iOS):** Features/Debts/DebtDetailSupport.swift:1162-1164 (DebtVoidCenter.declineVoid) → :1176-1203, request at :1183. UI: Features/Debts/DebtDetailView.swift:136-155 (performVoidDecision(confirm: false)). Path at Core/APIEndpoints.swift:471, case at :243.

#### Request

NO BODY. No Idempotency-Key. Debt id only.

#### Response

Any 2xx, discarded. iOS re-reads the detail (DebtDetailView.swift:144) and expects `void_request.status == 2` (declined), which makes the section render as re-offerable with a 'this was declined' note (DebtDetailView.swift:768-776).

#### Errors

409 debt.void_already_requested / 409 debt.not_voidable on the already-decided race. 403 forbidden when the caller is the requester. 403 identity.verification_required. 404 resource_not_found. Same 404-latches-the-feature-off rule.

#### What to build

AUTHORIZATION: the counterparty only, same rule as void-confirm.\n\nEFFECT: set void_request.status = 2 (DECLINED), decided_by/decided_at. Change NOTHING about the debt, its obligations or any balance — the record stays exactly as live as it was. A declined void must leave the debt fully payable.\n\nRE-REQUEST: a declined request must not block a later one. Keep the row for the audit trail and let a new PENDING row be created (the uniqueness constraint covers PENDING only). The debt SHOW payload should surface the most recent request row so iOS can render 'your cancellation was declined' and re-offer the ask.\n\nWHY THIS MATTERS BEYOND THE BUTTON: iOS's 'correct this debt' flow creates the REPLACEMENT record off the void REQUEST, before the counterparty has decided (DebtDetailView.swift:109-121). A decline therefore leaves TWO live records for one debt, both signed, both counted into every balance. iOS remembers this locally and warns (DebtVoidCenter.correctedDebtIds, DebtDetailSupport.swift:1093-1142), but the server has no idea. If the backend can link the replacement to the original (an optional `replaces_debt_id` on the new debt, set when it is created inside a correction), it should — it is the only way the two records can ever be reconciled server-side.\n\nNOTIFICATION: broadcast `debt.void_declined`.

_Backend state today:_ ABSENT. No route, no controller, no action, no migration. Live: GET https://dev.qarz-qurs.uz/api/debts/1/void-decline → 404 resource_not_found.


### A18 · `POST /debts/{debt}/remind`

**Severity** medium · **Auth tier** `identity-verified`

_Why that tier:_ A reminder is a push notification sent in the creditor's name to a named debtor about a real, live obligation — an outbound contact channel that an unverified account must not be able to drive. iOS already wraps the tap in appState.performAfterIdentityVerification (DebtDetailView.swift:172-174), so it expects a MyID-minted token. Mount inside the `identity.verified` group.

**Called by (iOS):** Features/Debts/DebtDetailSupport.swift:1011-1052 (DebtRemindCenter.remind), request at :1019 `apiClient.requestVoid(.remindDebt(debtId:), method: "POST")`. UI: Features/Debts/DebtDetailView.swift:172-190 (performRemind), gated by `canRemind` at :74-88. Path at Core/APIEndpoints.swift:468, case declared at :236-238.

#### Request

NO BODY AT ALL — iOS sends `Content-Type: application/json` with a zero-length body (Core/APIClient.swift:112-119, 269-271). The endpoint must not require any field, must not read an Idempotency-Key (none is sent), and must be addressed by the top-level debt id with NO scope segment: the controller resolves the debt itself and cannot rely on scopeBindings or EnsurePairMember. Standard headers only.

#### Response

Success: any 2xx; iOS discards the body (requestVoid). 204 No Content is the cleanest. On success iOS locally arms a 24h cooldown for that debt id (DebtDetailSupport.swift:1025-1027) and clears any remembered 'route missing' verdict (:1022).

#### Errors

429 THROTTLED — this is the designed path, not a failure. Return `{"message": …, "code": "reminder.too_soon", "retry_after": <seconds>}` AND the `Retry-After: <seconds>` header. iOS reads the body field first and falls back to the header (Core/APIClient.swift:535-543, 1227-1232), and treats either `code == "reminder.too_soon"` OR `status == 429` as cooling-down, rendering a plain 'possible again tomorrow' line rather than an error (DebtDetailSupport.swift:1042-1048). Use the existing ThrottledAuthActionException render path (bootstrap/app.php:129-139) which already emits exactly this shape.\n403 obligation.only_creditor_allowed when the caller is not the debt's creditor — REUSE THIS EXISTING CODE (mapped at Core/ErrorMessageResolver.swift:493-494 → 'only the creditor'); do NOT use debt.only_creator_allowed, which says 'creator' and is wrong here.\n409 debt.invalid_state when the debt is not live (mapped at ErrorMessageResolver.swift:529-531). Its localized sentence reads 'already finalized', which is imperfect for a settled debt — but any UNMAPPED code falls through to the generic 'something went wrong' (ErrorMessageResolver.swift:148-169, 174-183), so an imperfect mapped code beats a precise unmapped one until iOS ships a new string.\n403 forbidden for a non-party; 404 resource_not_found for an unknown debt id; 403 identity.verification_required.\nNOTE: a 404 from this route is interpreted by iOS as 'the feature does not exist on this deployment' — it latches the bell off for 7 days per host (DebtDetailSupport.swift:937-959, 1037-1041) and shows NO error. So a 404 must never be used to mean 'this debt is gone'.

#### What to build

AUTHORIZATION: creditor only. The creditor is `debts.recipient_id` (NOT creator_id — app/Domain/Debts/Models/Debt.php:24-31 and CreateObligationFromDebtAction.php:60-67 are explicit that the recipient is the collect-phase creditor and may be neither the creator nor a 'borrower'). iOS gates the button on Debt.isCreditor (Models/Obligation.swift:428-432) which reads `creditor_id` first and falls back to `direction`.\n\nSTATE GATE: allow only RecordStatusEnum ACTIVE (2) and PARTIALLY_ACCEPTED (5) — those are exactly the two states iOS offers the bell in (DebtDetailView.swift:81-87). DRAFT/APPROVAL_PENDING/REJECTED/SETTLED/CLOSED → 409.\n\nTHROTTLE: one reminder per DEBT per 24 hours, measured server-side. Not per user, not per debt+debtor pair — iOS mirrors a flat 24h per debt id (DebtDetailSupport.swift:997, 1025). Persist rather than cache-only, so the audit survives a cache flush: new table `debt_reminders` (id, debt_id FK→debts cascade, sent_by_user_id FK→users, created_at) with index (debt_id, created_at). Compute retry_after as 86400 − (now − last.created_at).\n\nSIDE EFFECT: dispatch a push to the debtor(s) — every participant of this debt whose status is ACCEPTED (2) and who has an OPEN obligation from it — via the existing BroadcastScopeUpdateAction (app/Domain/Shared/Actions/BroadcastScopeUpdateAction.php:24-40) with `type: 'debt.reminded'`, entityType 'debt', entityId = debt id. That action already resolves scope recipients, excludes the actor from push (:47-51) and defers to DB::afterCommit (:52). Recompute nothing; a reminder moves no money and must not touch balances, obligations or the debt's own status.\n\nSCOPE RESOLUTION: since the URL carries no group/pair, load the debt, read scope_type/scope_id, and re-run the same membership check the scoped routes use (GroupMember active for scope_type=1, Pair::hasUser for scope_type=2) before the creditor check — otherwise this route becomes the one place a non-member can probe debt ids.\n\nIDEMPOTENCY: none needed; the throttle IS the idempotency. A replayed POST inside the window returns the same 429 with a shrinking retry_after, which iOS renders identically to the first one.

_Backend state today:_ ABSENT EVERYWHERE. `git show origin/dev:routes/api.php | grep -i remind` → no match; same for routes/web.php, routes/admin.php, routes/console.php. `git grep -l -i remind origin/dev -- app/ database/` → no match (zero files). Live: GET https://dev.qarz-qurs.uz/api/debts/1/remind → 404 {"message":"Resource not found.","code":"resource_not_found"}; same on https://qarz-qurs.uz. Contrast with /obligations/1/forgive on the same host, which answers 405 'Supported methods: POST' — that is what a present POST-only route looks like.


## 5. Pair chat messages


### A19 · `GET /pairs/{pair}/messages`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ MUST sit outside identity.verified, with EnsurePairMember + ScopePairBindings, i.e. beside the other pair reads at routes/api.php:261-287. Two reasons, both already written into this codebase: (a) the read block's own rationale — a signed-in user must be able to see what they have been made party to (routes/api.php:204-209); (b) the App Store 1.2 moderation rationale (routes/api.php:176-187) says a phone-only session already receives push carrying user-authored text, so it can be harassed before it can verify. A user who cannot READ the abusive message cannot report it — and `GET /reports/reasons`, `POST /reports` and `/me/blocks` are all deliberately ungated for exactly that reason. Gating the read would also hide the composer permanently for phone-only users, because iOS keys `composerIsAvailable` off this GET answering (PairMessagesModel.swift:70-78).

**Called by (iOS):** Features/Pairs/PairMessagesModel.swift:83-86 (`loadInitial`, `limit=50`) and :131-135 (`loadOlder`, `limit=50&before_id=<oldest loaded id>`). Wired from Features/Pairs/PairChatView.swift:80 (model init), :420-423 (`.task` on entry), :955 (`refreshPairDetailsNow`), :292 (load-older button), :323 (`composerIsAvailable` gates whether the composer renders at all).

#### Request

No body. Query (both optional, both emitted only when > 0 — APIEndpoints.swift:631-640):
- `limit` — int, 1..100, DEFAULT 50. iOS clamps its own value with `min(limit, 100)` and sends 50.
- `before_id` — int > 0. Keyset cursor: return only rows with `id < before_id`, still ordered `id DESC`. **This must be honoured strictly.** A server that ignores it returns the identical newest page; iOS detects that (zero fresh ids) and permanently retires the load-older affordance (PairMessagesModel.swift:136-138), silently hiding the rest of the thread.

Standing headers. No Idempotency-Key on the read.

#### Response

200. iOS decoder `PairMessagesPage` (Models/PairMessage.swift:53-70) accepts `items` OR `data` for the array and defaults `has_more` to false. Emit the §1.6 keyset shape:

{
  "items": [
    {
      "id": int,                    // REQUIRED, monotonically increasing, the keyset key
      "pair_id": int,
      "sender_id": int,             // REQUIRED in practice: iOS masks the body against it and
                                    //   uses it for optimistic-twin dedupe (PairMessagesModel.swift:96-105)
      "body": string|null,          // ≤1000 chars; the sentinel "[content_hidden_blocked]" when masked
      "content_hidden": bool,       // true iff `body` was replaced
      "masked_fields": ["body"],    // §13.8 mechanics — same registry, never a second masking pass
      "created_at": string ISO-8601
    }
  ],
  "has_more": bool,
  "total_count": int                // §1.6; iOS ignores it today but the convention requires it
}

Order within `items` does not matter — iOS re-sorts ascending by id (PairMessagesModel.swift:88, :135). Every field except `id` is decoded defensively (`try?`), so a row missing `body` costs that bubble its text, not the page (PairMessage.swift:24-40).

CAUTION on `has_more`: iOS computes `hasOlder = page.hasMore || page.items.count >= pageSize` (PairMessagesModel.swift:92). A full 50-row page with `has_more:false` still shows the button once; the follow-up `before_id` call returning an empty page is what retires it. Set `has_more` correctly and this is a non-issue.

#### Errors

401 `unauthenticated`.
403 `pair.not_member` (EnsurePairMember) → ErrorMessageResolver.swift:393.
403 `auth.user_inactive`.
404 `resource_not_found` — TODAY this is what the whole route answers; iOS reads a 404 on this call as "the feature does not exist on this deployment", latches `isUnavailable = true`, hides the composer for the session and discards every queued outgoing message with its idempotency key (PairMessagesModel.swift:113-125). Do NOT use 404 for an unknown pair on this route once it ships — a per-pair 404 would switch the feature off app-wide for that session. Let EnsurePairMember's 403 handle non-membership and let route-model binding's 404 only fire for a genuinely nonexistent pair id.
422 `validation_error` with `errors.limit` / `errors.before_id`.

#### What to build

TABLE `pair_messages` (additive migration):
  id            bigIncrements
  pair_id       unsignedBigInteger, FK → pairs.id cascadeOnDelete
  sender_id     unsignedBigInteger, FK → users.id cascadeOnDelete
  body          string(1000) NOT NULL
  idempotency_key  uuid NULL
  payload_hash     char(64) NULL          -- sha256 fingerprint, per §1.2 cash-loan discipline
  timestamps
  INDEX (pair_id, id)                      -- the keyset read path
  UNIQUE (sender_id, idempotency_key)      -- one key = one message per author

ROUTING: put GET (and POST, see the next row) inside the existing
`Route::middleware([EnsurePairMember::class, ScopePairBindings::class])->prefix('/pairs/{pair}')` group — GET in the READ group at routes/api.php:261-287, POST in the write group at routes/api.php:377-424. `ScopePairBindings` needs no change for a route with no nested child parameter; if you ever add `/messages/{message}`, add `'message' => 'pair.message_not_found'` to `ScopePairBindings::NOT_FOUND_CODES` (ScopePairBindings.php:48-53) or it will throw a LogicException by design (`:118-123`).

AUTHORIZATION: `EnsurePairMember` is the whole rule — a pair has exactly two participants and no roles (PairPolicy.php:23-44). No extra per-row check is needed; every message in a pair is readable by both parties.

MASKING: run each row through `BlockedContentPresenter::maskPayload($row, $viewerId, $senderId, ['body'])` (BlockedContentPresenter.php:64-89). That single call sets both `masked_fields` and `content_hidden` correctly and is the ONE registry the handoff insists on. Do not invent a second mechanism. iOS mirrors it at decode time (PairMessage.swift:31-38).

NO DELETE / NO EDIT: iOS has no affordance for either and the App-Store-1.2 story is report+block, not redaction.

RETENTION/ORDER: `id DESC` is the only ordering; `created_at` is display only. Ids must be strictly increasing per pair for the keyset to be sound.

_Backend state today:_ MISSING EVERYWHERE. `git show origin/dev:routes/api.php | grep -i message` → no match; routes/web.php and routes/admin.php → no match. No `pair_messages` migration (`git grep pair_messages origin/dev` → nothing), no message model or controller (`git ls-tree -r origin/dev --name-only | grep -i message` returns only app/Domain/Notifications/Actions/BuildScopePushMessageAction.php). Live: GET https://dev.qarz-qurs.uz/api/pairs/1/messages → **404 `resource_not_found`**; prod → 404. Specced but never built: DesignReviews/2026-08-12-backend-implementation-spec.md:310-324 (§7 M3).


### A20 · `POST /pairs/{pair}/messages`

**Severity** blocker · **Auth tier** `identity-verified`

_Why that tier:_ Mount in the write group (routes/api.php:377-424, inside `Route::middleware('identity.verified')` at :291). This is what the spec declares (DesignReviews/2026-08-12-backend-implementation-spec.md:316, "Tier identityVerified") and what iOS is built for: PairChatView.swift:333 routes Send through `performAfterIdentityVerification`, so a phone-only user gets the MyID sheet instead of a 403. The safety asymmetry is deliberate and matches the moderation block: READ + report + block are ungated so a phone-only user who is harassed can respond; WRITING to a counterparty is the channel that can harass, so it needs a verified identity behind it.

**Called by (iOS):** Features/Pairs/PairMessagesModel.swift:202-208 (`deliver(localId:)`, invoked by `send(body:)` at :158 and `retry(outgoingId:)` at :164). UI: Features/Pairs/PairChatView.swift:323-339 — the composer is wrapped in `appState.performAfterIdentityVerification`, so the tap raises the MyID sheet before the write on a phone-only session.

#### Request

Body (Core/APIClient.swift:98-104 `[String: Any]` overload, PairMessagesModel.swift:206):

{ "body": "…" }

- `body` — string, REQUIRED, trimmed non-empty, `max:1000`. iOS trims and refuses to send an empty or >1000-char string client-side (PairMessagesModel.swift:150-151; the cap constant is `PairMessagesModel.maxMessageLength = 1000` at :45). Apply Laravel's `NotObjectionable` rule (App\Domain\Moderation\Rules\NotObjectionable) the way every other free-text create does — iOS already lifts per-field objectionable-content errors out of `errors.<field>[0] == "moderation.objectionable_content"` (Core/ErrorMessageResolver.swift:828-843).

HEADER `Idempotency-Key: <uuid>` — REQUIRED. iOS always sends it (PairMessagesModel.swift:207, header name `Idempotency-Key` from Core/APIClientHeaders.swift:19). One key per MESSAGE, not per attempt: the key is minted from the intent `"pair-message|v1|{pairId}|{localId}"` (PairMessagesModel.swift:185) and survives a timeout so Retry replays instead of double-sending. Read it exactly as the cash-loan commands do — `CashLoanIdempotency::keyFromRequest` (CashLoanIdempotency.php:26-37): trim, require `Str::isUuid`, lowercase; a missing or non-UUID key is a 422 with `errors._idempotency_key`.

Standing headers, including `X-Locale`.

#### Response

201 on first write, 200 on replay (iOS accepts any 2xx — Core/APIClient.swift:431). Envelope is MANDATORY:

{ "data": { …one message row, identical field set to the GET rows above… } }

iOS decoder: `APIResponse<PairMessage>` (PairMessagesModel.swift:203, Models/APIResponse.swift:3-5) — a bare object or an `items` array will fail to decode and the bubble goes to `.failed`. Unlike the cash-loan commands, iOS does NOT read `idempotent_replay` here, so including it is harmless but unused.

The returned row is appended directly to the thread if its id is not already present (PairMessagesModel.swift:210-212), so the response must carry the real persisted `id`, `sender_id` and `created_at`.

#### Errors

401 `unauthenticated`.
403 `identity.verification_required` (EnsureIdentityVerified.php:26-33).
403 `pair.not_member` (EnsurePairMember.php:53-59).
403 `auth.user_inactive`.
404 `resource_not_found` — see the warning on the GET row: iOS latches the whole feature off on a 404 here too (PairMessagesModel.swift:219-221).
409 `message.idempotency_key_reused` — same key, different payload (the per-domain code named in spec §1.2, DesignReviews/2026-08-12-backend-implementation-spec.md:39-40). iOS treats 409 as terminal and releases the key (PairMessagesModel.swift:231-236).
422 `validation_error` with `errors.body` (empty / >1000) or `errors._idempotency_key` (missing or non-UUID).
422 `moderation.user_blocked` — a block in EITHER direction. Reuse `EnsureNotBlockedAction` verbatim (EnsureNotBlockedAction.php:70-77): SAME code, SAME 422; do not mint a 403 variant. iOS matches on the code and switches the composer to the standing blocked copy (PairMessagesModel.swift:222-227, ErrorMessageResolver.swift:792).
422 `validation_error` with `errors.body[0] == "moderation.objectionable_content"` from the `NotObjectionable` rule.
429 with `retry_after` if you throttle.

#### What to build

IDEMPOTENCY (the §1.2 discipline, copied from CreatePairBorrowRequestAction.php:106-154):
  1. compute `fingerprint = sha256(json_encode(ksort(['action'=>'pair_message.create','actor_id'=>…,'pair_id'=>…,'body'=>…])))`;
  2. inside a transaction, `CashLoanIdempotency::lock('message', $actorId, $key)` then `SELECT … WHERE sender_id = ? AND idempotency_key = ? FOR UPDATE`;
  3. found + fingerprint matches → return the stored row with 200;
  4. found + fingerprint differs → 409 `message.idempotency_key_reused`;
  5. not found → insert, return 201.

SIDE EFFECTS:
  - Broadcast through the existing pipeline: `BroadcastScopeUpdateAction::execute(scopeType: ScopeTypeEnum::PAIR, scopeId: $pair->id, actorId: $senderId, type: 'message_received', entityType: 'message', entityId: $message->id, payload: ['sender_id' => …])` (BroadcastScopeUpdateAction.php:24-48; it already suppresses the push to the actor and fires `DB::afterCommit`).
  - **`entity_type` MUST be exactly `"message"`.** iOS routes realtime events through a substring matcher (Core/RealtimeScopeObserver.swift:128-165): any entity_type containing "pair", "debt", "expense", "pay", "payment", "obligation" or "settlement" is diverted into a partial MONEY refresh. `"pair_message"` would match "pair" and quietly refresh the balances instead of the thread; `"message"` matches nothing and falls through to `.fullReload`.
  - Localize the push from day one (uz/ru/en) per spec §1.7 — it carries user-authored text, so follow the existing localized-push path, not a raw body echo.

REPORTING DEPENDENCY (cross-domain, but this feature is dead without it): iOS builds the report as `ReportContentTarget(reportableType: .message, reportableId: message.id, context: .pair, …)` (Features/Pairs/PairChatView.swift:294-300; the enum case is Models/Moderation.swift:75). The backend's `ReportableTypeEnum` (app/Domain/Moderation/Enums/ReportableTypeEnum.php:26-31) has NO `message` case, so every message report is a 422 today. Add `case MESSAGE = 'message';` with `modelClass() => PairMessage::class` and `textFields() => ['body']`, and surface it in `GET /reports/reasons`' reportable-type list.

BALANCE/LEDGER: none. A message moves no money and must never touch obligations or balances.

_Backend state today:_ Same receipts as the GET row: no route, no controller, no model, no migration anywhere on origin/dev (fe3e05a). Live: the path 404s on both dev and prod, so a POST cannot even reach an auth check.


## 6. Group roster & rename


### A21 · `PATCH /groups/{group}`

**Severity** high · **Auth tier** `phone-only-ok`

_Why that tier:_ Should NOT sit inside `identity.verified`. A group's title is not a money fact, and the client makes this argument explicitly at Features/Groups/GroupDetailView.swift:125-132: raising the MyID passport/DOB/face sheet to edit a group name is exactly the over-collection App Review objected to, and it also SWALLOWED the request — the gate answered first, so the call that would have proved the route missing was never sent. Put it beside `GET /groups/{group}` at routes/api.php:233 with an owner/admin policy check as the real authorization.

**Called by (iOS):** Features/Groups/GroupDetailViewModel.swift:204-208 `try await apiClient.requestVoid(.updateGroup(id: groupId), method: "PATCH", body: ["name": trimmed])` in `renameGroup(to:)` (:200-220). Screen: Features/Groups/GroupDetailView.swift:137 (`performRename`, :133-142) — the group info screen's rename field. Path at Core/APIEndpoints.swift:472 (case declared :246). NOTE the entry point is currently DARK: `GroupDetailViewModel.manageRoutesAreDeployed = false` (:46) keeps `manageIsUnavailable` true (:24) so the control does not render — flip that constant in the release that ships this route.

#### Request

Untyped dictionary (GroupDetailViewModel.swift:207):
```
{ "name": "Toshkent trip 2026" }
```
- **The wire key is `name`, NOT `title`.** This disagrees with `POST /groups`, which sends `title`. The backend spec agrees with the client (DesignReviews/2026-08-12-backend-implementation-spec.md:342, "`PATCH /groups/{group}` `{name}`"), so implement `name` and map it onto the `groups.title` column. Accepting BOTH keys would be kinder still.
- `name`: string, REQUIRED. The client trims and refuses to send an empty string (:201-202). Apply the same rules as create: `['required','string','min:1','max:120', new NotObjectionable]`.
- No `Idempotency-Key`.

#### Response

iOS uses `requestVoid` and DISCARDS the body (GroupDetailViewModel.swift:204) — ANY 2xx is success, and the client immediately re-fetches `GET /groups/{group}` (:209). Return `200 {"data": {"id":…, "title":…, "status":…, "owner_id":…, "created_at":…}}` for consistency with the other group routes.

#### Errors

403 `group.only_owner_allowed` → `error_code_group_owner_only` (Core/ErrorMessageResolver.swift:404-405) or `group.owner_required` → `error_code_group_owner_required` (:406-407); 422 `validation_error` with `errors.name[0] == "moderation.objectionable_content"` for the content filter (same field-level shape as create); 404 `resource_not_found`; 401 `unauthenticated`; 500 `server_error`. The client also latches on 404/405 as "route not deployed" and shows `group_manage_unavailable` (:269-276) — 405 is what a PATCH against the GET-only URI produces today.

#### What to build

Table: `groups` (database/migrations/2026_01_16_154110_create_groups_table.php) — update `title` only; `description` is not editable from this screen.
Authorization: owner OR admin, i.e. the caller's `group_members` row for this group has `status = 2 (ACTIVE)` and `role IN (1 OWNER, 2 ADMIN)` — `GroupMemberRoleEnum::canManageGroup()` already encodes exactly this (app/Domain/Groups/Enums/GroupMemberRoleEnum.php:24-30). Add a `GroupPolicy::update` beside `archive` (app/Http/Policies/GroupPolicy.php:23-27) rather than reusing `archive`, which is owner-only AND additionally requires status ACTIVE.
State machine: refuse on an ARCHIVED group — 409 `group.already_archived` (the code already exists, ArchiveGroupAction.php:25-31, and is already localized client-side).
Moderation: run the SAME `NotObjectionable` rule create uses, and return the refusal as `errors.name[0]`, never as a top-level code — the spec is explicit that the renamed title enters the REACTIVE surface too (reportable via `ReportableTypeEnum::GROUP`, masked by `BlockedContentPresenter`), so no extra plumbing is needed beyond the write-time filter.
Side effects: broadcast a scope update so other members' open group screens refresh — reuse `BroadcastScopeUpdateAction` exactly as `AddGroupMemberAction` does (app/Domain/Groups/Actions/AddGroupMemberAction.php:128-139) with `type: 'group.renamed'`, `entityType: 'group'`. iOS already listens (`RealtimeScopeObserver`, GroupDetailViewModel.swift:65-71).
Idempotency: none needed — a rename is naturally idempotent.

_Backend state today:_ NO route exists. `git show origin/dev:routes/api.php | grep -n 'Route::patch'` returns nothing (the only non-POST/GET verbs in the whole file are at :145, :198, :294, :324, :345, :386, :399 — none of them a group update). `routes/admin.php` and `routes/web.php` carry no group-update route either. There is no `UpdateGroupController` anywhere: `git ls-tree -r origin/dev --name-only | grep -i Groups/` lists Archive/Create/Leave/List/Show only. Confirmed independently by the iOS side's own note at Models/Group.swift:73-76 ("routes/api.php (origin/dev) exposes create, archive, leave and members and NO group update route at all").


### A22 · `DELETE /groups/{group}/members/{user}`

**Severity** high · **Auth tier** `phone-only-ok`

_Why that tier:_ Should NOT sit inside `identity.verified` — same reasoning as the rename, argued in the client at Features/Groups/GroupDetailView.swift:125-132: a group's roster is not a money fact, and the ONE place money enters is the refusal itself (409 `group.member_has_obligations`), which the server owns. Gating it behind MyID also swallows the request before it is sent, so the client can never discover the route's real answer. Authorization is owner/admin, not identity tier.

**Called by (iOS):** Features/Groups/GroupDetailViewModel.swift:237-240 `try await apiClient.requestVoid(.removeGroupMember(groupId: groupId, userId: userId), method: "DELETE")` in `removeMember(userId:)` (:235-259). Screen: Features/Groups/GroupDetailView.swift:149 (`performRemoval(of:)`, :145-165) — the group info screen's roster rows. Path at Core/APIEndpoints.swift:473 (case declared :247). Like the rename, the entry point is dark behind `GroupDetailViewModel.manageRoutesAreDeployed = false` (:46).

#### Request

No body. Two integer path segments: `{group}` and `{user}` (the member's USER id, not the membership row id — interpolated at Core/APIEndpoints.swift:473). Method DELETE, passed explicitly. No `Idempotency-Key`.

#### Response

iOS uses `requestVoid` and DISCARDS the body (GroupDetailViewModel.swift:237) — any 2xx is success, and the client immediately re-fetches `fetchGroupDetails()` (:241). Return `200 {"data": {"user_id": 12, "status": 4}}` (status 4 = REMOVED) for consistency; 204 also works.

#### Errors

**409 `group.member_has_obligations`** → `error_code_member_has_obligations` (Core/ErrorMessageResolver.swift:254-255). This code is handled SPECIALLY and must not be merged with anything else: it is the only refusal rendered as a calm explanation under the row it answers rather than as a failure (`MemberRemovalOutcome.refused`, GroupDetailViewModel.swift:225-229, :244-250; GroupDetailView.swift:152-158). Also: 403 `group.only_owner_allowed` → `error_code_group_owner_only`; 404 `group.member_not_found` → `error_code_group_member_not_found` (:425-426); 409 `group.member_not_active` → `error_code_group_member_not_active` (:427-428) — **do NOT merge this with `member_has_obligations`**, they are unrelated codes and the handoff spec forbids it (DesignReviews/2026-08-12-backend-implementation-spec.md:342, echoed in the iOS comment at Core/ErrorMessageResolver.swift:252-253); 404 `resource_not_found`; 401 `unauthenticated`; 500 `server_error`. A 404 or 405 also trips the client's "route not deployed" latch (:269-276).

#### What to build

Table: `group_members` (database/migrations/2026_01_16_154149_create_group_members_table.php:14-30) — `role` tinyint (1 OWNER / 2 ADMIN / 3 MEMBER), `status` tinyint (1 INVITED / 2 ACTIVE / 3 LEFT / 4 REMOVED), `joined_at`, `left_at`, unique (`group_id`,`user_id`).
State machine: set `status = GroupMemberStatusEnum::REMOVED (4)` and `left_at = now()` — a SOFT transition, exactly as `LeaveGroupAction` does for LEFT (app/Domain/Groups/Actions/LeaveGroupAction.php:82-87). Never hard-delete the row: `Group::hasUser()` (app/Domain/Groups/Models/Group.php:62-68) and every historical obligation lookup depend on it existing.
Authorization: owner or admin (`GroupMemberRoleEnum::canManageGroup()`), and NEVER the owner as a target — removing the owner would orphan the group; answer 403 `group.only_owner_allowed` for that. Removing yourself is `POST /groups/{group}/leave`, not this route.
Preconditions, in this order: (1) membership must exist → 404 `group.member_not_found`; (2) membership must be ACTIVE → 409 `group.member_not_active`; (3) **zero open obligations in this group** → 409 `group.member_has_obligations`. Compute (3) exactly like the leave guard so the two can never disagree: `FinancialExitGuardAction::assertUserCanLeaveGroup` (app/Domain/Users/Actions/FinancialExitGuardAction.php:19-36) → `hasOpenObligations` (:57-71: `obligations` where `status = OPEN` and (`creditor_id` = target or `debtor_id` = target) and `scope_type = GROUP` and `scope_id = group`) plus `hasPendingFinancialApprovals` (:73-79). Reuse the method and map BOTH of its exceptions onto `group.member_has_obligations`, or emit the guard's own `group.leave_has_open_obligations` / `group.leave_has_pending_financial_approvals` — both are already localized client-side (Core/ErrorMessageResolver.swift:433-436) but only `member_has_obligations` gets the calm in-row treatment, so prefer it.
Side effects: broadcast a scope update (`BroadcastScopeUpdateAction`, pattern at AddGroupMemberAction.php:128-139) with `type: 'group.member_removed'`, `entityType: 'group_member'`, payload `{removed_user_id}` so the removed member's own open group screen reacts. Recompute nothing — a removal moves no money by construction.
Idempotency: removing an already-REMOVED member must answer 409 `group.member_not_active`, not 404 — the client's roster is the source of truth for what is removable.

_Backend state today:_ NO route exists. The only DELETE routes in `git show origin/dev:routes/api.php` are at lines 145 (`/me`), 198 (`/me/blocks/{user}`), 324, 345, 386, 399 (debts/expenses) — none under `/groups/{group}/members`. `git ls-tree -r origin/dev --name-only | grep -i GroupMembers/` lists only `AddGroupMemberController.php` and `ListGroupMembersController.php`. No `RemoveGroupMemberAction` exists. Today the URI resolves for no verb, so a DELETE is a 404 `resource_not_found` from the NotFoundHttpException handler (bootstrap/app.php:120-129).


---

# Part B — Endpoints that exist but do not match what iOS sends (15)

These route, but the contract differs: a wrong verb, a wrong tier, a missing field, or a different shape. Each note says exactly what to change.


### B1 · `POST /reports`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ Correct as deployed, and deliberately so — same guideline 1.2 reasoning as `/reports/reasons` (routes/api.php:176-187). Reporting abuse must not require a passport.

**Called by (iOS):** Core/ModerationStore.swift:424 `let response: APIResponse<ContentReportReceipt> = try await apiClient.request(.reports, method: "POST", body: body)` in `submitReport(...)` (:392-457); body assembled :400-420. Screen: Features/Moderation/ReportContentSheet.swift:460. Report entry points that feed it: Features/Pairs/PairChatView.swift:295 (`.message`), Features/Pairs/PairUserInfoView.swift:427 (`.user`), Features/Groups/GroupDetailView.swift:232 (`.group`), Features/Debts/DebtDetailView.swift:341 (`.debt`), Features/Expenses/ExpenseDetailView.swift:167 (`.expense`), Features/Chats/MoneyConversationBubble.swift:37 and :204, Features/Pairs/PairChatSections.swift:901 and :1981. Path at Core/APIEndpoints.swift:492 (case :287).

#### Request

Untyped dictionary (Core/ModerationStore.swift:400-420), encoded through `AnyEncodable`:
```
{
  "reportable_type": "debt",   // string, REQUIRED, one of the ReportableTypeEnum values
  "reportable_id": 918,        // int, REQUIRED, min 1
  "reason": "harassment",      // string, REQUIRED, one of the ContentReportReasonEnum values
  "context": "pair",           // string, ALWAYS SENT by iOS; one of pair|group|profile; server default "pair"
  "details": "free text"       // string, OPTIONAL — omitted entirely when empty after trimming
}
```
- `reportable_type` values iOS can send (Models/Moderation.swift:67-90): `debt`, `expense`, `expense_bundle`, `borrow_request`, `group`, `user`, and **`message`** — the last one is NOT in the server enum (see backend status).
- `reason` values iOS can send: the seven at Models/Moderation.swift:18-25, plus whatever `/reports/reasons` added.
- `details`: required when `reason == other` (server: `['nullable','required_if:reason,other','string','max:2000']`). iOS enforces the requirement from `details_required_for`, not from a literal, and CLAMPS to 2000 CODE POINTS via `ComposerTextClamp` rather than Swift `prefix` (:406-420, limit constant at :507-512) precisely because Laravel's `max:2000` counts `mb_strlen`.
- `context` is always present on the wire; iOS derives it from the surface (`.pair` / `.group` / `.profile`).
- No `Idempotency-Key`. Duplicate suppression is server-side by (reporter, type, id).

#### Response

201, `{"data": {...}}` — `APIResponse<ContentReportReceipt>` (Models/Moderation.swift:163-181). EVERY field is optional in Swift:
```
{
  "data": {
    "id": 55,                        // int|null
    "status": "pending",             // string|null
    "status_label": "Pending",       // string|null
    "reason": "harassment",          // string|null
    "reportable_type": "debt",       // string|null
    "reportable_id": 918,            // int|null
    "created_at": "2026-08-12T...",  // ISO8601 string|null
    "review_sla_hours": 24           // int|null — drives the confirmation line, must equal the terms' 24h
  }
}
```

#### Errors

422 `validation_error` with `errors.<field>[]` (unknown `reportable_type`/`reason`, `details` missing when reason=other, `details` > 2000); 404 `resource_not_found` → `error_code_resource_gone` (Core/ErrorMessageResolver.swift:460-475) — deliberately the same answer for "does not exist" and "you cannot see it", so the route is not an enumeration oracle; 409 `moderation.report_already_submitted` → the client treats this as a SUCCESS state `.alreadyReported`, never an error (ModerationStore.swift:432-435, :502-503); 429 `moderation.report_rate_limited` → `error_code_moderation_report_rate_limited` plus a countdown built from `retry_after`/`Retry-After` (:436-455, AuthRetryAdvice at Models/User.swift:360-372); 401 `unauthenticated`; 500 `server_error`.

#### What to build

(1) Add `case MESSAGE = 'message'` to `ReportableTypeEnum` with `modelClass()` → the pair-message model, `label()` "Message", `textFields()` `['body']`; add the matching arm to `ResolveReportableAction::reporterCanSee` (visible iff the reporter is a member of the message's pair — mirror the BORROW_REQUEST arm at ResolveReportableAction.php:62-66) and to `authorId()` (the sender) and the `snapshot()` field list. Both matches are exhaustive `match` expressions, so a missing arm is a fatal \UnhandledMatchError, not a silent gap. (2) Give the hourly cap a `retry_after`: either promote it to `ThrottledAuthActionException` (which the handler already renders with `retry_after` + the `Retry-After` header, bootstrap/app.php:132-142) or extend the DomainException render to forward a retry hint. Compute seconds as (oldest report in the trailing hour + 1h) − now. Limits, for the record: 10/min per user or IP at the route (AppServiceProvider.php:110), 10/hour per user in the action (`config('moderation.reports.max_per_hour', 10)`, CreateContentReportAction.php:105).

_Backend state today:_ routes/api.php:190-192 `Route::post('/reports', StoreContentReportController::class)->middleware('throttle:moderation-reports')`. Controller app/Http/Controllers/Api/Moderation/StoreContentReportController.php:21-54 (validation :23-29, 201 response :40-53). Action app/Domain/Moderation/Actions/CreateContentReportAction.php:21-97 (duplicate 409 :49-55, per-user hourly cap :103-123). Visibility check app/Domain/Moderation/Actions/ResolveReportableAction.php:32-45, :47-72 — all failures collapse to one 404 (:170-177). Enum app/Domain/Moderation/Enums/ReportableTypeEnum.php:22-31.

TWO CONFIRMED DEFECTS:
(1) `reportable_type: "message"` — iOS sends it from Features/Pairs/PairChatView.swift:296 (`reportableType: .message`, declared Models/Moderation.swift:75). `ReportableTypeEnum` has no MESSAGE case (ReportableTypeEnum.php:26-31), so `Rule::in(ReportableTypeEnum::values())` rejects it: EVERY report of a pair chat message is a 422 with no machine `code`. This is the one UGC surface App Review 1.2 is most about.
(2) The per-user hourly 429 carries no retry hint. The route limiter's 429 does (`self::throttled(...)` at app/Providers/AppServiceProvider.php:84-91 emits `retry_after` in the body AND the `Retry-After` header, wired at :110-115), but the per-user cap throws a plain `DomainException` (CreateContentReportAction.php:116-122) which the handler renders as `{message, code}` only (bootstrap/app.php:145-154) — no `retry_after`, no header. iOS expects one (`"seconds(from:) is expected to answer here"`, ModerationStore.swift:436-450); it degrades to a message with no countdown and a live Submit button that can only earn the same refusal.


### B2 · `GET /me/balances`

**Severity** blocker · **Auth tier** `phone-only-ok`

_Why that tier:_ Correct as-is and must stay. routes/api.php:200-217: reads were deliberately moved out of the MyID gate so the app is not a blank wall to someone who has signed in but not finished MyID — "it only stops the app being a blank wall … and lets them see what they have been made party to." The route is already scoped to the caller's own obligations, so ungating it widens nothing.

**Called by (iOS):** Features/Home/HomeViewModel.swift:131-134 (Home balance cards + the offline snapshot, via `requestData` so the raw bytes are persisted); Features/Payments/PayViewModel.swift:148-155 (the pay-target picker, server-side narrowed by scope/counterparty); Features/Activity/ActivityViewModel.swift:395-401 (Activity feed, keyset-paged with `before_id`); Features/Activity/SettledArchiveSection.swift:64-66 and :89-91 (the SETTLED ARCHIVE tab, `state=settled` + `before_id`).

#### Request

No body. Query only (Core/APIEndpoints.swift:585-625).
- `type` — **REQUIRED**, `"pay"` | `"receive"` (BalanceType, APIEndpoints.swift:4-7).
- `limit` — int, 1…200. **iOS ALWAYS sends it**, defaulting to the contract maximum 200 (`meBalancesMaxLimit`, APIEndpoints.swift:30, :617-618) because the route has no pages and omitting it would silently drop rows past the server default of 100. The settled archive sends 50.
- `scope_type` + `scope_id` — int pair, BOTH-OR-NEITHER (APIEndpoints.swift:600-603). scope_type: 1=GROUP, 2=PAIR.
- `counterparty_user_id` — int ≥ 1.
- `source_type` — int (1=DEBT 2=EXPENSE 3=EXPENSE_BUNDLE 4=BORROW_REQUEST 5=CONSOLIDATION), `source_id` — int ≥ 1.
- `state` — string. Absent = today's open-items default. `"settled"` = the archive view. **SENT BY iOS, IGNORED BY THE SERVER — see backend status.**
- `before_id` — int > 0, keyset cursor (rows with `obligations.id` strictly less than this, within the same type-filtered query). **SENT BY iOS, IGNORED BY THE SERVER.**
No `page`/`per_page` — the source-compat shim at APIEndpoints.swift:445-447 drops them rather than putting them on the wire.
The five filter names are deliberately identical to `POST /pay`'s body fields so the query that rendered a figure can be turned into the payment of that figure.

#### Response

HTTP **200**. Envelope `{"data": …}` — REQUIRED.
```json
{"data":{
 "type":"pay",
 "totals":{
   "selected_currency_code":"UZS",
   "totals_by_view_currency":{"UZS":{"pay":"120000.00","receive":"0.00","balance":"-120000.00"},"USD":{…}},
   "balances_by_currency":[{"currency_code":"UZS","pay":"120000.00","receive":"0.00","balance":"-120000.00"}],
   "global_totals_by_view_currency":{…},
   "global_balances_by_currency":[…]
 },
 "items_count":37,
 "items":[{
   "obligation_id":9001,"type":"pay","title":"Lunch",
   "amount":"90000.00","currency_code":"UZS",
   "due_date":"2026-08-20","created_at":"2026-08-12T10:00:00+00:00",
   "overdue":{"bucket":"…","days":…,"due_date":"2026-08-20","label":"…"},
   "scope":{"type":2,"id":7,"title":"Ahad"},
   "source":{"type":1,"id":55,"title":"Lunch"},
   "counterparty":{"user_id":8,"full_name":"Ahad Karimov"},
   "amounts":{"total":"90000.00","paid":"0.00","remaining":"90000.00"}
 }]
}}
```
iOS decodes `APIResponse<MeBalancesData>` (Models/MeBalanceTotals.swift:3-39):
- `type` — `"pay"`/`"receive"`, **strictly required** (throws if absent).
- `totals` — optional (defaults to zeros), `items` — optional (defaults to `[]`), `items_count` — Int?/String?/Double? tolerated, `pagination` — optional and NOT sent today.
- Money is a **major-unit decimal STRING** everywhere; iOS also accepts Int and Double (`decodeMinorUnitsIfPresent`, `CurrencyMinorUnitsSupport`).
- Row fields (Models/MeBalanceItem.swift:137-322) — every single one is non-throwing; a bad row costs its own fields, never the list. `obligation_id`, `type`, `title`, `amount`, `currency_code`, `due_date`, `created_at`, `overdue`, nested `scope{type,id,title}`, `source{type,id,title}`, `counterparty{user_id,full_name}`, `amounts{total,paid,remaining}`.
- `created_at` MUST be strict ISO-8601 with an offset. `ListCurrentUserBalanceItemsAction.php` parses it explicitly (`CarbonImmutable::parse(...)->utc()->toIso8601String()`) rather than casting, because the raw `"2026-08-12 10:00:00"` form is rejected by the client date parser and the Activity row falls back to "unknown date".
- `content_hidden` (Bool) — decoded but **drives nothing** by design (MeBalanceItem.swift:41-65). Masking is signalled per-field by the server substituting `BlockedContentPresenter::SENTINEL` into `counterparty.full_name` and `source.title`; a row-level flag cannot answer a per-person question. Do not start relying on it.
- `pending_receipt` (Bool?) and `settled_at` (String?) — decoded, absent today.
Truncation: iOS treats `items.count >= 200` as "there may be more" and refuses to state a total (HomeViewModel.swift:609-616).

#### Errors

- **401** `unauthenticated`.
- **403** `auth.user_inactive`.
- **422** `validation_error` — missing/invalid `type`, `limit` outside 1…200, unknown `scope_type`/`source_type`.
- **500** `server_error`.
- **403** `identity.verification_required` must NOT be returned. iOS defensively drops that code from the banner on the archive tab (SettledArchiveSection.swift:105-110) because printing it would offer a phone-only reader a Retry button whose only effect is to raise the MyID sheet — but the route is supposed to be readable.

#### What to build

PARTIAL — the route exists and the open-items view is correct, but TWO query parameters iOS sends are silently dropped, and two response fields are missing.

**1. `before_id` is not validated and not applied.** ListCurrentUserBalanceItemsController.php:26-33 validates only `type`, `scope_type`, `scope_id`, `source_type`, `source_id`, `counterparty_user_id`, `limit`; Laravel's `validate()` returns ONLY validated keys and the controller passes `$validated` straight through as `$filters` (:42), so `before_id` never reaches the action. The action (`:90-124`) reads no such key. Consequence: `Features/Activity/ActivityViewModel.swift:395-401` asks for page 2 and receives page 1 again; `appendUnique` drops every row and the walk stops. The 200-row ceiling is a hard wall, not a page boundary.
FIX: add `'before_id' => ['nullable','integer','min:1']` to the validator, and in the action add `if (! empty($filters['before_id'])) { $query->where('o.id', '<', (int) $filters['before_id']); }` immediately before the existing `->orderByDesc('o.id')->limit($limit)`. The ordering is already `o.id DESC`, so the cursor is consistent. **Each `type` is its own independent keyset sequence** — iOS keeps a separate cursor per direction (SettledArchiveSection.swift:44-49) precisely because one merged cursor would jump the higher-id direction past unread rows.

**2. `state=settled` is not validated and not applied.** Same drop. The action hardcodes `->where('o.status', ObligationStatusEnum::OPEN->value)` and `->whereRaw('o.amount > COALESCE(pay.paid_minor,0)')` (:87-88). Consequence: the entire SETTLED ARCHIVE tab (Features/Activity/SettledArchiveSection.swift) is empty of server rows — it receives OPEN rows, sees no `settled_at` on them, and drops them all (`droppedUnmarkedRows`, :123-127). The tab renders only client-notebook settlements.
FIX: add `'state' => ['nullable','string', Rule::in(['open','settled'])]`. `state=settled` selects `o.status = SETTLED` (and/or `o.amount <= paid`), same row shape, PLUS a new `settled_at` field on each item (ISO-8601 with offset, from the obligation's settlement timestamp). Absent/`open` keeps today's behaviour exactly.
**`settled_at` is the honesty gate**: iOS keys the archive on its PRESENCE, so a server that accepts `state` but omits `settled_at` still shows an empty archive — deliberately, so live money is never filed as settled. Both halves must ship together.

**3. Pagination envelope.** Do NOT add `{items, has_more, total_count}` here. This route's shape is `{type, totals, items_count, items}` and iOS's `MeBalancesData` models exactly that; it infers has-more from `items.count >= limit`. The newer keyset convention applies to the newer routes, not to this one. Keep `items_count` = the size of THIS page.

**4. `pending_receipt`** (Bool) is decoded by iOS and absent server-side. Add it when receipts land; until then its absence is correct and drives nothing.

No new tables. No new authorization rule — the query is already `debtor_id = me` / `creditor_id = me`. No idempotency (GET). Totals are computed BEFORE masking and must stay that way: a block hides words, never money.

_Backend state today:_ routes/api.php:217-218 `Route::get('/me/balances', ListCurrentUserBalanceItemsController::class)->name('auth.me.balances')`, inside the reads block (:200-216 comment), outside `identity.verified`. Controller: app/Http/Controllers/Api/User/ListCurrentUserBalanceItemsController.php:24-45. Action: app/Domain/Users/Actions/ListCurrentUserBalanceItemsAction.php:40-267. Live probe: 401 on dev AND prod (route present).


### B3 · `POST /auth/myid/verifications/{verification}/complete`

**Severity** high · **Auth tier** `phone-only-ok`

_Why that tier:_ This is the call that GRANTS identity verification, so it cannot require it. routes/api.php:131-132, inside `['auth:sanctum','account.active']`, outside `identity.verified`. It must be reachable with the phone-only token minted at verify-otp, AND it must be the SAME token that started the session (see below).

**Called by (iOS):** Features/Auth/AuthViewModel.swift:1411-1415 (`completeMyID(appState:)`), called with the one-time code the MyID SDK returns. Screen: onboarding step 4 (MyID scan result).

#### Request

Path parameter: `{verification}` bound by `external_id` (`{verification:external_id}`, routes/api.php:131) — the UUID string returned as `data.verification_id` from `POST /auth/myid/session`. iOS builds the path at Core/APIEndpoints.swift:456: `"/auth/myid/verifications/\(verificationId)/complete"`.

Swift Encodable (Models/User.swift:431-433):
```swift
struct MyIDCompleteRequest: Codable, Hashable {
    let code: String
}
```
BODY: `{"code":"<myid one-time code>"}`
- `code` — string, REQUIRED, `max:2048` (CompleteMyIdAuthController.php:65-67). iOS trims whitespace and refuses to send empty (AuthViewModel.swift:1400).
NO `Idempotency-Key`.

THREE authorization checks that must all survive (CompleteMyIdAuthController.php:29-64):
1. `verification.user_id` must equal the caller — otherwise throw the SAME `ModelNotFoundException` a missing UUID throws, so another user's verification id is indistinguishable from a nonexistent one.
2. `sdk_payload.auth_token_id` must exist — otherwise `409 identity.verification.session_binding_missing`.
3. The caller's CURRENT `PersonalAccessToken` id must equal `auth_token_id` — otherwise, again, a 404. A verification started by another login is not completable.

#### Response

HTTP **200**. **BARE object — NO `{"data":…}` envelope.**
```json
{
  "token":"13|newIdentityVerifiedToken…",
  "user":{"id":42,"phone":"998901234567","role":null,"status":1,"identification_status":2,"requires_identification":false},
  "verification":{"id":"<uuid>","provider":"myid","status":2,"result_code":null,"comparison_value":"0.93","completed_at":"…","consent_at":"…","legal":{"accepted_documents":[…]}}
}
```
iOS decodes `MyIDCompletionResponse` (Models/User.swift:435-454) with a HAND-WRITTEN init:
- `token` — String, **strict, throws if absent**.
- `user` — `User`, **strict, throws if absent**. Same flat `identification_status` + `requires_identification` shape as verify-otp; iOS reconstructs the nested snapshot (User.swift:544-561).
- `verification` — decoded with `try?`, so ANY shape drift inside it is free. Read by nothing.
Token abilities MUST be `['phone-authenticated','identity-verified']` (ApiTokenAbilityEnum::identityVerified()). The pre-MyID token for THIS login is deleted and replaced (CompleteMyIdAuthController.php:110-111); other devices keep their sessions.

What iOS does next: stores the new token, then calls `GET /me` and reads `identityAccessState` from THAT (AuthViewModel.swift:1428-1447). `requires_identification` in this response is computed from `identification_status` alone (:118) and cannot see a SUSPENDED account, so only `/me` can.

#### Errors

- **401** `unauthenticated` (and 401s with any other code are NOT session-killing on the client — see /auth/myid/session).
- **403** `auth.user_inactive` → `error_code_user_inactive`. TERMINAL on iOS: `MyIDTerminalFailure.accountRestricted` stops offering another scan (Models/User.swift:390-415).
- **404** `resource_not_found` — unknown UUID, another user's UUID, or a UUID started by another login.
- **409** `identity.verification.already_completed` → `auth_myid_verification_expired`.
- **409** `identity.verification.code_already_used` → `auth_myid_verification_expired`. TERMINAL.
- **409** `identity.verification.session_mismatch` → `auth_myid_start_over`.
- **409** `identity.verification.session_binding_missing` → `auth_myid_upstream_retry`.
- **409** `identity.verification.subject_mismatch` → `auth_myid_details_mismatch` (scanned document ≠ the passport typed on step 3).
- **409** `identity.profile.pinfl_conflict` → `error_code_identity_pinfl_conflict`. TERMINAL.
- **409** `identity.profile.pinfl_already_linked` → `error_code_identity_pinfl_already_linked`. TERMINAL.
- **409** `identity.profile.existing_pinfl_missing` → `error_code_identity_pinfl_missing`. TERMINAL.
- **422** `identity.profile.pinfl_required` → `error_code_identity_pinfl_required`.
- **502** `identity.myid.*` family (connection_failed / invalid_*_response / request_failed) → `auth_myid_session_failed`.
- **503** `identity.myid.not_configured` / `identity.disabled` → `auth_identity_unavailable`.
- **500** `server_error`.

FIVE codes the server can emit that iOS does NOT map (they fall through to the generic "something went wrong"): `identity.myid.job_missing` (502, CompleteMyIdVerificationAction.php:313-316), `identity.myid.inconsistent_profile` (502, :345-348), `identity.myid.invalid_pinfl` (502, :353-356), `identity.myid.invalid_document` (502, :361-364), `identity.myid.subject_missing` (502, :411-414). Either avoid them on the happy-path surface or expect an unhelpful message.

#### What to build

PARTIAL — one branch answers 200 with a body iOS cannot decode.

CompleteMyIdAuthController.php:83-102: when `$verification->status !== SUCCEEDED || ! $verification->user`, the controller returns **HTTP 200** carrying ONLY `{"verification":{…}}` — no `token`, no `user`. iOS `MyIDCompletionResponse.init(from:)` (Models/User.swift:448-453) does `try container.decode(String.self, forKey: .token)` and `try container.decode(User.self, forKey: .user)` unconditionally, so that body throws `APIError.decodingError`. The user sees a generic "something went wrong" with no code, on the screen that just cost them a face scan, and `myIDTerminalFailure` stays nil so the step offers another scan that cannot help.

Fix (backend side, and this is the correct fix — do not weaken the client decoder, `token` is the whole point of the call):
- Never answer 2xx without `token` + `user`. A verification that ended FAILED (status 3) or CANCELLED (status 4) is a failure and must be a non-2xx with a stable `code`.
- Suggested: **409** `identity.verification.failed` for status 3, **409** `identity.verification.cancelled` for status 4, both carrying the `verification` block as context. Then add the two codes to Core/ErrorMessageResolver.swift (iOS side) — until they exist there they resolve to the generic fallback, which is still strictly better than a decode failure because the payload survives.
- If you must keep a 200 for a still-PENDING verification, that is a different contract (polling) and iOS has no code path for it — don't.

_Backend state today:_ routes/api.php:131-132 `Route::post('/auth/myid/verifications/{verification:external_id}/complete', CompleteMyIdAuthController::class)`. Controller: app/Http/Controllers/Api/Auth/CompleteMyIdAuthController.php:29-137. Action throw sites: app/Domain/Identity/Actions/CompleteMyIdVerificationAction.php:37,101,124,204,218,255,275,285,313,345,353,361,401,411,420,441,449,468.


### B4 · `POST /contacts/invite`

**Severity** medium · **Auth tier** `identity-verified`

_Why that tier:_ Keep it gated. This route probes whether an arbitrary phone number belongs to a registered account — the 409 vs 200 split IS a directory-membership oracle (InviteContactAction.php:25-31). The backend's stated reason for gating `/users` and `/contacts*` (routes/api.php:213-215, "would let an unverified account enumerate who is on the platform") applies to this one exactly. It sits behind no onboarding step, so gating costs nothing.

**Called by (iOS):** Features/ContactsViewModel.swift:346 `let response: InviteResponse = try await apiClient.request(.inviteContact, method: "POST", body: body)` in `inviteContact(phone:)` (:337-363). Screen: Features/Profile/ContactsView.swift:305 (Invite a friend sheet). Path at Core/APIEndpoints.swift:487 (case :271).

#### Request

Encodable struct `InviteContactRequest` (Features/ContactsViewModel.swift:109-111):
```swift
struct InviteContactRequest: Codable { let phone: String }
```
```
{ "phone": "998901234567" }
```
- `phone`: string, REQUIRED. The client normalizes with `ContactPhoneNormalization.normalize(phone) ?? phone` (Features/ContactsViewModel.swift:345), i.e. it sends canonical 12-digit `998XXXXXXXXX` whenever normalization succeeds and the user's RAW typed text (which may contain spaces and a leading `+`, because the field groups digits while typing — Features/ContactPhoneNormalization.swift:69-82) when it does not.
- Server rule today: `['required','string','regex:/^(998\d{9}|\+998\d{9}|\d{9})$/']`. NOTE this regex REJECTS the spaced display form (`+998 90 123 45 67`) that the client can send on the un-normalizable path; that produces a bare `422 validation_error` with no `code`, which the client cannot localize. Recommend widening to strip non-digits before matching, then applying the same rule.
- No `Idempotency-Key`.

#### Response

200, BARE object — no `data` envelope. Decoder `InviteResponse` (Features/ContactsViewModel.swift:113-119):
```
{ "invite_link": "https://qarz-qurs.uz/invite/<32-char token>" }
```
- `invite_link`: string, REQUIRED and non-optional in Swift — omitting it or nesting it under `data` is a hard decode failure that surfaces as `error_invite_failed`.

#### Errors

422 `contact.phone_invalid` → `error_code_phone_invalid` (Core/ErrorMessageResolver.swift:307-309); 409 `contact.user_already_registered` → `error_code_contact_already_registered` (:444-445) — the sheet branches on this code specifically to offer directory search instead of a retry (Features/ContactsViewModel.swift:250-251, :351-360); 422 `validation_error` (regex miss); 401 `unauthenticated`; 403 `identity.verification_required`; 500 `server_error`.

#### What to build

To make invites real, add a `contact_invites` table: `id`, `inviter_user_id` (FK users, cascade), `phone` (string 20, normalized 998+9), `token` (string 32, UNIQUE, indexed), `accepted_by_user_id` (FK users, nullable), `accepted_at` (timestamp, nullable), `expires_at` (timestamp, nullable), timestamps; unique on (`inviter_user_id`,`phone`) with re-issue-on-conflict so a second invite to the same number returns the SAME live link rather than minting a second token. Persist inside the action before returning the URL. Side effect to consider: SMS delivery is NOT part of this contract — the client only shares the returned link itself.

_Backend state today:_ routes/api.php:301-302 `Route::post('/contacts/invite', InviteContactController::class)`. Controller app/Http/Controllers/Api/Contacts/InviteContactController.php:14-28. Action app/Domain/Contacts/Actions/InviteContactAction.php:13-36. PARTIAL because the token is generated and DISCARDED: `$token = Str::random(32); return config('app.url').'/invite/'.$token;` (InviteContactAction.php:33-35) — nothing is persisted, there is no `contact_invites` migration anywhere in origin/dev (`git ls-tree -r origin/dev --name-only | grep -i contact` returns only the four Contacts actions, ContactLink, the three controllers and `create_contact_links_table`), and therefore no token this route mints can ever be resolved by `POST /invites/accept`.


### B5 · `POST /invites/accept`

**Severity** medium · **Auth tier** `unknown`

_Why that tier:_ iOS ALWAYS calls it with a live session (both call sites run from signed-in screens and the client attaches `Authorization` whenever a token exists — Core/APIClient.swift:258-260). The backend mounts it OUTSIDE `auth:sanctum` (routes/api.php:120-121, while the authenticated group opens at :127), so today the server does not learn WHO is accepting — which is precisely why it cannot create a link. Recommendation: move it INSIDE `auth:sanctum` + `account.active` but OUTSIDE `identity.verified`. Accepting an invite is how a brand-new phone-only user gets their first counterparty; requiring MyID first makes the invite worthless as an acquisition path. Marked `unknown` because this is a decision the backend owner must ratify, not a fact I can read off the code.

**Called by (iOS):** Features/ContactsViewModel.swift:375 `let payload = try await apiClient.requestData(.acceptInvite, method: "POST", body: body)` in `acceptInvite(token:)` (:372-394); duplicate implementation at App/AppState.swift:773 (`AppState.acceptInvite`). Screen: Features/Profile/ContactsView.swift:493 (Enter invite code sheet) and :512 (navigates into `.group(groupId)` / `.pair(pairId)` when the response names one). Path at Core/APIEndpoints.swift:490 (case :274).

#### Request

Untyped dictionary body, `["token": token]` (Features/ContactsViewModel.swift:374, App/AppState.swift:772), encoded through `AnyEncodable` (Core/APIClient.swift:208).
```
{ "token": "<opaque string>" }
```
- `token`: string, REQUIRED. Server rule today `['required','string']`; the action additionally demands `strlen(trim($token)) >= 16` (AcceptInviteAction.php:17-23). The client trims before sending (ContactsView.swift:493 passes `trimmedToken`) but applies NO length floor of its own.
- No `Idempotency-Key`.

#### Response

200, BARE object (no `data` envelope), read as raw `Data` via `requestData` and hand-parsed — so the shape is unusually forgiving:
```
{ "status": "ok", "inviter_id": 17 }
```
- `inviter_id`: int|null. THIS FIELD IS THE ENTIRE CONTRACT. iOS treats a null/absent/≤0 `inviter_id` as `.notLinkedYet` — an explicit "nothing was linked" state, NOT a success (Features/ContactsViewModel.swift:135-143, :380-383). Read from the top level or from under `data` (`inviterId(in:)`, :400-407).
- OPTIONAL navigation keys, any ONE of which sends the user straight into the new conversation (Models/ScopeContext.swift:161-195, resolver tried on top level then under `data`): `pair_id` (int) → opens that pair; `group_id` (int) → opens that group; or the pair `context_type`+`context_id` / `scope_type`+`scope_id` where the type string normalizes to `PAIR` or `GROUP`. Emitting `pair_id` alongside `inviter_id` is what turns acceptance into a usable outcome.
- `status` is ignored by the client.

#### Errors

422 `invites.token_invalid` → `error_code_invite_invalid` (Core/ErrorMessageResolver.swift:446-447). This is the ONLY code this route emits today. 422 `validation_error` when `token` is missing. If the route moves behind auth: 401 `unauthenticated`.

#### What to build

Depends on the `contact_invites` table proposed for `POST /contacts/invite`. Behaviour to implement: look the token up; 422 `invites.token_invalid` if unknown, already accepted by a DIFFERENT user, or expired; otherwise, inside one transaction — set `accepted_by_user_id` = caller, `accepted_at` = now, create the reciprocal `ContactLink` rows in BOTH directions (`owner_id`=inviter/`contact_user_id`=acceptor and the mirror), and return `inviter_id` plus the `pair_id` if a pair already exists between the two. Idempotency: re-accepting the SAME token as the SAME user must be a 200 with the same `inviter_id`, never a 409 — the client has no retry guard on this sheet. Refuse when either party has blocked the other (reuse `EnsureNotBlockedAction::execute`, app/Domain/Moderation/Actions/EnsureNotBlockedAction.php:25-30, → 422 `moderation.user_blocked`). Note the ContactLink the acceptance creates will be DELETED by the acceptor's next `POST /contacts/sync` if the inviter's number is not in their phonebook (SyncContactsAction.php:30-33) — decide deliberately whether invite-born links need a `source` column that sync must not reap.

_Backend state today:_ routes/api.php:120-121 (unauthenticated). Controller app/Http/Controllers/Api/Invites/AcceptInviteController.php:14-26 — returns `['status'=>'ok','inviter_id'=>$result['inviter_id']]`. Action app/Domain/Contacts/Actions/AcceptInviteAction.php:14-37 — validates only the ≥16-character length, carries the comment block "We do NOT create users / We do NOT mark invites as used / We only acknowledge the invite" (:26-31), and returns `['inviter_id' => null]` UNCONDITIONALLY (:34-36). So every 200 from this route is `.notLinkedYet` on the client, forever.


### B6 · `POST /groups/{group}/leave`

**Severity** medium · **Auth tier** `phone-only-ok`

_Why that tier:_ Currently inside `identity.verified` (routes/api.php:309) and that is the wrong side of the line, by the backend's OWN precedent: account deletion sits outside the gate at :145-146 with the comment "Leaving must never be harder than joining". Leaving a group is the same shape of act — an exit, protected by `FinancialExitGuardAction` rather than by KYC. A phone-only user can be added to a group without consent (`AddGroupMemberAction` creates memberships ACTIVE, no invite) and must be able to get out of it. Move it out; the financial guard at LeaveGroupAction.php:77-80 is the control that matters.

**Called by (iOS):** Features/Groups/GroupDetailViewModel.swift:165 `try await apiClient.requestVoid(.leaveGroup(groupId: groupId), method: "POST")` in `leaveGroup()` (:153-176). Screen: Features/Groups/GroupDetailChatView.swift:387 (the group chat's overflow menu, confirmation dialog). Path at Core/APIEndpoints.swift:499 (case :300).

#### Request

No body at all (`requestVoid(.leaveGroup(groupId:), method: "POST")` passes `body: nil`). `{group}` is an integer path segment. No `Idempotency-Key`.

#### Response

200, `{"message": "Success. You`ve just left the group."}` — bare, no `data` envelope. iOS DISCARDS the body entirely (`requestVoid`); any 2xx is success and the screen pops. The message string is never displayed.

#### Errors

404 `group.member_not_found` → `error_code_group_member_not_found` (Core/ErrorMessageResolver.swift:425-426); 409 `group.member_not_active` → `error_code_group_member_not_active` (:427-428) — note this is LEAVE's code and is unrelated to the removal codes; 409 `group.owner_cannot_leave` → `error_code_group_owner_cannot_leave` (:429-430); 409 `group.leave_has_open_obligations` → `error_code_group_leave_open_obligations` (:433-434); 409 `group.leave_has_pending_financial_approvals` → `error_code_group_leave_pending_approvals` (:435-436); 403 `forbidden` (from `GroupPolicy::leave`, which pre-empts the owner case); 403 `identity.verification_required` (today); 404 `resource_not_found`; 401 `unauthenticated`; 500 `server_error`.

#### What to build

Single change: move the route out of the `identity.verified` group (routes/api.php:291) and mount it beside the group reads at :233. No payload, policy or state-machine change.

_Backend state today:_ routes/api.php:309-310 `Route::post('/groups/{group}/leave', LeaveGroupController::class)`, inside `identity.verified` (:291) — PARTIAL for that reason alone; the behaviour is correct. Controller app/Http/Controllers/Api/Groups/LeaveGroupController.php:23-32 (`authorize('leave', …)` :25). Policy app/Http/Policies/GroupPolicy.php:29-52 — owner may leave only when they are the sole ACTIVE member (:40-49). Action app/Domain/Groups/Actions/LeaveGroupAction.php:37-88 — 404 :45-51, 409 not-active :53-59, 409 owner :61-75, financial guard :77-80, soft LEFT transition :82-87. Guard app/Domain/Users/Actions/FinancialExitGuardAction.php:19-36.


### B7 · `GET /pairs`

**Severity** medium · **Auth tier** `phone-only-ok`

_Why that tier:_ Mounted OUTSIDE the identity.verified group (routes/api.php:258-259; the reads-block rationale is written at routes/api.php:201-216). This is the app's home surface — the list of threads the caller is already a party to. Gating it behind MyID makes the app a blank wall to a signed-in-but-unverified user, and it widens nothing: the query is `where user_min_id = actor or user_max_id = actor` (ListPairsAction.php:31-35), so it can only return rows the caller is in.

**Called by (iOS):** Features/Pairs/PairsViewModel.swift:240-247 (`fetchAllPairs()`, driven by `PaginationSupport.collectAllPages(pageSize: 40, maxPages: 20)` — PairsViewModel.swift:74-75). Entry points: Features/Home/HomeView.swift:546 and :570, Features/Chats/ChatsView.swift:361 (all via `PairsViewModel.fetchPairs(forceRefresh:)` at PairsViewModel.swift:135). Rows feed the Chats list (Features/Chats/ChatsViewSupport.swift:106) and Home (Features/Home/HomeViewSections.swift:390).

#### Request

No body. Query only.

- `page` — int, optional, ≥1, default 1. NOT declared in the controller's validate() (ListPairsController.php:17-19); it is consumed straight from the query string by Laravel's `->paginate($perPage)` (ListPairsAction.php:41). iOS emits it only when > 0 (APIEndpoints.swift:700-701 → `paginationQueryItems`, APIEndpoints.swift:570-580).
- `per_page` — int, optional, `sometimes|integer|min:1|max:100`, default 20 (ListPairsController.php:17-22). iOS sends 40.

Headers (the standing set applied to EVERY request by Core/APIClient.swift:216-232 + Core/APIClientHeaders.swift:19-26): `Authorization: Bearer <sanctum token>`, `Content-Type: application/json`, `Accept: application/json`, `Accept-Language` (q-weighted, from the in-app language switcher), `X-Locale` (uz|ru|en), `X-Device-ID`, `X-App-Version`, `X-App-Build`, `X-Platform: ios`, `X-OS-Version`, `X-Correlation-ID` (client-minted UUID; the server must echo/reuse it). No Idempotency-Key (GET).

#### Response

200, bare (NOT wrapped in an extra `data` envelope beyond the list key):

{
  "data": [
    {
      "id": int,                       // REQUIRED — the only non-optional field for the iOS decoder
      "user_min_id": int,
      "user_max_id": int,
      "other": { "id": int, "full_name": string|null },
      "is_blocked": bool,
      "created_at": string|null,       // ISO-8601 with offset, e.g. "2026-08-12T09:12:33+00:00"
      "updated_at": string|null
    }
  ],
  "pagination": {
    "current_page": int, "per_page": int, "last_page": int,
    "total": int, "from": int|null, "to": int|null, "has_more_pages": bool
  }
}

Order: `updated_at DESC` (ListPairsAction.php:40).

iOS decoder: `PairListResponse` (Models/Pair.swift:183-192) → `FlexibleListPayload<Pair>` (Models/APIResponse.swift:59-100). Leniency it grants: `data` may be an array OR `{data:{items|data:[…]}}`; a top-level `items` array is accepted as a fallback; pagination is read from `pagination` OR from sibling `current_page`/`per_page`/`last_page`/`total`/`from`/`to`/`has_more_pages` keys; a single unreadable row is dropped rather than failing the page (LenientArrayDecoding, Models/APIResponse.swift:176-192).

`Pair` (Models/Pair.swift:3-117): every key except `id` is `decodeIfPresent`. `is_blocked` is tolerant — bool, 0/1, or "true"/"false"/"yes"/"no" — and defaults to **false** when absent (Pair.swift:92, 98-116). `other.full_name` is passed through the client's blocked-author mask at decode time (PairUser.init, Pair.swift:172-180), so the server sentinel `[content_hidden_blocked]` (BlockedContentPresenter::SENTINEL, BlockedContentPresenter.php:20) is recognised and localised.

Fields iOS will decode here but which this route does NOT currently send: `balances_currency_code` (string ISO-4217), `current_user_owes_sum` / `current_user_takes_sum` (**major-unit decimal STRING**, e.g. "50000.00"), `current_user_owes_by_currency` / `current_user_takes_by_currency` (map ISO code → major-unit decimal string), `current_user_obligations` `{takes, owes, currency_code, takes_by_currency, owes_by_currency}` (Pair.swift:44-56, 70-89, 119-149).

MONEY TRAP — applies to every money field in this whole domain: `decodeMinorUnits` (Core/Extensions.swift:620-651) prefers a **major-unit decimal string** and, when given a bare JSON integer, ALSO reads it as MAJOR units. Sending `50000` instead of `"50000.00"` silently becomes 5 000 000 minor. Only keys explicitly suffixed `_minor` are read as raw integer minor units.

#### Errors

401 `unauthenticated` (bootstrap/app.php:83-92; envelope `{message, code}`). NOTE: Core/APIClient.swift:400 treats any 401 as a dead session and tears the login down — never use 401 for a business refusal.
403 `auth.user_inactive` (EnsureAccountActive.php:42-48) → ErrorMessageResolver.swift:313.
422 `validation_error` with `errors: {per_page: [...]}` (bootstrap/app.php:70-80) → ErrorMessageResolver reads `errors` via `APIErrorPayload.fieldErrors` (Core/APIClient.swift:1250-1252).
429 with `retry_after` + `Retry-After` header (bootstrap/app.php:132-142) → drives the countdown recovery (Core/APIClient.swift:1287).
5xx `server_error`.

#### What to build

Additive fix — put the pair balances on the list row. Today `PairsViewModel.needsBalanceHydration` (PairsViewModel.swift:328-334) is true for EVERY row, so `enrichPairsWithDetailBalancesIfNeeded` (PairsViewModel.swift:265-320) fires one extra `GET /pairs/{id}` per pair, in batches of 8, on every Home/Chats load. With 40 pairs that is 40 extra round-trips per refresh.

Add to each row, using exactly the ShowPairAction computation (ShowPairAction.php:44-76) but batched in one query over `obligations` grouped by `scope_id`:
  "balances_currency_code": "UZS",                                  // config('currency.default_code')
  "current_user_owes_sum": "50000.00",                              // major-unit decimal STRING via Money::fromMinor
  "current_user_takes_sum": "0.00",
  "current_user_owes_by_currency":  {"UZS": "50000.00"},            // per-currency, unconverted
  "current_user_takes_by_currency": {}
The iOS decoder already reads all five (Pair.swift:70-89); shipping them turns 41 requests into 1 with no client change. Keep `has_more_pages` accurate — `PaginationSupport.collectAllPages` stops on it.

_Backend state today:_ EXISTS: routes/api.php:258-259 `Route::get('/pairs', ListPairsController::class)->name('pairs.index')`, outside the `identity.verified` group that opens at routes/api.php:291. Controller app/Http/Controllers/Api/Pairs/ListPairsController.php:15-26; action app/Domain/Pairs/Actions/ListPairsAction.php:28-81; envelope app/Domain/Shared/Support/PaginatorResponse.php:25-39. Live: GET https://dev.qarz-qurs.uz/api/pairs → 401 (route present), same on prod.

PARTIAL because the row carries NO balance fields. `ListPairsAction.php:66-79` emits only id / user_min_id / user_max_id / other / is_blocked / created_at / updated_at.


### B8 · `POST /groups/{group}/expenses/{expense}/finalize`

**Severity** medium · **Auth tier** `identity-verified`

_Why that tier:_ Finalize locks the shares and materialises obligations — it is the moment the money claim comes into existence. Squarely inside the gate.

**Called by (iOS):** Features/Expenses/ExpensesViewModel.swift:90-116 (finalizeExpense → finalizeEndpoint at :493-500, method "POST"). Screens: Features/Expenses/ExpenseDetailView.swift:303 (Finalize CTA, refreshes after) and Features/Groups/GroupDetailChatSections.swift:294-299 (the in-chat Finalize bubble, which passes refreshAfterSuccess: false and therefore renders straight off this response).

#### Request

NO BODY (ExpensesViewModel.swift:95-98 passes none). No Idempotency-Key. Standing headers only.

#### Response

200 `{"data": {…}} + {…}` (envelope plus deprecated unwrapped alias, FinalizeExpenseController.php:41). Payload from FinalizeExpenseAction.php:115-134 — a THIN, finalize-specific shape, not the full expense:
  id int, status int (6 APPROVAL_PENDING), period, due_date, legalization_requested bool, split_type int, currency_code string,
  planned_amount MONEY string, paid_by_user_id int, total_paid MONEY string, finalized_at ISO-8601,
  shares[] {user_id int, share_amount MONEY string} — iOS reads participants out of this `shares` key (Models/ExpenseBundle.swift:297) and pins them as an override (ExpensesViewModel.swift:99-104)
  obligations — the obligation-materializer's WRAPPER OBJECT `{expense_id, scope_type, scope_id, creditor_id, status, created_count, obligations:[…]}` (CreateObligationsFromExpenseAction.php:287-295, assigned at FinalizeExpenseAction.php:104 and returned at :133), NOT the plain array GET show sends. iOS unwraps either shape (Models/ExpenseBundle.swift:249-266); the inner rows key their id as `obligation_id`, which ObligationSnapshot aliases (Models/Obligation.swift:519-529). When bundle_id is non-null the materializer is skipped entirely and `obligations` is `[]` (:80-86).

#### Errors

403 `expense.only_creator_allowed` (FinalizeExpenseCoreAction.php:58-64). 409 `expense.not_draft` (:66-72) → error_code_not_draft. 404 `expense.not_in_group` (FinalizeExpenseAction.php:46-52) / `expense.not_in_scope` (core :50-56). 403 `group.not_member` (FinalizeExpenseAction.php:60-66). 422 `expense.participants_required` (core :82-88), `expense.paid_by_user_invalid` (:92-98), `expense.planned_amount_required` (:110-116), `expense.custom_shares_incomplete` (:145-151), `expense.share_amount_invalid` (:154-160), `expense.custom_shares_sum_mismatch_planned` (:167-173). 403 `identity.verification_required`.

#### What to build

Two real defects in the response, both visible only on the in-chat Finalize which does not refetch (GroupDetailChatSections.swift:296-298):
(1) `'paid_by_user_id' => (int) $finalized->paid_by_user_id` (FinalizeExpenseAction.php:124) casts NULL to 0. Every sibling response uses the `=== null ? null : (int)` form (e.g. CloseExpenseController.php:40). A client that renders who-paid off this response gets user 0. Fix: emit null.
(2) The payload omits `title`, `note`, `scope_type`, `scope_id`, `creator_id`, `bundle_id`, `settled_at`, `created_at`, `content_hidden`, `masked_fields`. iOS survives it (title → "", scopeId/creatorId → 0) but any consumer that trusts it is holding a half-expense. Recommendation: make finalize return the SAME full shape as CloseExpenseController.php:34-59 plus the `shares` and `obligations` keys, and keep `shares` — iOS depends on it for the post-finalize participant override.
(3) `obligations` changing type between finalize (object) and show (array) is a wart the client had to absorb. New consumers should not have to; state both shapes in the spec or normalise finalize to an array and move the wrapper metadata to sibling keys.

_Backend state today:_ routes/api.php:348-349 → FinalizeExpenseController.php:26-42 → FinalizeExpenseAction.php:36-135 → FinalizeExpenseCoreAction.php:33-189 (+ CreateObligationsFromExpenseAction). Verb registered on dev AND prod (`GET /groups/1/expenses/1/finalize` → 405 on both).


### B9 · `GET /groups/{group}/expense-bundles/{bundle}/obligations`

**Severity** medium · **Auth tier** `phone-only-ok`

_Why that tier:_ Mounted with the group reads (routes/api.php:254-255, outside the gate). It states what the reader already owes or is owed inside a bundle they belong to; a pre-MyID user must be able to see a claim standing against them.

**Called by (iOS):** Features/Bundles/BundlesViewModel.swift:144-159 (fetchBundleObligations), called after finalize (:88) and by BundleDetailView. The result feeds BundleDetailView.swift:32, 86 and is what the Pay step is built from. Failures are reported through a SEPARATE `obligationsError` field so a failed obligations fetch never erases the bundle diagnosis (BundlesViewModel.swift:10-19).

#### Request

No body, no query. Standing headers only.

#### Response

200 `{"data": [ … ]}` — ListExpenseBundleObligationsController.php:36-46, ordered by id:
  id int REQUIRED
  from_user_id int  ← the DEBTOR
  to_user_id int    ← the CREDITOR
  currency_code string
  amount MONEY string (major decimal, 2dp)
  status int (ObligationStatus)
  settled_at ISO-8601|null
iOS decodes `APIResponse<[ObligationSnapshot]>` (Models/APIResponse.swift:4-6 + Models/Obligation.swift:479-544). ObligationSnapshot accepts BOTH namings — `creditor_id`/`debtor_id` and `from_user_id`/`to_user_id` (:496-507, 530-533) — so this endpoint's vocabulary decodes, but it is the ONLY expense-domain payload using the from/to form; every sibling uses creditor/debtor.

#### Errors

403 `forbidden` (GroupPolicy::view, controller :21). 404 bare `abort(404)` → rendered as `{message:"Resource not found.", code:"resource_not_found"}` when the bundle is not in the group (:24-26). 401 `unauthenticated`.

#### What to build

Two gaps, both affecting what the payer can be told:
(1) The rows omit `amount_paid` and `remaining_amount`. Every other obligation payload in the app carries them (compare ShowExpenseCoreAction.php:116-125, which emits amount / amount_paid / remaining_amount). ObligationSnapshot leaves both nil (Models/Obligation.swift:536-537), so the bundle detail screen can only show the ORIGINAL amount — a partially-paid bundle obligation reads as if nothing has been paid. Fix: add `amount_paid` = Σ allocations and `remaining_amount` = max(0, amount − paid), as MONEY strings, exactly as the expense show action does.
(2) `from_user_id`/`to_user_id` instead of `creditor_id`/`debtor_id` is a one-off vocabulary in this domain. It decodes today only because ObligationSnapshot was taught the alias. Emit BOTH pairs (or migrate to creditor/debtor and keep from/to as a deprecated alias) so no future consumer has to learn the exception.
Also missing: `created_at` (optional in Swift), and `source_type`/`source_id`, which would let a client tell a bundle obligation from a per-expense one without inferring it from the route.

_Backend state today:_ routes/api.php:254-255 → ListExpenseBundleObligationsController.php:19-47. Live on dev and prod (401 on both).


### B10 · `GET /legal/required?context=auth`

**Severity** medium · **Auth tier** `public`

_Why that tier:_ MUST stay unauthenticated. iOS calls it from the welcome screen BEFORE any sign-in (AuthViewModel.swift:1005-1030) — that is the App Store guideline 1.2 pre-sign-up terms gate, and a reviewer who never gets past it must still see the agreement. The controller resolves a bearer by hand when one is present and stays usable without one (ListRequiredLegalDocumentsController.php:33-41).

**Called by (iOS):** Features/Auth/AuthViewModel.swift:951 (`loadRequiredLegalDocuments()`, onboarding step 3 — the MyID details + terms screen, with a 3-attempt retry ladder); Features/Auth/AuthViewModel.swift:1010-1012 (`loadPreAuthLegalDocuments()`, the SIGNED-OUT welcome/consent screen, Features/Auth/AuthWelcomeConsent.swift); Features/Profile/ProfileViewSections.swift:642-643 (Profile → Legal documents reader).

#### Request

No body. Query only.
- `context` (string, optional, `Rule::in(['auth','app'])`, defaults `auth`). iOS ALWAYS sends `context=auth` at all three call sites (APIEndpoints.swift:582-584 substitutes `auth` for an empty/whitespace value, so the parameter is never absent).
HEADERS: standing set. `Authorization: Bearer …` present when the user is signed in, absent on the welcome screen — BOTH must work.
Note: iOS de-duplicates concurrent identical GETs keyed on URL + Authorization + `X-Locale` (APIClient.swift:456-466), so the server may see one request where the UI made two.

#### Response

HTTP **200**. Envelope `{"data": …}` — REQUIRED.

SIGNED-OUT branch (ListRequiredLegalDocumentsController.php:43-53):
```json
{"data":{"context":"auth","acceptance_required":true,"required_documents":[{…}]}}
```
SIGNED-IN branch (:35-41, spreads GetUserLegalStatusAction) adds `current_required_documents`:
```json
{"data":{"context":"auth","acceptance_required":false,"required_documents":[],"current_required_documents":[{…}]}}
```
iOS decodes `APIResponse<LegalRequiredPayload>` (Models/User.swift:79-91):
- `context` — String, NON-optional (throws if absent).
- `acceptance_required` — Bool, NON-optional.
- `required_documents` — array, NON-optional (may be empty).
- `current_required_documents` — array, OPTIONAL (nil on the signed-out branch).
`ProfileLegalSupport.documents(from:)` prefers `required_documents` and falls back to `current_required_documents` when it is empty — a signed-in user who already accepted still gets the full text to sign against for MyID.

Each document (LegalDocumentVersion::publicPayload(), app/Domain/Legal/Models/LegalDocumentVersion.php:65-82) → iOS `LegalDocument` (Models/User.swift:93-148):
- `code` — String, REQUIRED (`"qarz_qurs_terms"`)
- `type` — String? (`"public_offer"`)
- `version` — String, REQUIRED (`"2026-08-05"`)
- `title` — String, REQUIRED
- `acceptance_text` — String?
- `summary` — array of String? (server sends `[]` not null when empty)
- `body_format` — String? (`"markdown"`; iOS renders markdown paragraph-by-paragraph, User.swift:128-147)
- `body` — String?
- `content_hash` — String, REQUIRED, **exactly 64 hex chars** (sha256). This is the value echoed back on every acceptance and it is validated `size:64` on the way in.
- `requires_reacceptance` — Bool?
- `effective_at`, `published_at` — String? ISO-8601
iOS identity for the document is `code-version-content_hash` (User.swift:107), so changing any of the three invalidates a standing tick on screen.

#### Errors

- **422** `validation_error` (a `context` outside `auth`/`app`).
- **422** `legal.context_invalid` → `error_code_legal_unavailable` (ErrorMessageResolver.swift:384-390) when the context is not configured (ListRequiredLegalDocumentsAction.php:24-30).
- **422** `legal.active_terms_required`, `legal.current_version_required`, `legal.document_config_invalid`, `legal.document_hash_failed`, `legal.document_version_content_changed` — all → `error_code_legal_unavailable`.
- **500** `server_error`.
Note iOS treats a FAILURE here as non-fatal on the welcome screen: it silently falls back to a bundled offline copy of the terms and still demands the tick (AuthViewModel.swift:1032-1041). It does NOT fall back on step 3 — there a failure blocks MyID.

#### What to build

PARTIAL — one real gap, no wire-shape change needed.

**The route ignores `X-Locale` entirely.** Probed live on dev 2026-08-12 with `X-Locale: uz`, `ru`, `en` (and matching `Accept-Language`): identical `title`, identical `content_hash`, English body in all three. `config/legal.php` defines ONE English document with no locale variants, and `publicPayload()` reads the columns straight.

Consequence already shipped around on the client: iOS build 51 carries bundled uz/ru renderings in Features/Auth/LegalDocumentTranslations.swift, keyed by `content_hash` and offered ONLY when the server's hash matches the hash they were written against. Acceptance is still recorded against the English `code`/`version`/`content_hash` byte-for-byte, and the screen labels itself a translation.

What the backend should do (additive, non-breaking):
1. Add per-locale rows for a document version — a `legal_document_version_translations` table (`legal_document_version_id`, `locale`, `title`, `summary` json, `acceptance_text`, `body`) or locale-keyed config.
2. Have `publicPayload()` select by `X-Locale` (`uz`|`ru`|`en`, fold anything else to `uz`) and return the translated `title`/`summary`/`acceptance_text`/`body`.
3. **`content_hash` must then be computed over the LOCALE THE USER READ**, and echoed back on acceptance — the same rule the obligation acceptance documents already follow. `X-Locale` is on every iOS request already (APIClientHeaders.swift:90-102) and iOS keys its in-flight GET dedupe on it precisely so two locales can never share a response (APIClient.swift:460-466).
4. Publish a per-locale hash and the iOS translation table stops matching on its own and can be deleted in the same release.
Until (3) exists, do NOT localize the body without changing the hash — that would have Russian readers signing a hash computed over English.

_Backend state today:_ routes/api.php:106-107 `Route::get('/legal/required', ListRequiredLegalDocumentsController::class)->name('legal.required')` — the FIRST route in the file, outside every middleware group. Controller: app/Http/Controllers/Api/Legal/ListRequiredLegalDocumentsController.php:21-54. Live probe 2026-08-12: 200 on BOTH dev and prod with `qarz_qurs_terms` v`2026-08-05`, `content_hash` `21a6948d15016594b3ce74d49faeb08a9118b46821201f415466a8d7f63051a6`.


### B11 · `GET /groups/{group}/debts`

**Severity** medium · **Auth tier** `phone-only-ok`

_Why that tier:_ Reading debts you are already a party to must work before MyID. A phone-only account that skipped verification must still be able to see what it has been made party to — this is exactly the 'blank wall' the App Store 5.1.1(v) rejection was about. The route is already mounted OUTSIDE identity.verified (routes/api.php:240) and the comment block at routes/api.php:201-216 states the policy explicitly. Do NOT move it inside the gate.

**Called by (iOS):** Features/Debts/DebtsViewModel.swift:65-75 (fetchAllDebts) via listEndpoint at :362-369 → APIEndpoints.Path.listDebts; Features/Groups/GroupDetailViewModel.swift:515-524 (fetchAllGroupDebts, drives the group chat/timeline). Path built at Core/APIEndpoints.swift:509; query built at Core/APIEndpoints.swift:696-697. Method omitted at the call site → GET default (Core/APIClient.swift:83-90).

#### Request

No body. Query parameters iOS sends: `page` (int ≥1, only when non-nil) and `per_page` (int ≥1) — Core/APIEndpoints.swift:570-579,696-697. iOS's collector uses pageSize=40, maxPages=20 (DebtsViewModel.swift:31-32). Headers: standard set only (Authorization: Bearer, Accept: application/json, Accept-Language, X-Locale, X-Device-ID, X-App-Version, X-Platform, X-App-Build, X-OS-Version, X-Correlation-ID — Core/APIClient.swift:232-256). NO Idempotency-Key (read).

#### Response

Envelope `{"data": [ … ]}`. Decoder: DebtListResponse (Models/Obligation.swift:625-634) → FlexibleListPayload (Models/APIResponse.swift:61-102): accepts `data` as a bare array, or `{data:{items|data:[…], pagination}}`, or top-level `items`. `pagination` is OPTIONAL; when absent iOS treats `fetchedCount >= 40` as 'maybe more' and stops on the first page that adds nothing new (Core/PaginationSupport.swift:37-51).\n\nEach row decodes into `Debt` (Models/Obligation.swift:116-328). Keys the server sends today (ListGroupDebtsAction.php:53-72): id (int, required — the ONLY hard-required key), scope_type (int 1=GROUP/2=PAIR, lenient), scope_id (int; iOS also accepts legacy `group_id`, Models/Obligation.swift:228-230), creator_id (int), creditor_id (int|null), mode (int 1=COLLECT_ONLY/2=REPAY_EXACT; absent→1; unknown→null), currency_code (string ISO-4217, uppercase), title (string), note (string|null), period (string|null), due_date ("YYYY-MM-DD"|null), legalization_requested (bool), overdue (object|null: {bucket:string|null, due_date:string|null, days_overdue:int|null, label:string|null, formal_notice_available:bool|null, evidence_package_recommended:bool|null} — Models/Obligation.swift:824-875), split_type (int 1=EQUAL/2=CUSTOM|null), status (int RecordStatus 1..7; absent→1 draft; unknown→null), planned_amount (decimal STRING "90000.00", sum of participant shares, present from creation), finalized_amount (decimal STRING|null, null until finalize), finalized_at (ISO8601|null), settled_at (ISO8601|null), created_at (ISO8601|null), masked_fields (array<string>), content_hidden (bool).\n\nKeys iOS also decodes but this route does NOT send (all optional/nullable, safe to add): direction ("they_owe_me"|"i_owe_them"|null — unknown value degrades to null, never a decode failure), debtor_id (int|null), participants (array|null), obligations (array|null), acceptance_document (object|null), void_request (object|null).\n\nLenient fields: every enum (mode/status/split_type/scope_type/direction) degrades to null on an unknown value rather than failing the row; legalization_requested/content_hidden accept bool, 0/1, or "true"/"false" (Models/Obligation.swift:395-413).

#### Errors

401 unauthenticated (bootstrap/app.php:83-92). 403 group.not_member (ListGroupDebtsAction.php:33-40) → error_code_no_access (ErrorMessageResolver.swift:393-396). 403 forbidden from the `view` policy (bootstrap/app.php:95-105, GroupPolicy.php:15-21) → error_status_forbidden (:276-277). 404 resource_not_found (unknown {group}) → error_code_resource_gone (:460). 500 server_error. NOTE: any code NOT in ErrorMessageResolver falls through to the generic sentence (ErrorMessageResolver.swift:148-169) — never invent new codes here.

#### What to build

Additive only. (a) Honour `page`/`per_page` with Laravel's standard paginator (`{data:[…], current_page, per_page, last_page, total, from, to}`) — FlexibleListPayload already reads exactly those keys (Models/APIResponse.swift:69-75, 104-121). Cap per_page at 100 and default to 40 to match the client. Until then a 400-debt group ships 400 rows on every timeline refresh. (b) Emit `void_request` on each row once the void feature lands (see the /debts/{debt}/void-* rows) — it is nullable by contract, so shipping it early is harmless. (c) Do NOT add a new `status` integer without also adding it to `GET /enums` and to iOS's DebtStatus (Models/Enums.swift:385-392): an unknown status renders no pill at all.

_Backend state today:_ EXISTS: routes/api.php:240 (`Route::get('/debts', ListGroupDebtsController::class)->name('groups.debts.index')`, inside `Route::scopeBindings()->prefix('/groups/{group}')`, outside identity.verified). Controller app/Http/Controllers/Api/Groups/Debts/ListGroupDebtsController.php:15-25. Action app/Domain/Debts/Actions/Groups/ListGroupDebtsAction.php:28-77. Query app/Domain/Debts/Actions/Core/ListScopeDebtsCoreAction.php:16-24. Live probe: GET https://dev.qarz-qurs.uz/api/groups/1/debts → 401 {"code":"unauthenticated"} (route present); same on prod.\n\nPARTIAL, two divergences: (1) the route is UNPAGINATED — ListScopeDebtsCoreAction.php:19-23 is `Debt::where(scope)->latest('id')->get()` with no limit — so `page`/`per_page` are read nowhere and the whole table for the scope comes back in one response. (2) No `pagination` key is emitted, so iOS falls back to its heuristic and, for a scope with ≥40 debts, issues a pointless second request that returns the identical full list.


### B12 · `GET /pairs/{pair}/debts`

**Severity** medium · **Auth tier** `phone-only-ok`

_Why that tier:_ Identical to the group list: EnsurePairMember already scopes the data to a pair you belong to, so dropping the identity requirement widens nothing and is what stops the app being a blank wall pre-MyID. Outside the gate today (routes/api.php:266-267, inside the EnsurePairMember + ScopePairBindings middleware group at :261).

**Called by (iOS):** Features/Debts/DebtsViewModel.swift:65-75 via listEndpoint :366-367; Features/Pairs/PairDetailViewModel.swift:587-592 (fetchAllPairDebts — note this one does NOT paginate, it takes the first response only). Path at Core/APIEndpoints.swift:535; query at :714-715.

#### Request

No body. Query `page` / `per_page` (ignored by the server today). Standard headers, no Idempotency-Key.

#### Response

Envelope `{"data": [ … ]}` (ListPairDebtsController.php:22-31). Per row (ListPairDebtsAction.php:47-83): id, scope_type (2), scope_id, creator_id, creditor_id, debtor_id (int — `participants->first()?->user_id ?? 0`; a pair debt has exactly one), direction ("they_owe_me"|"i_owe_them", computed FOR THE REQUESTING USER — DebtDirectionEnum::forViewer), mode, currency_code, title, note, period, due_date, legalization_requested, overdue, status, planned_amount (decimal string), finalized_amount (decimal string|null), finalized_at, settled_at, created_at, updated_at, masked_fields, content_hidden.\n\nDIFFERENCE FROM THE GROUP LIST: this one HAS `direction` and `debtor_id`, and LACKS `split_type`. iOS tolerates the missing split_type (optional, Models/Obligation.swift:319) — it costs the 'split' row on the facts card only.\n\n`direction` is viewer-relative and MUST be computed per request; `creditor_id`/`debtor_id` stay absolute (Models/Obligation.swift:49-72, 121-126).

#### Errors

403 pair.not_member (EnsurePairMember.php:56-57 and again in ListPairDebtsAction.php:30-36) → error_code_no_access (ErrorMessageResolver.swift:393-396). 404 pair.resource_not_found (ScopePairBindings.php:55, 83-85). 401 unauthenticated. 404 resource_not_found (unknown pair).

#### What to build

Additive: (a) add keyset or page pagination as for the group list; (b) add `split_type` (int 1|2) so the two scopes present one shape — iOS already decodes it; (c) add `void_request` when void ships.

_Backend state today:_ EXISTS: routes/api.php:266-267 (`Route::get('/debts', ListPairDebtsController::class)->name('pairs.debts.index')`, inside the EnsurePairMember/ScopePairBindings prefix group at :261, outside identity.verified). Controller app/Http/Controllers/Api/Pairs/Debts/ListPairDebtsController.php:13-33. Action app/Domain/Debts/Actions/Pairs/ListPairDebtsAction.php:24-86. Live probe: GET dev /api/pairs/1/debts → 401 unauthenticated (present).\n\nPARTIAL: same two divergences as the group list — unpaginated (ListScopeDebtsCoreAction.php:19-23 has no limit) and no `pagination` key, so `page`/`per_page` do nothing. Additionally `split_type` is absent from the payload while the group list sends it.


### B13 · `GET /reports/reasons`

**Severity** low · **Auth tier** `phone-only-ok`

_Why that tier:_ Correct as deployed. This is one of the five App Store guideline 1.2 safety controls; the backend's own comment (routes/api.php:176-187) is the right justification and should not be weakened: a phone-only session already receives push carrying user-authored text, so it can be harassed before it can verify, and an App Review tester has no Uzbek passport and cannot pass a MyID liveness check. Gating this route was part of what got build 47 rejected.

**Called by (iOS):** Core/ModerationStore.swift:242 `let response: APIResponse<ReportReasonsPayload> = try await apiClient.request(.reportReasons)` in `loadReportReasonsIfNeeded()` (:239-249). Screen: Features/Moderation/ReportContentSheet.swift:211 `.task { await moderation.loadReportReasonsIfNeeded() }`, consumed at :277 (the reason picker), :402 (`requiresDetails`) and :444 (the SLA line in the confirmation). Path at Core/APIEndpoints.swift:491 (case :286).

#### Request

No body, no query parameters (no case in `queryItems` → `default: []`). Method GET (client default). Standing headers as above; the server localizes `label` off `Accept-Language`.

#### Response

200, `{"data": {...}}` — decoded through `APIResponse<ReportReasonsPayload>` (Models/APIResponse.swift:4-6, payload at Models/Moderation.swift:105-160):
```
{
  "data": {
    "reasons": [ {"value":"spam","key":"SPAM","label":"Spam or unwanted content"}, ... ],
    "reportable_types": [ {"value":"debt","key":"DEBT","label":"Debt"}, ... ],
    "details_required_for": ["other"],
    "review_sla_hours": 24
  }
}
```
- `reasons[]`: `{value: string REQUIRED, key: string|null, label: string|null}` (Models/Moderation.swift:46-63). Seven values today: `spam`, `harassment`, `hate_speech`, `sexual_content`, `violence`, `fraud`, `other`. A value iOS does not know still RENDERS, from the server's `label`; known values render the in-app translation instead, because `X-Locale` recognises only uz/ru/en and a Russian reader must not get an English label (:29-42).
- `reportable_types[]`: same row shape.
- `details_required_for`: array of reason values whose `details` field is mandatory. The sheet drives the required-ness of the free-text box off THIS, never off a literal (:110-113, ReportContentSheet.swift:402).
- `review_sla_hours`: int|null, printed in the confirmation (ReportContentSheet.swift:444).
Every field is decoded with `try?`/`decodeIfPresent` and defaults to empty (:118-125), so a partial payload degrades rather than fails. If `reasons` comes back EMPTY the client silently substitutes its 7-reason compile-time fallback (ModerationStore.swift:243, Models/Moderation.swift:152-160) — so an empty list is indistinguishable from an outage and will NOT produce an empty picker.

#### Errors

401 `unauthenticated`; 500 `server_error`. Any failure is swallowed and the offline fallback picker is used (ModerationStore.swift:245-248) — the user can still file the report and the server revalidates `reason`.

#### What to build

Add `case MESSAGE = 'message'` to `ReportableTypeEnum` (with `label()` "Message" and `textFields()` `['body']`) so the picker's type list agrees with what the pair thread actually submits.

_Backend state today:_ routes/api.php:188-189 `Route::get('/reports/reasons', ListReportReasonsController::class)`, inside `auth:sanctum`+`account.active` and OUTSIDE `identity.verified` — correct. Controller app/Http/Controllers/Api/Moderation/ListReportReasonsController.php:14-24. Row shape from `EnumHelpers::toArray()` (app/Domain/Shared/Enums/EnumHelpers.php:23-33 → `{value, key, label}`). Reasons: app/Domain/Moderation/Enums/ContentReportReasonEnum.php:13-19. Types: app/Domain/Moderation/Enums/ReportableTypeEnum.php:26-31. PARTIAL only because `reportable_types` omits `message` — see `POST /reports`.


### B14 · `GET /groups/{group}/expenses`

**Severity** low · **Auth tier** `phone-only-ok`

_Why that tier:_ Reading expenses you are already a party to is not a money-moving act. routes/api.php:201-216 states the policy explicitly: reads sit OUTSIDE `identity.verified` so a phone-only session is not shown a blank wall, and the route is already scoped by group membership (ListGroupExpensesAction.php:27-35 throws 403 group.not_member). Moving it inside the gate would make the whole group tab dead for a pre-MyID user and for an App Review tester who cannot pass a liveness check.

**Called by (iOS):** Features/Expenses/ExpensesViewModel.swift:62-70 (fetchAllExpenses → listEndpoint, ExpensesViewModel.swift:475-482) — drives the group Expenses list and every ExpenseDetailView refresh (ExpensesViewModel.swift:107, 190). Features/Groups/GroupDetailViewModel.swift:504-513 (fetchAllGroupExpenses) — the group chat/timeline. Method omitted at both call sites; APIClient.request default is GET (Core/APIClient.swift:83-90).

#### Request

No body. Query string: iOS appends `page` (Int ≥1) and `per_page` (Int ≥1) via APIEndpoints.swift:694-695 → paginationQueryItems, with pageSize=40 / maxPages=20 (ExpensesViewModel.swift:35-36, GroupDetailViewModel pageSize). Both parameters are currently READ BY NOBODY server-side. Standing headers on every request (Core/APIClient.swift:231-245): Content-Type/Accept application/json, Accept-Language (q-weighted, e.g. `uz, ru;q=0.8, en;q=0.5`), X-Locale (uz|ru|en), X-Device-ID, X-App-Version, X-App-Build, X-Platform, X-OS-Version, X-Correlation-ID (`corr_ios_<uuid>`), Authorization: Bearer <sanctum token>. No Idempotency-Key (grep of Features/ shows zero expense route sends one).

#### Response

200 `{"data": [Expense, …]}`. iOS decodes ExpenseListResponse (Models/ExpenseBundle.swift:527-536) via FlexibleListPayload (Models/APIResponse.swift:61-102), which also accepts a top-level `pagination` object or flat `current_page`/`per_page`/`last_page`/`total`/`from`/`to`/`has_more_pages` keys — none are sent today. Each Expense row (decoder Models/ExpenseBundle.swift:97-186; producer ListGroupExpensesAction.php:72-93):
  id int REQUIRED (decode throws without it)
  scope_type int (1=GROUP,2=PAIR) nullable/lenient
  scope_id int (falls back to `group_id`, then 0)
  creator_id int (→0 if absent)
  paid_by_user_id int|null
  title string (→"" if absent)
  note string|null
  period string|null
  due_date string|null — DATE ONLY `YYYY-MM-DD` (due_date?->toDateString())
  legalization_requested bool (tolerant: also accepts 0/1 or "true")
  overdue object|null (OverdueBucket::fromDueDate)
  currency_code string ("UZS"|"USD"|…, normalised client-side)
  status int — RecordStatusEnum 1 DRAFT / 2 ACTIVE / 3 SETTLED / 4 CLOSED / 5 PARTIALLY_ACCEPTED / 6 APPROVAL_PENDING / 7 REJECTED. Unknown value → nil (costs the pill only), absent → .draft
  split_type int 1=EQUAL 2=CUSTOM, same leniency
  planned_amount MONEY: a MAJOR-UNIT DECIMAL STRING, always 2dp — `Money::fromMinor()` ("600000.00"). NOT amount_minor. iOS decodeMinorUnits (Core/Extensions.swift:620-650) parses the string to storage minor units (major×100). A bare JSON number is off-contract and is read as MAJOR units.
  total_paid MONEY string (same form) — must come from the allocation ledger (ExpensePaidTotals::forExpenseIds), never the cached expenses.total_paid column
  finalized_at / settled_at / created_at ISO-8601 string|null
  masked_fields string[] and content_hidden bool — stamped by BlockedContentPresenter::maskPayload over ['title','note','period'] (ListGroupExpensesAction.php:93). content_hidden must be true iff masked_fields is non-empty.
LIST rows deliberately omit `participants`, `obligations`, `remaining_amount`, `rejected_amount`, `absorbed_by_user_id`, `acceptance_document` — iOS treats their absence as "unknown", not "empty" (ExpensesViewModel.swift:25-31 hasLoadedExpenseDetails).

#### Errors

401 `unauthenticated` (bootstrap/app.php AuthenticationException handler). 403 `group.not_member` → error_code_no_access (ErrorMessageResolver.swift:393-396). 404 `resource_not_found` when {group} does not bind. 403 `forbidden` from GroupPolicy::view. 500 → generic. iOS never special-cases anything else here.

#### What to build

What differs: the route accepts `page`/`per_page` and ignores them, returns EVERY expense in the group in one array (`->latest('id')->get()`, no limit), and emits no `pagination` node. Consequence today: PaginationSupport.resolveHasMore (Core/PaginationSupport.swift:37-51) reads "came back full" (≥40 rows) as "there is more", so a group with ≥40 expenses costs a second, byte-identical GET whose rows are then thrown away by appendUnique. It is not a correctness bug, it is a doubled query on the biggest groups, and it becomes an unbounded payload as groups age. Fix EITHER of two ways, not both: (a) implement real page/per_page and return alongside `data` a `pagination` object `{current_page:int, per_page:int, last_page:int, total:int|null, from:int|null, to:int|null, has_more_pages:bool}` — iOS already decodes exactly this (Models/APIPagination.swift:3-20) and will then stop after the last page; or (b) keep it unpaginated and say so in the spec, in which case iOS should call it once like the pair twin already does (PairDetailViewModel.swift:571-586 documents this decision). Do NOT invent keyset `before_id`/`limit` here: this route is page-based on the client and the keyset style belongs to the newer /me/* routes.

_Backend state today:_ routes/api.php:243-244 → ListGroupExpensesController (app/Http/Controllers/Api/Groups/Expenses/ListGroupExpensesController.php:15-26) → ListGroupExpensesAction.php:25-95. Mounted inside `auth:sanctum`+`account.active` (routes/api.php:127) and OUTSIDE `identity.verified` (which opens at routes/api.php:291) — tier matches. Live on dev AND prod (unauthenticated GET returns 401 on both, not 404).


### B15 · `GET /groups/{group}/expense-bundles`

**Severity** low · **Auth tier** `phone-only-ok`

_Why that tier:_ Mounted with the group reads (routes/api.php:250-251, outside the gate opened at :291) and already scoped by active membership (ListGroupExpenseBundlesAction.php:29-41). A bundle is a grouping of records the reader is already party to.

**Called by (iOS):** Features/Bundles/BundlesViewModel.swift:40 (fetchBundles — no page params). Features/Groups/GroupDetailViewModel.swift:528-534 (fetchAllGroupBundles — driven through PaginationSupport.collectAllPages WITHOUT passing pagination back, so hasMore is decided purely by "came back full").

#### Request

No body. iOS may append `page`/`per_page` (APIEndpoints.swift:698-699); both are ignored. Standing headers only.

#### Response

200 `{"data": [ExpenseBundle, …]}` — ListGroupExpenseBundlesAction.php:49-61, ordered by created_at ASC. iOS decodes BundleListResponse (Models/ExpenseBundle.swift:763-765), a plain `{data:[…]}` with no pagination support at all. Each row (decoder Models/ExpenseBundle.swift:578-609):
  id int REQUIRED, group_id int REQUIRED, creator_id int REQUIRED, title string REQUIRED,
  note string|null,
  status int REQUIRED — ExpenseBundleStatusEnum 1 DRAFT / 2 ACTIVE / 3 SETTLED. iOS calls 2 "finalized" (BundleStatus, Models/ExpenseBundle.swift:685-715) and ALSO accepts the strings "DRAFT"/"ACTIVE"/"FINALIZED"/"SETTLED". An unknown value THROWS and kills the whole row — this is the one non-lenient enum in the bundle model.
  finalized_at / settled_at ISO-8601|null,
  created_at ISO-8601 REQUIRED (non-optional in Swift — a null here fails the decode),
  masked_fields[] + content_hidden — over ['title','note'] against the BUNDLE's creator_id (:59).
List rows carry no `expenses` and no `summary`; both are optional in the model.

#### Errors

403 `group.not_member` (ListGroupExpenseBundlesAction.php:35-41). 403 `forbidden` (GroupPolicy::view). 404 `resource_not_found`. 401 `unauthenticated`.

#### What to build

Same pagination mismatch as the group expense index, with one extra wrinkle: GroupDetailViewModel.swift:533 constructs `PaginationSupport.Page(items:)` WITHOUT a pagination value even if the server sent one, so this route can only ever be driven by the "came back full → ask again" heuristic — a group with ≥40 bundles costs a duplicate GET whose rows are discarded. Two acceptable fixes, and the spec must pick one: (a) add real `page`/`per_page` plus a `pagination` object — but note BundleListResponse (Models/ExpenseBundle.swift:763-765) does NOT decode a pagination node, so the iOS side would need a change too; or (b) declare it permanently unpaginated, which is the cheaper and more honest option given a group has few bundles. Also hard-guarantee `created_at` and `status` are never null: both are non-optional in the Swift model and a null takes the entire bundle list down.

_Backend state today:_ routes/api.php:250-251 → ListGroupExpenseBundlesController.php:15-27 → ListGroupExpenseBundlesAction.php:27-62. Live on dev and prod (401 on both).

---

# Appendix A — Complete inventory (121 endpoints)

Every endpoint the iOS client can call, with its state on `origin/dev` today. `exists` means the route is registered and the contract matches; it does **not** mean it has been re-tested against build 51.

| Method | Path | State | Priority | Auth tier |
|---|---|---|---|---|
| `GET` | `/agreements` | ✅ exists | — | phone-only-ok |
| `POST` | `/attachments` | ❌ missing | high | phone-only-ok |
| `DELETE` | `/attachments/{id}` | ❌ missing | medium | phone-only-ok |
| `GET` | `/attachments/{id}` | ❌ missing | high | phone-only-ok |
| `GET` | `/attachments?attachable_type={string}&attachable_id={int}` | ❌ missing | high | phone-only-ok |
| `POST` | `/auth/myid/session` | ✅ exists | — | phone-only-ok |
| `POST` | `/auth/myid/verifications/{verification}/complete` | ⚠️ partial | high | phone-only-ok |
| `POST` | `/auth/request-otp` | ✅ exists | — | public |
| `POST` | `/auth/verify-otp` | ✅ exists | — | public |
| `POST` | `/cash-handovers/{cashHandover}/confirm-receipt` | ✅ exists | — | identity-verified |
| `POST` | `/cash-handovers/{cashHandover}/dispute` | ✅ exists | — | identity-verified |
| `POST` | `/cash-handovers/{cashHandover}/withdraw` | ✅ exists | — | identity-verified |
| `POST` | `/cash-payment-requests/{cashPaymentRequest}/cancel` | ✅ exists | — | identity-verified |
| `POST` | `/cash-payment-requests/{cashPaymentRequest}/confirm` | ✅ exists | — | identity-verified |
| `POST` | `/cash-payment-requests/{cashPaymentRequest}/dispute` | ✅ exists | — | identity-verified |
| `GET` | `/contacts` | ✅ exists | — | phone-only-ok |
| `POST` | `/contacts/invite` | ⚠️ partial | medium | identity-verified |
| `POST` | `/contacts/sync` | ✅ exists | — | phone-only-ok |
| `POST` | `/debts/{debt}/remind` | ❌ missing | medium | identity-verified |
| `POST` | `/debts/{debt}/void-confirm` | ❌ missing | high | identity-verified |
| `POST` | `/debts/{debt}/void-decline` | ❌ missing | high | identity-verified |
| `POST` | `/debts/{debt}/void-request` | ❌ missing | high | identity-verified |
| `GET` | `/enums` | ✅ exists | — | phone-only-ok |
| `POST` | `/groups` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}` | ✅ exists | — | phone-only-ok |
| `PATCH` | `/groups/{group}` | ❌ missing | high | phone-only-ok |
| `POST` | `/groups/{group}/archive` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/debts` | ⚠️ partial | medium | phone-only-ok |
| `POST` | `/groups/{group}/debts` | ✅ exists | — | identity-verified |
| `DELETE` | `/groups/{group}/debts/{debt}` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/debts/{debt}` | ✅ exists | — | phone-only-ok |
| `POST` | `/groups/{group}/debts/{debt}/close` | ✅ exists | — | identity-verified |
| `POST` | `/groups/{group}/debts/{debt}/finalize` | ✅ exists | — | identity-verified |
| `POST` | `/groups/{group}/debts/{debt}/participant-decision` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/expense-bundles` | ⚠️ partial | low | phone-only-ok |
| `POST` | `/groups/{group}/expense-bundles` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/expense-bundles/{bundle}` | ✅ exists | — | phone-only-ok |
| `POST` | `/groups/{group}/expense-bundles/{bundle}/finalize` | ✅ exists | — | identity-verified |
| `POST` | `/groups/{group}/expense-bundles/{bundle}/items` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/expense-bundles/{bundle}/obligations` | ⚠️ partial | medium | phone-only-ok |
| `GET` | `/groups/{group}/expenses` | ⚠️ partial | low | phone-only-ok |
| `POST` | `/groups/{group}/expenses` | ✅ exists | — | identity-verified |
| `POST` | `/groups/{group}/expenses/review` | ✅ exists | — | identity-verified |
| `DELETE` | `/groups/{group}/expenses/{expense}` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/expenses/{expense}` | ✅ exists | — | phone-only-ok |
| `POST` | `/groups/{group}/expenses/{expense}/close` | ✅ exists | — | identity-verified |
| `POST` | `/groups/{group}/expenses/{expense}/finalize` | ⚠️ partial | medium | identity-verified |
| `POST` | `/groups/{group}/expenses/{expense}/participant-decision` | ✅ exists | — | identity-verified |
| `GET` | `/groups/{group}/expenses/{expense}/payments` | ✅ exists | — | phone-only-ok |
| `POST` | `/groups/{group}/leave` | ⚠️ partial | medium | phone-only-ok |
| `GET` | `/groups/{group}/members` | ✅ exists | — | phone-only-ok |
| `POST` | `/groups/{group}/members` | ✅ exists | — | identity-verified |
| `DELETE` | `/groups/{group}/members/{user}` | ❌ missing | high | phone-only-ok |
| `GET` | `/groups?page=<n>&per_page=<n>` | ✅ exists | — | phone-only-ok |
| `POST` | `/invites/accept` | ⚠️ partial | medium | unknown |
| `POST` | `/legal/acceptances` | ✅ exists | — | phone-only-ok |
| `GET` | `/legal/required?context=auth` | ⚠️ partial | medium | public |
| `GET` | `/loan-requests/{borrowRequest}/agreements` | ✅ exists | — | phone-only-ok |
| `POST` | `/loan-requests/{borrowRequest}/cancel` | ✅ exists | — | identity-verified |
| `POST` | `/loan-requests/{borrowRequest}/decline` | ✅ exists | — | identity-verified |
| `POST` | `/loan-requests/{borrowRequest}/handover` | ✅ exists | — | identity-verified |
| `POST` | `/logout` | ✅ exists | — | phone-only-ok |
| `DELETE` | `/me` | ✅ exists | — | phone-only-ok |
| `GET` | `/me` | ✅ exists | — | phone-only-ok |
| `GET` | `/me/balances` | ⚠️ partial | blocker | phone-only-ok |
| `GET` | `/me/blocks` | ✅ exists | — | phone-only-ok |
| `POST` | `/me/blocks` | ✅ exists | — | phone-only-ok |
| `DELETE` | `/me/blocks/{user}` | ✅ exists | — | phone-only-ok |
| `GET` | `/me/cash-payment-requests?page={int}&per_page={int}` | ✅ exists | — | phone-only-ok |
| `POST` | `/me/devices/register` | ✅ exists | — | phone-only-ok |
| `POST` | `/me/devices/unregister` | ✅ exists | — | phone-only-ok |
| `POST` | `/me/ledger-entries` | ❌ missing | blocker | phone-only-ok |
| `PATCH` | `/me/ledger-entries/{id}` | ❌ missing | blocker | phone-only-ok |
| `POST` | `/me/ledger-entries/{id}/settle` | ❌ missing | blocker | phone-only-ok |
| `POST` | `/me/ledger-entries/{id}/void` | ❌ missing | blocker | phone-only-ok |
| `GET` | `/me/ledger-entries?status={csv-of-ints}&limit={int}&before_id={int}` | ❌ missing | blocker | phone-only-ok |
| `PUT` | `/me/name` | ✅ exists | — | identity-verified |
| `GET` | `/me/receipts?limit={int}&before_id={int}` | ❌ missing | high | identity-verified |
| `POST` | `/obligations/{obligation}/forgive` | ✅ exists | — | identity-verified |
| `GET` | `/pairs` | ⚠️ partial | medium | phone-only-ok |
| `POST` | `/pairs/with/{user}` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}` | ✅ exists | — | phone-only-ok |
| `GET` | `/pairs/{pair}/borrow-requests` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/borrow-requests` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/borrow-requests/{borrowRequest}` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/cash-loan-records` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/cash-loan-records/review` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/debts` | ⚠️ partial | medium | phone-only-ok |
| `POST` | `/pairs/{pair}/debts` | ✅ exists | — | identity-verified |
| `DELETE` | `/pairs/{pair}/debts/{debt}` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/debts/{debt}` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/debts/{debt}/close` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/debts/{debt}/finalize` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/debts/{debt}/participant-decision` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/due` | ✅ exists | — | phone-only-ok |
| `GET` | `/pairs/{pair}/expenses` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/expenses` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/expenses/review` | ✅ exists | — | identity-verified |
| `DELETE` | `/pairs/{pair}/expenses/{expense}` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/expenses/{expense}` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/expenses/{expense}/close` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/expenses/{expense}/finalize` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/expenses/{expense}/participant-decision` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/expenses/{expense}/payments` | ✅ exists | — | phone-only-ok |
| `GET` | `/pairs/{pair}/history` | ✅ exists | — | phone-only-ok |
| `GET` | `/pairs/{pair}/messages` | ❌ missing | blocker | phone-only-ok |
| `POST` | `/pairs/{pair}/messages` | ❌ missing | blocker | identity-verified |
| `GET` | `/pairs/{pair}/obligation-consolidations` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/obligation-consolidations` | ✅ exists | — | identity-verified |
| `POST` | `/pairs/{pair}/obligation-consolidations/preview` | ✅ exists | — | identity-verified |
| `GET` | `/pairs/{pair}/obligation-consolidations/{proposal}` | ✅ exists | — | phone-only-ok |
| `POST` | `/pairs/{pair}/obligation-consolidations/{proposal}/decision` | ✅ exists | — | identity-verified |
| `POST` | `/pay` | ✅ exists | — | identity-verified |
| `POST` | `/pay/preview` | ✅ exists | — | identity-verified |
| `POST` | `/receipts` | ❌ missing | high | identity-verified |
| `POST` | `/receipts/preview` | ❌ missing | medium | identity-verified |
| `POST` | `/receipts/{id}/confirm` | ❌ missing | high | identity-verified |
| `POST` | `/receipts/{id}/dispute` | ❌ missing | high | identity-verified |
| `POST` | `/reports` | ⚠️ partial | blocker | phone-only-ok |
| `GET` | `/reports/reasons` | ⚠️ partial | low | phone-only-ok |
| `GET` | `/users?search=<term>&page=<n>&per_page=<n>` | ✅ exists | — | identity-verified |
---

# Appendix B — Cross-cutting notes per domain


## social-graph (contacts · invites · directory search · moderation/reports/blocks · groups + membership)

## Cross-cutting facts a backend dev needs before reading the rows

**HTTP method defaults (verified, not assumed).** `APIClient.request<T>` defaults to `method: "GET"` (Core/APIClient.swift:85 and :100); `requestVoid` defaults to `method: "POST"` (:114 and :128); `requestData` defaults to `"GET"` (:194 and :204). So `apiClient.request(.contacts)` is a GET and `apiClient.requestVoid(.leaveGroup(...))` would be a POST even without the explicit `method:` the call site passes.

**Standing headers on every request in this domain** (Core/APIClient.swift:232-267 + Core/APIClientHeaders.swift:88-100): `Content-Type: application/json`, `Accept: application/json`, `Accept-Language` (q-weighted from the in-app switcher, e.g. `uz, ru;q=0.8, en;q=0.5`), `Authorization: Bearer <token>` when a session exists, `X-Locale` (uz|ru|en), `X-Platform: ios`, `X-Device-ID`, `X-App-Version`, `X-App-Build`, `X-OS-Version`, `X-Correlation-ID` (`corr_ios_<lowercased uuid>`, minted client-side so a timeout still has an id in the backend log).

**No route in this domain takes an `Idempotency-Key`.** I grepped every header injection site in the app (`APIClientHeaders.idempotencyKey`): only ledger, receipts, attachments, pair messages, cash-loan and pay use it. Two consequences: `POST /me/blocks` must be idempotent by CONSTRUCTION (it already is — BlockUserAction.php:54-74), and `POST /groups` is not (a double-tapped Create makes two groups today).

**Three different envelopes are in play and they are not interchangeable.**
- `{"data": …}` — `/reports/reasons`, `POST /reports`, `POST /me/blocks`, `DELETE /me/blocks/{user}`, `POST /groups`, `GET /groups/{group}`, `GET /groups/{group}/members`, `POST /groups/{group}/members`, `POST /groups/{group}/archive`.
- `{"data": [...], "total": n}` — `GET /contacts`, `GET /me/blocks`, `GET /users` (which adds a `meta` object iOS ignores). Note `UserListResponse.total` is NON-OPTIONAL in Swift (Models/User.swift:993-996) while `ContactListResponse.total` is optional — dropping `total` from `/users` is a hard decode failure, dropping it from `/contacts` is not.
- `{"data": [...], "pagination": {...}}` — `GET /groups` only, via `PaginatorResponse::format` (app/Domain/Shared/Support/PaginatorResponse.php:25-39). The pagination keys live INSIDE the nested object; iOS reads `has_more_pages` from there to stop its page loop and will fall back to guessing from page size if it is absent.
- BARE, no envelope — `POST /contacts/sync` (`{"status":"ok"}`), `POST /contacts/invite` (`{"invite_link": …}`), `POST /invites/accept` (`{"status":"ok","inviter_id":…}`), `POST /groups/{group}/leave` (`{"message": …}`). Adding a `data` wrapper to `/contacts/invite` would BREAK the client (`InviteResponse.inviteLink` is non-optional at the top level, Features/ContactsViewModel.swift:113-119); `/invites/accept` tolerates both because it is hand-parsed (:400-407).

**Pagination style.** This domain is entirely PAGE-based or unpaginated. Only `GET /groups` (`page` + `per_page`, max 100) and `GET /users` (`page` + `per_page`, max 50) paginate. The newer keyset style (`before_id` + `limit` → `{items, has_more, total_count}`) appears NOWHERE in the social graph — `/contacts`, `/me/blocks`, and `/groups/{group}/members` all return the complete set in one response, and the client has no cursor for any of them. Do not retrofit keyset pagination onto these three without a client change: the decoders read `data`, not `items`.

**Money crosses the wire as a major-unit decimal STRING**, never an integer, on the one route in this domain that carries money — `GET /groups/{group}`'s `current_user_obligations.owes` / `.takes` / `.*_by_currency` (`Money::fromMinor`, app/Domain/Shared/Support/Money.php:71-81 → `"150000.00"`). iOS converts back to minor units at decode (Core/Extensions.swift:620-658) and treats a bare JSON number as MAJOR units, so an integer `50000` would be read as 50 000.00, not 500.00. There is no `amount_minor` anywhere in the social graph.

**Enum wire values** (backend ints, all matching iOS exactly): group status 1=ACTIVE 2=ARCHIVED (GroupStatusEnum.php:13-14 ↔ Models/Enums.swift:106-108); member role 1=OWNER 2=ADMIN 3=MEMBER (GroupMemberRoleEnum.php:11-13 ↔ :142-145); member status 1=INVITED 2=ACTIVE 3=LEFT 4=REMOVED (GroupMemberStatusEnum.php:11-14 ↔ :183-187). iOS also accepts the uppercase NAME strings for all three. Leniency rule worth honouring: an UNKNOWN member `status` decodes to nil (not "active") on purpose, because an unknown status rendered as active would admit a member to expense/debt participant pickers (Models/Group.swift:286-292); an ABSENT key still defaults to active.

**Error envelope.** Every refusal is `{"message": <English prose>, "code": <stable machine key>}` at the status the exception carries (bootstrap/app.php:64-210). iOS localizes ONLY off `code` (Core/ErrorMessageResolver.swift:248-805) and never off `message`; it keys the recovery affordance (Retry / no-Retry / countdown) off the HTTP STATUS (Core/APIClient.swift:1280-1290: 401→reauth, 403→not-allowed, 404→refresh, 409→refetch, 422→field error, 429→countdown). Two consequences for this domain: (a) a validation refusal must be `422 validation_error` with `errors.<field>[]` — the content-filter rejection in particular has NO top-level code and is read as `errors.title[0] == "moderation.objectionable_content"` (:836-845), so a two-field form can name the offending field; (b) any 429 must carry `retry_after` in the body AND the `Retry-After` header, which the route limiter does (AppServiceProvider.php:84-91) but the per-user report cap does NOT (see the `POST /reports` row).

**The identity.verified line, restated as a policy.** Currently INSIDE the gate: `/contacts`, `/contacts/sync`, `/contacts/invite`, `/users`, `POST /groups`, `POST /groups/{group}/leave`, `POST /groups/{group}/archive`, `POST /groups/{group}/members`. Currently OUTSIDE: `/reports/reasons`, `POST /reports`, all three `/me/blocks` routes, `GET /groups`, `GET /groups/{group}`, `GET /groups/{group}/members`. Fully unauthenticated: `POST /invites/accept`. My recommendation moves FOUR routes out of the gate — `/contacts`, `/contacts/sync`, `POST /groups/{group}/leave`, and (when built) `PATCH /groups/{group}` + `DELETE /groups/{group}/members/{user}` — and moves `POST /invites/accept` IN as far as `auth:sanctum`. The concrete live bug: onboarding step 6 of 6 (Features/Auth/Step4ContactsSyncView.swift:32, :245, :259) calls both contacts routes with no identity check of its own, and step 4 offers a documented MyID skip (Features/Auth/AuthViews.swift:69), so a MyID-skipping user's last onboarding screen answers 403 `identity.verification_required` on both the load and the primary button.

**Two group-manage routes do not exist and the client already knows it.** `PATCH /groups/{group}` and `DELETE /groups/{group}/members/{user}` are gated behind a client constant `GroupDetailViewModel.manageRoutesAreDeployed = false` (Features/Groups/GroupDetailViewModel.swift:46) so the rename field and the roster's remove control do not render at all. That constant must be flipped to `true` in the same release that ships the routes; until then the endpoints can be deployed safely with no client impact. Note the rename body key is **`name`**, not `title` (:207) — this disagrees with `POST /groups`, and the handoff spec sides with the client (DesignReviews/2026-08-12-backend-implementation-spec.md:342).

**The report pipeline has a hole on the one surface App Review cares most about.** `ReportableTypeEnum` (app/Domain/Moderation/Enums/ReportableTypeEnum.php:26-31) has six cases; iOS has seven (Models/Moderation.swift:67-90) and sends the seventh, `message`, from the pair chat (Features/Pairs/PairChatView.swift:296). Every attempt to report a chat message is therefore a `422 validation_error` with no machine code — the reporting control exists, opens, accepts text, and then fails. Both `ReportableTypeEnum::modelClass()` / `textFields()` and `ResolveReportableAction::reporterCanSee()` / `authorId()` are exhaustive PHP `match` expressions, so adding the case is a compile-time-guided change with no silent gaps.

**Invites are a two-route stub, not a feature.** `POST /contacts/invite` mints a 32-character token and throws it away (InviteContactAction.php:33-35); `POST /invites/accept` validates only that the string is ≥16 characters and returns `inviter_id: null` unconditionally (AcceptInviteAction.php:14-36); no `contact_invites` migration exists anywhere in origin/dev. The client is honest about it — it renders a distinct `.notLinkedYet` state rather than claiming success (Features/ContactsViewModel.swift:135-143) — but the whole invite funnel currently links nobody. The two implementation-notes blocks in those rows together describe the minimum table and behaviour.

**One dependency worth flagging across domains:** the ContactLink an accepted invite would create is deleted by the acceptor's very next `POST /contacts/sync` if the inviter's number is not in their phonebook (SyncContactsAction.php:30-33). Whoever builds invites must decide whether ContactLink needs a `source` column that sync leaves alone.

**On `/me/ledger-entries` (not my domain, but I verified the premise):** `curl -H 'Accept: application/json' https://dev.qarz-qurs.uz/api/me/ledger-entries` → `404 {"message":"Resource not found.","code":"resource_not_found"}`, and identically on prod — while every social-graph GET I probed on both hosts returned `401 unauthenticated`, which is the signature of a route that exists behind `auth:sanctum`. So the 404 is a genuinely missing route, not an auth artefact, exactly as the task states. That endpoint belongs to another agent's domain, so I have not written its contract; I flag only the fact that my probe corroborates it on BOTH environments.

_Coverage:_ **How I enumerated.** I did not work from the assigned list. I read `Core/APIEndpoints.swift` in full (751 lines) and took the `var string: String` switch at :449-567 as the authoritative path list, then selected every case whose path falls in the social graph: `.contacts` (:485), `.syncContacts` (:486), `.inviteContact` (:487), `.acceptInvite` (:490), `.users` (:484), `.reportReasons` (:491), `.reports` (:492), `.blocks`/`.createBlock` (:493), `.deleteBlock` (:494), `.groups` (:495), `.group` (:496), `.updateGroup` (:472), `.groupMembers` (:497), `.addGroupMembers` (:498), `.removeGroupMember` (:473), `.leaveGroup` (:499), `.archiveGroup` (:500). That is 17 cases collapsing to 19 method+path pairs, because `/me/blocks` carries GET and POST on one case, `/groups` carries GET and POST on one case, and `/groups/{id}/members` carries GET and POST on two cases pointing at the same URI. All 19 are reported.

**Beyond the assigned list I added** `PATCH /groups/{id}` (from `.updateGroup`, which the brief listed only as "show/update"), `DELETE /groups/{id}/members/{id}` (from `.removeGroupMember`), and the GET/POST split on `/me/blocks` and `/groups` — the brief's phrasing would have let a reader miss the create verbs.

**Call-site sweep.** I grepped the whole iOS tree for every one of those enum cases (`grep -rn --include="*.swift" -E "\.(contacts|syncContacts|inviteContact|acceptInvite|users\(|reportReasons|reports|blocks|createBlock|deleteBlock|groups\(|group\(|groupMembers|addGroupMembers|leaveGroup|archiveGroup|updateGroup|removeGroupMember)"`) and then traced each hit to the view model method and from there to the screens that call it, so every `ios_callers` field carries file:line receipts on both the network call and at least one UI entry point. Test files and `DebugUIStateCatalog.swift` fixtures were excluded deliberately.

**Backend side.** I read `routes/api.php` from `wepay origin/dev` @ `fe3e05a` in full (472 lines) via `git show`, never checking anything out, plus `routes/web.php` and `routes/admin.php` to be sure no group-manage route hides there. For each existing route I read the controller, the domain action, the relevant enums, the policy, the migration, and `bootstrap/app.php` for the error envelope. For the two MISSING routes I proved absence three ways: no matching `Route::` line in any of the three route files, no controller class in `git ls-tree -r origin/dev --name-only`, and no `Route::patch` anywhere in the API routes at all.

**Live verification.** Safe unauthenticated GETs only (no POST/PATCH/DELETE, nothing that could create data) against both `https://dev.qarz-qurs.uz/api` and `https://qarz-qurs.uz/api`: `/reports/reasons`, `/me/blocks`, `/contacts`, `/users?search=abc`, `/groups`, `/groups/1`, `/groups/1/members` all returned `401 unauthenticated` on both hosts, confirming the routes are deployed on prod as well as dev; `/me/ledger-entries` returned `404 resource_not_found` on both, corroborating the task's premise.

**Where I am uncertain, and said so in the rows rather than guessing.** (1) The correct auth tier for `POST /invites/accept` is marked `unknown` — iOS always calls it authenticated, the server mounts it publicly, and choosing between "public so a fresh install can accept before signing in" and "authenticated so the server learns who accepted" is a product decision I cannot read off the code. (2) I could not exercise any authenticated response body, so every response shape is derived from the controller's literal array plus the Swift `Decodable`, not from an observed payload — where the two could differ (e.g. whether `GET /groups` list rows carry balances) I stated what the controller emits and what the client does about it. (3) I did not verify that prod's older deploy matches `origin/dev` for these controllers; the 401/404 probe proves route EXISTENCE on prod, not payload identity.


## pairs (the 1:1 money thread): /pairs, /pairs/with/{user}, /pairs/{pair}, /pairs/{pair}/due, /pairs/{pair}/history, /pairs/{pair}/messages, /pairs/{pair}/borrow-requests(+/{id}), /pairs/{pair}/obligation-consolidations(+/preview, /{id}, /{id}/decision)

**Coverage verdict for this domain: 13 of 15 endpoints EXIST on `origin/dev` (fe3e05a) and on prod, 1 is PARTIAL, and 2 are MISSING everywhere — both halves of `/pairs/{pair}/messages`.** The 404 the backend developer is complaining about (`/me/ledger-entries`) has an exact twin here.

---

**1. The two missing routes, and why they are the whole story for pairs.**
`GET|POST /pairs/{pair}/messages` exist in no routes file, no controller, no model and no migration on `origin/dev`, and 404 live on both dev and prod. iOS build 51 ships the full client half: a model (`Models/PairMessage.swift`), a view model (`Features/Pairs/PairMessagesModel.swift`), bubbles, a composer, optimistic sends with per-message idempotency keys, keyset load-older, report-per-bubble and blocked-composer copy. The client degrades honestly — a 404 on the list latches `isUnavailable` and the composer never renders (PairMessagesModel.swift:70-78, :113-125) — so nothing crashes, but the entire §9 chat-text feature is dead on arrival. The spec that was handed over does describe it (DesignReviews/2026-08-12-backend-implementation-spec.md:310-324); it was simply never built.

**2. Two cross-domain dependencies the messages work will hit.**
- `ReportableTypeEnum` (app/Domain/Moderation/Enums/ReportableTypeEnum.php:26-31) has no `message` case, while iOS sends `reportable_type: "message"` (Features/Pairs/PairChatView.swift:294-300, Models/Moderation.swift:75). Every message report is a 422 until that case is added — and messages-without-reporting is exactly the App Store 1.2 gap that got build 47 rejected.
- iOS routes realtime events by SUBSTRING (Core/RealtimeScopeObserver.swift:128-165). Any `entity_type` containing `pair`, `debt`, `expense`, `pay`, `payment`, `obligation` or `settlement` is diverted to a partial money refresh. Use `entity_type: "message"` for the message push, never `"pair_message"`.

**3. The money-encoding trap, which is domain-wide and will bite a new backend dev immediately.**
`KeyedDecodingContainer.decodeMinorUnits` (Core/Extensions.swift:620-651) prefers a **major-unit decimal string** (`"50000.00"`) and, when handed a bare JSON integer, reads it as MAJOR units too. Sending `50000` where `"50000.00"` was meant silently becomes 5 000 000 minor — a 100× overstatement with no error anywhere. Only keys explicitly suffixed `_minor` (`target_amount_minor`, `remaining_amount_minor`, `converted_amount_minor`, `original_amount_minor`) are read as raw integer minor units, via a separate flexible-int decoder. Existing pair responses already follow this (everything goes through `Money::fromMinor`); the rule matters for `/pairs` if the balance fields recommended below are added, and for any new route. Note the tension with spec §1.8: NEW contracts are supposed to be `amount_minor` integers — for pairs, the safe pattern is the one the consolidation payload already uses, which ships BOTH (`target_amount` string + `target_amount_minor` int).

**4. Envelope inventory for this domain — there is no single convention, and each is load-bearing.**
- `{data:[…], pagination:{…}}` — GET /pairs (offset pagination via `PaginatorResponse::format`).
- `{data:[…]}` with no pagination — GET borrow-requests, GET obligation-consolidations.
- `{data:{…}}` — GET /due, GET/POST borrow-request detail, all four consolidation writes/reads, and (required) POST /messages.
- `{pair:{…}}` — GET /pairs/{pair} and POST /pairs/with/{user}. The key is `pair`, not `data`.
- Four sibling keys, no envelope — GET /pairs/{pair}/history: `{pair, due, data, pagination}`.
- `{data, idempotent_replay}` — POST borrow-requests only.
- `{items, has_more, total_count}` — the §1.6 keyset shape that /messages must adopt.
Getting one of these wrong is a silent decode failure, not an error the user sees.

**5. Pagination is three different mechanisms in one domain.**
Offset (`page`/`per_page` → `pagination.has_more_pages`) on `/pairs`; an opaque base64url sort-key cursor (`cursor` → `pagination.next_cursor`/`has_more`/`total`) on `/history`; nothing at all on the two `data`-array lists; and keyset (`limit`/`before_id` → `has_more`/`total_count`) for `/messages`. Do not unify them under this spec — iOS is written against each individually (`PaginationSupport.collectAllPages` for /pairs, `historyPagination.nextCursor` for /history, one-shot fetches for the arrays).

**6. Auth-tier line, restated exactly.** Everything under `Route::middleware([EnsurePairMember, ScopePairBindings])->prefix('/pairs/{pair}')` at routes/api.php:261-287 is a READ and is phone-only OK; the identical-looking group at routes/api.php:377-424 sits inside `Route::middleware('identity.verified')` (opened at :291) and holds every write. `/pairs` (:258) is a read; `/pairs/with/{user}` (:369) is a write. The one route where the line is genuinely a judgement call is `/messages`, and it splits: GET phone-only (a harassed phone-only user must be able to read what to report — the same reasoning that ungated `/reports` and `/me/blocks` at routes/api.php:176-199), POST identity-verified (iOS already raises the MyID sheet on Send, PairChatView.swift:333).

**7. Two authorization mechanisms you get for free by mounting inside the existing groups.** `EnsurePairMember` runs `PairPolicy::view` and answers 403 `pair.not_member` (EnsurePairMember.php:53-59). `ScopePairBindings` is a hand-rolled `Route::scopeBindings()` — it 404s any nested `{debt}`/`{expense}`/`{borrowRequest}`/`{proposal}` belonging to a different pair, with a per-parameter code map (ScopePairBindings.php:48-55), and it **throws a LogicException by design** for a nested model it cannot relate to a pair (:118-123). Adding `/messages/{message}` without registering it there would be a 500, not a leak — fail-closed, but noisy.

**8. Error envelope, uniform across the whole API** (bootstrap/app.php:70-180): `{"message": <English, diagnostics only>, "code": <stable dot-namespaced machine code>}`, plus `errors: {field: [sentences]}` on 422 `validation_error` and `retry_after` on throttles. iOS localises off `code` ONLY and never displays `message` (Core/APIClient.swift:1246-1249). A refusal with no `code` reaches the user as a generic fallback sentence — the one such case in this domain is the self-pair 422 at GetOrCreatePairController.php:29-32. **Never answer 401 for a business refusal**: Core/APIClient.swift:400 treats any 401 as a dead session and signs the user out.

**9. Feature-flag semantics for consolidation.** `404 obligation_consolidation.disabled` (EnsureObligationConsolidationEnabledAction.php:22-26) is matched by CODE, not status, and latches the feature off for the iOS session (PairDetailViewModel.swift:1246-1249). It is a one-way veto downwards; only `/enums`' `features.obligation_consolidation.enabled` can turn it back on (`applyConsolidationCapability`, :1152-1155). If you ever change that code string, iOS reads a bare 404 as an ordinary missing resource and keeps the entry point visible.

**10. The notebook (`/me/ledger-entries`) — not in this domain, but the instruction asked.** It 404s on dev and prod (verified by curl just now, alongside the pairs probes). iOS build 51 runs it entirely on-device (`Features/Ledger/LocalLedgerNotebook.swift`) with rows carrying NEGATIVE ids. For the server implementation to be additive: never assume it is the only writer; accept a client-supplied stable local key on create (a UUID, unique per user) so an on-device row can be uploaded exactly once and re-uploads replay rather than duplicate; return the SERVER id in the create response so the client can rewrite its negative id in place; and make the list route tolerate ids the client has never seen. That work is another agent's domain — flagged here only because the sync-key requirement has to be designed into the create contract from day one, not retrofitted.

**11. Double-coverage note.** Four other `/pairs/{pair}/…` families appeared in my enumeration of Core/APIEndpoints.swift but belong to the obligations / cash-loan / payments domains: `/expenses*` (APIEndpoints.swift:527-534), `/debts*` (:535-541), `/cash-loan-records` + `/cash-loan-records/review` (:545-546), and the top-level cash-loan commands the borrow-request payload advertises (`/loan-requests/{id}/handover|decline|cancel|agreements`, `/cash-handovers/{id}/confirm-receipt|dispute|withdraw`, :547-553). All of them exist on `origin/dev` (routes/api.php:266-276, 379-415, 428-439, and `/agreements` at :150-152). I did not write full contracts for them; I verified only that none is missing, so no gap is hiding behind a domain boundary.

_Coverage:_ I enumerated the domain from the authoritative source rather than from the assignment list. Three passes:

(1) **Path list from `Core/APIEndpoints.swift`.** I grepped the `var string: String` switch (APIEndpoints.swift:449-568) for every case returning a path beginning `/pairs`, which yields APIEndpoints.swift:522-546 and :555-558 — 24 path-producing cases. Of these, the pairs-domain ones are: `.pairs` (:522), `.pair` (:523), `.pairWith` (:524), `.pairDue` (:525), `.pairHistory` (:526), `.pairMessages` (:477), `.sendPairMessage` (:478), `.listBorrowRequests` (:542), `.createBorrowRequest` (:543), `.borrowRequest` (:544), `.pairConsolidationPreview` (:555), `.pairConsolidations` (:556) — which is BOTH the GET list and the POST create, so it becomes two endpoints — `.pairConsolidation` (:557) and `.pairConsolidationDecision` (:558). That is 15 endpoints. The remaining `/pairs`-prefixed cases (`/expenses*`, `/debts*`, `/cash-loan-records*`) belong to other domains and are accounted for in domain_notes §11; I confirmed each has a live route so nothing falls through the cracks. Note the assignment list omitted `/pairs/{id}/messages`' POST half, the consolidation POST-create (which shares a path with the GET list), and `/pairs/with/{id}`'s method — all recovered here.

(2) **HTTP method from the call site, never assumed.** I verified in Core/APIClient.swift:83-89 that `request(...)` defaults to `"GET"` and at :112-118 that `requestVoid(...)` defaults to `"POST"`, then read each call site: `method: "POST"` is passed explicitly at PairsViewModel.swift:206, PairDetailViewModel.swift:655, :968, :1108 and PairMessagesModel.swift:205; every other pairs call omits `method:` and is therefore a GET. No pairs endpoint uses `requestVoid`, PUT, PATCH or DELETE.

(3) **Both sides receipted, then probed live.** For each endpoint I read the Swift Encodable/Decodable that defines the wire shape (Models/Pair.swift, Models/PairMessage.swift, Models/Obligation.swift:1750-2300, Models/CashLoan.swift:640-772, Models/APIResponse.swift) and the backend route + controller + action on `wepay origin/dev` (fe3e05a, fetched at the start of this session; read exclusively with `git show origin/dev:<path>` — nothing checked out, nothing modified in either repo). I then confirmed the routing conclusions against the running servers with unauthenticated GETs only: 401 on `/pairs`, `/pairs/1`, `/pairs/1/due`, `/pairs/1/history`, `/pairs/1/borrow-requests`, `/pairs/1/borrow-requests/1`, `/pairs/1/obligation-consolidations`, `/pairs/1/obligation-consolidations/1`; 405 on the POST-only `/pairs/with/1` and `/pairs/1/obligation-consolidations/1/decision` (proving the POST routes exist); 404 on `/pairs/1/messages`. Identical results on dev and prod, so the two missing routes are not a stale-prod artefact. I issued no POST/PATCH/DELETE against either environment.

Confidence and its limits: the request/response field tables are derived from source on both sides and are exact for the 13 existing endpoints. The two `/messages` rows are a specification, not a description — the request contract is pinned by the shipped iOS code (which cannot change without a new build), while the response shape is the minimum that satisfies `PairMessagesPage` and `APIResponse<PairMessage>`; the table/column layout, push type and error codes there are my recommendation, reconciled with DesignReviews/2026-08-12-backend-implementation-spec.md:310-324 and with the existing cash-loan idempotency and moderation-masking mechanics. One claim I could not verify by reading alone and have flagged rather than guessed: whether a `message_received` realtime event actually reloads the message list on iOS — the `PairDetailViewModel` realtime path refreshes money only, and the words reload via `PairChatView.refreshPairDetailsNow` (:948-957), which fires on foreground and push navigation; I documented the `entity_type` constraint that this imposes instead of asserting the end-to-end behaviour.


## expenses (group + pair expense lifecycle, and group expense-bundles)

CROSS-CUTTING FACTS A BACKEND DEV MUST HAVE BEFORE READING ANY ROW ABOVE.

1) MONEY IS NOT `amount_minor` IN THIS DOMAIN. Every expense and bundle amount — request and response, both scopes — is a MAJOR-UNIT DECIMAL STRING with exactly two decimals, produced by `Money::fromMinor()` and parsed by iOS `decodeMinorUnits` (Core/Extensions.swift:620-650): "600000.00", never 60000000, never 600000. Expenses are grandfathered alongside `POST /pay`; the `amount_minor` convention belongs to the newer /me/* routes only. Storage stays `major × 100` integer minor units for EVERY currency including zero-decimal UZS (Money.php:14-22). A bare JSON number is off-contract; iOS reads it as MAJOR units to avoid a silent 100× understatement, so do not "helpfully" send integers.
   Currency guards: `Money::toMinor($v, $currency)` rejects a fractional part on a zero-decimal currency with 422 `amount.sub_unit_not_allowed` and anything over 9999999999.99 with 422 `amount.exceeds_max` (Money.php:154-181). Both are DomainExceptions, so they carry a machine `code` and escape the `catch (InvalidArgumentException)` in GroupExpenseInput::normalizeMoneyInput.
   Client-side pre-guard worth knowing: iOS refuses an EQUAL split whose total is not a whole multiple of `participants.count × minorStep(currency)` BEFORE sending (ExpenseDomainSupport.swift:81-88; minorStep is 100 for UZS). So the server should never see an indivisible equal split from this client — but a second client would, and the split arithmetic (ExpenseSplit::equal, :42-65) would then hand somebody a sub-unit share that renders "0 soʻm" and can never be paid through a per-obligation flow.

2) TWO REQUEST SHAPES, ON PURPOSE. Group expenses take `planned_amount` + `participants` (int[] for EQUAL, [{user_id, share_amount}] for CUSTOM) + `bundle_id`. Pair expenses take `amount`, always exactly two participants implied by the pair, and no bundles (PairExpenseInput.php:14-22). Do not unify them — it would break a published contract and, more importantly, the pre-create review validates the IDENTICAL body per scope, so any divergence between review and create makes the signed document describe a request that was never sent.
   iOS writes each custom participant's figure under BOTH `share_amount` and `planned_amount` (ExpenseDomainSupport.swift:376-392). Each validator whitelists its own key and drops the other; the duplicate is deliberate insurance and costs nothing.

3) ENVELOPE. Every 2xx in this domain is `{"data": …}`. Two exceptions to be aware of: GET group-expense show and group-expense finalize additionally splat every key at top level as a deprecated alias (`['data'=>$data] + $data`, ShowExpenseController.php:33, FinalizeExpenseController.php:41) — iOS reads `data` and tolerates the unwrapped form too (ExpenseDomainSupport.swift:338-345). DELETE returns 204 with no body. Errors are always `{"message": string, "code": string}` at the status the DomainException names (bootstrap/app.php:145-154), except validation, which is `{"message":"Validation error.","code":"validation_error","errors":{field:[…]}}` at 422 (:70-80).

4) `moderation.objectionable_content` NEVER ARRIVES AS A TOP-LEVEL CODE. It is only ever `errors.<field>[0]` inside a 422 validation_error, produced by the `NotObjectionable` rule on title/note/period. iOS harvests the field names into `objectionableFields` so the composer can point at the right field (ErrorMessageResolver.swift:828-845, ExpensesViewModel.swift:10-17, BundlesViewModel.swift:20-26). Keep the rule attached to the FIELD; do not promote it to a top-level code.

5) BLOCKED-CONTENT MASKING IS PART OF THE READ CONTRACT. Every expense/bundle read runs `BlockedContentPresenter::maskPayload` and must emit `masked_fields: string[]` plus `content_hidden: bool`, where content_hidden is true IFF masked_fields is non-empty (BlockedContentPresenter.php:64-88). Expense text is masked against `creator_id` over ['title','note','period']; a bundle against its own creator over ['title','note']; expenses nested in a bundle against each expense's own creator. `paid_by_user_id` is never consulted for masking — the person who fronted the money did not necessarily type the title. Amounts, dates, statuses and obligations are NEVER masked: a block must not make money disappear. Participant names are not masked server-side at all; iOS masks them from its local block set (Models/ExpenseBundle.swift:465-478).

6) THE TWO ACCEPTANCE DOCUMENTS ARE DIFFERENT DOCUMENTS. `acceptance_document` on GET expense show is the per-participant OBLIGATION document ("I accept responsibility to repay", BuildObligationAcceptanceDocumentAction::forExpense) and is served only to a PENDING or REJECTED participant. `acceptance_document` in the review response is the CREATOR's pre-contract document (`document_type: "expense_creation_review"`, BuildExpenseReviewDocumentAction, VERSION '2026-08-11') and is the only acceptance document in the app carrying a participant table. Both are hashed the same way: `localizedDocument()` collapses the payload onto ONE language (`display_locale`, uz|ru|en, uz fallback), drops the other two and the `presentation` map, then sha256s the canonicalised JSON with `content_hash` removed. Consequences the spec must state loudly: (a) nothing time-derived may enter a hashed payload — `overdue` used to, and its `days_overdue` rolled over at UTC midnight, so a document fetched one evening failed its own hash the next morning; (b) the language is fixed at issue time, so the POST that signs it must pin `X-Locale` to the document's `display_locale`, which is exactly what iOS does (ExpensesViewModel.swift:139); (c) a client may not translate, reword or reorder any of it.
   HARD DECODE RULE: never emit `acceptance_document: []`. PHP's empty array serialises as a JSON array; `content_hash` is a required String in the Swift model (Models/Obligation.swift:1078) and a type mismatch there fails the ENTIRE expense decode. Emit `null` or omit the key.

7) STATE MACHINE (RecordStatusEnum, shared by debts and expenses): 1 DRAFT → (finalize) 6 APPROVAL_PENDING → participants decide → 2 ACTIVE (all accepted) / 5 PARTIALLY_ACCEPTED (mixed) / 7 REJECTED (everyone but the creator refused) → (all obligations paid, or the last decision lands with nothing open) 3 SETTLED → (creator files it) 4 CLOSED. Participant status is `shared.participant_status`: 1 PENDING, 2 ACCEPTED, 3 REJECTED — debts and expenses now use ONE numbering; the old debt numbering made `3` mean *accepted* on a debt and *rejected* on an expense. Transitions: PENDING→either, REJECTED→ACCEPTED is allowed (a rejection signs nothing and is reversible), ACCEPTED→anything is 409 `expense.participant_decision_locked`. A rejected share is NOT redistributed — it falls on the payer, reported as `rejected_amount` + `absorbed_by_user_id` on show. Bundle status is its own enum: 1 DRAFT, 2 ACTIVE, 3 SETTLED (iOS labels 2 "finalized").

8) ORDERING RULE THAT MUST NOT DRIFT. Participants are ordered by `user_id` in three places — the review document (BuildExpenseReviewDocumentAction.php:53-57), the preview split (ExpenseSplit::equal :49-64) and the finalized shares (FinalizeExpenseCoreAction.php:76-81) — so the extra minor unit of an indivisible equal split lands on the same person every time, regardless of the order the client submitted. `canonicalize()` ksorts maps but leaves LISTS in the order given, so an unsorted participant list hashes differently and breaks the signature.

9) THE REVIEW → CREATE HANDSHAKE, END TO END. POST …/expenses/review with the create body minus the review fields → 201 with a 15-minute `review_token` and a hashed document; nothing is written but one review row. POST …/expenses with the SAME body plus `review_token` + `accepted_terms:true` + `accepted_document_hash` → RedeemExpenseReviewAction (:40-149) locks the review row, checks ownership/scope/expiry/consumption, re-hashes the STORED payload (never a rebuilt one), compares it to the client's hash, and builds the expense from the REVIEW'S TERMS — the body's own terms are ignored. That is what makes the signature worth anything. The signed document is then copied onto the expense (`creation_document_*`, `creation_accepted_at`, `creation_locale`) so it stays readable after the review row is reclaimed. All six failure modes have distinct codes and distinct client recoveries (ExpenseReview.swift:329-362): review_expired / review_already_used / review_not_found → silently re-mint with the same body; expense_bundle.not_editable → re-mint with `bundle_id` dropped; review_document_hash_mismatch / review_integrity_failed → surface (client bug, never loop); review_rate_limited → wait. A code-less 404 or 405 is read as "route not deployed" and iOS falls back to the pre-review plain create — so a live route must NEVER answer a token problem with a code-less 404.

10) IDEMPOTENCY. NO route in this domain accepts `Idempotency-Key`, and iOS sends none (grep of Features/ shows it only on /pay, receipts, ledger, attachments, pair messages and cash-loan commands). The safety properties come from state instead: finalize demands DRAFT; participant-decision is a no-op when the status already equals the decision; bundle finalize returns the current state when already ACTIVE; add-items uses `syncWithoutDetaching`. If idempotency keys are ever added here they must be HEADER-based (`Idempotency-Key`), matching every other new route — `POST /pay` keeping it in the body is the grandfathered exception, not the pattern.

11) TIER SUMMARY. All 8 GET routes in this domain are phone-only (mounted between routes/api.php:127 and :291). All 14 write routes (POST/DELETE) are inside `identity.verified` and answer 403 `identity.verification_required` to a phone-only token (EnsureIdentityVerified.php:27-31); the middleware is prioritised to run BEFORE route-model binding (bootstrap/app.php:45-52) so a weak session cannot probe which ids exist by comparing 403 against 404. Two structural guards sit under everything: `Route::scopeBindings()` on the group prefixes 404s an {expense}/{bundle} belonging to another group, and `[EnsurePairMember, ScopePairBindings]` does the same for pairs (routes/api.php:261, 377).

12) THE NOTEBOOK (`/me/ledger-entries`) IS NOT IN THIS DOMAIN, but it touches it and the finding is worth carrying: it 404s on BOTH dev and prod right now (I probed it: `GET /api/me/ledger-entries` → 404 on both hosts), while Core/APIEndpoints.swift:224-227 defines four routes for it. iOS build 51 answers that 404 by running the notebook ENTIRELY ON-DEVICE (Features/Ledger/LocalLedgerNotebook.swift) with rows carrying NEGATIVE ids. Whoever implements the server side must therefore treat it as ADDITIVE, not authoritative: the server is one writer among two. Concretely — server-assigned ids must be positive so they can never collide with a local row; the create endpoint needs an `Idempotency-Key` header (or a client-supplied stable `client_id`/uuid column, unique per user) so an upload replayed after a dropped connection produces one row, not two; the list endpoint must keep the keyset `before_id` + `limit` shape iOS already sends (APIEndpoints.swift:654-668, limit clamped to 100, `status` as a CSV of ints) and return `{items, has_more, total_count}`; and the eventual sync has to be an upload of local rows in creation order that returns the server id for each, so the client can renumber its negative ids in place and keep every settle/void that was recorded offline. Do not design an endpoint that assumes an empty starting state or that rejects rows whose timestamps predate the account's first server write.

13) WHAT I COULD NOT VERIFY. The two `/expenses/review` routes cannot be probed unauthenticated on prod: `GET /groups/1/expenses/review` matches the GET show route with {expense}="review" and answers 401 on dev and prod alike, so the 405 method-not-allowed trick cannot distinguish "route present" from "route absent" there. Everything else in the domain is confirmed present on BOTH hosts by safe unauthenticated reads (all 8 GETs → 401; all 8 POST-only paths → 405 on a GET). Contemporary routes from the same deploy window (`/groups/1/debts/1/close`, `/pairs/1/debts/1/close`, `/agreements`) are present on prod, which makes the review routes likely present too — but that is inference, not a receipt.

_Coverage:_ I enumerated the domain from Core/APIEndpoints.swift itself rather than from the task's guide list. Method: (a) grepped the `case` declarations and the authoritative `var string: String` switch for every expense/bundle path (Core/APIEndpoints.swift:302-348 for the cases, :501-534 for the paths), which yields 22 distinct enum cases; (b) grepped every non-test Swift file for each case name to find production call sites, which surfaced two facts the case list alone does not show — DELETE reuses the `.expense(...)` / `.pairExpense(...)` detail case with an explicit verb (ExpensesViewModel.swift:206), so the 22 cases cover 24 method+path pairs; and the two `payments` cases have NO production caller at all, only a path assertion in QarzQursTests/AppCapabilitiesTests.swift:5103-5110. I covered them anyway, per the brief. (c) Verified the HTTP verb at every call site against Core/APIClient.swift:83-131, where `request(...)` defaults to GET and `requestVoid(...)` defaults to POST — I did not assume; the finalize/close/items calls rely on requestVoid's POST default while delete passes "DELETE" explicitly. (d) For each of the 24, read the backend route line in `git show origin/dev:routes/api.php` (fe3e05a), then the controller, then the domain action(s), then the request-input class, and recorded which side of the `identity.verified` group opened at line 291 the route sits on. (e) Derived every request contract from the actual Swift Encodable structs and their CodingKeys (ExpenseDomainSupport.swift:348-454, ExpenseReview.swift:273-322, Obligation.swift:1627-1690, BundlesViewModel.swift:182-193) checked field-by-field against the PHP validators (GroupExpenseInput.php, PairExpenseInput.php, AddExpenseBundleItemsRequest.php, and the inline `$request->validate()` calls). (f) Derived every response contract from the Swift Decodables (ExpenseBundle.swift, ExpenseReview.swift, Obligation.swift, APIResponse.swift) checked against the PHP array literals that build the payloads. (g) Took the error codes from ErrorMessageResolver.swift:380-650 — the definitive list of what iOS localises — and traced each back to the `codeKey:` that raises it. (h) Probed dev and prod with safe unauthenticated GETs only: 8 GET routes (401/401 on both) and 8 POST-only paths via the method-not-allowed trick (405/405 on both). No writes of any kind, no files modified in either repo.

Completeness claim: 24 method+path pairs, comprising all 9 group-expense operations (index, store, review, show, destroy, payments, finalize, participant-decision, close), all 9 pair-expense twins, and all 6 group expense-bundle operations (index, store, show, finalize, items, obligations). Every one EXISTS on origin/dev — nothing in this domain is MISSING, which is a materially different answer from the /me/ledger-entries case that prompted the audit. Four are PARTIAL: the group expense index and the bundle index (accept page/per_page, ignore them, return no pagination envelope), group finalize (thin payload; `paid_by_user_id` cast from null to 0), and bundle obligations (no amount_paid/remaining_amount; from_user_id/to_user_id vocabulary used nowhere else in the domain).

Known limit, stated rather than guessed: I could not confirm the two `/expenses/review` routes are deployed on prod, because the path collides with the GET show route and answers 401 on both hosts — see domain_notes item 13.


## money-notebook — /pay, /receipts, cash-payment-requests, cash-handovers, cash-loan records, /me/ledger-entries (private notebook), /attachments

STANDING REQUEST SHAPE (applies to every endpoint above; Core/APIClient.swift:222-280)
Every request, without exception, carries: `Content-Type: application/json` (replaced by `multipart/form-data; boundary=qq-<uuid>` on POST /attachments only), `Accept: application/json`, `Accept-Language` (q-weighted from the IN-APP language switch, never the device's — e.g. `uz, ru;q=0.8, en;q=0.5`, APIClient.swift:288-300), `X-Locale` (uz|ru|en), `X-Platform: ios`, `X-Device-ID`, `X-App-Version`, `X-App-Build`, `X-OS-Version` (Core/APIClientHeaders.swift:90-102), `X-Correlation-ID: corr_ios_<lowercased-uuid>` (APIClient.swift:252-253 — minted client-side so a timed-out request still names itself in the backend log), and `Authorization: Bearer <token>` when a session exists. Per-call headers are applied LAST and may override any of these (APIClient.swift:257-261) — that is how X-Locale gets pinned to a document's rendered locale on the cash-loan commands.

HTTP METHOD DEFAULTS — verified, not assumed
`apiClient.request(...)` and `apiClient.requestData(...)` default to **GET** (Core/APIClient.swift:85, 99, 194, 204). `apiClient.requestVoid(...)` defaults to **POST** (APIClient.swift:114, 128). So a call site with no `method:` on `request` is a GET; the single `requestVoid` in this domain (DELETE /attachments/{id}, AttachmentsSection.swift:119) passes its verb explicitly.

ERROR ENVELOPE AND LOCALISATION
`{"message": String, "code": String, "errors": {field: [String]}}`, plus `Retry-After` on 429. iOS localises **only off `code`** — never off `message`, which is treated as English diagnostics and is never rendered (Core/ErrorMessageResolver.swift:49-52). When a `code` is absent or unknown, the resolver falls back to a per-STATUS sentence and, on 422, names the rejected fields from the `errors` map (ErrorMessageResolver.swift:54-100). Consequences for the missing routes: `receipt.*` and `attachment.*` have **no arms at all** in ErrorMessageResolver (verified by grep), so for those families the HTTP STATUS is the whole user-visible contract until iOS ships copy. `ledger.*` already has four localised arms — `ledger.not_editable`, `ledger.not_voidable`, `ledger.settle_exceeds_amount`, `ledger.entry_terminal` (ErrorMessageResolver.swift:262-270; en strings at Resources/en.lproj/Localizable.strings:1229-1232) — so the notebook should use exactly those spellings and no others.

MONEY, TWICE
Two incompatible representations coexist and mixing them is a silent 100× bug:
- **NEW routes (/receipts, /me/ledger-entries):** integer minor units in a field literally named `amount_minor` / `settled_minor`. iOS decodes these with a plain `Int` decode. A decimal string in one of these fields decodes to **nil** and the row renders as zero.
- **/pay and /pay/preview (grandfathered):** major-unit decimal STRING, e.g. `"50000.00"`, in fields named `amount`, `total_allocated`, `remaining_before`, etc. iOS reads them through `decodeMinorUnits` (Core/Extensions.swift:610-658), which converts to Int minor units and **reads a bare integer as MAJOR units**. The `/pay` family also puts `idempotency_key` in the BODY; every other idempotent route in this domain takes `Idempotency-Key` as a HEADER.
Domain ceiling: `MoneyCodec.maxMinorUnits` = 999,999,999,999 (Money::MAX_MAJOR "9999999999.99") — above it, `422 amount.exceeds_max`. Zero-decimal currencies (UZS) reject a fractional part with `422 amount.sub_unit_not_allowed` (Money.php:166-169).

IDEMPOTENCY DISCIPLINE THE CLIENT ALREADY IMPLEMENTS
Keys are minted **per user intent, not per HTTP attempt**, and persisted in UserDefaults across relaunch (`CashLoanIdempotencyStore`, Core/APIClientHeaders.swift:119-167; `ExecuteIdempotencyStore` for /pay, Features/Payments/PayDomainSupport.swift:397-444, 24h TTL). The client SPENDS a key (clears it) only on a terminal refusal — 403, 404, 409, 422, plus the specific `*.idempotency_key_reused` codes — and KEEPS it on timeouts, 429s and 5xx so the retry replays instead of double-writing (LedgerStore.swift:432-441, 511-519; CashReceiptsStore.swift:206-215; PairDetailViewModel.swift:1075-1084; AttachmentsSection.swift:100-108). The server side of that bargain, for every NEW route: same key + same payload → replay the ORIGINAL response body; same key + DIFFERENT payload → 409 with a per-domain code (`ledger.idempotency_key_reused`, `receipt.idempotency_key_reused`). Keys must be UUID-shaped — the cash-loan family already 422s on anything else with the field name `_idempotency_key` (CashLoanIdempotency.php:26-37). Retain fingerprints ≥30 days.

TWO PAGINATION STYLES, BOTH LIVE IN THIS DOMAIN
- **Keyset (all NEW routes):** `?limit=` (≤100, iOS sends 50) + `?before_id=`, ordered `id DESC`, response `{items, has_more, total_count}` with `data` accepted as an alias for `items`. `has_more` absent → false, which stops paging. Used by GET /me/receipts and GET /me/ledger-entries.
- **Offset (the one legacy read):** GET /me/cash-payment-requests answers `{data: [...], pagination: {current_page, per_page, last_page, total, from, to, has_more_pages}}` and iOS walks every page off `has_more_pages` (ActivityViewModel.swift:449-451).
GET /attachments is neither — it returns a bare `{items: [...]}` with no cursor, because the per-record cap is 3.

ENVELOPE IS NOT UNIFORM — GET IT EXACTLY RIGHT
Strict `{"data": …}` REQUIRED (a bare object fails to decode): POST/PATCH/settle/void on /me/ledger-entries, POST /receipts, /receipts/{id}/confirm, /receipts/{id}/dispute, POST /attachments, /pay, /pay/preview.
Tolerant of BOTH shapes: POST /receipts/preview (Models/CashReceipt.swift:199-202), the cash-payment-request mutations (Models/PayExecutionModels.swift:627-639).
Bare list, `data` accepted as an alias for `items`: GET /me/receipts, GET /me/ledger-entries, GET /attachments.
Cash-loan commands use a THIRD shape: `{"data": …, "idempotent_replay": bool}` at the top level, 201 first / 200 on replay — a 200 on a create is success, not an error (Models/CashLoan.swift:757-771).

THE THREE AVAILABILITY LATCHES (and why the 404-vs-405 detail matters)
Three shipped iOS features probe for their own backend and go silently dark when it answers 404:
- **Notebook** — 404 **or 405** latches `isUnavailable` and switches to the on-device notebook, with no error shown (LedgerStore.swift:171-179, 522-527). 405 counts because a deploy that mounts the collection path for some other verb is the same absence.
- **Receipts** — 404 only (CashReceiptsStore.swift:217-220). Latching hides the "Pul oldim" button (PairChatView.swift:1066-1071) and the whole Activity receipts section (ReceiptSections.swift:32).
- **Attachments** — 404 or 405 on the LIST route hides the section everywhere and blocks uploads (AttachmentsSection.swift:56-65).
Practical consequence: a **partial deploy is worse than no deploy**. Shipping GET /me/receipts without POST /receipts un-hides a button whose action 404s. Shipping POST /attachments without GET /attachments strands every uploaded photo invisible AND disables the upload button. Each family must land whole.

AUTH-TIER MAP FOR THIS DOMAIN (the line that must not be crossed)
Outside `identity.verified` (phone-only token, ability `phoneOnly`): GET /me/cash-payment-requests (routes/api.php:228) — already shipped this way; ALL FIVE /me/ledger-entries routes (must be, or rejection 5.1.1(v) recurs); all four /attachments routes at the ROUTE level, with the MyID check applied in-action only when `attachable_type != ledger_entry`.
Inside `identity.verified` (routes/api.php:291): /pay, /pay/preview (:461, :463), the three /cash-payment-requests/{id}/* mutations (:465-470), all six cash-loan commands (:412-415, :428-439), and the whole /receipts family (per spec §4.2).
Its own middleware: GET /loan-requests/{id}/agreements uses `identity.session` (routes/api.php:150-151) — narrower than identity.verified in one direction (a fresh phone-only login cannot read it) and wider in another (a party keeps read access after a later KYC reset). iOS must not add its own gate over it.

MASKING / UGC NOTE
iOS applies block-masking at DECODE time to every authored string it can attribute: receipt `note`, `receiver_name`, `payer_name` (Models/CashReceipt.swift:84-95), pay-allocation `source_title` (PayExecutionModels.swift:60-72), cash-payment-request `failure_reason` (PayExecutionModels.swift:512-546). The server should emit these plainly and, where it screens (`NotObjectionable`), return the standard 422 field map — iOS reads it via `ErrorMessageResolver.objectionableFields` and highlights the field. `failure_reason` on cash-payment-request cancel/dispute is currently the one free-text field with NO server-side screening at all; adding `new NotObjectionable` to those two rules would close it.

FIELDS WITH NO CLIENT-SIDE CLAMP (expect 422s the user cannot self-diagnose)
`counterparty_name` and `note` on POST/PATCH /me/ledger-entries (LedgerEntryFormView.swift:201, :291 — both unbounded TextFields) and `note` on POST /receipts/{id}/dispute (ActivityView.swift:394). Every other free-text field in this domain IS clamped client-side, and always in code points via `ComposerTextClamp` to match Laravel's `mb_strlen`-based `max:` — 255 for cash-payment-request reasons, 1000 for cash-loan reasons, 2000 for cash-loan notes, 255 for cash-loan titles.

_Coverage:_ Enumeration was mechanical, from both sides, then verified live.

(1) iOS side. I read the authoritative `var string: String` switch in Core/APIEndpoints.swift:449-565 in full and pulled out every case whose path falls in this domain: /pay, /pay/preview, /receipts, /receipts/preview, /me/receipts, /receipts/{id}/confirm, /receipts/{id}/dispute, /me/cash-payment-requests, /cash-payment-requests/{id}/{confirm,cancel,dispute}, /cash-handovers/{id}/{confirm-receipt,dispute,withdraw}, /pairs/{id}/cash-loan-records, /pairs/{id}/cash-loan-records/review, /loan-requests/{id}/{handover,decline,cancel,agreements}, /me/ledger-entries, /me/ledger-entries/{id}, /me/ledger-entries/{id}/{settle,void}, /attachments, /attachments/{id}, and the query-carrying `.recordAttachments` case which also resolves to "/attachments" (APIEndpoints.swift:476). I then grepped the whole repo for every one of those enum cases to find call sites, excluding QarzQursTests, and read the query-string builder at APIEndpoints.swift:569-733 for each. That produced 30 endpoint rows — three more than the assigned list, because `.recordAttachments` (GET /attachments with query) and `.attachment(id:)` under two different verbs (GET for content, DELETE) are separate contracts, and PATCH vs GET on /me/ledger-entries/{id} are separate contracts.

(2) Method verification. I read Core/APIClient.swift:83-137 rather than assuming: `request`/`requestData` default to GET, `requestVoid` defaults to POST. Every row's method above is either an explicit `method:` at the call site or that verified default.

(3) Request/response shapes. Derived from the actual Swift types, quoted by file:line — CreateLedgerEntryRequest / UpdateLedgerEntryRequest / SettleLedgerEntryRequest / PersonalLedgerEntry / PersonalLedgerEntriesPage (Models/PersonalLedgerEntry.swift), CreateCashReceiptRequest / DisputeCashReceiptRequest / CashReceipt / CashReceiptsPage / CashReceiptPreview (Models/CashReceipt.swift), UnifiedPayPreviewRequest / UnifiedPayExecuteRequest / PaySelectionFilters / PaySelectionEcho (Models/PayRequests.swift), PayPreviewResult / PayExecutionResult / CashPaymentRequest / CashPaymentRequestDisputeBody (Models/PayExecutionModels.swift), CashLoan* request and response types (Models/CashLoan.swift), RecordAttachment / RecordAttachmentsPage (Models/RecordAttachment.swift). Where a hand-written `encode(to:)` changes the wire shape — UpdateLedgerEntryRequest's explicit nulls, PaySelectionFilters encoding into the caller's container, CashLoanRepaymentInput omitting due_date — I said so and cited the lines.

(4) Backend side. Read `git show origin/dev:routes/api.php` (fe3e05a) end to end, all 472 lines, and located the identity.verified boundary at :291. Confirmed absence of the missing families three ways: grep for ledger/receipt/attachment across routes/api.php, routes/web.php, routes/admin.php and routes/console.php (only hit is `confirm-receipt` at :434); `git ls-tree -r --name-only origin/dev | grep -i` for the same three words (only ConfirmCashHandoverReceipt*); and reading the actual controllers/actions/formatters for every route that DOES exist.

(5) Live verification. Probed all 16 distinct paths against dev AND prod with unauthenticated GETs (safe reads only — no POST/PATCH/DELETE was issued anywhere). The three-way signal is unambiguous: 401 = route exists behind auth (/me/cash-payment-requests, /agreements, /loan-requests/{id}/agreements); 405 = route exists for POST (/pay, /pay/preview, all six cash-loan commands, all three cash-payment-request mutations); 404 resource_not_found = route absent (every /me/ledger-entries path, every /receipts path, every /attachments path). Identical results on dev and prod, which also rules out "prod is just older" as an explanation for the notebook and receipts.

Residual uncertainty, stated rather than guessed: (a) the exact HTTP statuses for the not-yet-written `receipt.*` and `attachment.*` codes are my recommendation, not an observation — iOS has no localisation arm for either family, so the status is what the user actually sees; (b) whether `payment.nothing_to_pay` is still emitted — iOS maps it (ErrorMessageResolver.swift:643) but only `payment.no_open_obligations` appears in wepay origin/dev; (c) the `receipt` member of RecordAttachment.AttachableType has no shipped call site, so its party-scoping rule is inferred from §6 rather than from client behaviour; (d) `GET /me/ledger-entries/{id}` and the `?status=` filter on the list are specified and declared client-side but never exercised by any shipped call site.


## auth-identity

CROSS-CUTTING FACTS FOR THIS DOMAIN

**1. The envelope is NOT uniform, and the inconsistency is load-bearing.** Four of these routes answer a BARE object and iOS decodes them without any wrapper — wrapping them breaks the app:
- `GET /me` → bare `User` (App/AppState.swift:1325; MeController.php:29,66)
- `POST /auth/verify-otp` → bare `{token, user}` (Models/User.swift:25-28; VerifyPhoneOtpController.php:33-47)
- `POST /auth/myid/verifications/{id}/complete` → bare `{token, user, verification}` (Models/User.swift:435-454)
- `GET /enums` → bare enum tree (GetEnumsController.php:15)
Everything else in the domain uses `{"data": …}`: `/auth/request-otp` (201), `/auth/myid/session` (201), `/legal/required`, `/legal/acceptances` (201), `PUT /me/name`, `/me/balances`, `/agreements?format=json`. iOS decoding is STRICT — `JSONDecoder().decode(T.self, …)` with no envelope-probing fallback (Core/APIClient.swift:313-319) — so an envelope added or removed is an instant `APIError.decodingError` with no machine code for the user to act on.

**2. Default HTTP verb.** Verified in Core/APIClient.swift: `request(_:method:body:headers:)` defaults `method` to **"GET"** (:83-88, :98-103), while `requestVoid(_:method:body:headers:)` defaults to **"POST"** (:112-119, :126-132). Call sites that omit `method:` on `request` are GETs (`/me`, `/enums`, `/legal/required`, `/me/balances`, `/agreements`).

**3. Two token tiers, and where the line falls in this domain.** `POST /auth/verify-otp` mints `['phone-authenticated']`; `POST /auth/myid/verifications/{id}/complete` deletes that token and mints `['phone-authenticated','identity-verified']` (ApiTokenAbilityEnum). `IdentitySessionAccess::allowsVerifiedAccess` requires status==ACTIVE **AND** identification==VERIFIED **AND** passport not expired **AND** the identity-verified ability; Sanctum's legacy `*` is explicitly rejected. Of the 15 routes here, exactly ONE is inside `identity.verified`: `PUT /me/name` (routes/api.php:294). Everything else is public or phone-only, and each was moved there for a stated reason recorded in routes/api.php comments (:136-138, :141-144, :151-161, :167-172, :200-216, :220-225). Regressing any of them re-creates a shipped bug: a gate a phone-only user is shown but cannot satisfy.

**4. `account.active` runs alongside `auth:sanctum` on every authenticated route** (routes/api.php:127) and answers **403 `auth.user_inactive`**. SUSPENDED passes it deliberately (so a suspended participant can still retrieve signed evidence) but fails `identity.verified`. So a SUSPENDED account signs in, completes MyID, receives an identity-verified token, and STILL gets `requires_identification: true` from `/me` forever. iOS models this as a distinct terminal state (`IdentityAccessState.accountRestricted`, Models/User.swift:686-709) and stops offering MyID — do not "fix" `/me` to report `requires_identification: false` for a suspended account, or the client goes back into a 403→MyID→success→403 loop.

**5. Error envelope, guaranteed on every failure** (bootstrap/app.php:66-205): `{"message": <English, may be reworded>, "code": <stable machine code>}`, plus `"errors": {field: [sentences]}` on a 422 validation failure, plus `"retry_after": <int seconds>` and a `Retry-After` header on every 429. iOS keeps all four together (`APIErrorPayload`, Core/APIClient.swift:526-554) and localizes ONLY off `code` — `message` is never shown. Fixed codes from the renderers: `validation_error` (422), `unauthenticated` (401), `forbidden` (403), `resource_not_found` (404, both ModelNotFound and unknown route), `http_error` (any HttpException, e.g. 405), `server_error` (500).

**6. The 401 rule is special and must not be violated.** iOS tears the session down ONLY for a 401 whose body is exactly `{"message":"Unauthenticated.","code":"unauthenticated"}` (Core/APIClient.swift:404-425). A 401 carrying ANY other code is surfaced as an ordinary error, because MyID answers 401 for OUR server's credential problems and relaying it verbatim used to sign users out on prod with no explanation. So: never emit a 401 with a domain code for a valid bearer, and never emit a bare 401 with no code for a MyID upstream failure.

**7. `X-Locale` is a request parameter, not a diagnostic.** It is on every iOS request (Core/APIClientHeaders.swift:90-102) and iOS keys its in-flight GET de-duplication on URL + Authorization + `X-Locale` (Core/APIClient.swift:456-466) so two locales can never share a cached response. In this domain it currently affects only `/agreements`. It does **not** affect `/legal/required` — probed live on dev 2026-08-12 with uz/ru/en: identical title, identical `content_hash` `21a6948d15016594…`, English body. That is the gap Features/Auth/LegalDocumentTranslations.swift papers over on the client, and the fix is described in that endpoint's implementation notes.

**8. Money units in this domain.** `/me` and `/me/balances` both emit **major-unit decimal STRINGS** (`Money::fromMinor` → `"120000.00"`), not `amount_minor` integers. iOS converts to minor units and also tolerates Int and Double (`decodeMinorUnitsIfPresent`, `CurrencyMinorUnitsSupport`, Models/APIResponse.swift:8-58). Do not "modernize" these two to `amount_minor` without coordinating — the balance snapshot is persisted as RAW WIRE BYTES for offline Home (HomeViewModel.swift:131-170) and old snapshots are re-decoded through the same path.

**9. Ordering / state machine across the domain (the sequence iOS actually walks).**
`GET /legal/required` (signed out) → `POST /auth/request-otp` → `POST /auth/verify-otp` (phone-only token) → `GET /me` → `POST /me/devices/register` (allowed here now, deliberately) → `GET /legal/required` (signed in) → **either** `POST /auth/myid/session` (writes the acceptance rows AND starts MyID) → MyID SDK → `POST /auth/myid/verifications/{id}/complete` (identity-verified token) → `GET /me` → `PUT /me/name`; **or** `POST /legal/acceptances` → "Skip MyID for now". The two branches exist because skipping MyID BEFORE an acceptance row exists strands the user behind a re-acceptance gate whose Accept button used to 403 (AuthViewModel.swift:1228-1231, `canSkipMyIDForNow`). Both of the two writes that create the acceptance row must therefore stay reachable phone-only.

**10. Idempotency.** NONE of the 15 routes in this domain takes an `Idempotency-Key` header, and none should. `/me/devices/register` is naturally idempotent (`firstOrNew` on `device_token`). `POST /legal/acceptances` posted twice writes a second acceptance row — harmless (evidence is append-only) but worth a `firstOrCreate` on (user, version, context) if you want it clean.

**11. `/me/ledger-entries` (the private notebook) is NOT in this domain** — it is not in Core/APIEndpoints.swift's auth-identity group and I have not written its contract here. But it touches this domain's auth tier, so for whoever owns it: the route is defined in iOS at APIEndpoints.swift:224, :462 and its doc comment (:219-224) states it must be mounted **OUTSIDE `identity.verified`**, phone-only, "the whole point of the feature is working before MyID". Live probe 2026-08-12: 404 `resource_not_found` on BOTH dev and prod — it exists nowhere. iOS build 51 consequently runs the notebook entirely on-device when the route 404s (Features/Ledger/LocalLedgerNotebook.swift), and those local rows carry **NEGATIVE ids**. So when the server route lands it must be ADDITIVE: (a) server row ids must be strictly positive so the two id spaces can never collide; (b) the list endpoint must not assume it is the only writer — the client merges server rows with local negative-id rows; (c) an eventual upload needs a client-supplied dedupe key (a per-row UUID minted on device, unique per user) so replaying an upload after a partial failure cannot create duplicates, and the create response must return the server id so the client can retire the negative one; (d) local rows are purged only on account deletion (AppState.swift:733-737, LedgerStore.swift:410), never on logout, so an upload may arrive long after the row was written and must accept a client-supplied `created_at`.

_Coverage:_ Enumerated from Core/APIEndpoints.swift myself rather than from the assignment list. Method: read the full `enum Path` declaration (lines 175-447) and the authoritative `var string: String` switch (lines 449-567), then selected every case whose path belongs to auth/identity/session/profile-shell — `/auth/*`, `/legal/*`, `/logout`, `/me` and its direct children, `/enums`, `/agreements`. That yields 15 endpoints: the 14 named in the assignment plus **DELETE /me** (`case .deleteAccount` at APIEndpoints.swift:259, :483), which shares the `/me` path with the GET and is distinguished only by verb — exactly the kind of case a path-only list loses. I covered it.

Every one of the 15 was then traced BOTH ways with receipts:
- iOS side: `grep -rn --include="*.swift"` over the whole repo for each `APIEndpoints.Path` case, excluding QarzQursTests and the FAKE vendored `backend/`; then read each call site to recover the verb (`method:` argument, defaulting per Core/APIClient.swift:83-132), the Encodable request struct with its CodingKeys, and the Decodable response type with its envelope.
- Backend side: `git show origin/dev:routes/api.php` (fe3e05a, 472 lines) read end to end, then `git show origin/dev:<controller>` and `git show origin/dev:<action>` for each. Nothing was checked out and nothing in either repo was modified.
- Live: safe unauthenticated GET probes against dev AND prod for all 15 — 200 for `/legal/required`, 401 `unauthenticated` for the authenticated GETs (`/me`, `/enums`, `/me/balances`, `/agreements`), 405 "Supported methods: …" for the POST/PUT routes (which also CONFIRMS the verb from the server's own mouth: `/me/name` reports PUT). No POST/PATCH/DELETE was issued.

Auth tier for every route was read off the actual middleware nesting in routes/api.php, not inferred: `['auth:sanctum','account.active']` opens at :127 and `identity.verified` at :291, so a route's line number decides its tier. Exactly one route in this domain (`PUT /me/name`, :294) sits inside `identity.verified`.

Two claims I could NOT fully verify and am flagging rather than guessing: (1) the exact `overdue` block shape on `/me/balances` items — I read `OverdueBucket::fromDueDate` only by reference from the action, not the class itself, so I described the field as iOS decodes it (`OverdueMetadata?`, non-throwing, with `bucket`/`due_date`) rather than transcribing the server payload; (2) the full interior of the `document` object in the `/agreements` JSON response — it is built by `BuildObligationAcceptanceDocumentAction` and is large; iOS decodes it with `try?` so ANY drift inside it is free, which is why I stated that leniency explicitly instead of enumerating ~40 optional fields that cannot break the caller.


## debts (group-scoped + pair-scoped debt lifecycle, top-level debt commands, obligation forgiveness)

CROSS-CUTTING RULES FOR EVERY ROUTE IN THIS DOMAIN

1. HTTP METHOD DEFAULTS (verified, not assumed). `APIClient.request(...)` defaults to GET (Core/APIClient.swift:83-90, 98-105). `APIClient.requestVoid(...)` defaults to **POST** (Core/APIClient.swift:112-119, 126-133). Every debt command in this domain therefore travels as POST even where the call site omits `method:` — except the two deletes, which pass `method: "DELETE"` explicitly (DebtsViewModel.swift:341).

2. ENVELOPE. Every debt read and write is `{"data": …}`. There is no bare-object route here. Lists are `{"data": [...]}`; the list decoder (Models/APIResponse.swift:61-102) also tolerates `{"data":{"items":[…],"pagination":{…}}}` and a top-level `items`, and treats `pagination` as optional. The two deletes are 204 with an empty body. The participant-decision routes look like an exception (`response()->json($result)` with no wrapping) but are not: the action already returns `['data' => …]` (DecideDebtParticipantAction.php:100-107).

3. MONEY. **Debt routes are grandfathered onto major-unit decimal STRINGS, like POST /pay — they do NOT use `amount_minor`.** Requests send `"90000.00"`, `"25.00"` (always exactly two decimal places, Core/Extensions.swift:196-202) and are validated `numeric | min:0.01 or gt:0 | max:9999999999.99 | regex:/^\d+(?:\.\d{1,2})?$/` then pushed through `Money::toMinor($amount, $currency)` (app/Domain/Shared/Support/Money.php). Responses send `planned_amount`, `finalized_amount`, `obligations[].amount|amount_paid|remaining_amount` as major-unit strings too. Storage is always major×100 integer minor units regardless of currency, but the API edge rejects a fraction the currency cannot express: a UZS tiyin is `422 amount.sub_unit_not_allowed` (Money.php:166-170). iOS mirrors this with a per-currency "legal step" of 100 minor units for the five zero-decimal codes (Core/CurrencySelectionSupport.swift:31-33), so an EQUAL group split must divide into identical whole soʻm.

4. IDEMPOTENCY. **No debt route reads an `Idempotency-Key` header and iOS sends none on any of them.** Do not add one as a requirement. The safety properties come from state machines instead: create is a plain POST (the client guards with `createdDebtId == nil`), a repeated participant-decision with the same value is an explicit server-side no-op that reports current state without re-materialising obligations (DecideDebtParticipantAction.php:110-131), close on an already-closed debt is 200 (CloseDebtCoreAction.php:60-62), and the two new void routes get their idempotency from a PENDING-only uniqueness constraint.

5. AUTH TIERS — THE LINE IS ALREADY DRAWN CORRECTLY, DO NOT MOVE IT. All four debt READS (both scopes, list + show) sit OUTSIDE `identity.verified` (routes/api.php:240-241, 266-269) under the policy stated at routes/api.php:201-216: every one is already scoped to data you are a party to, and gating them made the app a blank wall to a phone-only user — the precise shape of the App Store 5.1.1(v) rejection. All eleven debt WRITES plus forgive sit INSIDE it (routes/api.php:291, 322-332, 397-407, 444-445). The two missing features (remind, void) are writes and belong inside. Refusal from the gate is `403 {"code":"identity.verification_required"}` (app/Http/Middleware/EnsureIdentityVerified.php:26-32), which iOS maps and uses to launch the MyID flow.

6. ERROR ENVELOPE. Every failure is `{"message": <English, never shown>, "code": <stable machine string>, "errors"?: {field: [string]}, "retry_after"?: int}`. Renderers at bootstrap/app.php:69-165: ValidationException→422 `validation_error` + `errors`; AuthenticationException→401 `unauthenticated`; AuthorizationException→403 `forbidden`; ModelNotFound/NotFoundHttp→404 `resource_not_found`; ThrottledAuthActionException→`retry_after` in the body **and** a `Retry-After` header; DomainException→its own status + codeKey.
   **HARD RULE: never emit a `code` that is not in Core/ErrorMessageResolver.swift.** An unmapped code falls through to `statusKey(forStatus:)` (ErrorMessageResolver.swift:148-169), which deliberately has no sentence for 400/404/409 and shows the generic "something went wrong". A precise new code is strictly worse than an imprecise mapped one until iOS ships a matching string. iOS reads `code` only — never the English `message` (ErrorMessageResolver.swift:238-247).
   iOS also keys its recovery affordance off the STATUS, not the code (APIErrorPayload.recovery, Core/APIClient.swift:1280-1290): 401→re-auth, 403→not-allowed, 404→refresh, 409→refetch, 422→field errors, 429→countdown. So the status on a code matters as much as the code.

7. SHARED ENUMS (server value = iOS value, verified on both sides).
   RecordStatus / DebtStatus: 1 DRAFT, 2 ACTIVE, 3 SETTLED, 4 CLOSED, 5 PARTIALLY_ACCEPTED, 6 APPROVAL_PENDING, 7 REJECTED (RecordStatusEnum.php:25-43 ↔ Models/Enums.swift:385-392).
   ParticipantStatus: 1 PENDING, 2 ACCEPTED, 3 REJECTED (ParticipantDecisionEnum.php:27-29 ↔ Models/Obligation.swift:572-576). **These numbers changed in §0.0.11 — 3 used to mean *accepted* on a debt and *rejected* on an expense. Do not resurrect the old numbering.**
   ObligationStatus: 1 OPEN, 2 SETTLED, 3 CLOSED. DebtMode: 1 COLLECT_ONLY, 2 REPAY_EXACT. SplitType: 1 EQUAL, 2 CUSTOM. ScopeType: 1 GROUP, 2 PAIR. DebtDirection: "they_owe_me" | "i_owe_them".
   iOS decodes every one of these leniently: an unknown value costs the single field, never the row (handoff §19.1). But that means a new status silently removes the pill the user acts on, so any new value must ship in `GET /enums` and in iOS first.

8. DEBT STATE MACHINE (authoritative, from the code).
   create → DRAFT (1).
   finalize (creator only, DRAFT only) → writes `finalized_amount` = sum of participant planned shares, `finalized_at`, sets APPROVAL_PENDING (6), then immediately runs CreateObligationFromDebtAction which recomputes the status from the participants (FinalizeDebtCoreAction.php:75-84).
   status is then always recomputed by `resolveApprovalStatus` (CreateObligationFromDebtAction.php:313-348): accepted>0 & no pending & no rejected → ACTIVE (2); accepted>0 otherwise → PARTIALLY_ACCEPTED (5); pending>0 → APPROVAL_PENDING (6); else → REJECTED (7).
   participant accept → materialises ONE obligation per accepted participant, always creditor = `debts.recipient_id`, debtor = the participant. REPAY_EXACT's reverse leg is created later by a separate action, not here.
   REJECTED→ACCEPTED is allowed (§0.0.4); ACCEPTED→anything is `409 debt.participant_decision_locked` (DecideDebtParticipantAction.php:133-146).
   all obligations settled → SETTLED (3) via the shared `settleSourceIfComplete`. close (creator only, SETTLED only) → CLOSED (4). delete (creator only, allowed in ANY status **while no obligation exists**) → row gone, 204.
   forgive closes one obligation without money and can therefore be what finally settles the debt and unlocks close.

9. THE CREDITOR IS `debts.recipient_id`, NOT `creator_id`. This is the single most dangerous confusion in this domain and the backend has already been bitten by it (BuildObligationAcceptanceDocumentAction.php:92-96 documents the bug where reading creator_id named the accepting user as their own creditor on a pair `direction=i_owe_them` debt). The column was renamed from `borrower_id` (database/migrations/2026_07_26_000001) because that name read backwards; the wire key is `creditor_id` everywhere and `borrower_id` is gone from every debt payload and from the create input (§0.0.8). Any new route in this domain must derive the creditor from `recipient_id`.

10. VIEWER-RELATIVE VS ABSOLUTE. `direction` is computed FOR THE REQUESTING USER and is `null` for a bystander (DebtPresenter.php:113-124). `debtor_id` is `null` when a debt has more than one debtor (DebtPresenter.php:57-63) — a group debt with three participants has no single debtor and naming `participants->first()` would be a lie. `creditor_id` is absolute. iOS's `Debt.isCreditor` reads `creditor_id` first and only falls back to `direction` (Models/Obligation.swift:415-432), so both must be consistent.

11. BLOCKED-CONTENT MASKING. Every debt list/show/close payload is passed through `BlockedContentPresenter::maskPayload($payload, $viewerId, $debt->creator_id, ['title','note','period'])` (app/Domain/Moderation/Support/BlockedContentPresenter.php:64-93). It replaces those three strings with the literal sentinel `[content_hidden_blocked]`, appends the replaced keys to `masked_fields` (array<string>) and stamps `content_hidden` (bool) **true and false** — the absence of the key means an older deployment, not a clean row. Amounts, dates, ids, status and currency are NEVER masked (a block hides words, never money). The acceptance_document is deliberately NOT masked server-side, because `content_hash` is a sha256 over its exact text and masking it would invalidate every signature the client echoes back; iOS masks it locally for display only and never recomputes the hash (Models/Obligation.swift:1142-1155 — the app links no hashing library at all).

12. THE ACCEPTANCE DOCUMENT AND `X-Locale` — THE ONE PLACE A HEADER CHANGES THE BODY. `BuildObligationAcceptanceDocumentAction` holds uz/ru/en prose, collapses onto ONE language (from `X-Locale`, falling back to body `locale`, falling back to `uz`), drops the other two, and only then hashes (BuildObligationAcceptanceDocumentAction.php:236-292, 323-329). So the GET show and the participant-decision POST must render the SAME language or the hash cannot match. iOS pins the POST to the document's own `display_locale` rather than to the live app language (DebtsViewModel.swift:256-263, 287; DebtDetailView.swift:568-578). Nothing time-derived may ever enter the hashed payload — `overdue` was removed for exactly this reason (:161-176), because `days_overdue` rolled over at UTC midnight and 409'd every acceptance signed the morning after it was fetched. A `409 obligation_acceptance.document_hash_mismatch` makes iOS auto-refetch the debt detail before letting the user retry (Models/Obligation.swift:1707-1718, DebtsViewModel.swift:312-321); it never silently re-POSTs a signature.

13. LISTS ARE UNPAGINATED ON BOTH SCOPES. `ListScopeDebtsCoreAction.php:19-23` is `Debt::where(scope)->latest('id')->get()` — no limit, and `page`/`per_page` are read nowhere. Ordering is newest-id-first. If pagination is added, use Laravel's standard paginator keys (`current_page`, `per_page`, `last_page`, `total`, `from`, `to`) — the shipped iOS decoder already reads exactly those (Models/APIResponse.swift:69-75, 104-121) and needs no client change. The newer keyset style (`before_id` + `{items, has_more, total_count}`) is NOT what these two routes' clients expect.

14. WHAT IS ACTUALLY MISSING IN THIS DOMAIN. Thirteen of the seventeen debt endpoints exist on `origin/dev` (fe3e05a) and answer on both dev and prod. Exactly four are absent from every branch, every route file, and every line of app/ and database/: `POST /debts/{debt}/remind`, `/void-request`, `/void-confirm`, `/void-decline`. All four are top-level (debt id only, no scope segment), all four take an EMPTY BODY, and all four must be mounted inside `identity.verified`. iOS ships them behind a self-latching availability memory: the first 404 hides the control for 7 days per API host and shows the user NOTHING — no alert, no error haptic (Features/Debts/DebtDetailSupport.swift:930-960, 1037-1041, 1191-1195). That is why nobody has filed a bug: the "Remind" bell and the entire "Cancel / correct this debt" section are simply invisible on every deployment. So these are not crash-level blockers, but two shipped features are dark, and the void feature in particular is the app's only answer to "we got the amount wrong" on a signed obligation.

15. THE NOTEBOOK (`/me/ledger-entries`) — NOT MY DOMAIN, BUT THE SERVER-SIDE CONSEQUENCE BELONGS HERE. I probed it: 404 `resource_not_found` on dev **and** prod, and `git grep` finds no ledger route or controller on origin/dev. As of iOS build 51 the notebook runs ENTIRELY ON-DEVICE when the route 404s (Features/Ledger/LocalLedgerNotebook.swift), storing rows at `Application Support/LocalNotebook/<userId>/entries.json`, **allocating ids NEGATIVELY from −1 downwards** (documented at LocalLedgerNotebook.swift:31-34) so `id < 0` is a reliable "this row exists only on this phone" test, and speaking the server's own error codes (`ledger.not_editable`, `ledger.not_voidable`, `ledger.settle_exceeds_amount`) so a local refusal reads identically to a server one. Three things the server implementation must therefore do: (a) **be additive — it is not the only writer.** The moment `/me/ledger-entries` starts answering 200, a device may hold local rows that predate the deploy and that the server has never seen; the list route must not be treated by anyone as the complete picture. (b) **never mint a non-positive id**, or the two id spaces collide and the client's local/remote routing breaks silently. (c) **provide an upload path that is safe to replay.** The local rows carry no server identity, so a bulk POST needs a client-supplied dedupe token — either accept `Idempotency-Key` per row on `POST /me/ledger-entries`, or take a `client_entry_uid` (opaque string, unique per (user, uid)) and return the same server row on a repeat. Without one of those, a retried sync duplicates the user's private notebook, and there is no counterparty to notice. The response to a successful upload must carry the new positive server id so the client can rewrite its local row and stop treating it as local.

_Coverage:_ Enumerated from Core/APIEndpoints.swift myself rather than from the assignment list. Method: (1) read the whole file (751 lines) and extracted every case whose `var string: String` arm (Core/APIEndpoints.swift:449-567) produces a path containing `/debts`, `/obligations` or the debt commands — that yields exactly 19 cases: seven group-scoped (listDebts, createDebt, debtDetails, finalizeDebt, debtParticipantDecision, cancelDebt, closeDebt — declared :316-327, paths :509-515), seven pair-scoped (listPairDebts, createPairDebt, pairDebt, finalizePairDebt, pairDebtParticipantDecision, cancelPairDebt, closePairDebt — declared :349-355, paths :535-541), four top-level debt commands (remindDebt, voidRequestDebt, voidConfirmDebt, voidDeclineDebt — declared :236-243, paths :468-471) and forgiveObligation (declared :410, path :561). Note `cancelDebt`/`cancelPairDebt` collapse onto the same paths as the show routes and are distinguished only by verb (DELETE), which is why they are 19 cases but 17 distinct method+path rows — I report all 17.

(2) Cross-checked by grepping the whole Swift tree for each identifier, which surfaced every call site with file:line and confirmed no debt endpoint is reached by any other route (including `serverAdvertised`, which is used only by the cash-loan available_actions flow, not by debts).

(3) Verified each one against wepay `origin/dev` @ fe3e05a by reading `routes/api.php` end to end (472 lines) plus `routes/web.php`, `routes/admin.php` and `routes/console.php`, and by reading the controller + action + core action for each existing route.

(4) Confirmed the four missing routes three independent ways: absent from all four route files; `git grep -l -i remind origin/dev -- app/ database/` and `git grep -l -i 'void_request|voidRequest|not_voidable' origin/dev -- app/ database/` both return zero files; and live unauthenticated GET probes against dev and prod return 404 `resource_not_found` for all four while every existing POST-only debt route on the same hosts returns 405 "Supported methods: POST" and every existing GET returns 401 `unauthenticated`. That 404-vs-405-vs-401 triple is what makes "missing" a receipt rather than an inference.

Endpoints deliberately excluded as belonging to other domains despite touching debts: `/pay` and `/pay/preview` (payments), `/me/balances` (balances), `/agreements` (agreement document), `/pairs/{pair}/obligation-consolidations*` (consolidation), `/receipts*` and `/cash-payment-requests/*` (cash), `/loan-requests/*` and `/cash-handovers/*` (cash loans), `/attachments` and `/pairs/{pair}/messages` (attachments/chat). `/me/ledger-entries*` is likewise another domain's row, but because the parent asked, its server-side sync requirements are written up in domain_notes item 15 with the on-device negative-id detail verified in Features/Ledger/LocalLedgerNotebook.swift.

Two things I could not verify and am flagging rather than guessing: the exact success status code the four missing routes should return is my recommendation (204/201), not a client requirement — iOS discards the body on all four; and the localized sentence behind `error_code_already_finalized` is an imperfect fit for a remind-on-settled-debt refusal, which I state in that row rather than pretending a better mapped code exists.

Read-only throughout: no file in either repo was modified, and every network call was an unauthenticated GET.

---

# Appendix C — How to know you are done

## C.1 The routing check

This is the fingerprint test, and it is the one that would have caught the original gap. **401 or 403 means the route exists and is auth-gated. 404 means it is not there.**

```bash
#!/usr/bin/env bash
# probe-contract.sh — every endpoint iOS calls that is missing today.
# Exit 0 = all present. Run against dev first, then prod after deploy.
HOST="${1:-https://dev.qarz-qurs.uz/api}"
fail=0
check() { # method path
  code=$(curl -s -o /dev/null -w "%{http_code}" -X "$1" "$HOST$2")
  if [ "$code" = "404" ] || [ "$code" = "405" ]; then
    printf '  MISSING  %-6s %-42s %s\n' "$1" "$2" "$code"; fail=1
  else
    printf '  ok       %-6s %-42s %s\n' "$1" "$2" "$code"
  fi
}
echo "== private notebook =="
check GET    /me/ledger-entries
check POST   /me/ledger-entries
check GET    /me/ledger-entries/1
check PATCH  /me/ledger-entries/1
check POST   /me/ledger-entries/1/settle
check POST   /me/ledger-entries/1/void
echo "== pair chat =="
check GET    /pairs/1/messages
check POST   /pairs/1/messages
echo "== cash receipts =="
check POST   /receipts
check POST   /receipts/preview
check GET    /me/receipts
check POST   /receipts/1/confirm
check POST   /receipts/1/dispute
echo "== debt nudge & void =="
check POST   /debts/1/remind
check POST   /debts/1/void-request
check POST   /debts/1/void-confirm
check POST   /debts/1/void-decline
echo "== attachments =="
check POST   /attachments
check GET    /attachments
check GET    /attachments/1
check DELETE /attachments/1
echo "== group roster & rename =="
check PATCH  /groups/1
check DELETE /groups/1/members/1
exit $fail
```

Routing is necessary, not sufficient — it proves the route exists, not that the body is right.

## C.2 The contract check

Routing green only means the door opened. For each feature, one authenticated round trip from a TestFlight build against the same environment:

| Feature | The check that actually proves it |
|---|---|
| Notebook | Create an entry on a **phone-only token** (no MyID). It must return 201, not 403. Then settle part of it and confirm `settled_minor` moved and `status` stayed 1. |
| Pair chat | Send a message, then re-read the thread with `before_id` and confirm the same message is not returned twice. |
| Receipts | Record a receipt, confirm it as the counterparty, and check the payer's balance moved by exactly the receipt amount. |
| Debt void | Request a void, decline it as the counterparty, and confirm the debt is still live and the request is closed. |
| Attachments | Upload, list by `attachable_type` + `attachable_id`, re-upload the same file with the same `Idempotency-Key`, and confirm you get **one** row back, not two. |
| Rename | `PATCH /groups/{id}` with a new name returns 200 and the name changed. Today it is a 405. |

## C.3 The one that will bite you

**Tier, not routing.** A notebook route that exists but sits after `routes/api.php:291` will answer **403 `identity.verification_required`** to exactly the users the feature was built for — and the probe above will show it as `ok`, because 403 is not 404. Verify with a phone-only token, not just with any token.

The same trap applies to `GET /me/balances`, `/agreements`, `/me/cash-payment-requests` and every group/pair **read**: those are deliberately before :291 today. Keep them there.

---

# Appendix D — How this document was produced

- Endpoint list extracted mechanically from the `var string: String` switch in `Core/APIEndpoints.swift` (100 path templates), then verb-resolved from the actual call sites — `APIClient.request` defaults to GET, `requestVoid` to POST, `uploadMultipart` hardcodes POST (`Core/APIClient.swift:83-89, 112-119, 147, 192-199`). Indirect call sites that pass an endpoint variable were resolved by reading the helper.
- Backend routes resolved from `git show origin/dev:routes/api.php` with prefix-group nesting and middleware tiers tracked by brace depth (101 declarations → 86 distinct paths).
- Request and response contracts derived from the Swift `Encodable`/`Decodable` types themselves, not from prose — so the field names, types and nullability below are what the client will actually send and accept.
- Live fingerprints: 124 (verb, path) combinations against dev and prod, unauthenticated, with a control probe (`GET /zzz-control-does-not-exist` → 404 on both) to prove 404 means "no route" rather than a catch-all.
- Six domain audits ran in parallel, one per feature area, each covering both sides of its slice.

**What this document does not claim:** that the 84 ✅ endpoints have been re-tested end to end against build 51. It claims their routes exist and their contracts match what iOS sends. Behaviour under load, under concurrency, and under partial failure is out of scope here.
