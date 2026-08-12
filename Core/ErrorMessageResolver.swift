import Foundation

enum ErrorMessageResolver {
    /// Shown when an action fails but the underlying error carries no
    /// user-readable message; failure must never be silent.
    static var fallbackMessage: String {
        "unknown_error_message".localized
    }

    static func readableMessage(for error: Error) -> String {
        if let transportKey = transportKey(for: error) {
            return transportKey.localized
        }
        if let apiError = error as? APIError {
            switch apiError {
            case .invalidURL, .noData, .decodingError, .invalidResponse:
                // Developer diction ("Invalid request URL.", "Failed to decode
                // server response.", "Unknown response") is not user copy; all
                // four are the same "something went wrong, try again" state to
                // the person.
                return fallbackMessage
            case .serverError(let payload):
                return readableMessage(for: payload)
            case .unauthorized:
                // The token is gone and the app is on its way to the auth flow.
                // This used to fall through to the generic sentence, so an
                // expired session read as a network fault — "check your
                // connection" — on the one screen transition where re-verifying
                // the phone is the whole answer. `APIError.errorDescription`
                // already resolves this case correctly (APIClient.swift:847);
                // the two must not disagree about the same error.
                return "session_expired".localized
            case .staleSession:
                // The token changed under an in-flight request — a fast
                // logout/login, or one of the session fences in the snapshot
                // repositories. Nothing is wrong with the account or the
                // network, so the only honest instruction is to repeat the
                // action; same sentence `errorDescription` gives it.
                return "error_try_again".localized
            }
        }
        // Everything else — a foreign NSError, an unrecognised failure — is prose
        // nobody promised is in the user's language, so it resolves to the one
        // localized generic sentence rather than being echoed.
        return fallbackMessage
    }

    /// The typed entry point. Contract §1 rule: **localize off `code`, never off
    /// `message`** — the server's sentence is English and may be reworded at any
    /// time, and matching prose also lets a future sentence that merely CONTAINS
    /// a needle hijack an unrelated mapping.
    static func readableMessage(for payload: APIErrorPayload) -> String {
        // The content filter's refusal, before anything else can swallow it.
        // It never arrives as a top-level `code` — the envelope is always
        // `422 validation_error` with `errors.<field>[0] ==
        // "moderation.objectionable_content"` (see `objectionableFields(in:)`
        // below) — so reading `code` first resolves it to the generic
        // "check the details", which tells the writer nothing and leaves them
        // retrying the same words forever. Forms that own per-field
        // highlighting (CreateDebt, PairDetail) still call
        // `objectionableFields(in:)` directly and paint the offending input;
        // this is the answer for every OTHER surface, which has only one
        // sentence to give.
        if payload.fieldErrors.contains(where: { $0.value.contains("moderation.objectionable_content") }) {
            return "moderation_field_refused".localized
        }
        if let code = payload.code, let key = localizationKey(forServerCode: code) {
            // `validation_error` is the code Laravel stamps on EVERY 422
            // (`bootstrap/app.php`, the `ValidationException` renderer), so
            // returning its generic sentence here short-circuited the
            // field-naming below on every real validation failure — the
            // enrichment at the bottom of this function only ever ran on
            // responses that carried no `code` at all, which no 422 does.
            // Same rule as there: when the payload names fields this app has
            // labels for, say which ones. `invalidFieldsMessage` falls back to
            // this exact sentence when it recognises none, so nothing else moves.
            if key == "error_status_invalid" {
                return Self.invalidFieldsMessage(for: payload)
            }
            return key.localized
        }
        // No `code`, or one this build has no copy for. This used to answer the
        // generic sentence — which told the user to check their connection for
        // what is almost always a permission, validation or server-state refusal.
        // Their connection is fine. Whole classes of real responses land here:
        // group 403s and every 422 carry no `code` at all, so on those paths the
        // connectivity sentence was not a rare fallback, it was the normal
        // outcome. `status` is the one fact all of them do carry, so it answers.
        let key = statusKey(forStatus: payload.status)
        // Laravel's `errors` map is the second machine fact on a refusal. Its
        // VALUES are English server prose and must never be shown (§1), but its
        // PRESENCE says something true in any language: the request was refused
        // over what the person typed, not over the network or their account. On
        // the statuses that have no context-free sentence of their own the generic
        // line is all that is left, and "check what you entered" is strictly more
        // useful than "something went wrong" whenever a field map came back.
        // Statuses that already own a precise sentence (403, 422, 429, 5xx) keep it.
        if key == "unknown_error_message", !payload.fieldErrors.isEmpty {
            return Self.invalidFieldsMessage(for: payload)
        }
        // A 422 already owns a precise sentence, but "check the details" does not
        // say WHICH detail — and the payload knows. Naming the fields turns a
        // rejection the reader has to hunt for into one they can act on.
        if key == "error_status_invalid" {
            return Self.invalidFieldsMessage(for: payload)
        }
        return key.localized
    }

    /// "Check the details" plus the fields the server actually rejected, when it
    /// named any this app has a label for. Falls back to the plain sentence
    /// rather than echoing backend diction at the reader.
    private static func invalidFieldsMessage(for payload: APIErrorPayload) -> String {
        let names = payload.localizedInvalidFieldNames
        guard !names.isEmpty else { return "error_status_invalid".localized }
        // `ListFormatter.localizedString(byJoining:)` conjugates the list in the
        // DEVICE locale, but the sentence around it — and the field names inside
        // it — follow the in-app language switch, so a Russian sentence on an
        // English phone read "Сумма and Доля". Pin the formatter to the app's
        // locale, same as every date and number formatter (Extensions.swift).
        let formatter = ListFormatter()
        formatter.locale = LocalizationManager.shared.locale
        return String(
            format: "error_status_invalid_fields".localized,
            formatter.string(from: names) ?? names.joined(separator: ", ")
        )
    }

    /// Was this failure the caller's own cancellation rather than a real one?
    ///
    /// A cancelled request is not something the person caused or can fix — switching
    /// tabs, backing out of a chat mid-load and pulling to refresh twice all produce
    /// one — so a screen that paints the generic sentence for it invents a phantom
    /// failure and tells the user to check a connection that is working. The same
    /// event arrives in three shapes: `URLSession` reports `URLError.cancelled`,
    /// `APIClient.joinInFlightGET` resumes a detached caller with a bare
    /// `CancellationError`, and a bridged error surfaces as `NSURLErrorDomain` /
    /// `NSURLErrorCancelled`. All three mean the same thing, so the test lives here
    /// once instead of being re-derived per view model.
    static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        let nsError = error as NSError
        return nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled
    }

    /// The sentence to SHOW, or nil when this failure is not worth showing at all.
    ///
    /// This is the default-safe entry point for any screen that stores an optional
    /// `errorMessage`: it answers exactly like `readableMessage(for:)` except that a
    /// cancellation resolves to nil, which CLEARS the banner rather than raising a
    /// phantom one. `readableMessage(for:)` stays the explicit opt-out for the rare
    /// caller that must say something even for a cancelled request.
    ///
    /// Assign the result AFTER resetting the loading flags. Returning early from the
    /// top of a catch block — before `isLoading = false` — strands the spinner
    /// forever on exactly the routine navigation this is meant to make invisible.
    static func visibleMessage(for error: Error) -> String? {
        guard !isCancellation(error) else { return nil }
        return readableMessage(for: error)
    }

    /// The honest sentence for a refusal whose `code` this build cannot name.
    ///
    /// Every sentence here must be true on **any** screen, because this is reached
    /// from all of them. That rules out reusing the code-level strings even when
    /// they look like a match: `error_code_resource_gone` ("This item is no longer
    /// available. Refresh to see the latest.") and `error_code_already_finalized`
    /// both presume the reader is looking at a list or a confirmation. Mapping
    /// 404/409 onto them put "This item is no longer available" under the phone
    /// field on the sign-in screen, where there is no item and nothing to refresh —
    /// worse than the generic line it replaced, not better.
    ///
    /// So only statuses with a context-free sentence get one. Everything else falls
    /// through to the generic sentence, which at least never asserts something false.
    private static func statusKey(forStatus status: Int) -> String {
        switch status {
        case 403:
            return "error_status_forbidden"
        case 422:
            return "error_status_invalid"
        case 429:
            return "error_status_too_many"
        case 500...599:
            return "error_status_server"
        default:
            // 400, 404, 409, 402, an unrecognised status: nothing context-free is
            // provable, so the generic sentence — which no longer blames the
            // network either — is the truthful answer.
            //
            // 404 in particular is NOT always "the thing you were looking at is
            // gone": a route the deployment does not serve returns 404 too, and
            // that is a build/backend mismatch the reader can do nothing about.
            return "unknown_error_message"
        }
    }

    /// Localizes a bare machine code that did not arrive as a thrown error. Batch
    /// endpoints answer 200 with a per-row `failed[].code` (adding group members
    /// is the live case), so those rows need the same table.
    static func readableMessage(forServerCode code: String) -> String {
        guard let key = localizationKey(forServerCode: code) else {
            // Anything past the known codes is a code this build has no copy for.
            // Even with the Accept-Language header we send, a deployment may still
            // answer in a language the user did not choose, and echoing that foreign
            // sentence reads worse than one clean localized line — so the generic
            // fallback wins over raw server text, always.
            return fallbackMessage
        }
        return key.localized
    }

    /// The one sentence this build actually has for THIS failure, or `nil` when the
    /// only thing it could say is the generic fallback.
    ///
    /// `readableMessage(for:)` is right for a screen whose whole answer is "it
    /// failed". A screen that owns a *better* line for its own action — "Couldn't
    /// send that invite" beats "Something went wrong" — asks through here instead:
    /// a mapped code still wins (a 409 `contact.user_already_registered` names the
    /// real reason), and an unmapped one leaves the screen free to say the more
    /// useful thing rather than being overwritten by the generic sentence.
    ///
    /// Same §1 rule as everywhere else: this switches on `code` only, never on the
    /// server's English `message`.
    static func specificMessage(for error: Error) -> String? {
        if let transportKey = transportKey(for: error) {
            return transportKey.localized
        }
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError,
              let code = payload.code?.trimmingCharacters(in: .whitespacesAndNewlines),
              let key = localizationKey(forServerCode: code) else {
            return nil
        }
        return key.localized
    }

    /// Transport failures arrive as raw `URLError`s, whose `localizedDescription`
    /// is Foundation prose in the DEVICE language — wrong for an app with its own
    /// language switcher, and it never names "offline" as a designed state.
    ///
    /// Returns the localization KEY rather than a finished sentence so
    /// `specificMessage(for:)` can tell "we have real copy for this" apart from
    /// "we only have the generic line" — which a resolved string cannot express.
    private static func transportKey(for error: Error) -> String? {
        guard let urlError = error as? URLError else { return nil }
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            return "error_offline"
        case .timedOut:
            return "error_timed_out"
        case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed, .secureConnectionFailed:
            return "error_server_unreachable"
        case .cancelled:
            // Callers decide whether a cancelled request is worth surfacing.
            return nil
        default:
            // No sentence of its own. `readableMessage(for:)` used to answer
            // `fallbackMessage` here and return early; falling through reaches the
            // same fallback at the bottom, so the resolved copy is unchanged.
            return nil
        }
    }

    /// Every spelling below was harvested from the backend itself (`codeKey:` and
    /// `'code' =>` sites), not from the integration doc — the doc lags the rename
    /// history and the previous table matched three OTP codes that no longer exist,
    /// which is why every throttled sign-in read "check your connection".
    ///
    /// Codes that differ only in WHICH internal guard tripped share one sentence:
    /// the person's next move is identical, and one precise line beats five
    /// near-duplicates nobody can tell apart. Backend configuration faults resolve
    /// to a localized retry/unavailable sentence rather than leaking server prose.
    private static func localizationKey(forServerCode code: String) -> String? {
        switch code {

        // MARK: Group manage (backend spec §9.3)
        // NOT merged with `group.member_not_active` (a 409 from LEAVE) — the
        // codes are unrelated and the handoff explicitly forbids merging them.
        case "group.member_has_obligations":
            return "error_code_member_has_obligations"

        // MARK: Void requests (backend spec §9.1)
        case "debt.void_already_requested":
            return "error_code_void_already_requested"
        case "debt.not_voidable":
            return "error_code_debt_not_voidable"

        // MARK: Personal ledger (backend spec §3.2)
        case "ledger.not_editable":
            return "error_code_ledger_not_editable"
        case "ledger.not_voidable":
            return "error_code_ledger_not_voidable"
        case "ledger.settle_exceeds_amount":
            return "error_code_ledger_settle_exceeds"
        case "ledger.entry_terminal":
            return "error_code_ledger_entry_terminal"

        // MARK: Shared API envelope
        case "unauthenticated":
            return "session_expired"
        case "forbidden":
            return "error_status_forbidden"
        case "validation_error":
            return "error_status_invalid"
        case "http_error":
            return "error_code_request_failed"
        case "server_error":
            return "error_status_server"

        // MARK: Auth / OTP
        // Per-IP backstop (AppServiceProvider) and the per-phone hourly cap.
        case "auth.rate_limited",
             "auth.otp_resend_limit":
            return "auth_otp_rate_limited"
        case "auth.otp_resend_cooldown":
            return "auth_otp_cooldown"
        case "auth.otp_attempts_exceeded":
            return "auth_otp_attempts_exhausted"
        case "auth.otp_invalid":
            return "error_code_otp_invalid"
        // All four are the same fact to the reader: the code could not be sent.
        // The last two fire only on a deployment whose SMS driver is explicitly
        // `null` or `log` (`NullSmsGateway.php:22-26`, `LogSmsGateway.php:21-27`),
        // which is a 5xx-shaped answer that would otherwise render as "something
        // went wrong on our side" — advice that hides the one thing the user can
        // usefully do, which is try again.
        case "auth.otp_delivery_failed",
             "auth.otp_delivery_unconfigured",
             "auth.sms_not_configured",
             "auth.sms_driver_unsafe":
            return "error_code_otp_delivery_failed"
        case "auth.phone_invalid",
             "contact.phone_invalid":
            return "error_code_phone_invalid"
        case "auth.phone_confirmation_required":
            return "error_code_phone_confirmation_required"
        case "auth.user_inactive":
            return "error_code_user_inactive"

        // MARK: Identity / MyID
        case "identity.verification_required":
            return "error_code_identity_verification_required"
        // 503s: the integration is switched off or unconfigured for this deployment.
        case "identity.disabled",
             "identity.myid.not_configured",
             "identity.fake.forbidden_in_production":
            return "auth_identity_unavailable"
        // 502s: MyID itself was unreachable or answered with something unusable.
        case "identity.myid.request_failed",
             "identity.myid.connection_failed",
             "identity.myid.invalid_session_response",
             "identity.myid.invalid_token_response",
             "identity.myid.invalid_json_response",
             "identity.myid.invalid_data_response",
             // §16 lists these two beside the 502 family: MyID answered, but the
             // answer had no subject / no job to read. Same shape of fault as an
             // unparseable body, same recovery — start the session again.
             "identity.myid.subject_missing",
             "identity.myid.job_missing":
            return "auth_myid_session_failed"
        // Every one of these means the verification the app is holding can never
        // be completed, so the only way forward is a new MyID session. The app
        // used to relaunch the SDK against the spent id and earn the identical
        // 409, on the user's own MyID attempt budget.
        //
        // `session_mismatch` in particular was documented in this file as a code
        // "the backend never emitted" — it does, from
        // `CompleteMyIdVerificationAction.php:344-350` and `:415-423`.
        case "identity.verification.already_completed",
             "identity.verification.code_already_used":
            return "auth_myid_verification_expired"
        case "identity.verification.session_mismatch":
            return "auth_myid_start_over"
        // Named a token-binding problem and told the user to start over, which
        // was wrong on both counts. Of the three server throw sites, two are
        // unreachable defensive guards; the one that fires lives in the MyID
        // gateway and answers a MALFORMED UPSTREAM RESPONSE (handoff §0.0 ask 8).
        // Nothing about the user's session is spent, so "start a new session"
        // spent a MyID attempt to fix a fault that was never local.
        case "identity.verification.session_binding_missing":
            return "auth_myid_upstream_retry"
        // `identity.verification.session_not_closed` and
        // `identity.myid.session_job_missing` were mapped here. Both are gone:
        // completion no longer calls MyID's session-recovery endpoint, which was the
        // only thing that produced them, and the 2026-08-06 handoff (§0.0, §2.5)
        // says in so many words to drop any handling. Nothing on the wire reaches
        // this switch with either string, and a case that can never match is a
        // standing invitation to re-derive behaviour the backend no longer has.
        //
        // The scanned document is not the passport the user typed. An ordinary
        // mistake with an ordinary fix, and it already has copy.
        //
        // §16's `myid.inconsistent_profile` / `.invalid_pinfl` / `.invalid_document`
        // are the same fact reached from MyID's side rather than ours: what the
        // scan carries and what the account claims do not agree. They joined the
        // same sentence because the reader's move is identical — check the
        // document and the details, do not burn another face scan on a retry.
        case "identity.verification.subject_mismatch",
             "identity.myid.inconsistent_profile",
             "identity.myid.invalid_pinfl",
             "identity.myid.invalid_document":
            return "auth_myid_details_mismatch"
        // A verified account whose PINFL column is null. Operator-only, and a
        // retry costs another face scan for nothing.
        case "identity.profile.existing_pinfl_missing":
            return "error_code_identity_pinfl_missing"
        case "identity.profile.pinfl_conflict":
            return "error_code_identity_pinfl_conflict"
        case "identity.profile.pinfl_already_linked":
            return "error_code_identity_pinfl_already_linked"
        case "identity.profile.pinfl_required",
             "identity.fake.invalid_pinfl":
            return "error_code_identity_pinfl_required"
        case "identity.name_locked":
            return "error_code_identity_name_locked"

        // MARK: Legal
        case "legal.acceptance_required":
            return "error_code_legal_acceptance_required"
        case "legal.document_version_stale",
             "legal.document_hash_mismatch":
            return "error_code_legal_terms_outdated"
        case "legal.active_terms_required",
             "legal.context_invalid",
             "legal.current_version_required",
             "legal.document_config_invalid",
             "legal.document_hash_failed",
             "legal.document_version_content_changed":
            return "error_code_legal_unavailable"

        // MARK: Membership and permission
        case "pair.not_member",
             "pair.access_denied",
             "group.not_member":
            return "error_code_no_access"
        case "debt.participant_not_found",
             "expense.participant_not_found":
            return "error_code_not_participant"
        case "debt.only_creator_allowed",
             "expense.only_creator_allowed",
             "expense_bundle.only_creator_can_finalize":
            return "error_code_only_creator_allowed"
        case "group.only_owner_allowed":
            return "error_code_group_owner_only"
        case "group.owner_required":
            return "error_code_group_owner_required"
        case "cash_loan.handover_forbidden",
             "cash_loan.withdrawal_forbidden",
             "cash_loan.decline_forbidden":
            return "error_code_lender_only"
        case "cash_loan.receipt_forbidden",
             "cash_loan.dispute_forbidden",
             "cash_loan.cancel_forbidden":
            return "error_code_borrower_only"
        case "cash_payment.cancel.forbidden":
            return "error_code_payer_only"
        case "cash_payment.confirm.forbidden",
             "cash_payment.dispute.forbidden":
            return "error_code_receiver_only"
        case "obligation_consolidation.only_reviewer_can_decide":
            return "error_code_reviewer_only"

        // MARK: Groups
        case "group.member_not_found":
            return "error_code_group_member_not_found"
        case "group.member_not_active":
            return "error_code_group_member_not_active"
        case "group.owner_cannot_leave":
            return "error_code_group_owner_cannot_leave"
        case "group.already_archived":
            return "error_code_group_already_archived"
        case "group.leave_has_open_obligations":
            return "error_code_group_leave_open_obligations"
        case "group.leave_has_pending_financial_approvals":
            return "error_code_group_leave_pending_approvals"
        case "group.title_required":
            return "error_code_group_title_required"
        // Batch add-members rows, not thrown errors — see readableMessage(forServerCode:).
        case "group.user_not_found":
            return "error_code_group_user_not_found"
        case "group.member_already_exists":
            return "error_code_group_member_already_exists"
        case "contact.user_already_registered":
            return "error_code_contact_already_registered"
        case "invites.token_invalid":
            return "error_code_invite_invalid"

        // MARK: Account deletion
        case "user.delete_has_open_obligations":
            return "account_delete_open_obligations"
        case "user.delete_has_unresolved_borrow_activity":
            return "account_delete_unresolved_borrow_activity"
        case "user.delete_has_pending_financial_approvals":
            return "error_code_delete_pending_approvals"
        case "owns_active_group":
            return "error_code_delete_owned_groups"

        // MARK: Gone / out of scope (404). Every one means "refresh the list".
        case "resource_not_found",
             "pair.resource_not_found",
             "pair.debt_not_found",
             "pair.expense_not_found",
             "pair.borrow_request_not_found",
             "debt.not_in_scope",
             "debt.not_in_group",
             "expense.not_in_scope",
             "expense.not_in_group",
             "expense_bundle.not_found",
             "expense_bundle.not_in_group",
             "obligation.not_in_scope",
             "obligation.payment_not_in_scope",
             "obligation_consolidation.not_found",
             "obligation_consolidation.not_in_pair":
            return "error_code_resource_gone"

        // `debt.not_draft` / `expense.not_draft` used to map here. §0.0.3 retired
        // both: the server no longer emits either, and the 409 a delete can still
        // earn is `delete_has_obligations`, mapped below. A case that can never
        // match is an invitation to re-derive a state the contract has dropped.

        // MARK: Filing a finished record away (§0.0.12)
        //
        // New: a debt could not be closed at all before 2026-08-10, so it had no
        // refusal of its own. `expense.not_settled` keeps its existing, differently
        // worded key further down — naming the record is worth two strings, and
        // folding them here would have silently rewritten the expense copy.
        // `debt.not_in_scope` / `not_in_group` are already mapped above.
        case "debt.not_settled":
            return "error_code_debt_not_settled"

        // MARK: Forgiving an obligation (§0.0.6)
        case "obligation.only_creditor_allowed":
            return "error_code_only_creditor_allowed"
        case "obligation.not_open":
            return "error_code_obligation_not_open"
        case "obligation.forgive_not_supported":
            return "error_code_forgive_not_supported"

        // MARK: The downloadable agreement (§0.0.13)
        case "agreement.not_a_party":
            return "error_code_agreement_not_a_party"
        case "agreement.not_found",
             "agreement.participant_not_found":
            return "error_code_agreement_not_found"
        case "agreement.participant_required":
            return "error_code_agreement_participant_required"

        // MARK: The expense pre-contract review (§0.0.2b)
        //
        // `review_expired` and `review_already_used` both mean the token is dead
        // and the recovery is the same — silently re-POST `/review` and show the
        // fresh document — so they share one sentence with `not_found`.
        case "expense.review_not_found",
             "expense.review_expired",
             "expense.review_already_used":
            return "error_code_expense_review_stale"
        case "expense.review_document_hash_mismatch",
             "expense.review_integrity_failed":
            return "error_code_acceptance_document_outdated"
        case "expense.review_rate_limited":
            // 20 review calls a minute per user. The screen must not call it on
            // every keystroke — only when the user taps Create — so a reader who
            // sees this is being told to slow down, not that anything failed.
            return "error_status_too_many"
        case "debt.delete_has_obligations",
             "expense.delete_has_obligations":
            return "error_code_delete_has_obligations"
        case "debt.invalid_state",
             "pair.debt_already_finalized":
            return "error_code_already_finalized"
        case "debt.not_finalized",
             "expense.not_finalized",
             "expense.shares_not_finalized",
             "expense_bundle.expense_not_finalized":
            return "error_code_not_finalized"
        case "debt.participant_decision_closed",
             "expense.participant_decision_closed":
            return "error_code_decision_closed"

        // Split off `_closed` since §0.0.4. They stopped meaning the same thing:
        // `_closed` is the record itself being past decisions, while `_locked` is
        // now specifically "you already ACCEPTED" — the one transition that is
        // still refused, because accepting is a signature that created an
        // obligation the other side is relying on. A rejection, which signs
        // nothing, can be taken back, so "this answer can no longer be changed"
        // is now false for the reader most likely to see it.
        case "debt.participant_decision_locked",
             "expense.participant_decision_locked":
            return "error_code_decision_locked"
        case "debt.participant_decision_invalid",
             "expense.participant_decision_invalid",
             "obligation_consolidation.decision_invalid":
            return "error_code_decision_invalid"
        case "debt.obligations_locked_by_payments",
             "expense.obligations_locked_by_payments",
             "expense_bundle.obligations_already_paid",
             "expense_bundle.expense_obligations_already_paid":
            return "error_code_obligations_locked_by_payments"
        case "expense.not_settled":
            return "error_code_expense_not_settled"

        // MARK: Participants and shares
        case "debt.participants_required",
             "expense.participants_required",
             "group.user_ids_required":
            return "error_code_participants_required"
        case "expense.participants_invalid",
             "expense.participants_invalid_format",
             "expense.paid_by_user_invalid",
             "expense.paid_by_required_for_custom_split",
             "pair.expense.custom_participants_invalid",
             "pair.expense.custom_participant_not_member",
             "pair.expense.paid_by_not_member",
             "pair.debt.invalid_users":
            return "error_code_participants_invalid"
        case "debt.participants_duplicate",
             "pair.expense.custom_participant_duplicate":
            return "error_code_participants_duplicate"
        case "debt.creditor_in_participants",
             "debt.participants_include_creditor",
             "pair.debt.same_user":
            return "error_code_creditor_in_participants"
        case "expense.custom_shares_sum_mismatch",
             "expense.custom_shares_sum_mismatch_planned":
            return "error_custom_shares_total"
        case "expense.custom_shares_incomplete",
             "expense.custom_share_required",
             "pair.expense.custom_shares_required",
             "pair.expense.custom_participants_incomplete":
            return "error_code_custom_shares_incomplete"
        case "debt.split_type_invalid":
            return "error_code_split_type_invalid"
        case "expense.invalid_scope_type":
            return "error_code_scope_invalid"

        // MARK: Amounts
        case "debt.finalized_amount_required",
             "debt.participant_amount_invalid",
             "debt.participant_planned_amount_invalid",
             "debt.per_member_amount_invalid",
             "pair.debt.invalid_amount",
             "borrow_request.amount_invalid",
             "cash_loan.principal_invalid",
             "payment.amount_invalid",
             "obligation.payment_amount_invalid",
             "obligation_consolidation.amount_invalid",
             "expense.planned_amount_invalid",
             "expense.planned_amount_required",
             "expense.share_amount_invalid",
             "expense.custom_share_negative",
             "currency.amount_negative":
            return "error_invalid_amount"
        case "amount.exceeds_max":
            return "error_code_amount_exceeds_max"
        case "amount.sub_unit_not_allowed":
            return "error_code_amount_sub_unit_not_allowed"

        // MARK: Bundles
        case "expense_bundle.not_editable":
            return "error_code_bundle_not_editable"
        case "expense_bundle.expense_already_bundled":
            return "error_code_bundle_expense_already_bundled"
        case "expense_bundle.expense_missing_payment_data",
             "expense_bundle.expense_missing_share_amount":
            return "error_code_bundle_expense_incomplete"
        case "expense_bundle.no_expenses",
             "expense_bundle.no_expense_ids":
            return "error_code_bundle_empty"
        case "expense_bundle.expenses_not_found":
            return "error_code_bundle_expenses_not_found"
        case "expense_bundle.scope_not_supported":
            return "error_code_bundle_group_only"

        // MARK: Obligations and payments
        case "obligation.already_settled":
            return "payment_already_paid_subtitle"
        case "obligation.not_payable":
            return "error_code_obligation_not_payable"
        case "obligation.payment_exceeds_remaining",
             "obligation.payment_allocation_exceeds_payment":
            return "error_code_payment_exceeds_remaining"
        case "payment.nothing_to_pay",
             "payment.no_open_obligations":
            return "error_code_nothing_to_pay"
        case "payment.currency_not_supported",
             "obligation_consolidation.currency_not_supported":
            return "error_code_payment_currency_unsupported"
        // Names the control that actually resolves it. The old sentence said
        // "choose one currency to pay in", which points at the "Pay in" picker —
        // the one field that cannot fix this, because the refusal is decided by
        // the obligations' own currencies and only `source_currency_code` filters
        // them.
        case "payment.multi_currency_not_supported":
            return "error_code_payment_multi_currency_pick_debts"
        case "payment.amount_too_small_after_conversion":
            return "error_code_payment_amount_too_small"
        case "payment.method_required",
             "payment.method_unsupported":
            return "error_code_payment_method_unsupported"
        case "payments.direct.disabled":
            return "error_code_payments_disabled"
        // One sentence for every "you spent this key on a different body" refusal.
        // §0.0.16 (ledger), §0.0.18 (debt/expense creates) and §0.0.19 (receipts)
        // each minted their own namespaced spelling of the same 409; the reader's
        // next move — the write did not happen, refresh and look — is identical,
        // so they share the key their four siblings already used.
        case "obligation.idempotency_key_reused",
             "payment.idempotency_key_invalid",
             "debt.idempotency_key_reused",
             "expense.idempotency_key_reused",
             "ledger.idempotency_key_reused",
             "receipt.idempotency_key_reused":
            return "error_code_duplicate_request"
        case "currency.rate_not_available",
             "currency.rate_invalid":
            return "error_code_fx_rate_unavailable"

        // MARK: Cash payment requests
        case "cash_payment.cancel.invalid_state",
             "cash_payment.confirm.invalid_state",
             "cash_payment.dispute.invalid_state",
             "cash_payment.confirm.no_allocations":
            return "error_code_cash_payment_state"

        // MARK: Receipts — the person who was PAID records it (§0.0.19)
        //
        // §0.0.22 re-graded `nothing_to_allocate` from 409 to 422 precisely so it
        // would stop reading as "already handled". Unmapped it landed on the 422
        // fallback instead, which says "check the details" — a complaint about
        // what the recorder typed, when the amount and the person are both fine
        // and the counterparty simply owes nothing. Both spellings were wrong in
        // opposite directions, so this needs its own sentence.
        case "receipt.nothing_to_allocate":
            return "error_code_receipt_nothing_to_allocate"
        // Only the payer may confirm or dispute; the recorder has no cancel by
        // design (§0.0.19), so a bare "not allowed" leaves them looking for a
        // control that does not exist.
        case "receipt.not_payer":
            return "error_code_receipt_not_payer"
        // The store refetches underneath this one (CashReceiptsStore), so the
        // honest instruction is "the answer is already on its way", not "retry".
        case "receipt.already_resolved":
            return "error_code_receipt_already_resolved"
        // `receipt.idempotency_key_reused` shares `error_code_duplicate_request`
        // with its siblings, above.

        // MARK: Cash loans
        //
        // Every one of these is a refusal the user can act on, so none may fall
        // through to the generic "something went wrong" — on a screen about
        // money that has already changed hands, a generic message is the
        // difference between retrying and giving up.
        case "cash_loan.invalid_state",
             "cash_loan.already_resolved",
             "cash_loan.handover_already_recorded",
             "cash_loan.obligation_conflict":
            return "error_code_cash_loan_state"
        // The document signed and the document stored no longer agree. Always
        // recoverable, and always by refetching rather than retrying.
        case "cash_loan.document_hash_mismatch",
             "cash_loan.document_integrity_failed",
             "cash_loan.agreement_terms_changed",
             "cash_loan.reviewed_document_missing":
            return "error_code_cash_loan_document_stale"
        case "cash_loan.review_expired",
             "cash_loan.review_already_used",
             "cash_loan.review_not_found":
            return "error_code_cash_loan_review_expired"
        case "cash_loan.idempotency_key_reused":
            return "error_code_duplicate_request"
        case "cash_loan.lender_acceptance_missing":
            return "error_code_cash_loan_lender_acceptance_missing"
        // A party is not ACTIVE + VERIFIED. Nothing the actor can fix by
        // retrying, and the counterparty is the one who has to act.
        case "cash_loan.party_ineligible",
             "cash_loan.lender_ineligible",
             "cash_loan.borrower_ineligible":
            return "error_code_cash_loan_party_ineligible"
        case "cash_loan.repayment_terms_expired":
            return "error_code_cash_loan_terms_expired"
        case "cash_loan.currency_unsupported":
            return "error_code_cash_loan_uzs_only"
        case "cash_loan.due_date_required",
             "cash_loan.due_date_not_allowed",
             "cash_loan.due_date_past",
             "cash_loan.due_date_before_handover":
            return "error_code_cash_loan_due_date"
        case "cash_loan.handover_date_future":
            return "error_code_cash_loan_handover_date_future"
        case "cash_loan.dispute_reason_required":
            return "loan_reason_detail_required"
        case "cash_loan.cross_currency_payment_not_allowed":
            return "error_code_cash_loan_original_currency"
        case "cash_loan.agreements_not_available",
             "cash_loan.agreements_incomplete":
            return "error_code_cash_loan_agreements_unavailable"
        case "cash_loan.agreements_integrity_failed":
            return "error_code_cash_loan_agreements_integrity"

        // MARK: Obligation acceptance documents
        case "obligation_acceptance.document_hash_mismatch",
             "obligation_acceptance.document_hash_missing",
             "obligation_acceptance.document_hash_required",
             // Deliberately NOT folded in with its consolidation twin below,
             // whose copy names a consolidation the signer is not looking at. On
             // an acceptance it means the record behind the document is gone, and
             // "open the record again" is exactly the recovery this key states.
             "obligation_acceptance.source_missing",
             "obligation_consolidation.document_hash_mismatch",
             "obligation_consolidation.document_hash_required":
            return "error_code_acceptance_document_outdated"

        // Split off the hash refusals since §0.0.14. It used to fire spuriously:
        // `overdue` sat inside the hashed document and ticked over at UTC
        // midnight, so re-sending an identical acceptance on a later day was read
        // as a second, different acceptance — which is what defeated the
        // re-decision no-op that makes a repeated ACCEPT harmless. Now that the
        // document has stopped moving, this code means what it says, and "the
        // agreement text changed, open it again" is the wrong instruction for it.
        case "obligation_acceptance.document_already_accepted":
            return "error_code_document_already_accepted"

        // MARK: Debt consolidation
        case "obligation_consolidation.disabled":
            return "error_code_consolidation_disabled"
        case "obligation_consolidation.not_pending":
            return "error_code_consolidation_not_pending"
        case "obligation_consolidation.source_changed",
             "obligation_consolidation.source_missing",
             "obligation_consolidation.source_not_eligible",
             "obligation_consolidation.items_missing":
            return "error_code_consolidation_source_changed"
        case "obligation_consolidation.pending_exists":
            return "error_code_consolidation_pending_exists"
        case "obligation_consolidation.pending_cash_payment_exists":
            return "error_code_consolidation_pending_cash"
        case "obligation_consolidation.no_open_obligations",
             "obligation_consolidation.obligations_required",
             "obligation_consolidation.obligations_invalid":
            return "error_code_consolidation_no_obligations"
        case "obligation_consolidation.repay_exact_not_supported":
            return "error_code_consolidation_repay_exact"
        // Handoff §12 lists this beside `repay_exact_not_supported` as a notable
        // refusal, and it fires on exactly the debts a pair is most likely to try
        // to combine. Unmapped it fell to the generic sentence, which names nothing
        // the reader can act on — the fix is to deselect the cash loan.
        case "obligation_consolidation.principal_only_cash_loan_not_supported":
            return "error_code_consolidation_cash_loan"

        // The only two 403s group-debt creation can raise, and the ones that fire
        // when a member leaves mid-flow. Thrown by CreateDebtAction.php:40 (the
        // chosen creditor) and :118 (a chosen participant). Unmapped, they fell
        // through to the generic sentence, which named nothing the reader could
        // act on — the fix is to reselect, and that has to be said.
        case "debt.creditor_not_member",
             "debt.participant_not_member":
            return "error_code_debt_member_left_group"

        // MARK: Moderation (App Store Review 1.2)
        //
        // `moderation.objectionable_content` is deliberately ABSENT from this
        // table. It is only ever a FIELD error inside `errors.<field>[0]` — there
        // is no response whose top-level `code` is that string (handoff §0.0) —
        // so it is resolved by `objectionableFieldMessage(in:)` below, against
        // the field that was actually rejected. Adding it here would produce a
        // sentence that names no field, on a form with several.
        case "moderation.user_blocked":
            return "error_code_moderation_user_blocked"
        case "moderation.block_self":
            return "error_code_moderation_block_self"
        case "moderation.block_not_found":
            return "error_code_moderation_block_not_found"
        case "moderation.report_already_submitted":
            return "error_code_moderation_already_reported"
        case "moderation.report_rate_limited":
            return "error_code_moderation_report_rate_limited"

        // MARK: Attachments (§0.0.20)
        //
        // The live one is `not_owner`: the viewer always offers Delete on
        // purpose — the server is the judge of who uploaded a photo — so the
        // refusal is the only thing that can explain the rule, and today it says
        // the context-free "you don't have permission".
        case "attachment.not_owner":
            return "error_code_attachment_not_owner"
        // The other three are pre-empted client-side (a per-record count gate,
        // and a 2048px JPEG re-encode that also disposes of the HEIC case), so
        // they fire only on a multi-device race or a photo that survives the
        // downscale oversized. Mapped anyway: 413 has no status fallback at all
        // and lands on "something went wrong", and both 422s land on "check the
        // details" — on a section whose only input is a picked photo.
        case "attachment.limit_reached":
            return "error_code_attachment_limit_reached"
        case "attachment.too_large":
            return "error_code_attachment_too_large"
        case "attachment.unsupported_type":
            return "error_code_attachment_unsupported_type"

        default:
            return nil
        }
    }

    /// The server `code` on a thrown API error, or nil when the error is not a
    /// server refusal.
    ///
    /// Callers that need to branch on a specific refusal — "already reported" is
    /// really a success, `block_not_found` means converge on the server — should
    /// ask through here rather than re-pattern-matching `APIError.serverError`,
    /// which is how the trimming and the optional-unwrapping drift.
    static func serverCode(for error: Error) -> String? {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError,
              let code = payload.code?.trimmingCharacters(in: .whitespacesAndNewlines),
              !code.isEmpty else {
            return nil
        }
        return code
    }

    /// The message for a free-text field the content filter refused.
    ///
    /// The refusal never arrives as a top-level code: the envelope is always
    /// `422 validation_error` with `errors.<field>[0] == "moderation.objectionable_content"`
    /// (handoff §0.0, "two corrections"). A form with a title AND a note has to
    /// say *which* one was rejected, so this returns the offending field names
    /// rather than a sentence, and the form decides where to put the error.
    ///
    /// The server never echoes the matched term — doing so would be both a slur
    /// amplifier and a probe oracle for mapping the wordlist — so neither does
    /// this.
    static func objectionableFields(in error: Error) -> [String] {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError else {
            return []
        }
        return payload.fieldErrors
            .filter { $0.value.contains("moderation.objectionable_content") }
            .map(\.key)
            .sorted()
    }
}
