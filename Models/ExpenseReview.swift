import Foundation

// MARK: - The expense pre-contract review (handoff §0.0.2b)

/// The terms the creator signs *before* the expense exists.
///
/// Until this endpoint, an expense was written first and shown second: the
/// creator posted a split and only saw what they had committed to once the
/// record was already in the timeline. `POST …/expenses/review` inverts that the
/// way cash loans already worked (§11.4) — it persists nothing but a 15-minute
/// token and a hashed document, and the create call then quotes the token back.
///
/// **On create the review wins.** The body still has to be a valid create body,
/// but when `review_token` is present the expense is built from the *reviewed*
/// terms and the body's own terms are ignored. That is the whole reason the
/// signature is worth anything: without it a client could be shown one split,
/// sign it, and post a different one.
struct ExpenseReviewResponse: Decodable {
    struct Payload: Decodable {
        let reviewToken: String
        let reviewExpiresAt: String?
        let normalizedTerms: ExpenseReviewTerms?
        let acceptanceDocument: ExpenseReviewAcceptanceDocument?

        enum CodingKeys: String, CodingKey {
            case reviewToken = "review_token"
            case reviewExpiresAt = "review_expires_at"
            case normalizedTerms = "normalized_terms"
            case acceptanceDocument = "acceptance_document"
        }
    }

    let data: Payload

    /// The token lives 15 minutes. After that the create is refused with
    /// `409 expense.review_expired` and the terms must be reviewed again — so the
    /// remaining time is shown rather than discovered by tapping.
    var expiresAt: Date? { DateParser.parse(data.reviewExpiresAt) }
}

/// What the server made of the numbers the form sent.
///
/// Worth rendering rather than trusting the local draft, because the two can
/// legitimately differ: create appends `paid_by_user_id` to `participants` when
/// it was not listed, so "300 000 with two friends" is 100 000 each and not
/// 150 000. Before this endpoint that only became visible after the record
/// existed.
struct ExpenseReviewTerms: Decodable, Hashable {
    let plannedAmountMinor: Int
    let currencyCode: String?
    let splitType: SplitType?
    let paidByUserId: Int?
    let dueDate: String?
    let title: String?
    let note: String?
    let period: String?
    let participants: [ExpenseReviewParticipant]

    enum CodingKeys: String, CodingKey {
        case title, note, period, participants
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case paidByUserId = "paid_by_user_id"
        case dueDate = "due_date"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        plannedAmountMinor = try container.decodeMinorUnitsIfPresent(forKey: .plannedAmount) ?? 0
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        // Lenient (contract rule 1 / §19.1): an unknown split type must cost the
        // caption, never the terms sheet the user is about to sign.
        splitType = container.decodeLenientEnum(SplitType.self, forKey: .splitType, absentDefault: .equal)
        paidByUserId = try container.decodeIfPresent(Int.self, forKey: .paidByUserId)
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        // These three are the creator's own words — the creator being whoever is
        // looking at this sheet, since only they can mint a review token — so
        // there is nobody here whose text could be withheld. The server refuses
        // a self-block outright (`422 moderation.block_self`).
        title = try container.decodeIfPresent(String.self, forKey: .title)
        note = try container.decodeIfPresent(String.self, forKey: .note)
        period = try container.decodeIfPresent(String.self, forKey: .period)
        participants = try container.decodeIfPresent([ExpenseReviewParticipant].self, forKey: .participants) ?? []
    }
}

/// One row of the split, as the server computed it.
struct ExpenseReviewParticipant: Decodable, Hashable, Identifiable {
    let userId: Int
    let fullName: String?
    let shareAmountMinor: Int
    let isPayer: Bool

    var id: Int { userId }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
        case shareAmount = "share_amount"
        case shareAmountMinor = "share_amount_minor"
        case isPayer = "is_payer"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        userId = try container.decodeIfPresent(Int.self, forKey: .userId) ?? 0
        // Masked against the participant's own id, not against a server flag:
        // this payload carries no `content_hidden`, and a create body naming a
        // blocked user is refused with `422 moderation.user_blocked` — so on the
        // one path where a blocked row could still arrive (a block landing
        // between two review calls) the local set is the only thing in front of
        // the name. Handoff §13.8.1 is the standing instruction to mask
        // defensively rather than wait for the server.
        fullName = BlockedContentMasking.maskAuthoredName(
            try container.decodeIfPresent(String.self, forKey: .fullName),
            authorId: try? container.decodeIfPresent(Int.self, forKey: .userId)
        )
        // `share_amount` is the decimal string; `share_amount_minor` the integer
        // beside it. The string is authoritative — it is what the hash covers —
        // and the minor field is only a fallback for a payload that omits it.
        shareAmountMinor = try container.decodeMinorUnitsIfPresent(forKey: .shareAmount)
            ?? container.decodeIfPresent(Int.self, forKey: .shareAmountMinor)
            ?? 0
        isPayer = try container.decodeIfPresent(Bool.self, forKey: .isPayer) ?? false
    }

    /// What to print when the server sent no name, or the local block set
    /// withheld the one it sent.
    func displayName(fallbackFormat: String) -> String {
        guard let fullName, !fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return String(format: fallbackFormat, userId)
        }
        return fullName
    }
}

/// The document the creator signs, rendered verbatim.
///
/// Separate from `ObligationAcceptanceDocument` because it is a different
/// document with a different job: that one is shown to a *participant* at accept
/// time and describes one obligation, this one is shown to the *creator* before
/// anything is written and describes the whole split. It is also the only
/// acceptance document in the app that carries a participant table.
///
/// Nothing here is localized by the client. The server collapsed the document
/// onto one language before hashing it (`display_locale`), so `content_hash`
/// identifies the exact bytes that were on screen — reword, reorder or translate
/// any of it and the signature stops describing what was signed.
struct ExpenseReviewAcceptanceDocument: Decodable, Hashable {
    /// `summary` is the free text the creator typed, plus the payer's name.
    ///
    /// ⚠️ `ExpenseReviewAcceptanceDocument.title` is the DOCUMENT title
    /// ("Xarajatni tasdiqlash"). The expense title the user typed is
    /// `summary.title`. The trap is easy to fall into on a screen that shows
    /// both, which is why they are not siblings here.
    struct Summary: Decodable, Hashable {
        let title: String?
        let note: String?
        let period: String?
        let payerName: String?

        enum CodingKeys: String, CodingKey {
            case title, note, period
            case payerName = "payer_name"
        }
    }

    let contentHash: String
    let documentType: String?
    let version: String?
    let reviewToken: String?
    let scopeType: ScopeType?
    let scopeId: Int?
    let creatorId: Int?
    let paidByUserId: Int?
    let plannedAmountMinor: Int
    let currencyCode: String?
    let splitType: SplitType?
    let dueDate: String?
    /// Signed along with the rest, because a bundled expense settles through the
    /// bundle's netted obligations instead of its own. When it is non-nil the
    /// terms screen has to say so — the server prose does not mention bundling,
    /// so that one line is the client's to write.
    let bundleId: Int?
    let participants: [ExpenseReviewParticipant]
    let summary: Summary?
    /// The ONE language this document was collapsed onto before it was hashed.
    /// `X-Locale` on the *create* call does not affect the check — the hash was
    /// fixed at review time — but it is pinned anyway so the evidence row names
    /// the words that were actually read.
    let displayLocale: String?
    let title: String?
    let acceptanceText: String?
    let checkboxLabel: String?
    let legalNote: String?

    enum CodingKeys: String, CodingKey {
        case title, summary, participants, version
        case contentHash = "content_hash"
        case documentType = "document_type"
        case reviewToken = "review_token"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case creatorId = "creator_id"
        case paidByUserId = "paid_by_user_id"
        case plannedAmount = "planned_amount"
        case plannedAmountMinor = "planned_amount_minor"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case dueDate = "due_date"
        case bundleId = "bundle_id"
        case displayLocale = "display_locale"
        case acceptanceText = "acceptance_text"
        case checkboxLabel = "checkbox_label"
        case legalNote = "legal_note"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Non-optional, alone among these: a document with no hash is nothing to
        // sign, and a create built on one would be refused with
        // `409 expense.review_document_hash_mismatch` after the user had already
        // agreed to it.
        contentHash = try container.decode(String.self, forKey: .contentHash)
        documentType = try container.decodeIfPresent(String.self, forKey: .documentType)
        // Decoded but deliberately never branched on. The handoff prints a
        // version here and then says "do not pin; render whatever arrives" —
        // and the three §0.0.x subsections that mention a version disagree with
        // each other about which one is current.
        version = try container.decodeIfPresent(String.self, forKey: .version)
        reviewToken = try container.decodeIfPresent(String.self, forKey: .reviewToken)
        scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        creatorId = try container.decodeIfPresent(Int.self, forKey: .creatorId)
        paidByUserId = try container.decodeIfPresent(Int.self, forKey: .paidByUserId)
        plannedAmountMinor = try container.decodeMinorUnitsIfPresent(forKey: .plannedAmount)
            ?? container.decodeIfPresent(Int.self, forKey: .plannedAmountMinor)
            ?? 0
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        splitType = container.decodeLenientEnum(SplitType.self, forKey: .splitType, absentDefault: nil)
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        bundleId = try container.decodeIfPresent(Int.self, forKey: .bundleId)
        participants = try container.decodeIfPresent([ExpenseReviewParticipant].self, forKey: .participants) ?? []
        summary = try container.decodeIfPresent(Summary.self, forKey: .summary)
        displayLocale = try container.decodeIfPresent(String.self, forKey: .displayLocale)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        acceptanceText = try container.decodeIfPresent(String.self, forKey: .acceptanceText)
        checkboxLabel = try container.decodeIfPresent(String.self, forKey: .checkboxLabel)
        legalNote = try container.decodeIfPresent(String.self, forKey: .legalNote)
    }

    /// Whichever participant list the document actually carries.
    ///
    /// The document's own list is preferred over `normalized_terms.participants`
    /// wherever both exist: this one is inside the hash, so it is the split the
    /// signature will cover.
    func participantRows(fallback: [ExpenseReviewParticipant]) -> [ExpenseReviewParticipant] {
        participants.isEmpty ? fallback : participants
    }
}

/// The three fields a reviewed create quotes back, plus the evidence trio.
///
/// All optional on the wire: omit them and the create behaves exactly as it did
/// before this endpoint existed, so nothing already shipped changes. Sending
/// `review_token: null` is treated as absent, which is why a nil token here
/// encodes to nothing rather than to an explicit null.
struct ExpenseReviewCommitment: Hashable {
    let reviewToken: String
    let acceptedDocumentHash: String
    /// Recorded against the signature (≤12). The document's own `display_locale`,
    /// not the app's current language: the two can differ if the user switched
    /// languages after reading, and the evidence must name what was read.
    let locale: String?
    /// ≤255 / ≤50, recorded beside the signature. The participant-decision
    /// endpoints take the same three, and — unlike the three cash-loan
    /// commands — these endpoints read the BODY fields, never the headers
    /// (handoff §1.1).
    let deviceId: String?
    let appVersion: String?

    init(
        reviewToken: String,
        acceptedDocumentHash: String,
        locale: String?,
        deviceId: String? = APIClientHeaders.deviceIDValue,
        appVersion: String? = APIClientHeaders.appVersionValue
    ) {
        self.reviewToken = reviewToken
        self.acceptedDocumentHash = acceptedDocumentHash
        self.locale = locale
        self.deviceId = deviceId.map { String($0.prefix(255)) }
        self.appVersion = appVersion.map { String($0.prefix(50)) }
    }

    /// Written into the create body by the request builders. `accepted_terms` is
    /// validated with Laravel's `accepted` rule, which a JSON `true` satisfies.
    func encode(into container: inout KeyedEncodingContainer<ExpenseReviewCommitmentKey>) throws {
        try container.encode(reviewToken, forKey: .reviewToken)
        try container.encode(true, forKey: .acceptedTerms)
        try container.encode(acceptedDocumentHash, forKey: .acceptedDocumentHash)
        try container.encodeIfPresent(locale.map { String($0.prefix(12)) }, forKey: .locale)
        try container.encodeIfPresent(deviceId, forKey: .deviceId)
        try container.encodeIfPresent(appVersion, forKey: .appVersion)
    }
}

/// The keys `ExpenseReviewCommitment` writes. Shared by all four create request
/// shapes so the wire names live in exactly one place.
enum ExpenseReviewCommitmentKey: String, CodingKey {
    case locale
    case reviewToken = "review_token"
    case acceptedTerms = "accepted_terms"
    case acceptedDocumentHash = "accepted_document_hash"
    case deviceId = "device_id"
    case appVersion = "app_version"
}

/// What went wrong with a review token, expressed as what the screen should do.
///
/// The handoff prescribes a different recovery per code and two of them are
/// silent: a dead token is re-minted without telling the user anything, because
/// nothing was written and the terms have not changed.
enum ExpenseReviewRecovery: Equatable {
    /// `review_expired` / `review_already_used` / `review_not_found` — the token
    /// is dead. Re-POST `/review` with the same body and show the fresh
    /// document. Never retry create with the old token.
    case remint
    /// `expense_bundle.not_editable` — the bundle closed underneath the review.
    /// Drop `bundle_id` and review again.
    case remintWithoutBundle
    /// `review_document_hash_mismatch` / `review_integrity_failed` — a hash was
    /// sent that is not the one the server issued. A client bug, not a
    /// user-recoverable state, so it surfaces rather than silently looping.
    case surface
    /// `review_rate_limited` — more than 20 review calls in a minute.
    case throttled

    /// Nil for anything that is not a review-lifecycle refusal, so the caller
    /// falls through to its ordinary error handling.
    static func from(errorCode: String?) -> ExpenseReviewRecovery? {
        switch errorCode {
        case "expense.review_expired",
             "expense.review_already_used",
             "expense.review_not_found":
            return .remint
        case "expense_bundle.not_editable":
            return .remintWithoutBundle
        case "expense.review_document_hash_mismatch",
             "expense.review_integrity_failed":
            return .surface
        case "expense.review_rate_limited":
            return .throttled
        default:
            return nil
        }
    }
}
