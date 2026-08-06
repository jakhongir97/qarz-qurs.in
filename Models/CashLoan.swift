import Foundation

// MARK: - Server-advertised actions
//
// `BuildBorrowRequestDataAction.php:113-185` decides which commands a given
// viewer may issue against a given record and ships them as `available_actions`.
// The client must not re-derive that set (handoff §19.9), and the reason is not
// tidiness: the server withholds `dispute_cash_receipt` once a dispute exists,
// withholds every lender action on a request created before the rewrite (no
// `terms_document_payload`), and keeps `confirm_cash_receipt` alive in DISPUTED
// and EXPIRED_UNCONFIRMED. None of that is visible from the status integer, so a
// locally-derived button set is wrong in both directions — offering taps that
// only earn a 403, and hiding the one action that resolves the record.

enum CashLoanActionCode: String, Codable, Hashable {
    case cancelRequest = "cancel_request"
    case acceptAndHandoverCash = "accept_and_handover_cash"
    case decline
    case confirmCashReceipt = "confirm_cash_receipt"
    case disputeCashReceipt = "dispute_cash_receipt"
    case withdrawCashHandover = "withdraw_cash_handover"

    /// Whether pressing this posts a signed acceptance
    /// (`accepted_terms` + `accepted_document_hash`) rather than a plain command.
    var requiresAcceptanceDocument: Bool {
        switch self {
        case .acceptAndHandoverCash, .confirmCashReceipt:
            return true
        case .cancelRequest, .decline, .disputeCashReceipt, .withdrawCashHandover:
            return false
        }
    }

    /// Whether pressing this needs a `reason_code` from a fixed list.
    var requiresReasonCode: Bool {
        switch self {
        case .disputeCashReceipt, .withdrawCashHandover:
            return true
        case .cancelRequest, .decline, .acceptAndHandoverCash, .confirmCashReceipt:
            return false
        }
    }

    /// The forward move of the handshake, rendered as the filled capsule.
    var isPrimary: Bool {
        switch self {
        case .acceptAndHandoverCash, .confirmCashReceipt:
            return true
        case .cancelRequest, .decline, .disputeCashReceipt, .withdrawCashHandover:
            return false
        }
    }

    var title: String {
        switch self {
        case .cancelRequest: return "loan_action_cancel_request".localized
        case .acceptAndHandoverCash: return "loan_action_accept_and_handover_cash".localized
        case .decline: return "loan_action_decline".localized
        case .confirmCashReceipt: return "loan_action_confirm_cash_receipt".localized
        case .disputeCashReceipt: return "loan_action_dispute_cash_receipt".localized
        case .withdrawCashHandover: return "loan_action_withdraw_cash_handover".localized
        }
    }

    var systemImage: String {
        switch self {
        case .cancelRequest: return "arrow.uturn.backward.circle.fill"
        case .acceptAndHandoverCash: return "banknote.fill"
        case .decline: return "xmark.circle.fill"
        case .confirmCashReceipt: return "checkmark.seal.fill"
        case .disputeCashReceipt: return "exclamationmark.triangle.fill"
        case .withdrawCashHandover: return "arrow.uturn.backward.circle.fill"
        }
    }
}

struct CashLoanAvailableAction: Codable, Hashable, Identifiable {
    /// Kept as the raw string so a code added server-side later is simply not
    /// rendered, rather than failing the decode of the whole loan.
    let code: String
    let method: String
    let href: String

    var id: String { code }

    var known: CashLoanActionCode? { CashLoanActionCode(rawValue: code) }

    /// The path to request, with the server's `/api` prefix stripped. Nil when
    /// the href is not a plain path on this host, in which case the caller falls
    /// back to a route it built itself rather than following network-supplied
    /// data to an unknown origin.
    var endpointPath: String? {
        APIEndpoints.relativeAPIPath(fromServerHref: href)
    }

    var endpoint: APIEndpoints.Path? {
        endpointPath.map { APIEndpoints.Path.serverAdvertised(path: $0) }
    }

    enum CodingKeys: String, CodingKey {
        case code, method, href
    }
}

// MARK: - The acceptance document

/// The exact document the server rendered, in exactly one language.
///
/// Nothing here may be re-rendered, re-translated or re-hashed on the device.
/// `localizedDocument` (`BuildCashLoanAcceptanceDocumentAction.php:409-431`)
/// strips the bilingual template, stamps `display_locale`, and computes
/// `content_hash` over the localized text — so the hash is a signature on the
/// sentences the user actually read. `resolveAcceptedDocument` (`:440-464`)
/// rejects a hash taken under a different locale outright. Substituting app copy
/// here, as the obligation-acceptance document deliberately does, would mean
/// showing one text and signing another.
struct CashLoanAcceptanceDocument: Codable, Hashable {
    /// One of `borrow_request_lender_handover_declaration`,
    /// `cash_loan_lender_handover_declaration`,
    /// `cash_loan_borrower_receipt_confirmation`.
    let documentType: String?
    let version: String?
    let displayLocale: String?
    /// The value posted back as `accepted_document_hash`. Never `agreement_hash`,
    /// never a hash computed here.
    let contentHash: String
    let agreementHash: String?
    let lenderDocumentHash: String?
    let participantUserId: Int?
    let acceptedRole: String?
    let sourceId: Int?
    let scopeId: Int?

    // Rendered verbatim.
    let title: String?
    let acceptanceText: String?
    let checkboxLabel: String?
    let legalNote: String?
    let activationRule: String?

    let loanTerms: CashLoanDocumentTerms?
    let memo: CashLoanDocumentMemo?
    let cashHandover: CashLoanDocumentHandover?

    enum CodingKeys: String, CodingKey {
        case version, title, memo
        case documentType = "document_type"
        case displayLocale = "display_locale"
        case contentHash = "content_hash"
        case agreementHash = "agreement_hash"
        case lenderDocumentHash = "lender_document_hash"
        case participantUserId = "participant_user_id"
        case acceptedRole = "accepted_role"
        case sourceId = "source_id"
        case scopeId = "scope_id"
        case acceptanceText = "acceptance_text"
        case checkboxLabel = "checkbox_label"
        case legalNote = "legal_note"
        case activationRule = "activation_rule"
        case loanTerms = "loan_terms"
        case cashHandover = "cash_handover"
    }

    /// Hand-written only to withhold a blocked author's memo text — and only
    /// when that author is someone other than the reader; see `memoAuthorId`.
    ///
    /// **Nothing else on this document is masked, deliberately.** It is the
    /// instrument the reader is about to sign, and `verified_name` is the
    /// counterparty's MyID legal name — issued identity, not authored content,
    /// and precisely what a person signing a loan agreement has to be able to
    /// see. Guideline 1.2 is about objectionable text a user typed; blanking the
    /// other party's legal name out of a contract would answer it by making the
    /// contract unreadable. `title`, `acceptance_text`, `checkbox_label`,
    /// `legal_note` and `activation_rule` are server-generated boilerplate and
    /// are never masked either (handoff §13.8).
    ///
    /// Masking the memo cannot invalidate the signature: the client posts back
    /// `content_hash` as a field and never recomputes a hash over this text —
    /// there is no SHA-256 anywhere in the target.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        documentType = try container.decodeIfPresent(String.self, forKey: .documentType)
        version = try container.decodeIfPresent(String.self, forKey: .version)
        displayLocale = try container.decodeIfPresent(String.self, forKey: .displayLocale)
        contentHash = try container.decode(String.self, forKey: .contentHash)
        agreementHash = try container.decodeIfPresent(String.self, forKey: .agreementHash)
        lenderDocumentHash = try container.decodeIfPresent(String.self, forKey: .lenderDocumentHash)
        participantUserId = try container.decodeIfPresent(Int.self, forKey: .participantUserId)
        acceptedRole = try container.decodeIfPresent(String.self, forKey: .acceptedRole)
        sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        acceptanceText = try container.decodeIfPresent(String.self, forKey: .acceptanceText)
        checkboxLabel = try container.decodeIfPresent(String.self, forKey: .checkboxLabel)
        legalNote = try container.decodeIfPresent(String.self, forKey: .legalNote)
        activationRule = try container.decodeIfPresent(String.self, forKey: .activationRule)
        loanTerms = try container.decodeIfPresent(CashLoanDocumentTerms.self, forKey: .loanTerms)
        cashHandover = try container.decodeIfPresent(CashLoanDocumentHandover.self, forKey: .cashHandover)

        memo = try container
            .decodeIfPresent(CashLoanDocumentMemo.self, forKey: .memo)?
            .masked(againstAuthor: Self.memoAuthorId(
                documentType: documentType,
                participantUserId: participantUserId,
                terms: loanTerms
            ))
    }

    /// Who actually typed `memo.title` / `memo.note`, by document type.
    ///
    /// This is NOT "the party who is not `participant_user_id`". That derivation
    /// is wrong for two of the three types the server can build, and the wrong
    /// half blanks the READER'S OWN words on the instrument they are signing —
    /// text whose `content_hash` was taken over the real string, which is the
    /// "showing one text and signing another" failure this file forbids above.
    /// `BuildCashLoanAcceptanceDocumentAction.php` decides it per producer:
    ///
    /// - `cash_loan_lender_handover_declaration` (`:44-57`) — participant is the
    ///   lender, and `memo` is `nonBindingMemo($title, $note)` built from the
    ///   arguments the LENDER typed into the review
    ///   (`CreatePairCashLoanReviewAction.php:124-134`, echoed back verbatim at
    ///   `CreatePairCashLoanRecordAction.php:181-191`). Author = lender = the
    ///   reader. Masking here would blank the lender's own note back at them.
    /// - `borrow_request_lender_handover_declaration` (`:87-99`) — participant is
    ///   the lender, `memo` is `$borrowRequest->title/note`, and a borrow request
    ///   is always created by the borrower (`CreatePairBorrowRequestAction.php:103`
    ///   sets `$borrowerId = $actorId`). Author = borrower = the counterparty.
    /// - `cash_loan_borrower_receipt_confirmation` (`:131-144`) — participant is
    ///   the borrower, `memo` is again `$borrowRequest->title/note`. Author =
    ///   borrower = the reader on the borrower-raised flow. See the caveat below
    ///   for the lender-recorded flow.
    ///
    /// The three names are exhaustive: the evidence endpoint rejects any other
    /// `document_type` outright (`GetCashLoanAgreementEvidenceAction.php:216-247`,
    /// `$allowedDocumentTypes`), so an unrecognised type is not a live shape. It
    /// returns nil rather than guessing a counterparty, because guessing wrong is
    /// how the previous derivation blanked the reader's own words; the sentinel
    /// and `serverFlagged` arms of `BlockedContentMasking.mask` still run.
    ///
    /// **Known residue — `cash_loan_borrower_receipt_confirmation` on the
    /// lender-recorded flow.** There the borrow request was created by the LENDER
    /// (`CreatePairCashLoanRecordAction.php:209-213` copies `$review->title/note`
    /// into the row, `creator_id = actorId = lender`), so the memo is the
    /// lender's words and a borrower who blocked the lender still sees them. The
    /// receipt payload carries nothing that separates the two flows —
    /// `initiation_type` and `creator_id` live on the enclosing borrow request,
    /// not in the document — so closing it needs the author passed in from
    /// `BorrowRequest.init(from:)`, which already resolves exactly this string's
    /// author for the chat row (Models/Obligation.swift, `textAuthorId`). Erring
    /// the other way is not neutral: it would blank a borrower's own request note
    /// on the receipt they are signing, which is the defect this method fixes.
    private static func memoAuthorId(
        documentType: String?,
        participantUserId: Int?,
        terms: CashLoanDocumentTerms?
    ) -> Int? {
        guard let documentType else { return nil }
        switch documentType {
        case "cash_loan_lender_handover_declaration":
            // `participant_user_id` is `$lender->id` on this producer (`:48`), so
            // it is the same person and the better fallback when an older stored
            // payload has no `loan_terms` to read the id out of.
            return terms?.lender?.userId ?? participantUserId
        case "borrow_request_lender_handover_declaration",
             "cash_loan_borrower_receipt_confirmation":
            // Read straight off `loan_terms.borrower.user_id` rather than off
            // "whoever is not the participant": a stored payload missing
            // `participant_user_id` used to make that comparison resolve to the
            // LENDER and disable the mask on a blocked borrower's text entirely.
            return terms?.borrower?.userId
        default:
            return nil
        }
    }
}

struct CashLoanDocumentTerms: Codable, Hashable {
    let lender: CashLoanDocumentParty?
    let borrower: CashLoanDocumentParty?
    let principal: CashLoanDocumentPrincipal?
    let repayment: CashLoanRepaymentTerms?
    let economicTerms: CashLoanEconomicTerms?

    enum CodingKeys: String, CodingKey {
        case lender, borrower, principal, repayment
        case economicTerms = "economic_terms"
    }
}

struct CashLoanDocumentParty: Codable, Hashable {
    let userId: Int?
    /// The MyID legal name, not the display name — this is a legal document.
    let verifiedName: String?

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case verifiedName = "verified_name"
    }
}

struct CashLoanDocumentPrincipal: Codable, Hashable {
    /// Minor units, as everywhere else in the app.
    let amount: Int
    let currencyCode: String?
    let wholeSomOnly: Bool?

    enum CodingKeys: String, CodingKey {
        case amount
        case currencyCode = "currency_code"
        case wholeSomOnly = "whole_som_only"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount) ?? 0
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        wholeSomOnly = try container.decodeIfPresent(Bool.self, forKey: .wholeSomOnly)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        try container.encodeIfPresent(wholeSomOnly, forKey: .wholeSomOnly)
    }
}

struct CashLoanEconomicTerms: Codable, Hashable {
    let principalOnly: Bool?
    let interestFree: Bool?
    let lateIncreaseAllowed: Bool?
    let indexationAllowed: Bool?

    enum CodingKeys: String, CodingKey {
        case principalOnly = "principal_only"
        case interestFree = "interest_free"
        case lateIncreaseAllowed = "late_increase_allowed"
        case indexationAllowed = "indexation_allowed"
    }
}

/// Free text the parties typed. `binding: false` is the server saying, in the
/// document itself, that this is a memo and not a term — so it must not be
/// presented alongside the amount and the repayment date as though it were one.
struct CashLoanDocumentMemo: Codable, Hashable {
    let title: String?
    let note: String?
    let binding: Bool?
    let mayModifyEconomicTerms: Bool?

    enum CodingKeys: String, CodingKey {
        case title, note, binding
        case mayModifyEconomicTerms = "may_modify_economic_terms"
    }

    /// The memo with a blocked author's words withheld.
    ///
    /// `BuildCashLoanAcceptanceDocumentAction` composes this from the request's
    /// own `title`/`note` and never runs it through `BlockedContentPresenter`,
    /// so it is a §13.8.1-class leak onto the acceptance sheet — the one screen
    /// where the counterparty's text is unavoidably in front of the reader.
    ///
    /// Only the memo is masked, and only because the document says on its own
    /// face that this part is not terms: `binding == false`,
    /// `may_modify_economic_terms == false`. The amount, the repayment terms and
    /// the parties' MyID names are left exactly as they are — see
    /// `CashLoanAcceptanceDocument.init(from:)`.
    ///
    /// There is deliberately no `guard isAuthorBlocked(authorId) else { return
    /// self }` in front of this. The local blocked-id set is only one of the
    /// three OR-ed signals `BlockedContentMasking.mask` weighs
    /// (`Models/Moderation.swift:479-489`): an early return on it alone skips the
    /// sentinel test, so a `[content_hidden_blocked]` the server ever starts
    /// sending here would land on the label verbatim and break contract rule 13.
    /// `/me/blocks` is fetched once per verified session
    /// (`App/AppState.swift:184-186`), so a block taken on another device is
    /// exactly the case where the sentinel is the only signal this device has.
    /// `maskAuthored` already returns the value untouched when
    /// nothing fires, so dropping the guard costs one comparison per field.
    func masked(againstAuthor authorId: Int?) -> CashLoanDocumentMemo {
        CashLoanDocumentMemo(
            title: BlockedContentMasking.maskAuthored(title, authorId: authorId),
            note: BlockedContentMasking.maskAuthored(note, authorId: authorId),
            binding: binding,
            mayModifyEconomicTerms: mayModifyEconomicTerms
        )
    }
}

struct CashLoanDocumentHandover: Codable, Hashable {
    let id: Int?
    let method: String?
    let declaredHandoverOn: String?
    let reportedAt: String?
    let reportedByUserId: Int?
    /// Both are always false: the platform records statements, it does not move
    /// or verify cash. Shown so the document says so on its face.
    let platformTransferredFunds: Bool?
    let platformVerifiedHandover: Bool?

    enum CodingKeys: String, CodingKey {
        case id, method
        case declaredHandoverOn = "declared_handover_on"
        case reportedAt = "reported_at"
        case reportedByUserId = "reported_by_user_id"
        case platformTransferredFunds = "platform_transferred_funds"
        case platformVerifiedHandover = "platform_verified_handover"
    }
}

// MARK: - Terms

struct CashLoanRepaymentTerms: Codable, Hashable {
    let type: String
    let dueDate: String?

    var isFixedDate: Bool { type == CashLoanRepaymentType.fixedDate.rawValue }

    enum CodingKeys: String, CodingKey {
        case type
        case dueDate = "due_date"
    }

    init(type: String, dueDate: String?) {
        self.type = type
        self.dueDate = dueDate
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decodeIfPresent(String.self, forKey: .type)
            ?? CashLoanRepaymentType.onDemand.rawValue
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
    }
}

enum CashLoanRepaymentType: String, Codable, Hashable, CaseIterable {
    case onDemand = "on_demand"
    case fixedDate = "fixed_date"

    var title: String {
        switch self {
        case .onDemand: return "loan_repayment_on_demand".localized
        case .fixedDate: return "loan_repayment_fixed_date".localized
        }
    }
}

struct CashLoanEconomicSummary: Codable, Hashable {
    let principalOnly: Bool?
    let interestFree: Bool?
    let fees: Bool?
    let penalties: Bool?
    let lateIncreaseAllowed: Bool?

    enum CodingKeys: String, CodingKey {
        case fees, penalties
        case principalOnly = "principal_only"
        case interestFree = "interest_free"
        case lateIncreaseAllowed = "late_increase_allowed"
    }
}

// MARK: - The cash handover

/// `cash_handover` is a single object or `null` — never a list
/// (`BuildBorrowRequestDataAction.php:95-107`). The three handover commands are
/// addressed by **this** id, not the borrow request's.
struct CashHandover: Codable, Identifiable, Hashable {
    let id: Int
    let status: Int
    /// Server prose, English only. Diagnostic — never rendered to a uz/ru reader.
    let failureReason: String?
    let handedOverAt: String?
    let declaredHandoverOn: String?
    /// When the receipt window closes. Default 72h from the handover
    /// (`config/borrow_requests.php:6`), but the per-record value is on the wire,
    /// so nothing here should assume the default.
    let receiptConfirmationExpiresAt: String?
    let completedAt: String?
    let failedAt: String?
    let withdrawnAt: String?

    enum CodingKeys: String, CodingKey {
        case id, status
        case failureReason = "failure_reason"
        case handedOverAt = "handed_over_at"
        case declaredHandoverOn = "declared_handover_on"
        case receiptConfirmationExpiresAt = "receipt_confirmation_expires_at"
        case completedAt = "completed_at"
        case failedAt = "failed_at"
        case withdrawnAt = "withdrawn_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        status = try container.decodeFlexibleIntIfPresent(forKey: .status) ?? 0
        failureReason = try container.decodeIfPresent(String.self, forKey: .failureReason)
        handedOverAt = try container.decodeIfPresent(String.self, forKey: .handedOverAt)
        declaredHandoverOn = try container.decodeIfPresent(String.self, forKey: .declaredHandoverOn)
        receiptConfirmationExpiresAt = try container.decodeIfPresent(
            String.self,
            forKey: .receiptConfirmationExpiresAt
        )
        completedAt = try container.decodeIfPresent(String.self, forKey: .completedAt)
        failedAt = try container.decodeIfPresent(String.self, forKey: .failedAt)
        withdrawnAt = try container.decodeIfPresent(String.self, forKey: .withdrawnAt)
    }

    var statusValue: CashHandoverStatus? { CashHandoverStatus(rawValue: status) }

    /// The deadline the server set for this record, parsed. Never computed from
    /// a local timeout constant: the window is configuration the client does not
    /// hold, and the handover may have been declared on another device.
    var receiptDeadline: Date? {
        DateParser.parse(receiptConfirmationExpiresAt)
    }
}

enum CashHandoverStatus: Int, Codable, Hashable {
    case cashHandedOver = 2
    case receiptConfirmed = 3
    case disputed = 6
    case expiredUnconfirmed = 7
    case withdrawnByLender = 8
}

// MARK: - Loan state

/// The string the server means the UI to read (§11.8: "prefer `state` for copy;
/// use `status` for logic"). `receipt_confirmation_expired` is derived and has no
/// numeric status: the record is formally still AWAITING_BORROWER_RECEIPT but the
/// deadline passed before the 15-minute sweep ran.
enum CashLoanState: String, Codable, Hashable {
    case requested
    case declined
    case awaitingBorrowerReceipt = "awaiting_borrower_receipt"
    case receiptConfirmationExpired = "receipt_confirmation_expired"
    case active
    case settled
    case cancelled
    case disputed
    case expiredUnconfirmed = "expired_unconfirmed"
    case withdrawnByLender = "withdrawn_by_lender"

    var title: String {
        switch self {
        case .requested: return "loan_state_requested".localized
        case .declined: return "loan_state_declined".localized
        case .awaitingBorrowerReceipt: return "loan_state_awaiting_borrower_receipt".localized
        case .receiptConfirmationExpired: return "loan_state_receipt_confirmation_expired".localized
        case .active: return "loan_state_active".localized
        case .settled: return "loan_state_settled".localized
        case .cancelled: return "loan_state_cancelled".localized
        case .disputed: return "loan_state_disputed".localized
        case .expiredUnconfirmed: return "loan_state_expired_unconfirmed".localized
        case .withdrawnByLender: return "loan_state_withdrawn_by_lender".localized
        }
    }

    /// A state nobody can move out of. DISPUTED and EXPIRED_UNCONFIRMED are
    /// deliberately absent: `CashHandoverState.php:26-34` keeps both open, the
    /// borrower can still confirm and the lender can still withdraw. Treating
    /// either as finished is what strands real cash off the ledger.
    var isTerminal: Bool {
        switch self {
        case .declined, .settled, .cancelled, .withdrawnByLender:
            return true
        case .requested, .awaitingBorrowerReceipt, .receiptConfirmationExpired,
             .active, .disputed, .expiredUnconfirmed:
            return false
        }
    }

    /// Cash is out and the record is not yet resolved — the states in which the
    /// thread must keep saying something is outstanding.
    var isUnresolvedHandover: Bool {
        switch self {
        case .awaitingBorrowerReceipt, .receiptConfirmationExpired, .disputed, .expiredUnconfirmed:
            return true
        case .requested, .declined, .active, .settled, .cancelled, .withdrawnByLender:
            return false
        }
    }
}

enum CashLoanKind: String, Codable, Hashable {
    /// The borrower asked.
    case borrowRequest = "borrow_request"
    /// The lender recorded cash already given. Has no decline or cancel — it is
    /// already past PENDING.
    case cashLoanRecord = "cash_loan_record"
}

// MARK: - Reason codes

enum CashHandoverDisputeReason: String, Codable, Hashable, CaseIterable {
    case cashNotReceived = "cash_not_received"
    case amountWrong = "amount_wrong"
    case other

    var requiresDetail: Bool { self == .other }

    var title: String {
        switch self {
        case .cashNotReceived: return "loan_dispute_reason_cash_not_received".localized
        case .amountWrong: return "loan_dispute_reason_amount_wrong".localized
        case .other: return "loan_dispute_reason_other".localized
        }
    }
}

enum CashHandoverWithdrawReason: String, Codable, Hashable, CaseIterable {
    case recordedInError = "recorded_in_error"
    case cashNotHandedOver = "cash_not_handed_over"
    case wrongTerms = "wrong_terms"
    case duplicateRecord = "duplicate_record"
    case other

    var requiresDetail: Bool { self == .other }

    var title: String {
        switch self {
        case .recordedInError: return "loan_withdraw_reason_recorded_in_error".localized
        case .cashNotHandedOver: return "loan_withdraw_reason_cash_not_handed_over".localized
        case .wrongTerms: return "loan_withdraw_reason_wrong_terms".localized
        case .duplicateRecord: return "loan_withdraw_reason_duplicate_record".localized
        case .other: return "loan_withdraw_reason_other".localized
        }
    }
}

// MARK: - Requests

/// `repayment.due_date` is `prohibited_unless:repayment.type,fixed_date`, so the
/// key is omitted entirely rather than sent as null.
struct CashLoanRepaymentInput: Encodable, Hashable {
    let type: CashLoanRepaymentType
    let dueDate: String?

    /// `date_format:Y-m-d` in a fixed Gregorian/POSIX calendar. A device on a
    /// non-Gregorian calendar or a locale with its own numerals would otherwise
    /// serialize a date the validator rejects.
    private static let wireFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func wireDate(_ date: Date) -> String {
        wireFormatter.string(from: date)
    }

    init(type: CashLoanRepaymentType, dueDate: String?) {
        self.type = type
        self.dueDate = dueDate
    }

    init(type: CashLoanRepaymentType, dueDate: Date?) {
        self.type = type
        self.dueDate = dueDate.map(Self.wireDate)
    }

    enum CodingKeys: String, CodingKey {
        case type
        case dueDate = "due_date"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(type.rawValue, forKey: .type)
        if type == .fixedDate, let dueDate {
            try container.encode(dueDate, forKey: .dueDate)
        }
    }
}

/// Posting `accepted_terms: true` alongside the hash of the document just shown.
/// `accepted_terms` is validated with Laravel's `accepted` rule, which a JSON
/// `true` satisfies.
struct CashLoanAcceptanceRequest: Encodable, Hashable {
    let acceptedDocumentHash: String
    let acceptedTerms: Bool

    init(acceptedDocumentHash: String) {
        self.acceptedDocumentHash = acceptedDocumentHash
        self.acceptedTerms = true
    }

    enum CodingKeys: String, CodingKey {
        case acceptedTerms = "accepted_terms"
        case acceptedDocumentHash = "accepted_document_hash"
    }
}

struct CashLoanRecordCommitRequest: Encodable, Hashable {
    let reviewToken: String
    let acceptedDocumentHash: String
    let acceptedTerms: Bool

    init(reviewToken: String, acceptedDocumentHash: String) {
        self.reviewToken = reviewToken
        self.acceptedDocumentHash = acceptedDocumentHash
        self.acceptedTerms = true
    }

    enum CodingKeys: String, CodingKey {
        case reviewToken = "review_token"
        case acceptedTerms = "accepted_terms"
        case acceptedDocumentHash = "accepted_document_hash"
    }
}

struct CashLoanReviewRequest: Encodable, Hashable {
    let principalAmount: String
    let currencyCode: String
    let cashHandedOverOn: String
    let repayment: CashLoanRepaymentInput
    let title: String?
    let note: String?

    enum CodingKeys: String, CodingKey {
        case repayment, title, note
        case principalAmount = "principal_amount"
        case currencyCode = "currency_code"
        case cashHandedOverOn = "cash_handed_over_on"
    }
}

/// `reason` is required only when `reason_code` is `other`, and capped at 1000.
struct CashLoanReasonRequest: Encodable, Hashable {
    let reasonCode: String
    let reason: String?

    enum CodingKeys: String, CodingKey {
        case reason
        case reasonCode = "reason_code"
    }
}

/// Decline and cancel take a plain optional `reason` and **no** `reason_code`.
struct CashLoanPlainReasonRequest: Encodable, Hashable {
    let reason: String?
}

// MARK: - Responses

/// Every cash-loan command answers `{data, idempotent_replay}` at the top level,
/// 201 on the first write and 200 on a replay. A 200 on a create is a success,
/// not an error.
struct CashLoanCommandResponse: Decodable {
    let data: BorrowRequest
    let idempotentReplay: Bool

    enum CodingKeys: String, CodingKey {
        case data
        case idempotentReplay = "idempotent_replay"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        data = try container.decode(BorrowRequest.self, forKey: .data)
        idempotentReplay = (try? container.decodeIfPresent(Bool.self, forKey: .idempotentReplay)) as? Bool ?? false
    }
}

struct CashLoanReviewResponse: Decodable {
    struct Payload: Decodable {
        let reviewToken: String
        let reviewExpiresAt: String?
        let normalizedTerms: NormalizedTerms?
        let acceptanceDocument: CashLoanAcceptanceDocument?

        enum CodingKeys: String, CodingKey {
            case reviewToken = "review_token"
            case reviewExpiresAt = "review_expires_at"
            case normalizedTerms = "normalized_terms"
            case acceptanceDocument = "acceptance_document"
        }
    }

    struct NormalizedTerms: Decodable, Hashable {
        let principalAmount: Int
        let currencyCode: String?
        let cashHandedOverOn: String?
        let repayment: CashLoanRepaymentTerms?

        enum CodingKeys: String, CodingKey {
            case repayment
            case principalAmount = "principal_amount"
            case currencyCode = "currency_code"
            case cashHandedOverOn = "cash_handed_over_on"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            principalAmount = try container.decodeMinorUnitsIfPresent(forKey: .principalAmount) ?? 0
            currencyCode = MoneyCodec.normalizedCurrencyCode(
                try container.decodeIfPresent(String.self, forKey: .currencyCode)
            )
            cashHandedOverOn = try container.decodeIfPresent(String.self, forKey: .cashHandedOverOn)
            repayment = try container.decodeIfPresent(CashLoanRepaymentTerms.self, forKey: .repayment)
        }
    }

    let data: Payload

    /// The token dies 15 minutes after it is minted
    /// (`CreatePairCashLoanReviewAction.php:23`). After that the terms must be
    /// re-reviewed — the commit cannot be retried against a stale token.
    var expiresAt: Date? { DateParser.parse(data.reviewExpiresAt) }
}

// MARK: - Signed evidence

struct CashLoanAgreementsResponse: Decodable {
    struct Payload: Decodable {
        let borrowRequestId: Int?
        let status: Int?
        /// `bilateral_activated_cash_loan` or `unilateral_cash_handover_record`.
        let evidenceType: String?
        /// True only in FUNDED and SETTLED, where both parties have signed.
        let bilateral: Bool
        let agreements: [CashLoanAgreement]
        /// Present exactly when `bilateral` is false: the lender's declaration
        /// plus what became of it. Null on a bilateral record.
        let unresolvedCase: CashLoanEvidenceCase?

        enum CodingKeys: String, CodingKey {
            case status, agreements, bilateral
            case borrowRequestId = "borrow_request_id"
            case evidenceType = "evidence_type"
            case unresolvedCase = "case"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            borrowRequestId = try container.decodeIfPresent(Int.self, forKey: .borrowRequestId)
            status = try container.decodeFlexibleIntIfPresent(forKey: .status)
            evidenceType = try container.decodeIfPresent(String.self, forKey: .evidenceType)
            bilateral = try container.decodeIfPresent(Bool.self, forKey: .bilateral) ?? false
            agreements = try container.decodeIfPresent([CashLoanAgreement].self, forKey: .agreements) ?? []
            unresolvedCase = try container.decodeIfPresent(CashLoanEvidenceCase.self, forKey: .unresolvedCase)
        }
    }

    let data: Payload
}

/// The lender's side of a loan the borrower never confirmed — and what ended it.
///
/// Four of the six evidence-bearing states are one-sided
/// (`GetCashLoanAgreementEvidenceAction.php:155-198`): the cash was declared
/// handed over and then disputed, swept unconfirmed, withdrawn, or is still
/// waiting. Without this block the screen can only show the lender's signature
/// and no account of what happened to it, which is the half a reader in a
/// disagreement most needs.
struct CashLoanEvidenceCase: Decodable, Hashable {
    let state: String?
    let cashHandoverId: Int?
    let declaredHandoverOn: String?
    let reportedAt: String?
    let receiptConfirmationExpiresAt: String?
    let resolution: CashLoanEvidenceResolution?

    enum CodingKeys: String, CodingKey {
        case state, resolution
        case cashHandoverId = "cash_handover_id"
        case declaredHandoverOn = "declared_handover_on"
        case reportedAt = "reported_at"
        case receiptConfirmationExpiresAt = "receipt_confirmation_expires_at"
    }

    /// `disputed_by_borrower` here, not the `disputed` the request payload uses —
    /// the two vocabularies are separate and this one names who acted.
    var caseState: CashLoanEvidenceCaseState? {
        state.flatMap(CashLoanEvidenceCaseState.init(rawValue:))
    }
}

enum CashLoanEvidenceCaseState: String, Hashable {
    case awaitingBorrowerReceipt = "awaiting_borrower_receipt"
    case expiredUnconfirmed = "expired_unconfirmed"
    case disputedByBorrower = "disputed_by_borrower"
    case withdrawnByLender = "withdrawn_by_lender"
    case unknown

    var title: String {
        switch self {
        case .awaitingBorrowerReceipt: return "loan_evidence_case_awaiting".localized
        case .expiredUnconfirmed: return "loan_evidence_case_expired".localized
        case .disputedByBorrower: return "loan_evidence_case_disputed".localized
        case .withdrawnByLender: return "loan_evidence_case_withdrawn".localized
        case .unknown: return "loan_evidence_case_unknown".localized
        }
    }
}

struct CashLoanEvidenceResolution: Decodable, Hashable {
    /// The broadcast event name, e.g. `borrow_request.cash_receipt_disputed`.
    let type: String?
    let actorUserId: Int?
    let reasonCode: String?
    /// Free text. **Only safe to render when `reasonCode` is present**: the server
    /// falls back to `cash_handover.failure_reason` when the event carries no
    /// reason of its own (`GetCashLoanAgreementEvidenceAction.php:194`), and that
    /// field holds the sweep's own English sentence
    /// (`ExpireStaleCashHandoversAction.php:72`) — server prose, which contract §1
    /// forbids showing. Read `displayableReason` rather than this.
    let reason: String?
    let at: String?

    enum CodingKeys: String, CodingKey {
        case type, reason, at
        case actorUserId = "actor_user_id"
        case reasonCode = "reason_code"
    }

    /// The reason only when it is the user's own words. An expiry has no
    /// `reason_code`, so its `reason` is the server's English timeout sentence and
    /// is withheld in favour of the app's own localized copy for that state.
    var displayableReason: String? {
        guard reasonCode != nil else { return nil }
        guard let trimmed = reason?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        // Up to 1000 characters the other party typed, and the evidence endpoint
        // does not run it through `BlockedContentPresenter` — so this is the
        // §13.8.1 class of leak, on a screen a blocked counterparty's dispute
        // lands on. `actorUserId` names the author exactly, so the mask is
        // per-person rather than per-record. `reasonCode` is a fixed wire token
        // and `localizedReasonCode` still renders it, so the reader is told a
        // dispute exists and on what grounds — only the free text is withheld.
        return BlockedContentMasking.maskAuthored(trimmed, authorId: actorUserId)
    }

    /// The app's own label for the code, so a dispute reason reads in the user's
    /// language rather than as a wire token.
    var localizedReasonCode: String? {
        guard let reasonCode else { return nil }
        if let dispute = CashHandoverDisputeReason(rawValue: reasonCode) { return dispute.title }
        if let withdraw = CashHandoverWithdrawReason(rawValue: reasonCode) { return withdraw.title }
        return nil
    }
}

/// One party's signed statement. Only the lender's exists until the borrower
/// confirms receipt; then both do. The server re-verifies both hashes on read,
/// so a mismatch arrives as `cash_loan.agreements_integrity_failed` rather than
/// as quietly truncated evidence.
struct CashLoanAgreement: Decodable, Hashable, Identifiable {
    let role: String
    let participantUserId: Int?
    let version: String?
    let documentHash: String?
    let documentPayload: CashLoanAcceptanceDocument?
    let acceptedAt: String?
    let locale: String?

    var id: String { "\(role)-\(participantUserId ?? 0)" }

    var isLender: Bool { role == "lender" }

    enum CodingKeys: String, CodingKey {
        case role, version, locale
        case participantUserId = "participant_user_id"
        case documentHash = "document_hash"
        case documentPayload = "document_payload"
        case acceptedAt = "accepted_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        role = try container.decodeIfPresent(String.self, forKey: .role) ?? ""
        participantUserId = try container.decodeIfPresent(Int.self, forKey: .participantUserId)
        version = try container.decodeIfPresent(String.self, forKey: .version)
        documentHash = try container.decodeIfPresent(String.self, forKey: .documentHash)
        // The stored payload is the bilingual template for older rows, so a
        // decode failure here must not cost the reader the rest of the evidence.
        documentPayload = try? container.decodeIfPresent(
            CashLoanAcceptanceDocument.self,
            forKey: .documentPayload
        )
        acceptedAt = try container.decodeIfPresent(String.self, forKey: .acceptedAt)
        locale = try container.decodeIfPresent(String.self, forKey: .locale)
    }
}

/// What a lender's commit attempt means for the review token it used.
///
/// A bare success flag cannot distinguish "the write may have landed, hold the
/// token so a retry replays it" from "the server is finished with this token,
/// re-review or the sheet is stuck" — and choosing wrong either records the same
/// cash twice or dead-ends the user on a document that will never be accepted.
enum CashLoanCommitOutcome {
    case committed
    /// Retry with the same token: it reproduces the same `Idempotency-Key`, so a
    /// write that already landed replays instead of duplicating.
    case retryable
    /// The token is spent or its document no longer matches. Go back to step 1.
    case reviewSpent
}
