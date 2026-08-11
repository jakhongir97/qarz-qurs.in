
import Foundation

// MARK: - Expense

struct Expense: Codable, Identifiable, Hashable {
    let id: Int
    let scopeType: ScopeType?
    let scopeId: Int
    let creatorId: Int
    let paidByUserId: Int?
    let bundleId: Int?
    let title: String
    let note: String?
    let period: String?
    /// `content_hidden` (handoff §13.8): the server replaced this expense's
    /// authored text with the sentinel because `creator_id` is someone the reader
    /// blocked. Stamped by `BlockedContentPresenter::maskPayload`
    /// (wepay app/Domain/Moderation/Support/BlockedContentPresenter.php:54-70) on
    /// list (`ListGroupExpensesAction.php:93`), show
    /// (`ShowExpenseCoreAction.php:115-120`) and the rows nested in a bundle
    /// (`ShowExpenseBundleAction.php:107`). Absent on the create/finalize
    /// responses, so a missing key reads as "nothing hidden", not as a failure.
    let contentHidden: Bool
    let dueDate: String?
    let overdue: OverdueMetadata?
    let acceptanceDocument: ObligationAcceptanceDocument?
    /// Whether this expense's obligations are recorded as legal evidence.
    ///
    /// READ-ONLY on the client. Five group-expense responses emit it
    /// (CreateExpenseAction.php:72, FinalizeExpenseAction.php:120,
    /// ShowExpenseCoreAction.php:73, ListGroupExpensesAction.php:75,
    /// CloseExpenseController.php:44) and group scope defaults it to true
    /// (config/obligations.php:25). It is deliberately never offered as a create
    /// toggle: CreateExpenseController.php:156 validates it as
    /// `['sometimes','accepted']` while legalization is required, so sending
    /// `false` is a 422 rather than an opt-out.
    let legalizationRequested: Bool?
    let currencyCode: String?
    /// Optional (handoff §19.1): an unknown status must cost the status pill,
    /// not the expense row or the detail screen — and must never masquerade as
    /// "draft", a state the user acts on. Absent still defaults to `.draft`.
    let status: ExpenseStatus?
    /// Optional for the same reason; unknown costs the split-type caption only.
    /// Absent still defaults to `.equal`.
    let splitType: SplitType?
    let plannedAmount: Int
    let totalPaid: Int
    let remainingAmount: Int?
    /// The share a participant REJECTED, and who is carrying it (handoff §0.0.5).
    ///
    /// A rejected share is not redistributed — raising what the other
    /// participants already signed for would invalidate their acceptance — so it
    /// falls on whoever paid. Until these two arrived nothing said so, and the
    /// payer was quietly further out of pocket than the screen showed.
    ///
    /// SHOW-only: both stay nil on list rows.
    let rejectedAmount: Int?
    let absorbedByUserId: Int?
    let finalizedAt: String?
    let settledAt: String?
    let createdAt: String?
    let participants: [ExpenseParticipant]?
    let obligations: [ObligationSnapshot]?
    /// `masked_fields[]` (handoff §13.8). Nil when the server states none.
    let maskedFields: Set<String>?

    var groupId: Int { scopeId }

    enum CodingKeys: String, CodingKey {
        case id, title, note, period, status, participants, obligations, overdue
        case contentHidden = "content_hidden"
        case maskedFields = "masked_fields"
        case rejectedAmount = "rejected_amount"
        case absorbedByUserId = "absorbed_by_user_id"
        case dueDate = "due_date"
        case acceptanceDocument = "acceptance_document"
        case legalizationRequested = "legalization_requested"
        case shares
        case participantIds = "participant_ids"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case groupId = "group_id"
        case creatorId = "creator_id"
        case paidByUserId = "paid_by_user_id"
        case bundleId = "bundle_id"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case plannedAmount = "planned_amount"
        case totalPaid = "total_paid"
        case remainingAmount = "remaining_amount"
        case finalizedAt = "finalized_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        // Lenient: a scope type this build does not know must cost the field,
        // not the whole row (handoff §19.1).
        scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
            ?? container.decodeIfPresent(Int.self, forKey: .groupId)
            ?? 0
        creatorId = try container.decodeIfPresent(Int.self, forKey: .creatorId) ?? 0
        paidByUserId = try container.decodeIfPresent(Int.self, forKey: .paidByUserId)
        bundleId = try container.decodeIfPresent(Int.self, forKey: .bundleId)
        // `masked_fields` names exactly which keys the server replaced (§13.8);
        // `content_hidden` is derived from it when present — true iff something
        // really was replaced — and read off the payload otherwise.
        let maskedKeys = BlockedContentMasking.maskedFields(
            try? container.decodeIfPresent([String].self, forKey: .maskedFields)
        )
        maskedFields = maskedKeys
        // Bound to a local before `serverMasked` closes over it: a nested function
        // inside `init` may not touch `self` until every stored property is
        // assigned, and this one runs while `title` and its two siblings are
        // still being decoded.
        let hidden = maskedKeys.map { !$0.isEmpty }
            ?? Self.decodeFlag(from: container, forKey: .contentHidden)
            ?? false
        contentHidden = hidden
        func serverMasked(_ key: String) -> Bool {
            BlockedContentMasking.isFieldMasked(key, maskedFields: maskedKeys, serverFlagged: hidden)
        }
        // Every word on an expense is the creator's: `creator_id` is the only
        // author id the server ever masks these three against
        // (ListGroupExpensesAction.php:93, ShowExpenseCoreAction.php:118).
        // `paid_by_user_id` is deliberately NOT consulted — the person who
        // fronted the money did not necessarily type the title, and masking on
        // their block would hide a third party's words.
        //
        // `period` joined the server-masked set in §0.0.5 — it is user-authored
        // free text screened by the same rule and was rendering verbatim — but
        // §13.8.1 leak (c) still lists it as unmasked on list and show, so the
        // client's own blocked-id set stays the thing standing in front of it.
        let author = creatorId > 0 ? creatorId : nil
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        title = rawTitle.isEmpty
            ? rawTitle
            : (
                BlockedContentMasking.maskAuthored(
                    rawTitle,
                    authorId: author,
                    serverFlagged: serverMasked("title")
                ) ?? rawTitle
            )
        note = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .note),
            authorId: author,
            serverFlagged: serverMasked("note")
        )
        period = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .period),
            authorId: author,
            serverFlagged: serverMasked("period")
        )
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        overdue = try container.decodeIfPresent(OverdueMetadata.self, forKey: .overdue)
        // The expense's own `content_hidden` reaches the nested document, which the
        // server leaves unmasked because its `content_hash` covers that exact text
        // (handoff §13.8.1). Without this a block made by the OTHER party — which
        // the viewer's blocked-id set cannot see — would mask the row and still
        // print the same words on the acceptance sheet.
        acceptanceDocument = try ObligationAcceptanceDocument.EnclosingMask.withContentHidden(contentHidden) {
            try container.decodeIfPresent(ObligationAcceptanceDocument.self, forKey: .acceptanceDocument)
        }
        legalizationRequested = Self.decodeFlag(from: container, forKey: .legalizationRequested)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        // Lenient enum reads (handoff §19.1): an unknown wire value costs the
        // field, never the row — the `absentDefault` covers only a MISSING key,
        // so an unknown status stays nil instead of masquerading as `.draft`.
        status = container.decodeLenientEnum(ExpenseStatus.self, forKey: .status, absentDefault: .draft)
        splitType = container.decodeLenientEnum(SplitType.self, forKey: .splitType, absentDefault: .equal)
        plannedAmount = try container.decodeMinorUnitsIfPresent(forKey: .plannedAmount) ?? 0
        totalPaid = try container.decodeMinorUnitsIfPresent(forKey: .totalPaid) ?? 0
        remainingAmount = try container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)
        rejectedAmount = try container.decodeMinorUnitsIfPresent(forKey: .rejectedAmount)
        absorbedByUserId = try container.decodeIfPresent(Int.self, forKey: .absorbedByUserId)
        finalizedAt = try container.decodeIfPresent(String.self, forKey: .finalizedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        participants = Self.decodeParticipants(from: container)
        obligations = Self.decodeObligations(from: container)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encode(creatorId, forKey: .creatorId)
        try container.encodeIfPresent(paidByUserId, forKey: .paidByUserId)
        try container.encodeIfPresent(bundleId, forKey: .bundleId)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(note, forKey: .note)
        try container.encodeIfPresent(period, forKey: .period)
        // Round-tripped so a cached expense reloads knowing its text was
        // withheld. The three fields above are already the masked values by the
        // time they get here — re-decoding them re-masks idempotently, and the
        // authoritative copy is the next fetch, not the cache.
        try container.encode(contentHidden, forKey: .contentHidden)
        try container.encodeIfPresent(maskedFields.map { Array($0).sorted() }, forKey: .maskedFields)
        try container.encodeIfPresent(dueDate, forKey: .dueDate)
        try container.encodeIfPresent(overdue, forKey: .overdue)
        try container.encodeIfPresent(acceptanceDocument, forKey: .acceptanceDocument)
        // Round-trip only. No request body is ever built from an encoded
        // `Expense` — create goes through the dedicated request structs in
        // ExpenseDomainSupport.swift — so this can never become the
        // `legalization_requested: false` that CreateExpenseController.php:156
        // rejects with 422.
        try container.encodeIfPresent(legalizationRequested, forKey: .legalizationRequested)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        // `encodeIfPresent`: a nil here means the wire value was one this build
        // does not know, and inventing a value for it would forge a state.
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(splitType, forKey: .splitType)
        try container.encodeMinorUnits(plannedAmount, forKey: .plannedAmount)
        try container.encodeMinorUnits(totalPaid, forKey: .totalPaid)
        try container.encodeMinorUnitsIfPresent(remainingAmount, forKey: .remainingAmount)
        try container.encodeMinorUnitsIfPresent(rejectedAmount, forKey: .rejectedAmount)
        try container.encodeIfPresent(absorbedByUserId, forKey: .absorbedByUserId)
        try container.encodeIfPresent(finalizedAt, forKey: .finalizedAt)
        try container.encodeIfPresent(settledAt, forKey: .settledAt)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(participants, forKey: .participants)
        try container.encodeIfPresent(obligations, forKey: .obligations)
    }

    /// `obligations` arrives in two different shapes under the same key, so this
    /// is lenient like every neighbouring field instead of throwing.
    ///
    /// GET expense show sends a plain array of rows
    /// (app/Domain/Expenses/Actions/Core/ShowExpenseCoreAction.php:95-104). The
    /// group finalize endpoint sends the obligation-materializer's whole WRAPPER
    /// object instead: FinalizeExpenseAction.php:104 assigns
    /// `$obligationsPayload = $obligationsResult` — that is
    /// `{expense_id, scope_type, scope_id, creditor_id, status, created_count,
    /// obligations: [...]}` (CreateObligationsFromExpenseAction.php:287-295) —
    /// and :133 returns it under `'obligations'`.
    ///
    /// A throwing `decodeIfPresent([ObligationSnapshot].self)` therefore failed
    /// with `DecodingError.typeMismatch` on the finalize of any expense whose
    /// `bundle_id` is null (FinalizeExpenseAction.php:80 — the normal, unbundled
    /// case), so the creator saw a failure over a screen the server had already
    /// advanced. Unwrapping the object costs nothing when the array shape is sent
    /// and keeps the expense decodable either way.
    private static func decodeObligations(
        from container: KeyedDecodingContainer<CodingKeys>
    ) -> [ObligationSnapshot]? {
        guard container.contains(.obligations),
              (try? container.decodeNil(forKey: .obligations)) != true else {
            return nil
        }

        if let rows = try? container.decode([ObligationSnapshot].self, forKey: .obligations) {
            return rows
        }

        if let wrapper = try? container.decode(ExpenseObligationMaterialization.self, forKey: .obligations) {
            return wrapper.obligations
        }

        return nil
    }

    /// Tolerant boolean read for flags the API states as a PHP bool but that a
    /// serializer elsewhere could render as 0/1 or "true". An unreadable flag
    /// degrades to nil instead of failing the whole expense.
    private static func decodeFlag(
        from container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> Bool? {
        if let value = try? container.decode(Bool.self, forKey: key) {
            return value
        }
        if let value = try? container.decode(Int.self, forKey: key) {
            return value != 0
        }
        if let value = try? container.decode(String.self, forKey: key) {
            switch value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes": return true
            case "0", "false", "no": return false
            default: return nil
            }
        }
        return nil
    }

    private static func decodeParticipants(
        from container: KeyedDecodingContainer<CodingKeys>
    ) -> [ExpenseParticipant]? {
        if let objectParticipants = try? container.decode([ExpenseParticipant].self, forKey: .participants) {
            return objectParticipants
        }
        if let shareParticipants = try? container.decode([ExpenseParticipant].self, forKey: .shares) {
            return shareParticipants
        }

        if let rawIds = try? container.decode([Int].self, forKey: .participants) {
            let unique = Array(Set(rawIds)).sorted()
            return unique.map { ExpenseParticipant(userId: $0, fullName: nil, shareAmount: nil) }
        }

        if let rawIds = try? container.decode([String].self, forKey: .participants) {
            let parsed = rawIds.compactMap(parseParticipantId)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let participantIds = try? container.decode([Int].self, forKey: .participantIds) {
            return participants(from: participantIds)
        }

        if let participantIds = try? container.decode([String].self, forKey: .participantIds) {
            let parsed = participantIds.compactMap(parseParticipantId)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let raw = try? container.decode(String.self, forKey: .participants) {
            let parsed = parseParticipantIds(from: raw)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let raw = try? container.decode(String.self, forKey: .participantIds) {
            let parsed = parseParticipantIds(from: raw)
            if !parsed.isEmpty {
                return participants(from: parsed)
            }
        }

        if let singleParticipantId = try? container.decode(Int.self, forKey: .participantIds) {
            return participants(from: [singleParticipantId])
        }

        if let singleParticipantRaw = try? container.decode(String.self, forKey: .participantIds),
           let singleParticipantId = parseParticipantId(singleParticipantRaw) {
            return participants(from: [singleParticipantId])
        }

        return nil
    }

    private static func participants(from userIds: [Int]) -> [ExpenseParticipant] {
        let unique = Array(Set(userIds)).sorted()
        return unique.map { ExpenseParticipant(userId: $0, fullName: nil, shareAmount: nil) }
    }

    private static func parseParticipantId(_ raw: String) -> Int? {
        Int(raw.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private static func parseParticipantIds(from raw: String) -> [Int] {
        raw
            .split(whereSeparator: { !$0.isNumber })
            .compactMap { Int($0) }
    }
}

/// The obligation-materializer result the group finalize endpoint nests under
/// `obligations` (CreateObligationsFromExpenseAction.php:287-295 → returned by
/// FinalizeExpenseAction.php:133). Only the inner rows are modelled: the wrapper's
/// other fields (`expense_id`, `scope_type`, `scope_id`, `creditor_id`, `status`,
/// `created_count`) either repeat what the expense already states or are
/// bookkeeping the client has no use for. Decode-only — nothing writes this shape
/// back out.
private struct ExpenseObligationMaterialization: Decodable {
    let obligations: [ObligationSnapshot]?

    private enum CodingKeys: String, CodingKey {
        case obligations
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligations = try container.decodeIfPresent([ObligationSnapshot].self, forKey: .obligations)
    }
}

/// Acceptance state of an expense participant.
///
/// Was its own enum, deliberately kept "distinct from the debt `ParticipantStatus`
/// enum, whose raw values differ". Those raw values no longer differ: the backend
/// collapsed both onto one `shared.participant_status` on the expense numbering
/// (handoff §0.0.11), and contract rule 15 now asks for **one decoder for debts and
/// expenses**. Keeping two would re-create exactly the drift that made `3` mean
/// *accepted* on a debt and *rejected* on an expense.
///
/// The name survives as an alias so the ~20 expense call sites keep reading in the
/// vocabulary of their own screen.
typealias ExpenseParticipantStatus = ParticipantStatus

struct ExpenseParticipant: Codable, Identifiable, Hashable {
    let userId: Int
    let fullName: String?
    let shareAmount: Int?
    let status: ExpenseParticipantStatus?

    var id: Int { userId }

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case id
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
        case name
        case shareAmount = "share_amount"
        case plannedAmount = "planned_amount"
        case status
        case user
    }

    private enum UserKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
    }

    init(from decoder: Decoder) throws {
        if let singleContainer = try? decoder.singleValueContainer() {
            if let rawInt = try? singleContainer.decode(Int.self) {
                userId = rawInt
                fullName = nil
                shareAmount = nil
                status = nil
                return
            }

            if let rawString = try? singleContainer.decode(String.self),
               let parsed = Int(rawString.trimmingCharacters(in: .whitespacesAndNewlines)) {
                userId = parsed
                fullName = nil
                shareAmount = nil
                status = nil
                return
            }
        }

        let container = try decoder.container(keyedBy: CodingKeys.self)
        let userContainer = try? container.nestedContainer(keyedBy: UserKeys.self, forKey: .user)

        let decodedUserId =
            (try? container.decode(Int.self, forKey: .userId)) ??
            (try? container.decode(Int.self, forKey: .id)) ??
            (try? userContainer?.decode(Int.self, forKey: .id)) ??
            0
        userId = decodedUserId

        let directFullName = try container.decodeIfPresent(String.self, forKey: .fullName)
        let nestedFullName = try userContainer?.decodeIfPresent(String.self, forKey: .fullName)
        let directFirstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        let directLastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        let nestedFirstName = try userContainer?.decodeIfPresent(String.self, forKey: .firstName)
        let nestedLastName = try userContainer?.decodeIfPresent(String.self, forKey: .lastName)
        let plainName = try container.decodeIfPresent(String.self, forKey: .name)

        // Masked against this participant's OWN id — a person's name is authored
        // by nobody else. No expense endpoint masks participant names server-side
        // (`ShowExpenseCoreAction.php:118` masks only `title`/`note` on the
        // expense itself), so the client's blocked-id set is the whole defence
        // for the split table, the per-person obligation rows and the
        // debtor→creditor sentence on the detail screen.
        fullName = BlockedContentMasking.maskAuthoredName(
            Self.composeFullName(
                preferredFullName: directFullName ?? nestedFullName ?? plainName,
                firstName: directFirstName ?? nestedFirstName,
                lastName: directLastName ?? nestedLastName
            ),
            authorId: decodedUserId > 0 ? decodedUserId : nil
        )
        // The live create validators and GET show both name this column
        // `share_amount`, while the integration handoff documents `planned_amount`
        // for the same number. Accept either so a rename on one side cannot
        // silently drop the per-person column: a custom split is by definition not
        // an even division, so losing it corrupts the split rather than degrading it.
        shareAmount = try container.decodeMinorUnitsIfPresent(forKey: .shareAmount)
            ?? container.decodeMinorUnitsIfPresent(forKey: .plannedAmount)
        // Lenient: an unrecognized future status value degrades to nil rather than
        // failing the whole participant/expense decode.
        status = (try? container.decodeIfPresent(ExpenseParticipantStatus.self, forKey: .status)) ?? nil
    }

    init(userId: Int, fullName: String?, shareAmount: Int?, status: ExpenseParticipantStatus? = nil) {
        self.userId = userId
        self.fullName = fullName
        self.shareAmount = shareAmount
        self.status = status
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userId, forKey: .userId)
        try container.encodeIfPresent(fullName, forKey: .fullName)
        try container.encodeMinorUnitsIfPresent(shareAmount, forKey: .shareAmount)
        try container.encodeIfPresent(status, forKey: .status)
    }

    private static func composeFullName(
        preferredFullName: String?,
        firstName: String?,
        lastName: String?
    ) -> String? {
        if let preferred = cleanName(preferredFullName) {
            return preferred
        }

        let parts = [firstName, lastName].compactMap { cleanName($0) }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " ")
    }

    private static func cleanName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

struct ExpenseListResponse: Decodable {
    let data: [Expense]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<Expense>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct ExpenseResponse: Codable {
    let data: Expense
}

struct ExpenseBundle: Codable, Identifiable, Hashable {
    let id: Int
    let groupId: Int
    let creatorId: Int
    let title: String
    let note: String?
    let status: BundleStatus
    let finalizedAt: String?
    let settledAt: String?
    let createdAt: String
    let expenses: [Expense]?
    let summary: BundleSummary?
    /// `content_hidden` for the bundle's own `title`/`note`, stamped against
    /// `creator_id` (wepay ShowExpenseBundleAction.php:81-90 and
    /// ListGroupExpenseBundlesAction.php:49-59).
    ///
    /// It says nothing about the expenses nested under `expenses`: the show
    /// action masks each of those separately against its own creator (`:91,107`),
    /// because "the bundle and each expense inside it are authored
    /// independently". Each `Expense` therefore carries its own flag.
    let contentHidden: Bool

    enum CodingKeys: String, CodingKey {
        case id, title, note, status, expenses, summary
        case contentHidden = "content_hidden"
        case groupId = "group_id"
        case creatorId = "creator_id"
        case finalizedAt = "finalized_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }

    /// Hand-written only so the bundle's own two authored strings are masked at
    /// the boundary where they enter the app; every other field decodes exactly
    /// as the synthesized initializer did. `encode(to:)` stays synthesized —
    /// nothing builds a request body from a bundle.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        groupId = try container.decode(Int.self, forKey: .groupId)
        let decodedCreatorId = try container.decode(Int.self, forKey: .creatorId)
        creatorId = decodedCreatorId
        contentHidden = (try? container.decode(Bool.self, forKey: .contentHidden)) ?? false

        let author = decodedCreatorId > 0 ? decodedCreatorId : nil
        let rawTitle = try container.decode(String.self, forKey: .title)
        title = rawTitle.isEmpty
            ? rawTitle
            : (
                BlockedContentMasking.maskAuthored(
                    rawTitle,
                    authorId: author,
                    serverFlagged: contentHidden
                ) ?? rawTitle
            )
        note = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .note),
            authorId: author,
            serverFlagged: contentHidden
        )

        status = try container.decode(BundleStatus.self, forKey: .status)
        finalizedAt = try container.decodeIfPresent(String.self, forKey: .finalizedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decode(String.self, forKey: .createdAt)
        expenses = try container.decodeIfPresent([Expense].self, forKey: .expenses)
        summary = try container.decodeIfPresent(BundleSummary.self, forKey: .summary)
    }
}

/// One currency's slice of a bundle's money.
///
/// GET bundle emits an array of these under `summary.totals_by_currency`
/// (ShowExpenseBundleAction.php:57-67, returned at :103). It is the ONLY place
/// the response states a MIXED bundle's figures: the flat `total_planned_amount`
/// and `total_paid` are `$singleCurrencyTotals[...] ?? null` (:69, :101-102), so
/// both go null the moment a second currency code is present.
struct BundleCurrencyTotal: Codable, Hashable, Identifiable {
    let currencyCode: String
    let totalPlannedAmount: Int
    let totalPaid: Int

    var id: String { currencyCode }

    enum CodingKeys: String, CodingKey {
        case currencyCode = "currency_code"
        case totalPlannedAmount = "total_planned_amount"
        case totalPaid = "total_paid"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // A row that cannot name its currency states no money at all — printing its
        // number under some other code would be a wrong money fact, so the whole
        // breakdown degrades to absent (via the caller's `try?`) instead.
        guard let code = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        ) else {
            throw DecodingError.dataCorruptedError(
                forKey: .currencyCode,
                in: container,
                debugDescription: "Bundle currency total without a currency code."
            )
        }
        currencyCode = code
        totalPlannedAmount = try container.decodeMinorUnitsIfPresent(forKey: .totalPlannedAmount) ?? 0
        totalPaid = try container.decodeMinorUnitsIfPresent(forKey: .totalPaid) ?? 0
    }
}

struct BundleSummary: Codable, Hashable {
    let expensesCount: Int
    let totalPlannedAmount: Int
    let totalPaid: Int
    let currencyCode: String?
    /// Per-currency totals; empty when the response omits them. The mixed-currency
    /// branch of bundle detail is the only reader — a single-currency bundle is
    /// already fully described by the flat totals above.
    let totalsByCurrency: [BundleCurrencyTotal]

    enum CodingKeys: String, CodingKey {
        case expensesCount = "expenses_count"
        case totalPlannedAmount = "total_planned_amount"
        case totalPaid = "total_paid"
        case currencyCode = "currency_code"
        case totalsByCurrency = "totals_by_currency"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        expensesCount = try container.decodeIfPresent(Int.self, forKey: .expensesCount) ?? 0
        // The bundle endpoint emits these as JSON null when the bundle has no expenses
        // (a fresh draft) or spans multiple currencies. decodeMinorUnitsIfPresent guards
        // decodeNil so a null total resolves to 0 instead of failing the whole response.
        totalPlannedAmount = try container.decodeMinorUnitsIfPresent(forKey: .totalPlannedAmount) ?? 0
        totalPaid = try container.decodeMinorUnitsIfPresent(forKey: .totalPaid) ?? 0
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        // Lenient like every neighbouring field: a breakdown the client cannot read
        // costs the mixed-currency figures, not the whole bundle response.
        totalsByCurrency = (try? container.decode([BundleCurrencyTotal].self, forKey: .totalsByCurrency)) ?? []
    }
}

enum BundleStatus: Int, Codable {
    case draft = 1
    case finalized = 2
    case settled = 3

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = BundleStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "DRAFT":
                self = .draft
                return
            case "ACTIVE", "FINALIZED":
                self = .finalized
                return
            case "SETTLED":
                self = .settled
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            BundleStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported expense bundle status value.")
        )
    }
    
    var title: String {
        switch self {
        case .draft: return "bundle_status_draft".localized
        case .finalized: return "status_finalized".localized
        case .settled: return "status_settled".localized
        }
    }
}

/// The two 409s the add-bundle-items endpoint raises. They are separate states
/// with separate remedies — one asks the person to detach the expense from the
/// other bundle, the other says the expense can never be bundled because
/// bundling would replace its obligations and discard recorded payments — so
/// they must not collapse into one "some expenses can't be attached" line.
enum ExpenseBundleConflict {
    case expenseAlreadyBundled
    case expenseObligationsAlreadyPaid

    /// Switches on the payload's machine `code`, per contract rule 2. This used to
    /// substring-match the server's English sentence, which meant a reworded
    /// message silently collapsed both states into the generic fallback.
    init?(error: Error) {
        guard let apiError = error as? APIError,
              case .serverError(let payload) = apiError,
              let code = payload.code else { return nil }

        switch code {
        case "expense_bundle.expense_obligations_already_paid":
            self = .expenseObligationsAlreadyPaid
        case "expense_bundle.expense_already_bundled":
            self = .expenseAlreadyBundled
        default:
            return nil
        }
    }

    var message: String {
        switch self {
        case .expenseAlreadyBundled:
            return "bundle_add_items_already_bundled_error".localized
        case .expenseObligationsAlreadyPaid:
            return "bundle_add_items_payments_recorded_error".localized
        }
    }
}

struct BundleListResponse: Codable {
    let data: [ExpenseBundle]
}

struct BundleResponse: Codable {
    let data: ExpenseBundle
}
