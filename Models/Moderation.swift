import Foundation

// MARK: - Reporting
//
// App Store Review rejected build 47 under guideline 1.2: an app whose users can
// type text another user reads must ship a way to flag that text and a way to
// block its author. `GET /reports/reasons` is the picker's only source — handoff
// §13.7 says populate from it and never hardcode, because the reason list, the
// reportable-type list, WHICH reasons demand free-text details, and the review
// SLA are all server-owned and all four appear in the same payload.

/// The seven reasons the server ships today. Kept as a *view* over the raw
/// string rather than the decoded type: a reason added server-side must still
/// render (from the server's own `label`) instead of failing the decode and
/// leaving the user with an empty picker on the one screen Apple will film.
enum ReportReason: String, Codable, Hashable, CaseIterable {
    case spam
    case harassment
    case hateSpeech = "hate_speech"
    case sexualContent = "sexual_content"
    case violence
    case fraud
    case other

    /// The in-app translation, so a Russian reader gets Russian.
    ///
    /// The server localizes `label` off `Accept-Language`, which `APIClient`
    /// already sends from the in-app switcher — but `X-Locale` recognises only
    /// `uz` and `en` (`APIClientHeaders.localeValue`), so Russian is the case
    /// where a server label can arrive in a language the reader did not choose.
    /// Known reasons therefore render locally and only unknown ones fall back to
    /// whatever the server sent.
    var localizedLabel: String {
        switch self {
        case .spam: return "report_reason_spam".localized
        case .harassment: return "report_reason_harassment".localized
        case .hateSpeech: return "report_reason_hate_speech".localized
        case .sexualContent: return "report_reason_sexual_content".localized
        case .violence: return "report_reason_violence".localized
        case .fraud: return "report_reason_fraud".localized
        case .other: return "report_reason_other".localized
        }
    }
}

/// One row of `data.reasons[]`: `{ "value": "spam", "key": "SPAM", "label": "…" }`.
struct ReportReasonOption: Decodable, Hashable, Identifiable {
    let value: String
    let key: String?
    let label: String?

    var id: String { value }

    var known: ReportReason? { ReportReason(rawValue: value) }

    /// Ours when we know the reason, the server's otherwise, and the raw value as
    /// the last resort — an unlabelled radio button is worse than a rough one.
    var displayLabel: String {
        if let known { return known.localizedLabel }
        if let label, !label.isEmpty { return label }
        return value
    }
}

/// What can be reported. `user` is the profile-level report; the rest are the
/// money records a bubble can carry.
enum ReportableType: String, Codable, Hashable {
    case debt
    case expense
    case expenseBundle = "expense_bundle"
    case borrowRequest = "borrow_request"
    case group
    case user

    /// The reportable type behind a `GET /pairs/{pair}/history` row.
    ///
    /// `data[].type` is one of `expense` · `debt` · `borrow_request` ·
    /// `obligation_consolidation` · `cash_payment_request` (handoff §6.4). The
    /// last two are nil here on purpose rather than mapped to something close:
    /// `ReportableTypeEnum` has no case for either, so a report naming one is a
    /// `422` — and neither carries a title or a note. A consolidation's only
    /// free text is the requester's title, which is reportable through the
    /// underlying debt or expense instead.
    init?(pairHistoryType: String) {
        switch pairHistoryType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "expense": self = .expense
        case "debt": self = .debt
        case "borrow_request": self = .borrowRequest
        case "expense_bundle": self = .expenseBundle
        default: return nil
        }
    }
}

/// Where the report was raised from. Defaults to `pair` server-side.
enum ReportContext: String, Codable, Hashable {
    case pair
    case group
    case profile
}

/// `GET /reports/reasons`, under `data`.
struct ReportReasonsPayload: Decodable, Hashable {
    let reasons: [ReportReasonOption]
    let reportableTypes: [ReportReasonOption]
    /// The reasons whose `details` field is mandatory — `["other"]` today. Read
    /// rather than assumed: submitting without details when the server wants
    /// them is a 422 the user cannot fix from a form that never showed the field.
    let detailsRequiredFor: [String]
    /// The same 24 hours the terms promise. Handoff §13.7: surface it in the
    /// confirmation, because the two must not disagree.
    let reviewSLAHours: Int?

    private enum CodingKeys: String, CodingKey {
        case reasons
        case reportableTypes = "reportable_types"
        case detailsRequiredFor = "details_required_for"
        case reviewSLAHours = "review_sla_hours"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        reasons = (try? container.decodeIfPresent([ReportReasonOption].self, forKey: .reasons)) ?? []
        reportableTypes = (try? container.decodeIfPresent([ReportReasonOption].self, forKey: .reportableTypes)) ?? []
        detailsRequiredFor = (try? container.decodeIfPresent([String].self, forKey: .detailsRequiredFor)) ?? []
        reviewSLAHours = try? container.decodeIfPresent(Int.self, forKey: .reviewSLAHours)
    }

    init(
        reasons: [ReportReasonOption],
        reportableTypes: [ReportReasonOption] = [],
        detailsRequiredFor: [String] = ["other"],
        reviewSLAHours: Int? = 24
    ) {
        self.reasons = reasons
        self.reportableTypes = reportableTypes
        self.detailsRequiredFor = detailsRequiredFor
        self.reviewSLAHours = reviewSLAHours
    }

    func requiresDetails(for reason: String) -> Bool {
        detailsRequiredFor.contains(reason)
    }

    /// The picker the sheet renders when `/reports/reasons` cannot be reached.
    ///
    /// A Report button that opens an empty sheet is the failure mode that got
    /// build 40 rejected in spirit — the control exists but does nothing. The
    /// seven reasons are a compile-time mirror of the server enum (§15.2), and
    /// the submit still goes to the server, which remains the authority on what
    /// it accepts.
    static var offlineFallback: ReportReasonsPayload {
        ReportReasonsPayload(
            reasons: ReportReason.allCases.map {
                ReportReasonOption(value: $0.rawValue, key: nil, label: nil)
            }
        )
    }
}

/// `POST /reports` → 201, under `data`.
struct ContentReportReceipt: Decodable, Hashable {
    let id: Int?
    let status: String?
    let statusLabel: String?
    let reason: String?
    let reportableType: String?
    let reportableId: Int?
    let createdAt: String?
    let reviewSLAHours: Int?

    private enum CodingKeys: String, CodingKey {
        case id, status, reason
        case statusLabel = "status_label"
        case reportableType = "reportable_type"
        case reportableId = "reportable_id"
        case createdAt = "created_at"
        case reviewSLAHours = "review_sla_hours"
    }
}

// MARK: - Blocking

/// What blocking actually does, as the server describes it.
///
/// Handoff §13.8: render the confirmation dialog from these rather than from
/// copy we invent, and `changesBalances` is the promise that matters — blocking
/// someone you owe money to does not erase the debt. Every flag is optional so a
/// server that stops sending one degrades to "do not claim it", not to `false`.
struct UserBlockEffects: Decodable, Hashable {
    let hidesAuthoredText: Bool?
    let hidesConversation: Bool?
    let preventsNewObligations: Bool?
    let changesBalances: Bool?

    private enum CodingKeys: String, CodingKey {
        case hidesAuthoredText = "hides_authored_text"
        case hidesConversation = "hides_conversation"
        case preventsNewObligations = "prevents_new_obligations"
        case changesBalances = "changes_balances"
    }
}

/// A row of `GET /me/blocks`, and the response to `POST /me/blocks`.
struct UserBlock: Decodable, Hashable, Identifiable {
    let userId: Int
    let reason: String?
    let blockedAt: String?
    let effects: UserBlockEffects?
    /// Present on some list rows; absent on the create response. This is the one
    /// place a blocked user's name is *wanted* — an unblock list of anonymous
    /// rows is unusable — so it is decoded here and masked nowhere.
    let fullName: String?

    var id: Int { userId }

    private enum CodingKeys: String, CodingKey {
        case reason, effects
        case userId = "user_id"
        case blockedAt = "blocked_at"
        case fullName = "full_name"
        case user
    }

    private enum NestedUserKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case displayName = "display_name"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        // `user_id` at the row's top level is the documented shape; a nested
        // `user` object is decoded too so a list endpoint that embeds the user
        // (the shape `GET /contacts` uses) does not land as an unusable row with
        // no id to unblock.
        let nested = try? container.nestedContainer(keyedBy: NestedUserKeys.self, forKey: .user)

        if let direct = try? container.decodeIfPresent(Int.self, forKey: .userId) {
            userId = direct
        } else if let nestedId = try? nested?.decodeIfPresent(Int.self, forKey: .id) {
            userId = nestedId
        } else {
            throw DecodingError.keyNotFound(
                CodingKeys.userId,
                DecodingError.Context(
                    codingPath: container.codingPath,
                    debugDescription: "A block with no user id cannot be unblocked."
                )
            )
        }

        reason = (try? container.decodeIfPresent(String.self, forKey: .reason)) ?? nil
        blockedAt = (try? container.decodeIfPresent(String.self, forKey: .blockedAt)) ?? nil
        effects = (try? container.decodeIfPresent(UserBlockEffects.self, forKey: .effects)) ?? nil

        let topLevelName = try? container.decodeIfPresent(String.self, forKey: .fullName)
        let nestedName = try? nested?.decodeIfPresent(String.self, forKey: .fullName)
        let nestedDisplay = try? nested?.decodeIfPresent(String.self, forKey: .displayName)
        fullName = [topLevelName, nestedDisplay, nestedName]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
    }

    init(
        userId: Int,
        reason: String? = nil,
        blockedAt: String? = nil,
        effects: UserBlockEffects? = nil,
        fullName: String? = nil
    ) {
        self.userId = userId
        self.reason = reason
        self.blockedAt = blockedAt
        self.effects = effects
        self.fullName = fullName
    }

    var resolvedDisplayName: String {
        if let fullName, !fullName.isEmpty { return fullName }
        return String(format: "user_number_fallback".localized, userId)
    }
}

// MARK: - The masking sentinel

/// The server replaces a blocked author's `title` / `note` with
/// `"[content_hidden_blocked]"` and sets `content_hidden: true` beside it
/// (handoff §13.8). Contract rule 13 is that this literal must never reach a
/// label — it is a wire sentinel for clients that predate the flag, not copy.
///
/// It is also, deliberately, not the only thing the client checks. Four
/// surfaces still return a blocked user's text unmasked (§13.8.1), one of them
/// leaking the *name*, so `BlockedContentMasking` masks from the local blocked-id
/// set as well and treats the sentinel as a second, weaker signal.
enum BlockedContentMasking {
    static let sentinel = "[content_hidden_blocked]"

    /// The viewer's blocked ids, readable from any thread.
    ///
    /// `ModerationStore` is the owner and is `@MainActor`; this is its mirror,
    /// and it exists because masking runs inside `Decodable` initialisers, which
    /// run off the main actor. Masking has to run there rather than at the point
    /// of render: a survey of the app counted roughly a hundred places where a
    /// user-authored string reaches a `Text`, spread across chat, home, activity,
    /// payments, groups and every detail screen. Masking at the boundary where
    /// the text ENTERS the app is one edit per model and cannot be forgotten by
    /// the next screen somebody writes; masking at the point of display is a
    /// hundred edits and a permanent invitation to miss one.
    enum Registry {
        private static let lock = NSLock()
        nonisolated(unsafe) private static var ids: Set<Int> = []

        static func replace(with newIds: Set<Int>) {
            lock.lock()
            defer { lock.unlock() }
            ids = newIds
        }

        static func contains(_ userId: Int?) -> Bool {
            guard let userId else { return false }
            lock.lock()
            defer { lock.unlock() }
            return ids.contains(userId)
        }

        static var snapshot: Set<Int> {
            lock.lock()
            defer { lock.unlock() }
            return ids
        }
    }

    /// Whether text authored by `userId` must be withheld from this viewer.
    static func isAuthorBlocked(_ userId: Int?) -> Bool {
        Registry.contains(userId)
    }

    /// The decode-time entry point: mask a field the given user authored.
    ///
    /// `serverFlagged` is `content_hidden` off the same payload. Either signal
    /// alone is enough — the server covers the surfaces it masks, and the local
    /// set covers the four it does not (handoff §13.8.1).
    static func maskAuthored(
        _ value: String?,
        authorId: Int?,
        serverFlagged: Bool = false
    ) -> String? {
        mask(value, isAuthorBlocked: isAuthorBlocked(authorId), serverFlagged: serverFlagged)
    }

    /// The same decision for a person's name.
    static func maskAuthoredName(
        _ value: String?,
        authorId: Int?,
        serverFlagged: Bool = false
    ) -> String? {
        maskName(value, isAuthorBlocked: isAuthorBlocked(authorId), serverFlagged: serverFlagged)
    }

    /// Whether a string the server sent is the sentinel. Trimmed, because the
    /// sentinel arrives inside fields that elsewhere carry padded user text.
    static func isSentinel(_ value: String?) -> Bool {
        guard let value else { return false }
        return value.trimmingCharacters(in: .whitespacesAndNewlines) == sentinel
    }

    /// What a hidden field renders as.
    static var placeholder: String { "content_hidden_blocked".localized }

    /// The name of someone the viewer has blocked. Distinct from `placeholder`
    /// so a row still reads as a person rather than as a redacted note.
    static var blockedPersonPlaceholder: String { "blocked_user_name_placeholder".localized }

    /// The single decision every render site funnels through.
    ///
    /// - `isAuthorBlocked` comes from the client's own blocked-id set, which is
    ///   what covers the §13.8.1 leaks and what makes suppression instant on tap
    ///   instead of one refetch later.
    /// - `serverFlagged` is `content_hidden` / `is_blocked` off the payload.
    static func mask(
        _ value: String?,
        isAuthorBlocked: Bool,
        serverFlagged: Bool = false
    ) -> String? {
        guard let value else { return nil }
        if isAuthorBlocked || serverFlagged || isSentinel(value) {
            return placeholder
        }
        return value
    }

    /// Same decision for a person's name.
    static func maskName(
        _ value: String?,
        isAuthorBlocked: Bool,
        serverFlagged: Bool = false
    ) -> String? {
        guard let value else { return nil }
        if isAuthorBlocked || serverFlagged || isSentinel(value) {
            return blockedPersonPlaceholder
        }
        return value
    }
}
