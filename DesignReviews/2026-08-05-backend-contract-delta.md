# Backend contract delta — remediation brief

**Date:** 2026-08-05
**Backend truth:** `origin/dev` @ `cef12f1` (PHP byte-identical to `f12525a`), snapshot at
`/private/tmp/claude-501/-Users-jakhongirnematov-Desktop-Qarz-Qurs/c578ba81-8ad9-417b-aec6-2d7c2aaf903a/scratchpad/wepay-dev`
**Doc:** `/Users/jakhongirnematov/Downloads/12_MOBILE_INTEGRATION_HANDOFF.md` (summary only — PHP wins)
**iOS:** `/Users/jakhongirnematov/Desktop/Qarz-Qurs`

87 verified findings, deduped to **47 work items**: 7 blockers, 7 high, 20 medium, 13 low.
Never cite `/Users/jakhongirnematov/Desktop/Qarz-Qurs/backend/` — it is a stale hand-authored sketch.

---

## 1. Verdict

**Dead:** the entire cash-loan feature. Every command the app can construct points at a route the backend
deleted (404), and even at the right URL every write would 422 because `APIClient` has no way to send the
required `Idempotency-Key` header. The borrower's *Confirm receipt* button never renders at all, because the
model still decodes `latest_disbursement` — a key that exists nowhere in the backend — so real cash changes
hands and no obligation is ever written. Group-scope cash handovers are equally unconfirmable: the account-wide
inbox is hard-disabled against a route that ships.

**Wrong:** money and state are misreported on the surfaces that matter most. A confirmed cash payment that the
ledger could only partially apply is announced as "Settled · <full amount>". Status `4`
(`AWAITING_BORROWER_RECEIPT` — *you* must act) is labelled "Disbursement in progress". Expiry copy tells the
user the loan became disputed, no debt was recorded, and they should "record it as a new debt" — which would
double-count. A pair expense recorded by the person who did *not* pay silently inverts the creditor. The
acceptance document a Russian- or English-speaking user signs is always rendered in Uzbek.

**Missing:** the whole rewritten lender path (review → 15-minute token → commit), the signed-agreement evidence
screen, the withdraw command, the dispute reason picker, the repayment-terms control on create, `X-Locale`,
`X-Device-ID`/`X-App-Version`, and copy for 35 `cash_loan.*` error codes — while 20 dead `borrow_request.*`
mappings the server no longer emits are still on the books.

---

## 2. Blockers

Ordered by how much of the app they take down.

### B1 — Every cash-loan command endpoint the app can build was deleted server-side (6 × 404)

**Backend.** `routes/api.php:305-345` is the complete cash-loan surface. Under `prefix('pairs/{pair}')` only:
`POST /borrow-requests` (`:308`), `POST /cash-loan-records/review` (`:310`), `POST /cash-loan-records` (`:312`),
`GET /borrow-requests` (`:314`), `GET /borrow-requests/{id}` (`:316`). The commands moved to top level:
`POST /loan-requests/{borrowRequest}/handover|decline|cancel` (`:334-339`) and
`POST /cash-handovers/{cashHandover}/confirm-receipt|dispute|withdraw` (`:340-345`), plus
`GET /loan-requests/{borrowRequest}/agreements` (`:139-141`, behind the narrower `identity.session` gate).
There is no `/decision`, no `/disbursements`, no `/cash/*` route anywhere in the file. The server even
advertises the correct hrefs in `available_actions[]` (`BuildBorrowRequestDataAction.php:109,128-185`).

**iOS.** `Core/APIEndpoints.swift:216-221` declares and `:314-319` builds
`/pairs/{p}/borrow-requests/{id}/decision`, `.../disbursements`, `.../disbursements/cancel`,
`.../cash/handover`, `.../cash/receipt`, `.../cash/dispute`. All six are POSTed from
`Features/Pairs/PairDetailViewModel.swift:599-627` and wired to buttons at
`Features/Pairs/PairChatView.swift:504-522`. A repo-wide grep for `loan-requests`, `cash-handovers`,
`cash-loan-records` across every `.swift` returns **zero** hits.

**Failure.** A lender tapping Accept or Reject on a PENDING request (status `1` still exists) gets 404
`resource_not_found`, which `Core/ErrorMessageResolver.swift:154-161` renders as
"Something went wrong. Please try again." The other four buttons never render for a separate reason (see **B3**).
Combined effect: a borrow request can be created and can then never be advanced, declined, cancelled, confirmed,
disputed or withdrawn by either party.

**Swift change.**
- Delete `Path` cases and string arms at `Core/APIEndpoints.swift:216-221` and `:314-319`.
- Add nine cases, **no `/api` prefix** (`APIEndpoints.baseURL`, `Core/APIEndpoints.swift:9`, already ends in `/api`):
  `cashLoanReview(pairId:)` → `/pairs/\(pairId)/cash-loan-records/review`;
  `cashLoanRecord(pairId:)` → `/pairs/\(pairId)/cash-loan-records`;
  `loanHandover(id:)` → `/loan-requests/\(id)/handover`;
  `loanDecline(id:)` → `/loan-requests/\(id)/decline`;
  `loanCancel(id:)` → `/loan-requests/\(id)/cancel`;
  `loanAgreements(id:)` → `/loan-requests/\(id)/agreements`;
  `cashHandoverConfirmReceipt(id:)` → `/cash-handovers/\(id)/confirm-receipt`;
  `cashHandoverDispute(id:)` → `/cash-handovers/\(id)/dispute`;
  `cashHandoverWithdraw(id:)` → `/cash-handovers/\(id)/withdraw`.
  **The last three take `cash_handover.id`, not the borrow-request id.**
- Delete `decideBorrowRequest` / `startBorrowRequestCashDisbursement` / `markBorrowRequestCashHandedOver` /
  `confirmBorrowRequestCashReceipt` / `disputeBorrowRequestCashReceipt` / `cancelBorrowRequestDisbursement`
  (`Features/Pairs/PairDetailViewModel.swift:599-627`) and the types `BorrowRequestDecisionValue`,
  `BorrowRequestDecisionRequest`, `BorrowRequestDisbursementMethod`, `BorrowRequestDisbursementRequest`
  (`Models/Obligation.swift:1150-1166`).
- **Decline and cancel are different actors, not two halves of `decision`.** `DeclineBorrowRequestAction.php:76-82`
  throws 403 `cash_loan.decline_forbidden` unless the actor is the lender; `CancelBorrowRequestAction.php:79-86`
  throws 403 `cash_loan.cancel_forbidden` unless the actor is *both* borrower and creator; both 409 when
  `initiation_type` is `LENDER_RECORDED_CASH`. Both take `{reason?}` (`nullable|string|max:1000`), no `reason_code`.
  Surface each only when `available_actions` contains `decline` / `cancel_request`.
- Prefer following `available_actions[].href` verbatim (strip exactly one leading `/api`) over rebuilding paths.
  A draft of the model layer, including `APIEndpoints.relativeAPIPath(fromServerHref:)`, is at
  `…/scratchpad/CashLoan.draft.swift`.

---

### B2 — `APIClient` cannot send a per-request header, so `Idempotency-Key` is never sent

**Backend.** `app/Domain/BorrowRequests/Support/CashLoanIdempotency.php:26-37` — `keyFromRequest()` reads
**only** `$request->header('Idempotency-Key')` (its docblock says the header is deliberately kept out of the
validated body so a client cannot fake it) and throws
`ValidationException::withMessages(['_idempotency_key' => ['The Idempotency-Key header must be a valid UUID.']])`
when it is not a UUID; a missing header trims to `""` and always throws. It is an unconditionally-evaluated
argument in all eight commands: `CreatePairBorrowRequestController.php:72`,
`CreatePairCashLoanRecordController.php:48`, `AcceptAndHandOverBorrowRequestCashController.php:51`,
`ConfirmCashHandoverReceiptController.php:48`, `DisputeCashHandoverController.php:47`,
`WithdrawCashHandoverController.php:53`, `DeclineBorrowRequestController.php:33`,
`CancelBorrowRequestController.php:33`. `bootstrap/app.php:63-73` renders it as 422
`{"message":"Validation error.","code":"validation_error","errors":{"_idempotency_key":[...]}}`.
`POST /pairs/{pair}/cash-loan-records/review` is the **only** cash-loan route that does *not* require it
(no `CashLoanIdempotency` import).
No middleware supplies a default — grep for `Idempotency-Key` over `app/` + `bootstrap/` hits only that file.

**iOS.** `Core/APIClient.swift:116-139` (`prepareRequest`) sets exactly four headers — `Content-Type`, `Accept`,
`Accept-Language`, `Authorization` — and none of the six public entry points (`request` / `requestVoid` /
`requestData`, `:64-105`) accepts headers. The transport at `:38-46` is `URLSessionConfiguration.ephemeral`
with no `httpAdditionalHeaders`. Repo-wide, `forHTTPHeaderField` appears only at `Core/APIClient.swift:123,124,129,132`
and `Core/RealtimeService.swift:331-333`. The app's only idempotency concept is the **body** field
`idempotency_key` on `POST /pay` (`Models/PayRequests.swift:149,162,200`) — a different mechanism these
controllers never read.

**Failure.** 422 on 100% of cash-loan writes, unrecoverable by retry. The user is told
"That didn't go through. Check the details and try again." (`ErrorMessageResolver.swift:249-250` →
`error_status_invalid`; `_idempotency_key` is unmapped in
`APIErrorPayload.localizedInvalidFieldNames`, `Core/APIClient.swift:840-875`, so it is dropped) about a header
they cannot influence. Note the ordering: on create, `$request->validate()` (`CreatePairBorrowRequestController.php:32-49`)
runs *before* line 72, so today's visible error is `errors.repayment` (see **B5**); the header is the wall behind it.

**Swift change.**
- Add `headers: [String: String] = [:]` to `APIClient.request` / `requestVoid` / `requestData` and thread it into
  `prepareRequest`, applying it **after** the four defaults so a caller can also override `Accept-Language`.
- Add `CashLoanIdempotencyStore` mirroring `ExecuteIdempotencyStore`
  (`Features/Payments/PayDomainSupport.swift:198-240`): one lowercase UUID per user-visible command intent,
  keyed by a request fingerprint, persisted across sheet dismissal and relaunch, cleared only on a 2xx or a
  non-retryable refusal (`PayViewModel.swift:197` is the existing `clear(for:)` precedent). Reuse of one key
  across *different* actions is safe — the server namespaces the lock per operation
  (`CashLoanIdempotency.php:48-58`).
- Same parameter carries `X-Locale` and the client-attribution headers (see **M2**, **M6**).

---

### B3 — `BorrowRequest` decodes the removed `latest_disbursement`; the borrower is never offered *Confirm receipt*

**Backend.** `BuildBorrowRequestDataAction.php` is the **only** borrow-request serializer, and both list
(`ListPairBorrowRequestsController.php:32-36`) and show (`ShowPairBorrowRequestController.php:32-36`) call it with
`includeDetails: true, viewerId:`. It emits, at `:38-207`:
`creator_id`/`borrower_id`/`lender_id` (`:41-43`), `state` (`:49`, string, built at `:210-237`),
`kind` (`:50`), `initiation_type` (`:51`), `loan_terms_type` (`:52`), `repayment{type,due_date}` (`:53-56`),
`terms{principal_only,interest_free,fees,penalties,late_increase_allowed}` (`:57-63`),
`accepted_at`/`declined_at`/`funded_at`/`settled_at` (`:64-67`), **`cash_handover`** (`:95-107`, object-or-null:
`id, status, failure_reason, handed_over_at, declared_handover_on, receipt_confirmation_expires_at,
completed_at, failed_at, withdrawn_at`; the first three timestamps non-null, the last four nullable),
**`available_actions[]`** (`:109,128-185`: `cancel_request`, `accept_and_handover_cash`, `decline`,
`confirm_cash_receipt`, `dispute_cash_receipt`, `withdraw_cash_handover`, each `{code, method, href}`),
`action_document` (`:110`), `agreement_evidence_href` (`:111-122`). Inside `obligation` (`:196-205`) there is
**no `currency_code`**. `grep -rn latest_disbursement` over the entire snapshot returns **zero** hits — the
`borrow_request_disbursements` table was dropped by
`database/migrations/2026_08_02_000000_add_cash_loan_schema.php:48`.

**iOS.** `Models/Obligation.swift:1013-1054` — `BorrowRequest.CodingKeys` (`:1028-1036`) lists
`id, title, note, status, borrower, lender, obligation, pair_id, amount, currency_code, latest_disbursement,
created_at, updated_at`, decoding `latestDisbursement` at `:1049` into `BorrowRequestDisbursement` (`:1068-1108`),
whose docblock cites a serializer shape that no longer exists. Nothing decodes `cash_handover`,
`available_actions`, `action_document`, `state` or `agreement_evidence_href` (verified by repo-wide grep).
`Features/Pairs/PairChatSections.swift:1799-1824` re-derives the button set locally: `guard request.status == 4`
then `switch request.latestDisbursement?.status`, which — being permanently nil — falls to `default: return []`.
`:1774` gates the handover clock on `request.latestDisbursement?.status == 2`, so it never renders either.

**Failure — money/legal.** On a live `AWAITING_BORROWER_RECEIPT(4)` loan the card shows **zero buttons for both
parties**. `PairChatSections.swift:1818` is the only origin of `.confirmReceipt`/`.disputeReceipt` in the entire
app, so the borrower cannot confirm; `ConfirmCashHandoverReceiptAction.php:270-275` is the only place `FUNDED(6)`
and the obligation are written. `ExpireStaleCashHandoversAction.php:63-69` then sweeps the record to
`EXPIRED_UNCONFIRMED` with **no obligation created**. Real cash left the lender's hands and nothing is on the
ledger. The lender is stranded too: the server offers `withdraw_cash_handover` (`:179-185`) and the app has no
such action at all.

**Swift change.**
- Rewrite `BorrowRequest` (`Models/Obligation.swift:1013-1054`) to the current shape: add `creatorId`,
  `borrowerId`, `lenderId`, `state: String`, `kind: String`, `initiationType: Int`, `loanTermsType: Int`,
  `repayment: LoanRepaymentTerms`, `terms: LoanEconomicTerms`, the four lifecycle timestamps,
  `cashHandover: CashHandover?` (**single object**, `decodeIfPresent` — never an array),
  `availableActions: [LoanAction]` (default `[]` — absent on history rows),
  `actionDocument: CashLoanAcceptanceDocument?`, `agreementEvidenceHref: String?`.
  Keep `handedOverAt` / `declaredHandoverOn` / `receiptConfirmationExpiresAt` non-optional inside `CashHandover`
  and the four resolution timestamps optional.
- Delete `BorrowRequestDisbursement` (`:1068-1108`).
- Delete `PairBorrowRequestCard.availableActions` (`PairChatSections.swift:1799-1824`) entirely and render one
  button per `available_actions` entry, in server order, dispatching on `code` — per handoff §19.9,
  "never derive available actions yourself". This also removes the hidden dependency on statuses `3`/`5`,
  which no longer exist.
- Delete the hydration pass at `PairDetailViewModel.swift:454-500` (see **L14**) — it exists solely to fill
  `latest_disbursement` and can never succeed.

---

### B4 — The acceptance document has no producer, so `handover` and `confirm-receipt` are unmeetable

**Backend.** `AcceptAndHandOverBorrowRequestCashController.php:31-40` and
`ConfirmCashHandoverReceiptController.php:32-41` both require `'accepted_terms' => ['required','accepted']` and
`'accepted_document_hash' => ['required','string','regex:/^[a-f0-9]{64}$/']`;
`CreatePairCashLoanRecordController.php:30-40` requires the same two plus `'review_token' => ['required','uuid']`.
The hash must equal the `content_hash` of the **localized** document the server rendered:
`BuildCashLoanAcceptanceDocumentAction.php:409-430` (`localizedDocument` strips `presentation`, stamps
`display_locale` and **re-hashes over the localized text**) and `:440-464` (`resolveAcceptedDocument` returns null
unless `display_locale` matches *and* `hash_equals`), surfacing as 409 `cash_loan.document_hash_mismatch`
(`AcceptAndHandOverBorrowRequestCashAction.php:208`, `ConfirmCashHandoverReceiptAction.php:235`,
`CreatePairCashLoanRecordAction.php:146`). The document is served as `action_document` on the detail response
(`BuildBorrowRequestDataAction.php:110,150-152,174-177`) and as `acceptance_document` on the review response
(`CreatePairCashLoanReviewController.php:91-94`). The client never recomputes SHA-256 — it echoes the
`content_hash` it was served.

**iOS.** No `action_document` key on `BorrowRequest` (`Models/Obligation.swift:1028-1036`); no Swift type for
`loan_terms` / `display_locale`. Worse, the three cash calls send **no body at all**:
`Features/Pairs/PairDetailViewModel.swift:613-623` route through `mutateBorrowRequest(endpoint:)`, whose
signature defaults `body: Encodable? = nil` (`:692`).

**Failure.** After the routes are fixed: 422 (missing `accepted_terms` / `accepted_document_hash`), or 409
`cash_loan.document_hash_mismatch` on a stale/foreign-locale hash. Since confirm-receipt is the sole
obligation-creating event, **no cash loan can ever become a debt**.

**Swift change.**
- Add `CashLoanAcceptanceDocument` decoding `document_type`, `version`, `display_locale`, `agreement_hash`,
  `lender_document_hash?`, `loan_terms` (nested `lender`/`borrower`/`principal`/`repayment`/`economic_terms`),
  `memo`, `cash_handover?`, `activation_rule?`, `title`, `acceptance_text`, `checkbox_label`, `legal_note`,
  `content_hash` (**non-optional**).
  The existing `ObligationAcceptanceDocument` (`Models/Obligation.swift:~640-760`) already models
  `content_hash` (`:690`), `acceptance_text` (`:701`), `checkbox_label` (`:702`), `legal_note` (`:703`) and can
  be reused/extended rather than duplicated.
- Render `title` / `acceptance_text` / `checkbox_label` / `legal_note` **verbatim** — never through `.localized`.
  (Contrast the obligation flow, where `Models/Obligation.swift:805-817` deliberately substitutes app copy for
  `documentType == "obligation_acceptance"`; cash-loan document types are
  `cash_loan_lender_handover_declaration` / `borrow_request_lender_handover_declaration`, so that override must
  **not** be extended to them — doing so would show app prose while signing the hash of server prose.)
- Gate the CTA on a checkbox and POST `{ "accepted_terms": true, "accepted_document_hash": <content_hash> }`.
  Do not compute the hash client-side; do not send `agreement_hash`.
- Pin the locale for the whole round trip (see **M2**).

---

### B5 — `POST /pairs/{pair}/borrow-requests` omits the required `repayment` object

**Backend.** `CreatePairBorrowRequestController.php:32-51`:
`'repayment' => ['required','array']`, `'repayment.type' => ['required','string', Rule::in(['on_demand','fixed_date'])]`,
`'repayment.due_date' => ['prohibited_unless:repayment.type,fixed_date','required_if:repayment.type,fixed_date','date_format:Y-m-d','after_or_equal:today']`,
`'currency_code' => ['required','string', Rule::in([CurrencyCodeEnum::UZS->value])]` (`:36`, upper-cased at `:28-30`),
and `'due_date'|'interest'|'interest_rate'|'apr'|'fee'|'penalty' => ['prohibited']` (`:45-50`).
Domain re-checks: `cash_loan.currency_unsupported` (`CreatePairBorrowRequestAction.php:57-63`),
`cash_loan.due_date_required` (`:76-83`), `cash_loan.due_date_not_allowed` (`:85-91`),
`cash_loan.due_date_past` (`:93-100`). (`Rule::in` fires first, so the controller's `validation_error` is what
the client actually sees.)

**iOS.** `Models/Obligation.swift:1138-1148` — `CreateBorrowRequestRequest` encodes only
`title`, `amount`, `note`, `currency_code`. `Features/Pairs/PairDetailViewModel.swift:555,577-587` builds and
POSTs exactly that (the function signature itself has no repayment parameter). The sheet
(`Features/Pairs/PairChatPresentations.swift:130-472`) renders title, amount, currency, note — **no
repayment-type control and no due-date picker** — while its CTA validity gate (`:168-170`) checks only title and
amount. Repo-wide grep for `repayment` in Swift returns only unrelated comments and two localization keys.

**Failure.** 422 `validation_error` with `errors.repayment: ["The repayment field is required."]` on **every**
submission, with every possible input. Additionally the sheet's currency picker
(`PairChatPresentations.swift:144,150-152,215,322-339`) is fed from the global `/enums` list via
`PayFlowCurrencySupport.currencyOptions` (`Features/Payments/PayFlowSupport.swift:195-206`), so 75 of the 76
offered codes are guaranteed 422s; before `/enums` lands the seed is still `["UZS","USD"]`
(`Core/AppPreferences.swift:33`), so USD is selectable on a cold launch.

**Swift change.**
- Add `let repayment: Repayment` to `CreateBorrowRequestRequest` with
  `Repayment { let type: String /* on_demand|fixed_date */; let dueDate: String? /* "yyyy-MM-dd" */ }`,
  keys `repayment` / `type` / `due_date`; **omit** `due_date` entirely for `on_demand`.
  Never add any of the six prohibited top-level keys.
- Add a segmented on-demand / fixed-date control plus a `DatePicker` floored at today to `PairBorrowRequestSheet`.
- Hard-pin the currency to `"UZS"` — drop the picker, show a static suffix on the amount field. The sibling
  `PairConsolidationSheet` (`PairChatPresentations.swift:477-487`) is **legitimate** and must keep its full list
  (`CreatePairObligationConsolidationController.php:25` uses `Rule::in(CurrencyCodeEnum::values())`).
- Extend `isFormValid` so the CTA is disabled until repayment terms are valid, rather than failing at submit.

---

### B6 — Dispute has no `reason_code`; withdraw has no client code at all

**Backend.** `DisputeCashHandoverController.php:27-39` — `reason_code` required,
`Rule::in(['cash_not_received','amount_wrong','other'])`; `reason` `['nullable','required_if:reason_code,other','string','max:1000']`;
re-checked at `DisputeCashHandoverAction.php:39-45` (422 `cash_loan.dispute_reason_required`).
`WithdrawCashHandoverController.php:27-45` — `reason_code` required,
`Rule::in(['recorded_in_error','cash_not_handed_over','wrong_terms','duplicate_record','other'])`, same `reason` rule;
`WithdrawCashHandoverAction.php:104-111` 403s `cash_loan.withdrawal_forbidden` unless the actor is both
`lender_id` and `handed_over_by_user_id`; `:123-132` sets handover `WITHDRAWN_BY_LENDER(8)` / request `(11)`.
Both are accepted in **any** unresolved state, including `DISPUTED(9)` and `EXPIRED_UNCONFIRMED(10)`
(`CashHandoverState.php:30-45`).

**iOS.** `Features/Pairs/PairDetailViewModel.swift:621-623` posts dispute with `body: nil` to the dead
`/cash/dispute` path; the only UI is a static `confirmationDialog` message
(`PairChatSections.swift:468-469` → `borrow_confirm_dispute_message`, `Resources/en.lproj/Localizable.strings:1062`).
`grep -rni withdraw --include=*.swift` returns **zero** hits repo-wide — no endpoint, no view model, no UI, no strings.
`grep -rn reason_code` in Swift: zero.

**Failure.** The borrower's only defence against a handover they never received, and the lender's only exit from
a handover recorded in error, are both unusable. Because `confirm_cash_receipt` stays advertised in
`EXPIRED_UNCONFIRMED` and `DISPUTED`, an in-error handover remains permanently convertible into a real
obligation while the lender has no retraction path.

**Swift change.**
- Two **separate** request types with **separate** enums:
  `DisputeCashHandoverRequest { reason_code: String; reason: String? }` (3 cases) and
  `WithdrawCashHandoverRequest { reason_code: String; reason: String? }` (5 cases).
- One reason-picker sheet, parameterised by the code list, with a free-text field that is required client-side
  when `other` is selected and capped at 1000 chars. Do **not** reuse `CashDisputeReasonAlert`
  (`Features/Payments/PayFlowActionComponents.swift:70-108`) as-is — it is free-text-only and belongs to the
  cash-payment-request flow, whose controller takes only a nullable `reason`.
- Add `withdrawCashHandover(cashHandoverId:reasonCode:reason:)`, surfaced only when `available_actions`
  contains `withdraw_cash_handover`.
- Keep decline/cancel on a plain optional `reason` — do **not** send `reason_code` there.

---

### B7 — Group-scope cash handovers can never be confirmed; the inbox is hard-disabled against a route that ships

**Backend.** `routes/api.php:152-153` registers `GET /me/cash-payment-requests` →
`ListCashPaymentRequestsController` inside the `identity.verified` group;
`ListCashPaymentRequestsController.php:17-28` validates `page`/`per_page` (max 100) and answers via
`PaginatorResponse::format`; `ListUserCashPaymentRequestsAction.php:26-39` returns every PENDING row
`where payer_id = $userId OR receiver_id = $userId` — explicitly the receiver's inbox. It is the only
account-wide source: `ExecutePayCoreAction.php:392-395` echoes rows only in the **payer's** own `POST /pay`
response, and `GetPairHistoryAction.php:243-259` re-emits them **pair-scope only** (there is no group history route).

**iOS.** `Features/Activity/ActivityViewSupport.swift:355-361` hard-codes
`static let current: ActivityCashRequestInboxAvailability = .localOnly`, justified by a comment citing wepay
dev `7d7e9f7` ("`GET /me/cash-payment-requests` does not exist on the real backend") — stale against `cef12f1`.
`Features/Activity/ActivityView.swift:326-329` guards every call on `== .serverListed`, so the complete
paginated fetch at `ActivityViewModel.swift:377-431` is dead from all four triggers (`:224, :302, :318, :338`)
and `Core/APIEndpoints.swift:147/256/365` is dead code. Consequently the only writer of
`AppState.adoptedCashPaymentRequests` is the payer-side broadcast
(`Features/Payments/PayViewModel.swift:204-210` → `ActivityView.swift:232-234`), and
`App/AppState.swift:132-147` documents `pendingCashPaymentRequestCount` as "structurally always 0".
`Features/Groups/GroupDetailChatView.swift:364-365` shows only `pendingOutgoingCashPaymentRequests`
(payer-side, `AppState.swift:709-712`).

**Failure.** In group scope the receiver has **no surface anywhere** that can reach
`POST /cash-payment-requests/{id}/confirm|dispute` (`routes/api.php:364-369`), so a group `POST /pay` can never
be settled: the obligation stays reserved by `PreviewPayCoreAction.php:322-328` while nobody can confirm.
Account-wide, the Activity badge (`Features/Main/MainTabView.swift:70`) and Home's pending-cash banner
(`Features/Home/HomeView.swift:205-213`) are permanently 0, and the card carries copy that is false against
this backend (`Resources/en.lproj/Localizable.strings:1282-1283`: "Handovers started on another device, or
before you opened the app, aren't listed here."). Pair scope survives only because pair history re-emits the
rows and `Features/Payments/PayFlowComponentSupport.swift:121-131` grants the receiver `.confirm`/`.dispute`
there.

**Swift change.**
- Set `ActivityCashRequestInboxAvailability.current = .serverListed`
  (`Features/Activity/ActivityViewSupport.swift:361`) and delete the
  `guard … == .serverListed` early return at `Features/Activity/ActivityView.swift:327`.
  This also zeroes `limitationNotice` (`:366-372`) and `emptyStateNotice` (`:383-389`), removing the false copy.
- Wire a **receiver-visible** group surface: `GroupDetailChatView` must read incoming requests, not only
  `pendingOutgoingCashPaymentRequests`.
- Delete the now-false comments at `PayViewModel.swift:4-6,200-203`, `AppState.swift:136-146`,
  `ActivityViewModel.swift:418-424`, `ActivityViewSupport.swift:355-361` — they will otherwise re-teach the
  next author that the route is missing.
- Ship with **H1** (the 24-hour pruning) and **M12** (the 404 latch); flipping the flag alone re-enables a fetch
  whose results are then silently pruned or latched off.

---

## 3. High

### H1 — 24-hour local pruning deletes still-PENDING server rows
`cash_payment_requests.expires_at` is created nullable
(`database/migrations/2026_05_02_000003_create_cash_payment_requests_tables.php:31`) and **nothing ever writes it**
— `ExecutePayCoreAction.php:297-309` omits it, no scheduler sweeps it (`routes/console.php:34,38` cover only
borrow requests), and `ListUserCashPaymentRequestsAction.php:14-19` documents this in prose. A PENDING request is
actionable forever and keeps its obligation reserved (`PreviewPayCoreAction.php:322-328`).
`App/AppState.swift:763-779` prunes any pending row older than `window: 24 * 60 * 60`; because `expiresAt` is
always nil the window branch always decides. Applied on read (`:701-703`), adopt (`:739`), replace (`:755-757`)
and restore (`:803-809`). `ActivityViewModel.swift:407-408` does **not** prune, so the two sets disagree.
**Failure:** a receiver who does not open the app for a day gets badge 0, no Home needs-action section, and the
payer loses the group-chat row plus its Cancel button, while the money stays reserved server-side.
**Change:** in `prunedCashPaymentRequests` keep only the terminal-status filter (`request.status == .pending`)
plus a real `expiresAt` check if the column is ever populated. Delete the `window` parameter.

### H2 — Receiver never sees `shortfall_amount`: a confirm that applied nothing reports the full amount as settled
`ConfirmCashPaymentRequestAction.php:72-113` clamps each allocation to the obligation's current remaining,
computes `$shortfall = max($locked->amount - $appliedTotal, 0)`, and still saves CONFIRMED with HTTP 200; when
every allocation clamps to zero, `confirmed_payment_id` is null (`:102`) and `shortfall_amount` equals the full
amount. `CashPaymentRequestFormatter.php:29` emits it. Backend tests cover both cases
(`tests/Feature/PaymentNettingFixesTest.php:197-238, 239-271`).
iOS defines `cashRequestShortfallText` (`Features/Payments/PayFlowComponentSupport.swift:228-242`) but its only
call site is the **payer's** post-execute card (`PayFlowSections.swift:583`), where every row is PENDING with
shortfall 0. The receiver's surfaces render nothing: `Features/Activity/ActivityView.swift:411-421` builds
`ActivitySettledCashConfirmation` from the **pre-confirm** request and discards the response
(`ActivityViewModel.swift:604-621` returns `Bool`; `AppState.prunedCashPaymentRequests:768-769` drops the
confirmed row immediately). `Features/Pairs/PairChatSections.swift:1437-1441` renders only
`cashRequestFailureReasonText`, which deliberately suppresses the server's `"Partially recorded: …"` sentence
(`PayFlowComponentSupport.swift:263-266`) on the grounds that the shortfall text "already states that same fact".
**Failure:** headline reads `Settled · <full amount>` while the remainder is still open. The permanent pair-chat
row (`GetPairHistoryAction.php:243-259` returns CONFIRMED rows too, decoded at `Models/Pair.swift:418-420`) keeps
saying so forever. Reachable when shares recompute downward —
`DecideExpenseParticipantAction.php:129` re-runs `CreateObligationsFromExpenseAction`, which force-fills a
smaller `amount` when the obligation has no allocations (`:233-240`), and a pending cash reservation is not an
allocation.
**Change:** have `ActivityViewModel.performCashPaymentRequestAction` and `PayViewModel.mutateCashPaymentRequest`
return the decoded `CashPaymentRequest` (they already hold `response.data`); build the settled card from that;
render `cashRequestShortfallText` and treat `confirmed_payment_id == nil` / `shortfall == amount` as its own
headline, not "Settled". Add the same to the pair-chat cash row and un-suppress the `"Partially recorded:"` reason.

### H3 — Lender-initiated review → record flow has no UI at all
`routes/api.php:310-313`. `CreatePairCashLoanReviewController.php:34-61` validates `principal_amount`
(decimal-2, >0, ≤ `Money::MAX_MAJOR`), `currency_code` ∈ {UZS}, `cash_handed_over_on`
(`date_format:Y-m-d` + `before_or_equal:today`), `repayment.type`, `repayment.due_date`
(`prohibited_unless`/`required_if` + `after_or_equal:cash_handed_over_on`), `title` ≤255, `note` ≤2000, and
**prohibits** `interest|interest_rate|apr|fee|penalty`; returns 201 with
`{review_token, review_expires_at, normalized_terms, acceptance_document}` (`:78-96`). TTL is 15 minutes
(`CreatePairCashLoanReviewAction.php:23,153`). **This route takes no `Idempotency-Key`.** Commit:
`CreatePairCashLoanRecordController.php:30-40` (`review_token` uuid + `accepted_terms` + `accepted_document_hash`),
with 404 `cash_loan.review_not_found`, 409 `cash_loan.review_expired`, 409 `cash_loan.review_already_used`
(`CreatePairCashLoanRecordAction.php:106-129`).
iOS: no `Path` case, no models, no sheet — the only creation UI is the borrower-asks `PairBorrowRequestSheet`.
**Failure:** the dominant local case ("I already gave the cash, record it") cannot be started. Partial
workaround exists — `Features/Pairs/CreatePairDebtView.swift:64-91` posts `direction: they_owe_me` — but it
produces a plain Debt with no acceptance document, no `cash_handed_over_on` and no receipt lifecycle.
**Change:** two-screen flow. Step 1 posts the review with **no** `Idempotency-Key`; step 2 renders
`acceptance_document` verbatim with a live countdown off `review_expires_at`, and commits
`{review_token, accepted_terms: true, accepted_document_hash}` **with** `Idempotency-Key`. On
`review_expired`/`review_already_used`, return to step 1 with a fresh token — never retry the commit.

### H4 — Pair expense create never sends `paid_by_user_id`, so the creator is always made the creditor
`CreatePairExpenseController.php:39` accepts it (`nullable|integer|exists:users,id`), forwards at `:77`;
`CreatePairExpenseAction.php:62` does `$paidByUserId ??= $actorId;`. The payer becomes creditor of every
obligation (`CreateObligationsFromExpenseAction.php:69,250`) and the creditor named in the signed acceptance
document (`BuildObligationAcceptanceDocumentAction.php:36`), persisted at `FinalizeExpenseCoreAction.php:174`.
**No endpoint anywhere accepts `paid_by_user_id` on update or finalize** — there is no second chance.
`Features/Expenses/CreateExpenseSupport.swift:209-318` (`CreatePairExpenseDraft`/`Submission`) has no payer
field; `Features/Pairs/CreatePairExpenseView.swift:285-294` omits the argument; `ExpenseDomainSupport.swift:161-171,214-224`
therefore sends nothing. The **group** form already does it right (`Features/Expenses/CreateExpenseView.swift:417`
→ `CreateExpenseSections.swift:167-175 CreateExpensePayerPicker`).
**Failure:** Bek pays, Aziz records → the obligation says "Bek owes Aziz", and Bek is served an acceptance
document naming Aziz as creditor.
**Change:** add `paidByUserId: Int?` (defaulting to the current user) to `CreatePairExpenseDraft` and
`CreatePairExpenseSubmission`, render a payer picker from the already-fetched `pairUsers`, and pass
`paidByUserId: submission.paidByUserId` at `CreatePairExpenseView.swift:285`. No request-struct change is needed —
`CreatePairExpenseRequest`/`CreatePairExpenseCustomRequest` already encode the key.

### H5 — OTP resend countdown is global, not per-phone
`RequestPhoneOtpAction.php:64-116` keys both throttles strictly on the normalized phone (60 s cooldown at
`:70-74`; hourly cap at `:93-107` with `retry_after` up to 3600). A different number has an entirely separate window.
`Features/Auth/AuthViewModel.swift:211-227` (`setPhoneDigits`) clears `phoneConfirmationExpiresAt`, `otpCode`,
`isPhoneOTPSent`, `refusedOTPAttempts` and the persisted challenge — but never `resendAvailableAt`, which is
only ever written (`:530,554,650`) and never nil'd. Same omission in `restartVerificationFromPhone` (`:884-897`).
`Features/Auth/AuthStep1PhoneView.swift:52-55,140-154` gates Send on it; `:630-634` gates Resend.
**Failure:** the typo path. Correct the digits and Send reads "Resend code in 47 s", disabled, for a number the
server would accept immediately; after the hourly cap trips on the wrong number the correct one is locked out
for up to 59 minutes. Recovery exists only via force-quit (undiscoverable).
**Change:** in the `normalized != phone` branch of `setPhoneDigits`, and in `restartVerificationFromPhone`, set
`resendAvailableAt = nil`. Better: store `(phone, Date)` and have `sendWaitRemaining` / `resendSecondsRemaining`
return 0 when the stored phone differs.

### H6 — Status/state vocabulary is two enums out of date
`BorrowRequestStatusEnum.php:13-21`: `PENDING=1, DECLINED=2, AWAITING_BORROWER_RECEIPT=4, FUNDED=6, SETTLED=7,
CANCELLED=8, DISPUTED=9, EXPIRED_UNCONFIRMED=10, WITHDRAWN_BY_LENDER=11` — **there is no 3 and no 5**.
`CashHandoverStatusEnum.php:13-17`: `2, 3, 6, 7, 8` — no 1, 4 or 5. `CashHandoverState.php:26-34` keeps
`DISPUTED(9)` and `EXPIRED_UNCONFIRMED(10)` **unresolved on purpose**. `BuildBorrowRequestDataAction.php:210-237`
also emits a derived `state` string including `receipt_confirmation_expired`, which has no numeric status.
iOS: `Features/Pairs/PairChatSections.swift:489-502` maps 3 → `borrow_status_awaiting_disbursement`,
**4 → `borrow_status_disbursement_in_progress`** ("Disbursement in progress",
`Resources/en.lproj/Localizable.strings:135`), 5 → `borrow_status_retry_available`, and returns nil for 10/11;
`:506-517` maps handover 1/4/5 and nils 7/8; `:381` `terminalStatuses = [2, 6, 7, 8, 9]`;
`:1786-1797` `statusColor` gives 3/5 warning and leaves 10/11 grey; `Features/Pairs/PairChatView.swift:783-790`
`isOpenHistoryItem` returns `[1,3,4,5].contains(status)`. `state` is not in `CodingKeys` at all.
**Failure:** status 4 (cash is out, *you* must confirm) is labelled as a disbursement in progress; 10 and 11
render no pill and stay pinned as live because they are not terminal; DISPUTED is treated as finished though the
borrower can still confirm it into FUNDED; 6 (FUNDED = an active loan) is wrongly listed as terminal;
`isOpenHistoryItem` drops 10, so `MoneyChatContextSupport.swift:167-176` renders "Everything is settled" over a
live cash loan.
**Change:** decode `state: String` and drive **all** pill copy and colour off it (handoff §11.8: "prefer `state`
for copy; use `status` for logic"), covering `requested, declined, awaiting_borrower_receipt,
receipt_confirmation_expired, active, settled, cancelled, disputed, expired_unconfirmed, withdrawn_by_lender`.
Delete `PairTimelineStatusCopy.disbursement` entirely. Replace `terminalStatuses` with
`availableActions.isEmpty` (server-driven, per **B3**); if a set is still needed use `[2, 7, 8, 11]`.
Set `isOpenHistoryItem` to `[1, 4, 6, 9, 10]`.

### H7 — Handover clock and expiry copy state a contract that no longer exists
`config/borrow_requests.php:6` — `cash_handover_timeout_hours` defaults to **72**, and the exact per-record
deadline is on the wire (`BuildBorrowRequestDataAction.php:103`, non-null;
`GetCashLoanAgreementEvidenceAction.php:190`). The sweep runs every 15 min
(`routes/console.php:34-36`) and moves the record to **`EXPIRED_UNCONFIRMED(10)`**, not DISPUTED
(`ExpireStaleCashHandoversAction.php:63-69`), and `ConfirmCashHandoverReceiptAction.php:151-157,256-257,288-289`
explicitly allows a **late confirm**, stamping `late_confirmation: true` while still creating the obligation at `:275`.
iOS: `Features/Pairs/PairChatSections.swift:587` `PairBorrowHandoverClock.timeoutHours = 24`, whose docblock
(`:571-586`) asserts the value is an assumption because "No payload carries it" and that at the cutoff the
request flips to DISPUTED with the cash gone — all three claims now false.
`Resources/en.lproj/Localizable.strings:1304-1308` — `borrow_handover_deadline`/`_you`/`borrow_handover_window`/`_you`
all say "…After that the request becomes disputed and no debt is recorded"; `borrow_disputed_no_debt` (rendered
for status 9 at `PairChatSections.swift:1764-1772`) says "…no debt was recorded for this request. If the money
did change hands, **record it as a new debt**."; the lender's pre-handover dialog repeats it at `:1058`.
**Failure:** the status-9 sentence is user-visible today and instructs an action that double-counts the obligation
the moment either party later confirms the original. The deadline sentences will render wrong (24 h vs 72 h) the
moment **B3** repairs the clock's data source.
**Change:** delete `PairBorrowHandoverClock.timeoutHours` and `deadline(from:)` and render the countdown from
`cash_handover.receipt_confirmation_expires_at`. Rewrite all five strings in en/ru/uz: expiry →
`expired_unconfirmed`, still confirmable and still withdrawable, and **no new debt should be created**. Drive
the terminal notice off `state`, not off `status == 9`.

---

## 4. Medium

### M1 — 35 `cash_loan.*` codes unmapped; 20 dead `borrow_request.*` mappings still present
Backend emits 35 distinct `cash_loan.*` `codeKey`s across `app/Domain/BorrowRequests/**`, rendered as
`{message, code}` by `bootstrap/app.php:138-146`: e.g. `invalid_state` (409, ×11),
`idempotency_key_reused` (409, ×8), `already_resolved` (409, ×4), `document_hash_mismatch` (409, ×3),
`agreement_terms_changed` (409, ×3), `borrower_ineligible` (409, ×3), the six `*_forbidden` (403),
`review_expired`/`review_already_used` (409), `review_not_found` (404),
`due_date_*`/`principal_invalid`/`dispute_reason_required`/`handover_date_future` (422).
`Core/ErrorMessageResolver.swift` maps **none** of them (repo-wide grep for `cash_loan` returns 0 in Swift and
in all three `.strings`), while `:340-347`, `:429-433` and `:556-573` map ~20 `borrow_request.*` codes the server
no longer emits. **Keep `borrow_request.amount_invalid` (`:482`) — it is still live**
(`CreatePairBorrowRequestAction.php:69`).
Unmapped 409s fall to `statusKey(forStatus:)` (`:143-163`) → `unknown_error_message`
("Something went wrong. Please try again.") — advice that is affirmatively wrong for a reused idempotency key,
a stale hash or an expired review token.
**Change:** delete the dead block, add a `cash_loan.*` block grouped by the user's next move — refetch-and-retry
(`document_hash_mismatch`, `document_integrity_failed`, `agreement_terms_changed`, `reviewed_document_missing`,
`review_expired`, `review_not_found`, `review_already_used`), wrong-actor (`*_forbidden` → existing
`error_code_lender_only` / `error_code_borrower_only`), already-done (`already_resolved`,
`handover_already_recorded`, `obligation_conflict`, `idempotency_key_reused`), counterparty-not-verified
(`borrower_ineligible`, `lender_ineligible`, `party_ineligible`), input (`principal_invalid`, `due_date_*`,
`currency_unsupported`, `handover_date_future`, `dispute_reason_required`). Have
`document_hash_mismatch` / `agreement_terms_changed` / `review_expired` additionally trigger a detail refetch.
Regenerate the table by grepping `codeKey:` in the snapshot, not from the handoff doc.

### M2 — `X-Locale` is never sent; acceptance documents always render in Uzbek
`BuildBorrowRequestDataAction.php:252-259` and the four cash-loan controllers
(`CreatePairCashLoanReviewController.php:27`, `CreatePairCashLoanRecordController.php:27`,
`AcceptAndHandOverBorrowRequestCashController.php:28`, `ConfirmCashHandoverReceiptController.php:29`) read
`$request->header('X-Locale', $request->input('locale', 'uz'))`. `BuildCashLoanAcceptanceDocumentAction.php:409-430`
re-hashes over the localized text and `:440-464` accepts only a hash whose `display_locale` matches.
`normalizeLocale` (`:466-471`) whitelists **only `uz` and `en`** — `ru` collapses to `uz`, and the presentation
arrays (`:333-372`) contain no Russian text at all.
iOS sends only `Accept-Language` (`Core/APIClient.swift:129,149-157`), which no API path reads for locale
(`CorrelateRequests.php:141-145` uses it for a log field; no API middleware calls `App::setLocale`; the only
`SetAdminLocale` is wired in `routes/admin.php:28`). `X-Locale` appears nowhere in the Swift.
**Change:** set `X-Locale` in `prepareRequest` for **every** request from `LocalizationManager.storedLanguage`
(`Core/LocalizationManager.swift:72-75` already exposes `en`/`uz`/`ru`), mapping `.russian → "en"` (readable
fallback; anything unmapped silently becomes `uz`). **Pin the value for the whole acceptance round trip** —
capture the locale that produced `content_hash` and resend that exact value on the POST, even if the user
switches language in between, or the accept 409s `cash_loan.document_hash_mismatch`.
Show a one-line notice when a `ru` user is about to sign a non-Russian document. See **Q1**.

### M3 — Non-ACTIVE accounts: permanent MyID loop, never told they are suspended
`VerifyPhoneOtpAction.php:88-96` lets SUSPENDED sign in; `CompleteMyIdVerificationAction.php:316-322` lets
SUSPENDED complete MyID and mints an identity-verified token; but
`IdentitySessionAccess.php:16-29` (`allowsVerifiedAccess`) requires `UserStatusEnum::ACTIVE`, so
`MeController.php:28` reports `requires_identification: true` forever and
`EnsureIdentityVerified.php:26-32` 403s every gated route. `MeController.php:40` does ship the real `status`.
Compounding it, `CompleteMyIdAuthController.php:118` computes its own `requires_identification` from
`identification_status` **alone**, and `AppState.swift:249-252` returns `.verified` whenever
`hasTrustedMyIDCompletion` is set (written unconditionally on a 200 at `AuthViewModel.swift:826,867`), while
`AppState.swift:1060-1062` clears it **only** if `/me` says verified.
iOS reads `status` in exactly one place — a cosmetic Profile pill
(`Features/Profile/ProfileViewSupport.swift:34,57-65` → `ProfileViewSections.swift:57-68`,
`status_suspended` = "Suspended") — which is unreachable during onboarding, where a re-signing-in suspended user
is pinned (`AppState.swift:388-403` → `markOnboardingStep(3)`).
**Failure:** every gated call 403s, each 403 re-opens MyID, MyID succeeds, nothing changes — an unbreakable loop
burning real MyID attempts, with the only sentence being the false "Verify your identity with MyID to continue."
**Change:** read `currentUser?.status` in `AppState.identityAccessState` / `identityProfileState`; when
`.suspended` or `.blocked`, return a new terminal `.accountRestricted` state, suppress
`presentIdentityVerificationRequest` and the step-3 jump in `handleServerIdentityVerificationRequired`
(`AppState.swift:388-405`), and render a non-retryable "account suspended, contact support" screen
(`error_code_user_inactive` copy already exists in all three `.lproj`). Change `AppState.swift:1060` to
`if user.identityAccessState != .unknown { hasTrustedMyIDCompletion = false }`, and stop treating the completion
response's `requires_identification` as equivalent to `/me`'s.

### M4 — `identification.passport_expires_on` is never decoded
`MeController.php:85` emits it (null on the redacted branch, `:48`), populated from MyID at
`CompleteMyIdVerificationAction.php:226,751-759`, backed by migration `2026_08_02_000002`.
`IdentitySessionAccess.php:19-24` fails `allowsVerifiedAccess` once `User::passportExpired()`
(`app/Domain/Users/Models/User.php:157-161`) is true.
`Models/User.swift:848-863` — `UserIdentificationSnapshot` has no expiry property or CodingKey (repo-wide grep: 0).
**Failure:** on the day the passport lapses `/me` silently flips and every gated call 403s; the app can only say
"Verify your identity with MyID" — the same sentence a brand-new user sees — with no warning in the weeks before.
**Change:** add `let passportExpiresOn: String?` (key `passport_expires_on`), parse with `DateParser`, show a
warning band in Profile within ~30 days, and word the re-verify prompt as "your passport expired on <date>" when
past. Treat `nil` as "no known expiry", never as expired.

### M5 — MyID completion 409s do not clear the session, so step 4 retries a dead verification
Reachable: `identity.verification.subject_mismatch` (`CompleteMyIdVerificationAction.php:524-530` — the scanned
document differs from the typed passport number: an ordinary user error),
`identity.verification.session_mismatch` (`:344-350`, `:415-423`),
`identity.verification.session_not_closed` (`:336-341`), `identity.profile.existing_pinfl_missing` (`:542-551`).
`Features/Auth/AuthViewModel.swift:902-932` clears the session only for `.codeAlreadyUsed` and the raw
`identity.verification.already_completed` (`:952`); everything else takes the `else` at `:930-932`, leaving
`myIDSDKSession`/`myIDVerificationId` standing, so `Features/Auth/AuthVerifyOTPView.swift:212-227` relaunches the
same SDK session against the same spent verification id and earns the identical 409 — the exact trap the
comment at `AuthViewModel.swift:920-924` documents. No copy exists, so `statusKey(409)` yields
"Something went wrong. Please try again."
Note `Core/ErrorMessageResolver.swift:294-296` **asserts as fact** that the backend never emits
`session_mismatch` — false — and `QarzQursTests/AppCapabilitiesTests.swift:393` repeats it.
**Change:** widen the spent-verification branch to `rawFailureCode?.hasPrefix("identity.verification.") == true`
plus `identity.profile.existing_pinfl_missing`, call `clearCurrentMyIDSession()` + `go(to: 3)`, and add per-code
copy. `subject_mismatch` should reuse the existing `auth_myid_details_mismatch` copy and the
`clearCurrentMyIDSession() + go(to: 3)` behaviour already at `AuthViewModel.swift:311-313`.
Do **not** map the 502 `identity.myid.*` family — `error_status_server` is the truthful message there.
Delete the stale comment at `:294-296`.
(`session_not_closed` per handoff means "wait / re-run SDK", so keep the same-session relaunch for it;
`session_binding_missing` is unreachable for rows this backend creates.)

### M6 — Acceptance evidence stores null `device_id` / `app_version` / `locale`
`RecordObligationAcceptanceSnapshotAction.php:73-77` and `RecordLegalAcceptancesAction.php:44-47` persist
`device_id`, `app_version`, `locale` onto the immutable acceptance rows. The four participant-decision
controllers (`Pairs/Debts/DecidePairDebtParticipantController.php:32-34,44-48`;
`Pairs/Expenses/DecidePairExpenseParticipantController.php:33-35,47-49`;
`Groups/Debts/DecideDebtParticipantController.php:35-37,49-51`;
`Groups/Expenses/DecideExpenseParticipantController.php:35-37,49-51`) and
`Legal/AcceptLegalDocumentsController.php:30-32,47-52` read them from the **body only** — no header fallback.
Only the cash-loan controllers accept `X-Device-ID`/`X-App-Version` as headers.
`CorrelateRequests.php:124-149` additionally logs `app_version`, `app_build`, `device_id`, `platform`,
`os_version`, `locale` on every `api/*` request.
iOS: `Models/Obligation.swift:969-994` (`ParticipantDecisionRequest`) and `Models/User.swift:41-47`
(`LegalAcceptanceRequest`, sent at `App/AppState.swift:497-500`) omit all three; `Core/APIClient.swift:116-139`
sends none of the five `X-*` headers. The values already exist —
`Features/Auth/AuthViewModel.swift:986-998` computes them for the MyID session **body** only.
**Change:** add `deviceId`, `appVersion`, `locale` to `ParticipantDecisionRequest` and `LegalAcceptanceRequest`
(they sit outside the hashed document, so `content_hash` is unaffected). Separately set all five headers once in
`prepareRequest`: `X-Platform: ios`, `X-OS-Version: UIDevice.current.systemVersion`,
`X-App-Version: CFBundleShortVersionString`, `X-App-Build: CFBundleVersion`,
`X-Device-ID: identifierForVendor` — alongside `X-Locale`.

### M7 — `GET /loan-requests/{id}/agreements` has no client code
`routes/api.php:139-141`, deliberately behind the narrower `identity.session` gate
(`EnsureIdentityVerifiedSession.php:24-37` → `IdentitySessionAccess.php:32-34`, which accepts SUSPENDED and
ignores KYC status and passport expiry) so a participant keeps read access after a later KYC reset.
`GetCashLoanAgreementEvidenceAction.php:142-151` returns `evidence_type`, `bilateral`,
`agreements[{role, participant_user_id, version, document_hash, document_payload, accepted_at, locale}]` and,
when unilateral, a `case` block with `state`, `declared_handover_on`, `reported_at`,
`receipt_confirmation_expires_at` and the `resolution` (`reason_code`, `reason`, actor, timestamp);
404 for non-participants (`:43`), 409 `cash_loan.agreements_not_available` before evidence exists (`:65-71`),
409 `agreements_incomplete` (`:95-101,113-119`), 409 `agreements_integrity_failed` (`:299-306`).
The server advertises the link on **every** payload — `BuildBorrowRequestDataAction.php:110-121` sets
`agreement_evidence_href` for all six evidence-bearing statuses — and iOS discards it.
**Change:** add `loanAgreements(id:)`, a `CashLoanAgreements` model, and a read-only screen linked from any
request whose `agreement_evidence_href != nil`. **Do not** wrap the call in
`appState.performAfterIdentityVerification` or any `identityAccessState == .verified` guard — that would block
exactly the suspended / KYC-reset users the server-side gate was widened for. Map
`agreements_integrity_failed` to its own message: escalate, do not retry.
Note the payload is bilateral only in FUNDED/SETTLED; in the other four states it is the lender declaration plus
the `case` block.

### M8 — Acceptance `content_hash` rotates daily for overdue items and nothing refetches after the 409
`BuildObligationAcceptanceDocumentAction.php:169` puts `'overdue' => OverdueBucket::fromDueDate($dueDate)` inside
the hashed payload, and `:188-197` hashes every key but `content_hash`; `OverdueBucket.php:40` derives
`days_overdue` from `now()`, so the digest changes at server **UTC** midnight (`config/app.php:74`; 05:00
Asia/Tashkent) for any past-due obligation. `DecideDebtParticipantAction.php:206-223` (and the expense twin at
`DecideExpenseParticipantAction.php:114-116`) answer 409 `obligation_acceptance.document_hash_mismatch`.
iOS sends the cached hash (`Features/Debts/DebtDetailView.swift:201-207`, loaded once via `.task` at `:102-104`
with no foreground refresh), and the failure branches (`DebtsViewModel.swift:262-267`,
`ExpensesViewModel.swift:128-135`) set only `errorMessage` — every subsequent tap resends the same stale hash.
Escape is pull-to-refresh (`DebtDetailView.swift:66-68`, `ExpenseDetailView.swift:63-66`) or leaving and
re-entering the screen.
**Change:** on a decision failure whose code is `obligation_acceptance.document_hash_mismatch` (or
`…_required`/`…_missing`), re-run the detail fetch before returning `false`. See **Q2** for the backend half.

### M9 — Consolidation propose/preview is permanently unreachable
`config/obligations.php:20-23` defaults `OBLIGATION_CONSOLIDATION_ENABLED` to false and
`EnsureObligationConsolidationEnabledAction.php:16-35` answers 404 `obligation_consolidation.disabled`; the flag
is runtime-togglable (`config/admin.php:81-84`, `routes/admin.php`) but `GetEnumsAction.php:37-93` emits **no**
top-level `features` node — the only capability on the wire is `payments.features.direct_enabled` (`:87-89`).
`Models/AppEnumsModels.swift:296` decodes a `features.obligation_consolidation.enabled` that does not exist and
`:342-347` (`resolvedCapabilities`, the branch every live response takes) hard-codes `false`;
`Features/Pairs/PairChatView.swift:740-741` gates the whole Combine-debts entry point on it. Meanwhile the
accept/reject card (`PairChatSections.swift:325-330`) is purely data-gated, so the review half self-enables the
moment an operator flips the flag while the propose half stays dark until a new App Store build.
**Change:** derive availability from the server. `PairDetailViewModel.swift:762-774` already fires
`GET /pairs/{id}/obligation-consolidations` on every `fetchPairDetails()` and throws the answer away in a
`#if DEBUG print` — record `consolidationAvailable` from its 200 vs 404 `obligation_consolidation.disabled`
outcome and read that in `canCurrentUserConsolidate`. Skip the list call once the 404 has been observed. See **Q4**.

### M10 — Pair expense form lets you submit an equal split it then refuses, with no rounding remedy
`ExpenseDomainSupport.swift:73-80` refuses `sanitizedAmount % (uniqueParticipants.count * step) != 0` for EQUAL
(scope-agnostic; pair passes both user ids as `participants`), but
`CreateExpenseSupport.swift:256-276` (`CreatePairExpenseDraft.isFormValid`) never checks divisibility, so the CTA
stays enabled and `ExpensesViewModel.swift:196-213` refuses **before** `isLoading = true` — a tap that appears to
do nothing but paint a red line. UZS `minorStep` is 100 (`CurrencySelectionSupport.swift:31`), so any odd-so'm
total (45 001, 33 333) fails. The group form handles it (`CreateExpenseSupport.swift:77,122` +
`CreateExpenseView.swift:305-307`: `equalSplitRefusalText`, `equalSplitRoundActionTitle`, `onRoundTotal`); the
debt form reshapes to CUSTOM (`CreateDebtSupport.swift:223-226`). Backend accepts an indivisible total and splits
with `intdiv` + remainder (`FinalizeExpenseCoreAction.php:123-131`), so nothing server-side rejects it.
**Change:** give `CreatePairExpenseDraft` an `equalSplitCorrection(participantIds:)`, include it in
`isFormValid(participantIds:)`, and surface the rounding action in `CreatePairExpenseView`.
**Also:** the guard is skipped entirely when `participantIds` is empty
(`CreatePairExpenseView.swift:26-28`, populated by an async `fetchPairParticipants()`), which lets an
equal-split payload through with no participants and produces exactly the sub-unit share the guard exists to
prevent. Block submission until participants have loaded.

### M11 — `cash_loan.cross_currency_payment_not_allowed` is unmapped on a live pay path
`PreparePayAmountAction.php:64-79` throws 422 when the resolved source currency differs from the pay currency
and the selection includes a `BORROW_REQUEST` obligation
(`PreviewPayCoreAction::includesCashLoan`, `:264-282`); it runs on `/pay/preview` **and** `/pay`
(`PreviewPayAction.php:55-68`, `ExecutePayAction.php:61-74`; test at
`tests/Feature/BorrowRequests/CashLoanIsolationTest.php:223-262`).
Unmapped in `Core/ErrorMessageResolver.swift` → `error_status_invalid` with no field named.
Reachable because `ShowPairAction.php:44` sets `balances_currency_code` from `config('currency.default_code')`
irrespective of the obligations' real currency, and `Features/Pairs/PairChatView.swift:199` passes it as
`defaultPayCurrencyCode` (`PayFlowView.swift:349-350` sends it as `pay_currency_code`).
**Change:** add the case with new copy (e.g. `error_code_cash_loan_original_currency` = "This loan must be repaid
in the currency it was given in."). Better: when the resolved target is `ObligationSourceType.borrowRequest`,
force `payCurrencyCode` to the obligation's own `currency_code`. Note the "Pay in" picker is the *fix*, not the
trigger — the current copy simply never names it. Home → balance row → "Pay now" already works, because
`BalanceListSupport.swift:204-227` passes the row's own currency for both axes.

### M12 — A single 404 permanently disables the cash inbox for the launch
`routes/api.php:152-153` registers the route and it sits behind `identity.verified`, which refuses with **403**,
not 404 — and `ListCashPaymentRequestsController.php:17-20` does no route-model binding, so a 404 here can only
be a deploy/proxy fault. `Features/Activity/ActivityViewModel.swift:381` guards on
`hasObservedCashInboxRouteAbsence`, set at `:426` by `isRouteLevelAbsence` (`:437-440`) for **any**
`serverError` with `payload.status == 404`, and `:427` nils `cashPaymentErrorMessage` so the failure is invisible.
The flag is never reset and the view model is a `@StateObject` on a tab, so it lasts the session; all four
refresh triggers no-op. (An HTML 404 from a proxy still trips it — `Core/APIClient.swift:331-348` builds the
status regardless of body decodability.)
**Change:** delete `hasObservedCashInboxRouteAbsence` (`:84, :381, :426`) and `isRouteLevelAbsence` (`:437-440`);
surface the failure through `cashPaymentErrorMessage` and let the next trigger retry. Must land with **B7**.

### M13 — `POST /pay` results reach `AppState` only through `ActivityView`'s `onReceive`
`Features/Payments/PayViewModel.swift:204-210` posts `.cashPaymentRequestsCreated`; the only subscriber is
`Features/Activity/ActivityView.swift:232-234`, and `attachInboxStore` has exactly one non-test call site —
`ActivityView.swift:221`, inside `.onAppear`. So both writers into `AppState`
(`ActivityViewModel.swift:480` echo and `:409` server refresh) are gated on the Activity tab having appeared
(`Features/Main/MainTabView.swift:65-70`, lazily-appearing tab).
**Failure:** a payer who pays cash from a group chat and never opens Activity gets no group pending-handover card
(`Features/Groups/GroupDetailChatView.swift:364-365`) and no Home notice
(`Features/Home/BalanceListView.swift:102-121`) while the obligation is already reserved. Cancel remains
reachable from the pay result sheet (`PayFlowSections.swift:471,667-668`) and from the Activity tab.
**Change:** attach the inbox store at app root, or have `PayViewModel` write created requests straight into the
injected store (it already takes an `APIClient` by injection); keep the notification only as a refresh hint.

### M14 — Foreground push banners are rebuilt from `data.payload`, rendering money the server withheld
`BuildScopePushMessageAction.php:32-52` chooses a neutral `body` while `:58-71` puts the raw payload in `data`;
`ConfirmCashPaymentRequestAction.php:127-132` broadcasts `cash_payment.confirmed` with
`payload.amount` (minor units) and `payload.currency_code`; `ApnsPushGateway.php:64-74` ships it verbatim.
Handoff §14.3-§14.4 (`12_MOBILE_INTEGRATION_HANDOFF.md:1541-1557`) states this explicitly: amounts must never
appear on a lock screen, "Do not 'improve' this by rendering `payload` into a local notification", and "never
render an amount straight out of a broadcast payload."
`Core/PushNotificationManager.swift:112-118` suppresses the server banner (`return []`) and schedules its own
(`:510-529`); `PushNotificationPayloadReader` (`:1086-1106`) includes `data.payload` as a lookup root and
`:898-924` formats `amount` via `MoneyCodec.currencyString(fromMinorUnits:code:)`; `:690-691` renders the bare
amount as the body under the title `push_title_payment_recorded`. The synthesized alert persists in Notification
Center via `.list`, and the 0.1 s trigger (`:526`) turns it into a system banner if the user backgrounds
immediately. The in-file comment at `:558-563` asserting this branch cannot fire "because there is no amount"
is false for `cash_payment.confirmed`.
**Change:** delete the `PushNotificationPresentationResolver` / `presentForegroundNotification` path. Treat a
push purely as a refresh trigger: post `.realtimeScopeUpdated` and return `[.badge, .sound, .banner, .list]` so
iOS renders `aps.alert` exactly as the server wrote it. If localized copy is wanted, it must come from a
Notification Service Extension keyed on `data.type` only — never from `data.payload` values.

### M15 — Foreground push is delivered twice and the 2 s dedup drops one
`ApnsPushGateway.php:65-72` sends every alert with `'content-available' => 1`, so a foregrounded app receives it
on **both** `willPresent` and `didReceiveRemoteNotification`; `BroadcastScopeUpdateAction.php:48,100` fixes one
`$at` per event, so both carry byte-identical `data`.
`Core/PushNotificationManager.swift:97-100` and `:125-128` both call
`resolveProcessableRoute(fromUserInfo:channel: .refresh)`, and `registerRouteIfNeeded` (`:469-491`) keys on
`notificationFingerprint` (`Models/ScopeContext.swift:119-135`) with
`routeDeduplicationWindow: TimeInterval = 2` (`:27`), returning false for the second caller. `.opened` is the
only channel with its own dictionary. When the app-delegate path wins, `handleForegroundNotification` returns
`[]` — no banner, no sound, **and no `.list`**, so it is not even retained in Notification Center. Delivery
order is unspecified, so the loss is intermittent.
**Change:** give the two entry points separate dedup channels (`.foregroundPresentation` / `.backgroundRefresh`),
or move the presentation decision out of `resolveProcessableRoute` so `willPresent` always returns the options
and only the refresh post is deduplicated. See **Q9**.

### M16 — Device registration runs on a phone-only session → 403 plus a mistimed permission prompt
`routes/api.php:145,154-157` places `/me/devices/register` and `/unregister` inside `identity.verified`;
`EnsureIdentityVerified.php:26-32` 403s any session without a MyID-minted token
(`IdentitySessionAccess.php:47-56` requires the `IDENTITY_VERIFIED` ability, rejecting Sanctum's `*`).
`Core/PushNotificationManager.swift:140-148` (`configure()`, called unconditionally from
`App/QarzQursApp.swift:23`) proceeds on `guard isPushPreferenceEnabled, tokenStore.isLoggedIn`, and
`Core/TokenManager.swift:54-56` defines `isLoggedIn` as merely `getToken() != nil` — true right after OTP verify.
`:255-262` then requests OS notification authorization on `guard userInitiated || tokenStore.isLoggedIn`. The
preference defaults to **true** (`:47-49`), and a cold launch mid-onboarding restores `.onboarding(resumeStep:)`
(`App/AppState.swift:1138-1157`). This bypasses the gate `App/AppState.swift:956-971` exists to enforce.
**Failure:** the iOS permission alert appears over a restored MyID screen with no rationale — iOS asks once per
install, so a reflexive "Don't Allow" permanently kills push. The `/me/devices/register` POST 403s and repeats
each foreground (error swallowed at `:305-309`), though it self-heals once onboarding completes.
**Change:** gate `configure()` / `enablePushFlow` / `handleAppDidBecomeActive` / `syncTokenWithBackendIfNeeded`
on onboarding completion (the same `onboarding_completed` flag `AppState` uses), not on `tokenStore.isLoggedIn`,
so the ask stays owned by `Step4ContactsSyncView`'s rationale sheet (`:278-306`) and `handleSessionActivated()`.
Gate `unregisterTokenFromBackendIfPossible()` the same way.
*Not a defect:* `Step4ContactsSyncView.swift:127` → `refreshAuthorizationStatus()` never prompts; it registers
for APNs only when already authorized. Step 6 is reached only after MyID.

### M17 — `auth.rate_limited` carries no retry hint and the app installs no fallback
`AppServiceProvider.php:66-71` — the `auth-otp` limiter's response closure takes **no parameters**, so Laravel's
`$headers` (the only source of `Retry-After`) is discarded and the body has no `retry_after`; contrast
`bootstrap/app.php:130-134`, which sends both. `bootstrap/app.php:175-177` re-emits the prebuilt response unchanged.
`Core/APIClient.swift:336-345` therefore leaves `retryAfter` nil; `Models/User.swift:316-322`
(`AuthRetryAdvice.seconds(from:)`) returns nil; `Features/Auth/AuthViewModel.swift:553-555` is a bare `if let`
with no else, so `resendAvailableAt` is untouched and both CTAs (`AuthStep1PhoneView.swift:149`, `:485`) stay
enabled with no countdown for up to a minute. (Repeated taps do **not** extend the window — Laravel throws
before `hit()` — and `AuthServerErrorCode.rateLimited` (`Models/User.swift:280`) is never read.)
Trigger is a shared NAT/carrier IP; a single user is gated first by the per-phone cooldown.
**Change:** in `requestOTP`'s catch, when advice is nil and the status is 429, fall back to
`Self.assumedResendCooldownSeconds`. Same guard on the `verifyOTP` path, which already does exactly this for
`auth.otp_attempts_exceeded` at `:650-652`. Backend fix in **Q3**.

### M18 — An expired OTP is reported as a wrong code and counted as a spent attempt
`VerifyPhoneOtpAction.php:61-77` — when `expires_at` has passed, `attempts` is **not** incremented (the increment
at `:64-66` is inside the `$isUsable` branch) and the action returns the identical 422 `auth.otp_invalid` a wrong
code produces (`:113-119`). The client already knows better: `request-otp` handed it `data.expires_at`
(`RequestPhoneOtpController.php:22-27`; TTL 10 min, `config/auth.php:155`).
`Features/Auth/AuthStep1PhoneView.swift:568-589` (`submitOTPIfComplete`) guards only on `isPhoneOTPSent` and
`:607-618` (`verifyCode`) has no guard either, so both submit after expiry;
`Core/ErrorMessageResolver.swift:265-266` renders "That code is incorrect. Check it and try again." while
`:526-546` (`codeNotice`) is simultaneously rendering "This code has expired. Request a new one."
`AuthViewModel.swift:666-668` also increments `refusedOTPAttempts`, driving the attempt-limit warning at `:340-342`.
**Change:** in `submitOTPIfComplete` **and** `verifyCode`, return early with `"auth_code_expired".localized` when
`viewModel.phoneConfirmationExpiresDate` is in the past; skip the `refusedOTPAttempts` increment in that case.
(The restored-challenge path at `AuthViewModel.swift:138-149` and the burned-challenge path at `:637-656` are
already correct — do not regress them.)

### M19 — `identity.profile.existing_pinfl_missing` is neither localized nor terminal
`CompleteMyIdVerificationAction.php:542-551` — a VERIFIED account whose `pinfl` column is null gets 409;
the handoff classes it with the terminal PINFL answers ("Support"), and there is a backend test
(`tests/Feature/AuthSecurityFixesTest.php:124-157`).
`Models/User.swift:277-284` (`AuthServerErrorCode`) has no case, so `MyIDTerminalFailure` (`:328-338`) cannot be
built and `Core/ErrorMessageResolver.swift:300-306` has no mapping — the user gets a generic 409 sentence plus a
live retry that burns another MyID face scan against an operator-only condition, and the `else` branch does not
clear the session.
Reachable only for legacy/migrated rows (current code cannot create the state: VERIFIED is assigned only at
`:227`, after the `:286-292` null-PINFL guard).
**Change:** add the case to `AuthServerErrorCode`, a matching `MyIDTerminalFailure` case with its own localized
key, and a resolver mapping — the same treatment `pinflConflict` gets at `AuthViewModel.swift:908-914`.
Folds naturally into **M5**.

### M20 — `Localizable.strings` has no vocabulary for the new contract and 11 keys describe a dead flow
Verified: grepping every new token (ten `state` values, six `available_actions` codes, the 3 dispute and 5
withdraw reason codes, `cash_loan.`) across `Resources/{en,ru,uz}.lproj/Localizable.strings` returns **zero**
hits in all three files. Because `state`/`available_actions` are not decoded, nothing renders raw tokens today —
the live defect is wrong copy from the int status (see **H6**) plus expiry copy that is factually false
(**H7**). Full key list in §6.

---

## 5. Low

| # | Item | Cites | Change |
|---|---|---|---|
| L1 | Wrong-token MyID completion 404 is unhandled — same retry loop, and `resource_not_found` maps to "this no longer exists, refresh the list", meaningless on an identity step. Not reachable in the shipped app (no refresh endpoint; every route back to step 3 clears the session), but the handoff §0.2 A2 rule is unimplemented. | `CompleteMyIdAuthController.php:52-61`; `bootstrap/app.php:100-109`; `Core/ErrorMessageResolver.swift:391-407`; `Features/Auth/AuthViewModel.swift:902-940` | Scope-match the 404 to `.myIDComplete` only: `clearCurrentMyIDSession()` + `go(to: 3)`. Do **not** map `resource_not_found` globally. |
| L2 | `.unknown` identity state fires the protected action and learns the gate from the 403; the parked intent is cleared before the action runs, so MyID completion does not resume it. | `App/AppState.swift:463-479`, `:1081-1090`; `EnsureIdentityVerified.php:26-32` | On `.unknown` **after a failed `/me`**, surface the retry affordance (as `Features/Chats/ChatsView.swift:78-93` does) instead of firing. Only 4 of ~20 call sites actually mutate (`UsersViewModel.swift:296`, `ContactsView.swift:460`, `GroupDetailView.swift:189`, `ActivityView.swift:398`). |
| L3 | `auth.sms_not_configured` / `auth.sms_driver_unsafe` unmapped → `error_status_server` instead of the existing "couldn't send the code" copy. Only fires on an explicitly misconfigured deployment (`SMS_DRIVER=null`/`log`); the realistic unconfigured case is `auth.otp_delivery_unconfigured`, which **is** mapped. | `NullSmsGateway.php:22-26`, `LogSmsGateway.php:21-27`, `EskizSmsGateway.php:183-193`; `Core/ErrorMessageResolver.swift:267-269` | Add both strings to the existing `error_code_otp_delivery_failed` case. No new strings. |
| L4 | `X-Correlation-ID` is never captured, and there is no Release-build channel to surface one (`NetworkDebugLogger` is `#if DEBUG`, `Analytics.track` compiles empty, no support screen). | `CorrelateRequests.php:22-23,42-43`; `CorrelationId.php:14`; `Core/APIClient.swift:331-346`, `:754-784` | Better: **send** a client-generated `X-Correlation-ID` from `prepareRequest` (the server honours inbound), so transport failures at `Core/APIClient.swift:203-214` are covered too. Surface it on the error banner (`Core/DesignSystem.swift:788-830`). |
| L5 | `idempotent_replay` is a **top-level sibling of `data`** on all eight cash-loan commands (opposite of `/pay`, where it is inside `data`), and is never decoded. Create answers 201 first / 200 on replay — inert, `Core/APIClient.swift:246` accepts `200...299`. | `CreatePairBorrowRequestController.php:75-82`; `ExecutePayController.php:67`; `Models/Obligation.swift:1121-1136` vs `Models/PayExecutionModels.swift:145,177,254` | Add `let idempotentReplay: Bool?` at the top level of `BorrowRequestPayloadResponse`; use it to choose "created" vs "already recorded" copy. (`PairDetailViewModel.swift:589` already re-snapshots, so no duplicate row can persist.) |
| L6 | `GET /pairs/{pair}/borrow-requests` is unpaginated but driven through `PaginationSupport.collectAllPages`; ditto `ListPairDebtsController.php:30` and `ListPairExpensesController.php:39`. One wasted duplicate GET each per refresh once a collection reaches 40 rows. | `ListPairBorrowRequestsController.php:30-39`; `Features/Pairs/PairDetailViewModel.swift:519-541,543-553`; `Core/PaginationSupport.swift:44-51` | Call all three once and drop the paged wrapper for pair-scoped lists. |
| L7 | Detail-hydration N+1: `filter { $0.status == 4 && $0.latestDisbursement == nil }` selects every open loan on every refresh and the cache guard (`cached.latestDisbursement != nil`) can never be satisfied. | `GetPairHistoryAction.php:187`; `Features/Pairs/PairDetailViewModel.swift:453-500` | Disappears with **B3** — delete the hydration pass; history rows already carry the summary and the detail fetch belongs on the request-detail screen. |
| L8 | `/enums` test fixture asserts removed `borrow_requests.disbursement_method` / `disbursement_status` and never covers the new `cash_handover_status`. No runtime impact (the dict is untyped). | `GetEnumsAction.php:40-43`; `QarzQursTests/AppCapabilitiesTests.swift:4408-4412,4456-4458` | Fixture + assertions; see §7. |
| L9 | Expense create hard-codes `note: nil` in all four request shapes and `ExpenseCreateInput` has no `note` member, so an expense can never carry the free-text context a debt can; expense **detail** also does not render an externally-authored note (list rows do). | `CreatePairExpenseController.php:35`, `CreateExpenseController.php` rules; `BuildObligationAcceptanceDocumentAction.php:172`; `Features/Expenses/ExpenseDomainSupport.swift:16-28,131,145,165,217` | Add `note` to both drafts/submissions, `ExpenseCreateInput`, the `createExpense` signature and both builders; render a note field (the debt sheets are a direct template) and a note row in `ExpenseDetailFactsSection` (`Features/Expenses/ExpenseDetailView.swift:586-645`). |
| L10 | `formal_notice_available` / `evidence_package_recommended` are decoded and read only by tests. Both are pure functions of `bucket`, which **is** rendered, so no information is lost, and no backend endpoint consumes them. | `OverdueBucket.php:47,54,73-74`; `Models/Obligation.swift:535-536,569-570` | Leave the decode for forward-compat and add a comment saying they are intentionally unread; or surface a creditor-only advisory under the existing overdue banner. **Do not offer a button** — there is no endpoint. |
| L11 | Cancel never sends a `reason`, so the counterparty's timeline row shows a cancelled handover with a blank `failure_reason` and no other in-app channel exists (no message routes). Dispute does send one. | `CancelCashPaymentRequestController.php:21-29`; `CancelCashPaymentRequestAction.php:48`; `PayViewModel.swift:245-247`, `ActivityViewModel.swift:601-602` | Reuse `CashPaymentRequestDisputeBody` (rename `CashPaymentRequestReasonBody`) and add an optional reason field to the cancel dialogs at `ActivityViewSections.swift:171-184`, `PayFlowSections.swift:490`, `PairChatSections.swift:1558`. |
| L12 | Privacy/support links open the English page for everyone. | `routes/web.php:15-18`; `ShowPrivacyPageController.php:23-25`; `Features/Profile/ProfileViewSupport.swift:116,124` | Make both computed from `LocalizationManager.shared` (`en`/`ru`/`uz`; anything else 404s). Recompute on read, not `static let`. Mitigated by the on-page locale switcher. |
| L13 | The §14 realtime contract has no compiled client: `Core/RealtimeService.swift:312` is behind `REALTIME_PUSHER`, which is never defined (`project.pbxproj:1210,1229`), PusherSwift is not a package dependency (`:1420-1435`), and `INFOPLIST_KEY_REALTIME_ENABLED = NO` (`:1276,1369`). | `ScopeUpdated.php:47-55`; `routes/channels.php:8-10`; `bootstrap/app.php:29-32` | Deliberate 1.0 deferral with an in-code re-enable recipe (`RealtimeService.swift:294-311`). `BroadcastScopeUpdateAction` queues an equivalent APNs push for every event and iOS consumes it into the same `.realtimeScopeUpdated`, so parity holds. Residual: a user who denied notifications sees no live update while stationary on a screen. If re-enabled, gate `RealtimeService.start` on `identityAccessState == .verified` — `/api/broadcasting/auth` is behind `identity.verified`. |

---

## 6. Ordered work plan

Shared foundations first; nothing in Phase 2+ compiles or works without Phase 0–1.

### Phase 0 — Transport (unblocks every cash-loan item)
1. **Per-request headers.** `Core/APIClient.swift:64-105` (add `headers:` to all six entry points),
   `:116-139` (apply after the four defaults). → **B2**
2. **Standing headers** in `prepareRequest`: `X-Locale` (from `Core/LocalizationManager.swift:72-75`,
   `.russian → "en"`), `X-Platform`, `X-OS-Version`, `X-App-Version`, `X-App-Build`, `X-Device-ID`.
   → **M2**, **M6**
3. **Correlation id**: send one, and capture the response header into `APIErrorPayload`
   (`Core/APIClient.swift:331-346`, `:754-784`) + render on the banner (`Core/DesignSystem.swift:788-830`).
   → **L4**
4. **`CashLoanIdempotencyStore`**, modelled on `Features/Payments/PayDomainSupport.swift:198-240`. → **B2**

### Phase 1 — Cash-loan model + endpoint layer
5. **`Core/APIEndpoints.swift`**: delete `:216-221` / `:314-319`, add the nine cases, add
   `relativeAPIPath(fromServerHref:)`. → **B1**
6. **`Models/Obligation.swift`**: rewrite `BorrowRequest` (`:1013-1054`); add `CashHandover`, `LoanAction`,
   `LoanRepaymentTerms`, `LoanEconomicTerms`, `CashLoanAcceptanceDocument`, `CashLoanAgreements`; add
   `repayment` to `CreateBorrowRequestRequest` (`:1138-1148`); add `idempotentReplay` to
   `BorrowRequestPayloadResponse` (`:1121-1136`); delete `BorrowRequestDisbursement` (`:1068-1108`) and
   `:1150-1166`. Start from `…/scratchpad/CashLoan.draft.swift`. → **B3**, **B5**, **L5**
7. **`Features/Pairs/PairDetailViewModel.swift`**: delete `:599-627`, add `handover`, `decline`, `cancel`,
   `confirmCashReceipt`, `disputeCashHandover`, `withdrawCashHandover`, `cashLoanReview`, `cashLoanRecord`,
   `loanAgreements`; give `mutateBorrowRequest` a required body where the server requires one (`:692`); delete
   the hydration pass (`:453-500`). → **B1**, **B4**, **B6**, **L7**

### Phase 2 — Cash-loan screens
8. **Server-driven actions.** Delete `availableActions` (`Features/Pairs/PairChatSections.swift:1799-1824`) and
   render `available_actions` in server order; rewire `Features/Pairs/PairChatView.swift:504-522`. → **B3**
9. **Acceptance sheet** (shared by handover / confirm-receipt / record-commit): render `action_document`
   verbatim, required checkbox, POST `{accepted_terms, accepted_document_hash}` + `Idempotency-Key` + pinned
   `X-Locale`. → **B4**
10. **Create sheet**: repayment control + due-date picker, pin UZS, tighten `isFormValid`
    (`Features/Pairs/PairChatPresentations.swift:130-472`, `Features/Expenses/CreateExpenseSupport.swift`). → **B5**
11. **Reason picker sheet** (dispute 3 codes, withdraw 5 codes, free text required on `other`). → **B6**
12. **Lender review → record flow**: new two-screen sheet with a `review_expires_at` countdown. → **H3**
13. **Status/state copy + terminal handling**: `PairChatSections.swift:381,489-517,1786-1797`,
    `PairChatView.swift:783-790`, `Features/Chats/MoneyChatContextSupport.swift`. → **H6**
14. **Clock + expiry copy**: delete `PairBorrowHandoverClock` (`PairChatSections.swift:570-592`), render from
    `cash_handover.receipt_confirmation_expires_at`, rewrite the five strings. → **H7**
15. **Agreements screen**, linked off `agreement_evidence_href`, with **no** identity-verified guard. → **M7**

### Phase 3 — Error copy
16. `Core/ErrorMessageResolver.swift`: delete the dead `borrow_request.*` block (keep `:482`), add
    `cash_loan.*` (**M1**), `cash_loan.cross_currency_payment_not_allowed` (**M11**),
    `auth.sms_not_configured` / `auth.sms_driver_unsafe` (**L3**), the identity 409 family (**M5**, **M19**),
    scoped `resource_not_found` handling on MyID complete (**L1**). New strings in §6.

### Phase 4 — Payments / cash inbox (independent of Phases 1–3)
17. Flip `ActivityCashRequestInboxAvailability.current` to `.serverListed`
    (`Features/Activity/ActivityViewSupport.swift:361`), delete the guard
    (`Features/Activity/ActivityView.swift:327`) and the 404 latch
    (`ActivityViewModel.swift:84,381,426,437-440`). → **B7**, **M12**
18. Remove the 24 h window from `App/AppState.swift:763-779`. → **H1**
19. Receiver-visible group cash surface in `Features/Groups/GroupDetailChatView.swift:364-365`. → **B7**
20. Return the decoded `CashPaymentRequest` from the two mutate paths and render shortfall / partial state on the
    settled card and the pair-chat row. → **H2**
21. Inject the inbox store at app root. → **M13**
22. Cancel reason field. → **L11**
23. Delete the four stale "route does not exist" comments (`PayViewModel.swift:4-6,200-203`,
    `AppState.swift:136-146`, `ActivityViewModel.swift:418-424`, `ActivityViewSupport.swift:355-361`).

### Phase 5 — Auth / identity
24. `resendAvailableAt = nil` on phone change + restart (**H5**); 429 fallback cooldown (**M17**); expired-OTP
    guard (**M18**) — all in `Features/Auth/AuthViewModel.swift` + `AuthStep1PhoneView.swift`.
25. `.accountRestricted` state and the `hasTrustedMyIDCompletion` clear
    (`App/AppState.swift:249-252,388-405,1060`). → **M3**
26. `passportExpiresOn` on `UserIdentificationSnapshot` + Profile warning band. → **M4**
27. MyID 409 session clearing + copy; delete the false comment at `ErrorMessageResolver.swift:294-296`.
    → **M5**, **M19**
28. `.unknown` identity gate. → **L2**

### Phase 6 — Obligations / platform
29. Pair expense payer picker (**H4**), equal-split guard (**M10**), expense note (**L9**),
    participant-decision + legal metadata (**M6**), hash-mismatch refetch (**M8**).
30. Consolidation availability probe (**M9**).
31. Push: delete the local-presentation path (**M14**), split dedup channels (**M15**), gate registration on
    onboarding completion (**M16**).
32. Localized privacy/support URLs (**L12**); pair list pagination (**L6**).

### Phase 7 — Tests and cleanup
33. Update every test in §7; add the new-contract tests listed there.

---

## 7. New `Localizable.strings` keys (en / ru / uz)

**Delete** (describe a flow that no longer exists): `borrow_status_awaiting_disbursement`,
`borrow_status_disbursement_in_progress`, `borrow_status_retry_available`, `cash_status_started`,
`cash_status_succeeded`, `cash_status_failed` (the disbursement one at `en:144`), `cash_attempt_status_plain`,
`borrow_action_start_cash`, `borrow_action_mark_cash_handed_over`, `borrow_action_cancel_cash`,
`borrow_confirm_handover_message_timeout`, `borrow_confirm_cancel_*`, `borrow_handover_deadline*`,
`borrow_handover_window*`, `borrow_disputed_no_debt`.

**Add — loan states** (drive off `state`):
`loan_state_requested`, `loan_state_declined`, `loan_state_awaiting_borrower_receipt`,
`loan_state_receipt_confirmation_expired`, `loan_state_active`, `loan_state_settled`, `loan_state_cancelled`,
`loan_state_disputed`, `loan_state_expired_unconfirmed`, `loan_state_withdrawn_by_lender`.

**Add — action codes:** `loan_action_accept_and_handover_cash`, `loan_action_decline`,
`loan_action_cancel_request`, `loan_action_confirm_cash_receipt`, `loan_action_dispute_cash_receipt`,
`loan_action_withdraw_cash_handover`.

**Add — dispute reasons:** `loan_dispute_reason_cash_not_received`, `loan_dispute_reason_amount_wrong`,
`loan_dispute_reason_other`, `loan_reason_detail_required`.

**Add — withdraw reasons:** `loan_withdraw_reason_recorded_in_error`, `loan_withdraw_reason_cash_not_handed_over`,
`loan_withdraw_reason_wrong_terms`, `loan_withdraw_reason_duplicate_record`, `loan_withdraw_reason_other`.

**Add — review flow:** `loan_review_expires_in`, `loan_review_expired_redo`, `loan_record_review_cta`,
`loan_record_commit_cta`, `loan_memo_non_binding`.

**Add — receipt window (replacing the deleted deadline copy):** `loan_receipt_deadline`,
`loan_receipt_deadline_you`, `loan_receipt_expired_still_confirmable`,
`loan_receipt_expired_still_confirmable_you`, `loan_disputed_still_resolvable`.

**Add — evidence screen:** `loan_evidence_title`, `loan_evidence_role_lender`, `loan_evidence_role_borrower`,
`loan_evidence_accepted_at`, `loan_evidence_hash`, `loan_evidence_lender_only_yet`, `loan_evidence_resolution`.

**Add — `cash_loan.*` errors:** `error_code_cash_loan_document_hash_mismatch`, `_document_integrity_failed`,
`_agreement_terms_changed`, `_reviewed_document_missing`, `_review_not_found`, `_review_expired`,
`_review_already_used`, `_idempotency_key_reused`, `_already_resolved`, `_invalid_state`,
`_handover_already_recorded`, `_lender_acceptance_missing`, `_party_ineligible`, `_borrower_ineligible`,
`_lender_ineligible`, `_repayment_terms_expired`, `_obligation_conflict`, `_dispute_reason_required`,
`_handover_date_future`, `_due_date_required`, `_due_date_not_allowed`, `_due_date_before_handover`,
`_due_date_past`, `_principal_invalid`, `_currency_unsupported`, `_agreements_not_available`,
`_agreements_incomplete`, `_agreements_integrity_failed`. The six `*_forbidden` codes map onto the existing
`error_code_lender_only` / `error_code_borrower_only`.

**Add — other:** `error_code_cash_loan_original_currency` (**M11**), `account_suspended_title` /
`account_suspended_body` / `account_suspended_contact` (**M3**), `identity_passport_expiring_soon` /
`identity_passport_expired` (**M4**), `auth_myid_start_over` for the widened identity-409 family (**M5**),
`error_code_identity_pinfl_missing` (**M19**), `cash_partial_recorded_title` / `cash_partial_recorded_body` /
`cash_nothing_applied_title` (**H2**), `cash_cancel_reason_placeholder` (**L11**), and a replacement
`cash_request_inbox_empty` ("Nothing waiting on you") to supersede `cash_request_inbox_empty_session_only`
and `cash_request_inbox_session_only` (**B7**), plus removal of the "kept on this device only, for 24 hours"
sentence from `group_cash_handover_pending_hint` (**H1**).

---

## 8. Test impact

These tests encode the dead contract and will fail (or worse, keep passing against a fiction) after the changes.

**`QarzQursTests/AppCapabilitiesTests.swift`**
- `:393` — comment asserting the backend never emits `identity.verification.session_mismatch`. **False.** Delete
  with the resolver comment (**M5**).
- `:2895-2898` — asserts a hint-less 429 yields "a plain Retry, never a countdown stuck at zero". Must change
  with **M17** (the fallback cooldown).
- `:3610`, `:3621` — maps only `(1...9)` and asserts `XCTAssertNil(PairTimelineStatusCopy.borrowRequest(10))`.
  Replace with: every `BorrowRequestStatusEnum` value (1, 2, 4, 6, 7, 8, 9, 10, 11) and every
  `CashHandoverStatusEnum` value (2, 3, 6, 7, 8) maps to a non-empty localized string; add `state`-string coverage.
- `:3627-3635` — exercises `PairTimelineStatusCopy.disbursement(1...6)`. Delete with the function.
- `:3695` — asserts `PairBorrowHandoverClock.timeoutHours == 24`. Delete with the constant (**H7**).
- `:4313` — `latest_disbursement` fixture. Replace with a `cash_handover` + `available_actions` fixture.
- `:4408-4412`, `:4456-4458` — `/enums` fixture asserting `borrow_requests.disbursement_method` /
  `disbursement_status` are non-nil. Replace with `{"borrow_requests": {"status": …, "cash_handover_status": …}}`
  and assert `cash_handover_status` is present (`testEnumsResponseRetainsEveryCurrentBackendEnumNode` currently
  never covers it).
- `:4523-4524`, `:4576` — the only readers of `formalNoticeAvailable` / `evidencePackageRecommended` (**L10**).

**`QarzQursTests/AuditFixesTests.swift`**
- `:840-841` — asserts two dead `borrow_request.*` codes map. Delete with the resolver block (**M1**).
- `:617-628` — asserts `MyIDCompletionResponse` throws for `{"user":…}` / `{"token":…}` alone. **Keep** — see §10.

**`QarzQursTests/BackendContractHardeningTests.swift`**
- `:7-8` — asserts the two mapped OTP-delivery codes. Extend with `auth.sms_not_configured` /
  `auth.sms_driver_unsafe` (**L3**).

**New tests worth adding:** an `Idempotency-Key` header round-trip assertion on every cash-loan command; a
`prepareRequest` assertion that `X-Locale` matches `LocalizationManager.storedLanguage`; a decode test for the
current `BuildBorrowRequestDataAction` payload (all of `state`, `cash_handover`, `available_actions`,
`action_document`, `agreement_evidence_href`); and a guard that `PairChatSections` derives no action from
`request.status`.

---

## 9. Open questions for backend

1. **No Russian acceptance document.** `BuildCashLoanAcceptanceDocumentAction.php:333-372` ships only `en` and
   `uz` presentations, and `normalizeLocale` (`:466-471`) silently folds `ru → uz`. Sending `X-Locale: ru`
   therefore still yields Uzbek. Will a `ru` presentation ship, or should the app pin `ru` users to `en`?
   This is a legal-consent question, not cosmetics.
2. **`overdue` is inside the hashed acceptance document.** `BuildObligationAcceptanceDocumentAction.php:169` +
   `OverdueBucket.php:40` make `content_hash` rotate at UTC midnight for any past-due obligation, so a cached
   document reliably 409s the next morning. Can the volatile `overdue` block move outside the canonicalized
   payload? The client-side refetch (**M8**) is a workaround, not a fix.
3. **`auth-otp` limiter drops `Retry-After`.** `AppServiceProvider.php:66-71` — the response closure declares no
   parameters, so Laravel's `$headers` is discarded and the body carries no `retry_after`, unlike
   `bootstrap/app.php:130-134`. One-line fix:
   `static fn (Request $request, array $headers) => response()->json([...], 429)->withHeaders($headers)`.
4. **`/enums` publishes no `features` node.** `OBLIGATION_CONSOLIDATION_ENABLED` is admin-togglable at runtime
   (`config/admin.php:81-84`) but `GetEnumsAction.php:37-93` reflects nothing to clients, so the app cannot know
   the feature turned on. Can it be added next to `payments.features.direct_enabled`?
5. **`cash_payment_requests.expires_at` is never written** and nothing sweeps it
   (`ListUserCashPaymentRequestsAction.php:14-19` documents this). Confirm the client should treat a PENDING row
   as valid indefinitely (we are removing the 24 h client guess, **H1**), or ship an expiry.
6. **`idempotent_replay` placement is asymmetric** — top-level sibling of `data` on the eight cash-loan commands,
   inside `data` on `/pay` (`ExecutePayController.php:67`). Intentional?
7. **`/me/devices/register` sits behind `identity.verified`** (`routes/api.php:154-157`). That forces push
   registration to wait for MyID, and any pre-MyID attempt 403s. Could it move behind `identity.session` or
   plain `auth:sanctum`?
8. **APNs sets `content-available: 1` on alert pushes** (`ApnsPushGateway.php:65-72`), which is what causes the
   double foreground delivery in **M15**. Is the background-fetch wake intentional alongside `apns-push-type: alert`?
9. **Legacy rows.** `identity.verification.session_binding_missing`
   (`CompleteMyIdVerificationAction.php:505-511`, `CompleteMyIdAuthController.php:44-50`) and
   `identity.profile.existing_pinfl_missing` (`:542-551`) are unreachable for rows this backend creates. Do
   pre-binding / null-PINFL rows exist in production? The answer decides whether **M19** is worth copy.

**Doc-vs-PHP disagreements (the PHP wins; each is a doc defect to fix):**
- `docs/startup-project-kit/04_ENV_REFERENCE.md:34` says `SMS_DRIVER` defaults to `null`;
  `config/services.php:38-43` defaults it to `eskiz`.
- Handoff line ~385 documents a token-less 200 on failed MyID completion
  (`CompleteMyIdAuthController.php:81-99`); that branch is dead code — `FAILED`/`CANCELLED` are never assigned
  anywhere in `app/`, and every provider failure exits as a throw. See §10.
- Handoff line ~113 says `X-Device-ID` / `X-App-Version` are recorded into acceptance evidence. Only the
  cash-loan controllers read those headers; the four participant-decision controllers and the legal-acceptance
  controller read the **body** only, with no header fallback (**M6**).
- Handoff §11.4 lists `cash_loan.review_not_found` among 403/409/422; it is a **404**
  (`CreatePairCashLoanRecordAction.php:111`).
- The handoff's cash-loan failure table lists `identity.verification.session_not_closed` as "Wait / re-run SDK"
  while grouping the other 409s as "New session" — the app must not treat them uniformly (**M5**).

---

## 10. Already handled — do not "fix"

- **`MyIDCompletionResponse` strict decode** (`Models/User.swift:365-370`, locked by
  `QarzQursTests/AuditFixesTests.swift:617-628`). It throws on a 200 carrying only `verification`. That response
  shape cannot occur against `cef12f1`: `UserIdentityVerificationStatusEnum::FAILED`/`CANCELLED` are never
  assigned anywhere in `app/`, `CompleteMyIdVerificationAction::execute()` has exactly one return path (`:143 → :267`)
  and exits every other way by throwing, and the `! $verification->user` branch is unreachable because
  `resolveVerifiedUser()` (`:295-297`) does `findOrFail` under a row lock (a soft-deleted user 404s there
  instead). The strictness is deliberate and commented (`User.swift:361-364`). The handoff documents a defensive
  branch the current PHP cannot enter — that is a doc defect (§9), not an iOS delta.
- **Pair-scope cash confirm/dispute already works.** `GetPairHistoryAction.php:243-259` returns cash requests
  scope-wide (not payer-only), `Models/Pair.swift:418` decodes them, and
  `Features/Payments/PayFlowComponentSupport.swift:121-131` grants the receiver `.confirm`/`.dispute`. **B7** is
  scoped to the account-wide inbox and to group scope — do not rebuild the pair path.
- **`X-Device-ID` on cash-loan acceptance** is not a separate defect; it is one header in Phase 0 step 2, inside
  a flow that must be written from scratch anyway (**B4**). The plumbing exists already at
  `Features/Auth/AuthViewModel.swift:986-998`.
