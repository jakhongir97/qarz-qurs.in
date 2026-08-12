
import Foundation

// MARK: - Debt

enum DebtMode: Int, Codable, CaseIterable {
    case collectOnly = 1
    case repayExact = 2

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = DebtMode(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "COLLECT_ONLY", "COLLECTONLY", "PER_MEMBER":
                self = .collectOnly
                return
            case "REPAY_EXACT", "REPAYEXACT", "TOTAL_TARGET":
                self = .repayExact
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            DebtMode.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported debt mode value.")
        )
    }

    var title: String {
        switch self {
        case .collectOnly: return "debt_mode_collect_only".localized
        // Not `debt_mode_repay_exact`: that label read as the opposite of what the
        // mode does, in all three languages. uz "Aniq toʻlash" — "pay exactly" —
        // is the natural reading for an ordinary loan, while the mode means the
        // person COLLECTING must hand the same sum back afterwards; only the
        // caption underneath disambiguated it. The replacement names the
        // obligation the mode creates. The wire value is untouched: `DebtMode`
        // still encodes to 2 whatever the label says.
        case .repayExact: return "debt_mode_repay_exact_label".localized
        }
    }
}

/// Who owes whom, expressed **relative to the viewer**: the same pair debt
/// reads `they_owe_me` for the creditor and `i_owe_them` for the debtor, while
/// `creditorId`/`debtorId` stay absolute ids. Direction is independent of
/// `DebtMode` — the mode is the settlement rule, the direction is who is in
/// debt — so neither may ever be derived from the other.
enum DebtDirection: String, Codable, CaseIterable {
    case theyOweMe = "they_owe_me"
    case iOweThem = "i_owe_them"

    /// A direction the server invents later must not take a whole debt list
    /// down with it, so an unrecognised value resolves to nil and callers fall
    /// back to the absolute creditor id instead of a decoding failure.
    init?(wireValue: String?) {
        guard let wireValue else { return nil }
        switch normalizedEnumKey(wireValue) {
        case "THEY_OWE_ME", "THEYOWEME":
            self = .theyOweMe
        case "I_OWE_THEM", "IOWETHEM":
            self = .iOweThem
        default:
            return nil
        }
    }
}

/// §11.1's two-sided cancel (backend §9.1): one party asks, the other decides.
/// Absent on every server that predates the feature — the nullable payload
/// field IS the availability gate for rendering state.
struct DebtVoidRequest: Codable, Hashable {
    enum Status: Int, Codable, Hashable {
        case pending = 1
        case declined = 2
        case confirmed = 3
    }

    let id: Int?
    let requestedBy: Int?
    private let statusRaw: Int?
    let createdAt: String?
    /// Everyone who has already agreed. §0.0.20: "asking already counts as the
    /// requester's own yes, and a group debt needs **every** party", so on a
    /// group debt the request stays PENDING through every intermediate agreement
    /// and `requested_by` alone cannot say whether THIS reader has answered.
    /// Without it a party who confirmed was handed the Confirm/Decline card
    /// again on every refresh, for a decision they had already made.
    ///
    /// Defaults to empty rather than nil: a server that omits the key tells us
    /// nothing about who agreed, and "nobody yet" is the reading that keeps the
    /// card on screen — the safe side, since a second confirm is a no-op.
    let confirmedBy: [Int]

    var status: Status? {
        statusRaw.flatMap(Status.init(rawValue:))
    }

    enum CodingKeys: String, CodingKey {
        case id
        case requestedBy = "requested_by"
        case statusRaw = "status"
        case createdAt = "created_at"
        case confirmedBy = "confirmed_by"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try? container.decodeIfPresent(Int.self, forKey: .id)
        requestedBy = try? container.decodeIfPresent(Int.self, forKey: .requestedBy)
        statusRaw = try? container.decodeIfPresent(Int.self, forKey: .statusRaw)
        createdAt = try? container.decodeIfPresent(String.self, forKey: .createdAt)
        confirmedBy = ((try? container.decodeIfPresent([Int].self, forKey: .confirmedBy)) ?? nil) ?? []
    }

    init(id: Int?, requestedBy: Int?, status: Status?, createdAt: String? = nil, confirmedBy: [Int] = []) {
        self.id = id
        self.requestedBy = requestedBy
        self.statusRaw = status?.rawValue
        self.createdAt = createdAt
        self.confirmedBy = confirmedBy
    }
}

/// §0.0.21 / §13: an attestation line on a debt — somebody who saw the two
/// parties agree.
///
/// Not a party and not a user. A witness receives NOTHING: no SMS, no account,
/// no notification, and `phone` is never dialled by anything. It is one more
/// line of the signed text, which is why the form has to say so — a name-plus-
/// phone form that says nothing else reads exactly like an invitation.
///
/// The array lives INSIDE the hashed content, so a debt with witnesses hashes
/// differently from the same debt without: they can only be named at create and
/// are immutable once the acceptance document is signed. Nothing in this client
/// may offer to edit them afterwards.
struct DebtWitness: Codable, Hashable {
    /// Required, `max:120` server-side.
    let name: String
    /// Optional per §13, and never used to reach them.
    let phone: String?

    /// The hard ceiling from §0.0.21. Enforced on the client as well as the
    /// server because exceeding it 422s a finished form.
    static let maxCount = 2
    /// `max:120`, counted the way Laravel's `max:` counts (see `ComposerTextClamp`).
    static let nameLimit = 120

    init(name: String, phone: String? = nil) {
        self.name = name
        self.phone = phone
    }

    enum CodingKeys: String, CodingKey {
        case name, phone
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = ((try? container.decodeIfPresent(String.self, forKey: .name)) ?? nil) ?? ""
        phone = ((try? container.decodeIfPresent(String.self, forKey: .phone)) ?? nil)
    }
}

struct Debt: Codable, Identifiable, Hashable {
    let id: Int
    let scopeType: ScopeType?
    let scopeId: Int
    let creatorId: Int
    /// Viewer-relative; absent on group debts, whose shape cannot express it.
    let direction: DebtDirection?
    /// Absolute ids. These, not `creatorId`, say who is owed and who owes: on an
    /// `i_owe_them` debt the creator is the debtor.
    let creditorId: Int?
    let debtorId: Int?
    /// §11.1: the live void request, when one exists. Nullable BY CONTRACT —
    /// absence is both "no request" and "pre-deploy server", and the UI renders
    /// nothing in either case.
    let voidRequest: DebtVoidRequest?
    /// User-authored, and therefore masked at decode time against `creatorId` —
    /// see the block in `init(from:)`.
    let title: String
    let note: String?
    let period: String?
    /// At least one authored field on this debt is withheld from this viewer.
    ///
    /// Handoff §13.8: masking is per-author, not per-row, so this says
    /// *something* here is hidden — never that everything is. On a debt the two
    /// masked fields share one author, so in practice it covers `title`, `note`
    /// and `period` together.
    ///
    /// Both signals are folded in. The server's `content_hidden` is stamped
    /// `true` **and** `false` by `BlockedContentPresenter::maskPayload` (:56-70),
    /// so its absence means an older deployment rather than a clean row; and this
    /// client's own blocked-id set is what covers the surfaces handoff §13.8.1
    /// lists as still leaking — `period` among them, which is masked nowhere on
    /// the server except `/pairs/{pair}/history`.
    let contentHidden: Bool
    let dueDate: String?
    let overdue: OverdueMetadata?
    let acceptanceDocument: ObligationAcceptanceDocument?
    /// Every debt payload carries it — `ShowDebtAction.php:103`,
    /// `ListGroupDebtsAction.php:58`, `ListPairDebtsAction.php:60`,
    /// `FinalizeDebtAction.php:135` — so the legal-evidence marker has to survive
    /// the round trip here too, not only on `Expense`.
    let legalizationRequested: Bool?
    let currencyCode: String?
    /// Optional because the wire value set is the backend's to grow (handoff
    /// §19.1): a mode this build does not know must cost the reader one
    /// direction line, not the whole row — and must never render as a mode the
    /// server never claimed. Absent still defaults to `.collectOnly`.
    let mode: DebtMode?
    let splitType: SplitType?
    // `per_member_amount` and `target_amount` are deliberately absent. Neither is
    // a debt response key: `per_member_amount` exists only on the CREATE request
    // and `target_amount` belongs to the unrelated obligation-consolidation
    // proposal.
    /// Optional for the same §19.1 reason as `mode`: an unknown status (the
    /// planned DISPUTED, say) must cost the status pill, not the row or the
    /// detail screen — and must never masquerade as "draft" or "active",
    /// because the user acts on this state. Absent still defaults to `.draft`.
    let status: DebtStatus?
    /// The sum of the participant shares, present from creation (handoff §0.0.9).
    ///
    /// A draft debt used to carry no money field at all — its amount lived only
    /// in `participants[].planned_amount`, which list endpoints did not send — so
    /// a freshly created debt decoded nil, fell through every fallback and
    /// rendered as "0 soʻm" until a second call. The app compensated by summing
    /// the participants (`DebtDetailSnapshot.plannedTotalMinor`); that sum stays
    /// as the fallback for a deployment older than this key.
    ///
    /// Same decimal-string shape as `finalizedAmount`, and a different fact:
    /// this is the proposed total, that is the agreed one, and it stays `null`
    /// until finalize.
    let plannedAmount: String?
    let finalizedAmount: String?
    let finalizedAt: String?
    let settledAt: String?
    let createdAt: String?
    let participants: [DebtParticipant]?
    let obligations: [ObligationSnapshot]?
    /// `masked_fields[]` (handoff §13.8). Nil when the server states none.
    let maskedFields: Set<String>?
    /// §0.0.21: the attestation lines named at create and echoed back here. Nil
    /// on a server that predates the feature; empty on a debt created without
    /// any. Deliberately NOT masked with `title`/`note` — a witness name is not
    /// the debt author's authored content, and the server's masking list
    /// (`maskPayload(..., ['title', 'note'])`) does not include it.
    let witnesses: [DebtWitness]?

    var groupId: Int { scopeId }

    enum CodingKeys: String, CodingKey {
        case id, title, note, period, status, mode, participants, obligations, overdue, direction
        case witnesses
        case acceptanceDocument = "acceptance_document"
        case legalizationRequested = "legalization_requested"
        case contentHidden = "content_hidden"
        case maskedFields = "masked_fields"
        case dueDate = "due_date"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case groupId = "group_id"
        case creatorId = "creator_id"
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case plannedAmount = "planned_amount"
        case finalizedAmount = "finalized_amount"
        case finalizedAt = "finalized_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
        case voidRequest = "void_request"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        voidRequest = (try? container.decodeIfPresent(DebtVoidRequest.self, forKey: .voidRequest)) ?? nil
        witnesses = (try? container.decodeIfPresent([DebtWitness].self, forKey: .witnesses)) ?? nil
        // Lenient: a scope type this build does not know must cost the field,
        // not the whole row (handoff §19.1).
        scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
            ?? container.decodeIfPresent(Int.self, forKey: .groupId)
            ?? 0
        creatorId = try container.decodeIfPresent(Int.self, forKey: .creatorId) ?? 0
        direction = DebtDirection(
            wireValue: try container.decodeIfPresent(String.self, forKey: .direction)
        )
        // Optional on purpose: the old `borrower_id ?? 0` collapsed "unknown"
        // into user 0, which compares equal to nobody and read as "you owe" for
        // both parties. An absent creditor must stay absent.
        //
        // `borrower_id` is gone from every debt payload and from the create input
        // (§0.0.8) — it was a duplicate of `creditor_id` emitted in nine places,
        // under a name that read backwards to anyone new to the payload. It
        // survives on *borrow requests* (§11.8), where it means what it says.
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        // Blocked-author masking, done here rather than at the ~100 places a
        // debt title reaches a `Text`. `title` and `note` are the only two the
        // server masks — `ListPairDebtsAction.php:50-81`, `ShowDebtAction.php:92`
        // and `ListGroupDebtsAction.php:51-72` each call
        // `maskPayload(..., $debt->creator_id, ['title', 'note'])`, so the author
        // of all three fields is the debt's creator. `period` joined them
        // server-side in §0.0.5 — it is user-authored free text screened by the
        // same rule and was rendering verbatim — but §13.8.1 row 3 still lists it
        // as unmasked on list and show, so the local blocked-id set stays the
        // decider here rather than the server's word alone.
        //
        // Amounts, dates, status, currency and every id are untouched: a block
        // hides words, never money (contract rule 14).
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        let rawNote = try container.decodeIfPresent(String.self, forKey: .note)
        let rawPeriod = try container.decodeIfPresent(String.self, forKey: .period)
        // `masked_fields` names exactly which keys the server replaced (§13.8) and
        // is preferred over the row bool; `content_hidden` is derived from it —
        // true iff something really was replaced — and read off the payload only
        // when the server states no list.
        //
        // The sentinel counts as a third signal: a build that reaches a server
        // older than the `content_hidden` stamp still sees `"[content_hidden_blocked]"`
        // in the field itself and must not print it.
        let maskedKeys = BlockedContentMasking.maskedFields(
            try? container.decodeIfPresent([String].self, forKey: .maskedFields)
        )
        maskedFields = maskedKeys
        let serverHid = maskedKeys.map { !$0.isEmpty }
            ?? (Self.decodeFlag(from: container, forKey: .contentHidden) ?? false)
        let hidden = serverHid
            || BlockedContentMasking.isAuthorBlocked(creatorId)
            || BlockedContentMasking.isSentinel(rawTitle)
            || BlockedContentMasking.isSentinel(rawNote)
            || BlockedContentMasking.isSentinel(rawPeriod)
        contentHidden = hidden
        // Per key rather than per row. All three share one author on a debt, so
        // the visible result is the same today — but asking per key is what stops
        // a null-but-flagged sibling from hiding a field nobody masked, which is
        // the defect §13.8 records.
        func serverMasked(_ key: String) -> Bool {
            BlockedContentMasking.isFieldMasked(key, maskedFields: maskedKeys, serverFlagged: hidden)
        }
        // An EMPTY title is left alone, the same rule `PairHistoryItem` follows:
        // it carries no words to hide, and redacting it would replace the
        // type-word fallback the detail and chat screens draw for a titleless
        // row (`item.title.isEmpty ? fallbackTitle : item.title`) with a
        // redaction notice.
        title = rawTitle.isEmpty
            ? rawTitle
            : (
                BlockedContentMasking.maskAuthored(
                    rawTitle,
                    authorId: creatorId,
                    serverFlagged: serverMasked("title")
                ) ?? rawTitle
            )
        note = BlockedContentMasking.maskAuthored(rawNote, authorId: creatorId, serverFlagged: serverMasked("note"))
        period = BlockedContentMasking.maskAuthored(rawPeriod, authorId: creatorId, serverFlagged: serverMasked("period"))
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        overdue = try container.decodeIfPresent(OverdueMetadata.self, forKey: .overdue)
        // `hidden` travels into the nested document: the server withholds this
        // row's authored text but leaves the same words inside `acceptance_document`
        // untouched, because its `content_hash` covers them (handoff §13.8.1).
        acceptanceDocument = try ObligationAcceptanceDocument.EnclosingMask.withContentHidden(hidden) {
            try container.decodeIfPresent(ObligationAcceptanceDocument.self, forKey: .acceptanceDocument)
        }
        legalizationRequested = Self.decodeFlag(from: container, forKey: .legalizationRequested)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        // Lenient enum reads (handoff §19.1): an unknown wire value costs the
        // field, never the row — and the `absentDefault` covers only a MISSING
        // key, so an unknown mode/status stays nil instead of masquerading as
        // the default state.
        mode = container.decodeLenientEnum(DebtMode.self, forKey: .mode, absentDefault: .collectOnly)
        splitType = try? container.decodeIfPresent(SplitType.self, forKey: .splitType)
        status = container.decodeLenientEnum(DebtStatus.self, forKey: .status, absentDefault: .draft)
        plannedAmount = try container.decodeIfPresent(String.self, forKey: .plannedAmount)
        finalizedAmount = try container.decodeIfPresent(String.self, forKey: .finalizedAmount)
        finalizedAt = try container.decodeIfPresent(String.self, forKey: .finalizedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        participants = try container.decodeIfPresent([DebtParticipant].self, forKey: .participants)
        obligations = try container.decodeIfPresent([ObligationSnapshot].self, forKey: .obligations)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encode(creatorId, forKey: .creatorId)
        try container.encodeIfPresent(direction, forKey: .direction)
        try container.encodeIfPresent(creditorId, forKey: .creditorId)
        try container.encodeIfPresent(debtorId, forKey: .debtorId)
        // Never re-emit a redaction as if it were the user's own words.
        //
        // Once masked, `title`/`note`/`period` hold the LOCALIZED placeholder, so
        // encoding them verbatim would write one reader's Russian "Content
        // hidden" into a payload indistinguishable from a real title. Writing the
        // machine sentinel instead keeps the round trip honest and idempotent:
        // re-decoding it masks again, in whatever language that reader uses.
        //
        // Belt and braces rather than a live fix — nothing re-POSTs a decoded
        // `Debt`. `APIClient.swift:203` is the only encoder of a request body and
        // every debt write goes through a dedicated `Encodable` request struct;
        // the two persistence writers (`AppState.swift:887`,
        // `PayDomainSupport.swift:258`) store cash-payment rows and idempotency
        // entries, not debts.
        try container.encode(contentHidden ? BlockedContentMasking.sentinel : title, forKey: .title)
        try container.encodeIfPresent(Self.encodableAuthoredText(note, hidden: contentHidden), forKey: .note)
        try container.encodeIfPresent(Self.encodableAuthoredText(period, hidden: contentHidden), forKey: .period)
        try container.encode(contentHidden, forKey: .contentHidden)
        // Round-tripped so a re-decoded `Debt` keeps the per-key attribution
        // instead of falling back to the row bool.
        try container.encodeIfPresent(maskedFields.map { Array($0).sorted() }, forKey: .maskedFields)
        try container.encodeIfPresent(dueDate, forKey: .dueDate)
        try container.encodeIfPresent(overdue, forKey: .overdue)
        try container.encodeIfPresent(acceptanceDocument, forKey: .acceptanceDocument)
        // Round-trip only. No request body is built from an encoded `Debt` —
        // create goes through the dedicated request structs — so this can never
        // become the `legalization_requested: false` that
        // `CreateDebtRequest.php:49` (`['sometimes','accepted']`) rejects with 422.
        try container.encodeIfPresent(legalizationRequested, forKey: .legalizationRequested)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        // `encodeIfPresent`: a nil here means the wire value was one this build
        // does not know, and inventing a value for it would forge a state.
        try container.encodeIfPresent(mode, forKey: .mode)
        try container.encodeIfPresent(splitType, forKey: .splitType)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeIfPresent(plannedAmount, forKey: .plannedAmount)
        try container.encodeIfPresent(finalizedAmount, forKey: .finalizedAmount)
        try container.encodeIfPresent(finalizedAt, forKey: .finalizedAt)
        try container.encodeIfPresent(settledAt, forKey: .settledAt)
        try container.encodeIfPresent(createdAt, forKey: .createdAt)
        try container.encodeIfPresent(participants, forKey: .participants)
        try container.encodeIfPresent(obligations, forKey: .obligations)
    }

    /// The wire form of an authored field on an already-masked row: the stable
    /// machine sentinel, never the reader's localized placeholder. Nil stays nil —
    /// an absent note is not hidden content, the same rule
    /// `BlockedContentPresenter::mask` (:38-44) follows server-side.
    private static func encodableAuthoredText(_ value: String?, hidden: Bool) -> String? {
        guard let value else { return nil }
        return hidden ? BlockedContentMasking.sentinel : value
    }

    /// Tolerant boolean read, the twin of `Expense.decodeFlag`: the API states the
    /// flag as a PHP bool, but a serializer elsewhere could render it as 0/1 or
    /// "true". An unreadable flag degrades to nil instead of failing the whole debt.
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

    /// Whether `userId` is the party the money is owed **to**.
    ///
    /// This replaces the retired `borrower_id`, which despite its name always
    /// carried the creditor and so read backwards to anyone new to the payload.
    /// `creditorId` is absolute and settles it outright; `direction` is only a
    /// fallback because the server computes it *for the requesting user*, so it
    /// answers for the current session and for nobody else.
    ///
    /// Both can be `null` when there is no single answer (§7.1) — a group debt
    /// with three participants has no one debtor, and a member reading a debt
    /// between two *others* is a bystander. `false` is then the honest answer to
    /// "is this reader the creditor", and callers that need more must read
    /// `participants`.
    func isCreditor(_ userId: Int) -> Bool {
        if let creditorId { return creditorId == userId }
        if let direction { return direction == .theyOweMe }
        return false
    }
}

struct DebtParticipant: Codable, Identifiable, Hashable {
    var id: Int { userId }
    let userId: Int
    let fullName: String?
    let plannedAmount: String?
    /// Optional because handoff §18 already announces a DISPUTED participant
    /// state this build does not know (§19.1 forbids hardcoding the set). An
    /// unknown status costs this participant their status pill — it must never
    /// read as "accepted" or "pending", states the user acts on.
    let status: ParticipantStatus?

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
        case plannedAmount = "planned_amount"
        case status
    }

    /// Hand-written only so the name can be masked against **this participant's
    /// own id** — nobody else authored it.
    ///
    /// `ShowDebtAction.php:115-121` sends `participants[].full_name` straight off
    /// the user row: the row-level `maskPayload` call below it lists only
    /// `['title','note']` and is keyed to the debt's creator, so a blocked
    /// co-participant's name arrives verbatim on the one screen that lists
    /// everyone. Masking per person keeps the rest of the roster readable —
    /// blocking one member must not blank the others — and leaves `user_id`,
    /// `planned_amount` and `status` alone, because a block hides words, never
    /// money (contract rule 14).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedUserId = try container.decode(Int.self, forKey: .userId)
        userId = decodedUserId
        fullName = BlockedContentMasking.maskAuthoredName(
            try container.decodeIfPresent(String.self, forKey: .fullName),
            authorId: decodedUserId
        )
        plannedAmount = try container.decodeIfPresent(String.self, forKey: .plannedAmount)
        // Lenient: an unknown participant status (handoff §18's planned
        // DISPUTED) costs this row its pill, never the whole debt screen.
        status = try? container.decodeIfPresent(ParticipantStatus.self, forKey: .status)
    }
}

struct ObligationSnapshot: Codable, Identifiable, Hashable {
    let id: Int
    let creditorId: Int?
    let debtorId: Int?
    let fromUserId: Int?
    let toUserId: Int?
    let currencyCode: String?
    let amount: Int
    let amountPaid: Int?
    let remainingAmount: Int?
    /// Optional (handoff §19.1): an unknown obligation status must cost the
    /// status line, not the leg — and never render as "open" or "settled",
    /// which decide whether a pay button appears. Absent still reads `.open`.
    let status: ObligationStatus?
    let settledAt: String?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, amount, status
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case fromUserId = "from_user_id"
        case toUserId = "to_user_id"
        case currencyCode = "currency_code"
        case amountPaid = "amount_paid"
        case remainingAmount = "remaining_amount"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Two wire shapes carry an obligation row. GET expense/debt show keys it
        // `id` (app/Domain/Expenses/Actions/Core/ShowExpenseCoreAction.php:96),
        // while the rows the obligation materializer returns — the ones the group
        // finalize response embeds — key it `obligation_id`
        // (app/Domain/Obligations/Actions/CreateObligationsFromExpenseAction.php:260).
        // Without the alias the materializer's rows fail to decode as a group and
        // the whole list silently degrades to empty, which looks correct only for
        // as long as that list happens to be empty.
        let aliasContainer = try? decoder.container(keyedBy: ObligationSnapshotAliasKeys.self)
        if let directId = try container.decodeIfPresent(Int.self, forKey: .id) {
            id = directId
        } else if let aliasContainer,
                  let aliasId = try aliasContainer.decodeIfPresent(Int.self, forKey: .obligationId) {
            id = aliasId
        } else {
            // Neither key is present: rethrow the original `id` failure rather
            // than inventing an id that would collide across rows.
            id = try container.decode(Int.self, forKey: .id)
        }
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        fromUserId = try container.decodeIfPresent(Int.self, forKey: .fromUserId)
        toUserId = try container.decodeIfPresent(Int.self, forKey: .toUserId)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        amount = try container.decodeMinorUnits(forKey: .amount)
        amountPaid = try container.decodeMinorUnitsIfPresent(forKey: .amountPaid)
        remainingAmount = try container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)
        // Lenient (handoff §19.1): unknown costs the field, absent keeps the
        // historical `.open` default, and neither kills the row.
        status = container.decodeLenientEnum(ObligationStatus.self, forKey: .status, absentDefault: .open)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
    }
}

/// Read-only wire aliases for `ObligationSnapshot`.
///
/// They cannot live in `ObligationSnapshot.CodingKeys`: that enum also drives the
/// synthesized `encode(to:)`, and a case with no matching stored property makes
/// the Encodable synthesis fail outright ("CodingKey case does not match any
/// stored properties"). Keeping the aliases in their own key space leaves the
/// encoded shape — the one `Debt`/`Expense` write back out — byte-identical.
private enum ObligationSnapshotAliasKeys: String, CodingKey {
    case obligationId = "obligation_id"
}

/// `shared.participant_status` — the ONE answer a debt or an expense participant
/// gives (handoff §0.0.11, contract rule 15). `ExpenseParticipantStatus` is an
/// alias for this type; there is deliberately no second decoder.
///
/// **These numbers changed, and the old ones were dangerous.** A debt participant
/// used to be `1 PENDING / 2 FULFILLED / 3 ACCEPTED / 4 REJECTED` while an expense
/// participant was `1 PENDING / 2 ACCEPTED / 3 REJECTED`, so `3` meant *accepted*
/// on a debt and *rejected* on an expense — the two opposite answers to the
/// question that decides whether anybody owes anything. Both records now use the
/// expense numbering.
///
/// `FULFILLED (2)` is gone entirely (§0.0.8): the server never assigned it and its
/// one reader treated it as a synonym for ACCEPTED. `2` now *is* ACCEPTED, so
/// nothing is lost — but a build that kept the old case would read every acceptance
/// as "fulfilled" and every rejection as an acceptance.
enum ParticipantStatus: Int, Codable, Hashable {
    case pending = 1
    case accepted = 2
    case rejected = 3

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ParticipantStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "PENDING":
                self = .pending
                return
            case "ACCEPTED":
                self = .accepted
                return
            case "REJECTED":
                self = .rejected
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ParticipantStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported participant status value.")
        )
    }

    var title: String {
        switch self {
        case .pending: return "participant_status_pending".localized
        case .accepted: return "participant_status_accepted".localized
        case .rejected: return "participant_status_rejected".localized
        }
    }

    /// Whether this participant may still be shown an Accept control.
    ///
    /// A REJECTED participant can now take the rejection back (§0.0.4) — the
    /// server allows `REJECTED → ACCEPTED` and returns them an
    /// `acceptance_document` so they have a hash to echo. Only ACCEPTED is
    /// terminal, refused with `409 <debt|expense>.participant_decision_locked`,
    /// because accepting is a signature that created an obligation the other side
    /// is relying on.
    var canStillAccept: Bool {
        self != .accepted
    }
}

struct DebtListResponse: Decodable {
    let data: [Debt]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<Debt>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct DebtResponse: Codable {
    let data: Debt
}

// MARK: - Obligation

struct Obligation: Codable, Identifiable, Hashable {
    let id: Int
    /// Optional (handoff §19.1): a source type this build does not know must
    /// cost the type glyph and label, not the row — one unknown row must never
    /// take the whole activity list down, and it must not claim to be a debt.
    let sourceType: ObligationSourceType?
    let sourceId: Int
    let scopeId: Int?
    let payerId: Int?
    let recipientId: Int?
    let amount: String
    let currencyCode: String?
    /// Optional for the same reason: unknown must not read as "open", which is
    /// what decides whether the row offers a pay action.
    let status: ObligationStatus?
    let createdAt: String

    enum CodingKeys: String, CodingKey {
        case id, amount, status
        case sourceType = "source_type"
        case sourceId = "source_id"
        case scopeId = "scope_id"
        case payerId = "payer_id"
        case recipientId = "recipient_id"
        case currencyCode = "currency_code"
        case createdAt = "created_at"
    }

    /// Declared explicitly because the custom `init(from:)` below suppresses
    /// the synthesized memberwise initializer `asObligation` builds with.
    init(
        id: Int,
        sourceType: ObligationSourceType?,
        sourceId: Int,
        scopeId: Int?,
        payerId: Int?,
        recipientId: Int?,
        amount: String,
        currencyCode: String?,
        status: ObligationStatus?,
        createdAt: String
    ) {
        self.id = id
        self.sourceType = sourceType
        self.sourceId = sourceId
        self.scopeId = scopeId
        self.payerId = payerId
        self.recipientId = recipientId
        self.amount = amount
        self.currencyCode = currencyCode
        self.status = status
        self.createdAt = createdAt
    }

    /// Synthesized-equivalent except for the two enums, which decode leniently:
    /// an unknown wire value costs the field, never the row (handoff §19.1).
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decode(Int.self, forKey: .sourceId)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        payerId = try container.decodeIfPresent(Int.self, forKey: .payerId)
        recipientId = try container.decodeIfPresent(Int.self, forKey: .recipientId)
        amount = try container.decode(String.self, forKey: .amount)
        currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode)
        status = try? container.decodeIfPresent(ObligationStatus.self, forKey: .status)
        createdAt = try container.decode(String.self, forKey: .createdAt)
    }
}

enum ObligationSourceType: Int, Codable {
    case debt = 1
    case expense = 2
    case expenseBundle = 3
    case borrowRequest = 4
    case consolidation = 5

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ObligationSourceType(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "DEBT":
                self = .debt
                return
            case "EXPENSE":
                self = .expense
                return
            case "EXPENSE_BUNDLE", "BUNDLE", "EXPENSEBUNDLE":
                self = .expenseBundle
                return
            case "BORROW_REQUEST", "BORROWREQUEST":
                self = .borrowRequest
                return
            case "CONSOLIDATION", "OBLIGATION_CONSOLIDATION", "OBLIGATIONCONSOLIDATION":
                self = .consolidation
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ObligationSourceType.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported obligation source type value.")
        )
    }
    
    var title: String {
        switch self {
        case .debt: return "obligation_type_debt".localized
        case .expense: return "obligation_type_expense".localized
        case .expenseBundle: return "obligation_type_bundle".localized
        case .borrowRequest: return "menu_borrow_request".localized
        case .consolidation: return "label_consolidation".localized
        }
    }

    /// One glyph per concept, shared by Home, Activity and the money chat so the same
    /// debt / expense / combined-bill / borrow / combined-debt type never renders
    /// three different icons across surfaces (three hand-maintained switch statements
    /// had already drifted). `.fill` variants suit the app's solid icon tiles.
    var symbolName: String {
        switch self {
        case .debt: return "creditcard.fill"
        case .expense: return "bag.fill"
        case .expenseBundle: return "shippingbox.fill"
        case .borrowRequest: return "hand.raised.fill"
        case .consolidation: return "arrow.triangle.merge"
        }
    }
}

enum ObligationStatus: Int, Codable {
    case open = 1
    case settled = 2
    case closed = 3

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ObligationStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "OPEN":
                self = .open
                return
            case "SETTLED":
                self = .settled
                return
            case "CLOSED":
                self = .closed
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ObligationStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported obligation status value.")
        )
    }
    
    var title: String {
        switch self {
        case .open: return "obligation_status_open".localized
        case .settled: return "settled".localized
        case .closed: return "obligation_status_closed".localized
        }
    }
}

struct ObligationListResponse: Codable {
    let data: [Obligation]
    let total: Int?
}

struct OverdueMetadata: Codable, Hashable {
    let bucket: String?
    let dueDate: String?
    let daysOverdue: Int?
    let label: String?
    /// Decoded and deliberately unread, both of them.
    ///
    /// `OverdueBucket.php:47,54,73-74` derives each purely from `bucket`, which the
    /// overdue banner already renders, so neither carries a fact the reader cannot
    /// see. And no endpoint consumes either one: there is no "send formal notice"
    /// and no "build evidence package" route anywhere in `routes/api.php`, so a
    /// control driven off these would be a button with nothing behind it. They stay
    /// decoded only so the payload keeps round-tripping if the server ever backs
    /// them with an action.
    let formalNoticeAvailable: Bool?
    let evidencePackageRecommended: Bool?

    enum CodingKeys: String, CodingKey {
        case bucket
        case dueDate = "due_date"
        case daysOverdue = "days_overdue"
        case label
        case formalNoticeAvailable = "formal_notice_available"
        case evidencePackageRecommended = "evidence_package_recommended"
    }

    init(
        bucket: String?,
        dueDate: String?,
        daysOverdue: Int?,
        label: String? = nil,
        formalNoticeAvailable: Bool? = nil,
        evidencePackageRecommended: Bool? = nil
    ) {
        self.bucket = bucket
        self.dueDate = dueDate
        self.daysOverdue = daysOverdue
        self.label = label
        self.formalNoticeAvailable = formalNoticeAvailable
        self.evidencePackageRecommended = evidencePackageRecommended
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bucket = try container.decodeIfPresent(String.self, forKey: .bucket)
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        daysOverdue = try container.decodeIfPresent(Int.self, forKey: .daysOverdue)
        label = try container.decodeIfPresent(String.self, forKey: .label)
        formalNoticeAvailable = try container.decodeIfPresent(Bool.self, forKey: .formalNoticeAvailable)
        evidencePackageRecommended = try container.decodeIfPresent(Bool.self, forKey: .evidencePackageRecommended)
    }
}

struct ObligationAcceptanceDocument: Codable, Hashable {
    struct ExpenseDetails: Codable, Hashable {
        let creatorId: Int?
        let paidByUserId: Int?
        let plannedAmount: String?
        let splitType: Int?

        enum CodingKeys: String, CodingKey {
            case creatorId = "creator_id"
            case paidByUserId = "paid_by_user_id"
            case plannedAmount = "planned_amount"
            case splitType = "split_type"
        }
    }

    struct DebtDetails: Codable, Hashable {
        let creatorId: Int?
        let recipientId: Int?
        let mode: Int?
        let splitType: Int?

        enum CodingKeys: String, CodingKey {
            case creatorId = "creator_id"
            case recipientId = "recipient_id"
            case mode
            case splitType = "split_type"
        }
    }

    struct SourceTotal: Codable, Hashable {
        let currencyCode: String?
        let amount: String?
        let amountMinor: Int?

        enum CodingKeys: String, CodingKey {
            case amount
            case currencyCode = "currency_code"
            case amountMinor = "amount_minor"
        }
    }

    struct SourceItem: Codable, Hashable {
        let obligationId: Int?
        let sourceType: Int?
        let sourceTypeLabel: String?
        let sourceId: Int?
        /// The title and period of the obligation being folded in — both written
        /// by one of the two parties, and both listed in handoff §13.8.1 (row 4)
        /// as leaking verbatim. A source item names no author of its own, so the
        /// decision is made one level up, in `ObligationAcceptanceDocument`'s
        /// initializer; `private(set)` is what lets it be applied there without
        /// exposing a setter to the rest of the app.
        private(set) var title: String?
        private(set) var period: String?
        let dueDate: String?
        let originalAmount: String?
        let originalAmountMinor: Int?
        let remainingAmount: String?
        let remainingAmountMinor: Int?
        let originalCurrencyCode: String?
        let targetCurrencyCode: String?
        let convertedAmount: String?
        let convertedAmountMinor: Int?
        let fxRate: String?

        enum CodingKeys: String, CodingKey {
            case title, period
            case obligationId = "obligation_id"
            case sourceType = "source_type"
            case sourceTypeLabel = "source_type_label"
            case sourceId = "source_id"
            case dueDate = "due_date"
            case originalAmount = "original_amount"
            case originalAmountMinor = "original_amount_minor"
            case remainingAmount = "remaining_amount"
            case remainingAmountMinor = "remaining_amount_minor"
            case originalCurrencyCode = "original_currency_code"
            case targetCurrencyCode = "target_currency_code"
            case convertedAmount = "converted_amount"
            case convertedAmountMinor = "converted_amount_minor"
            case fxRate = "fx_rate"
        }

        /// Withholds the two authored strings, leaving every amount, currency,
        /// FX rate and date exactly as sent. `maskAuthored` still runs its own
        /// sentinel check, so a server that starts masking these later is
        /// handled by the same call.
        fileprivate func maskingSourceText(hidden: Bool) -> SourceItem {
            var copy = self
            copy.title = BlockedContentMasking.maskAuthored(title, authorId: nil, serverFlagged: hidden)
            copy.period = BlockedContentMasking.maskAuthored(period, authorId: nil, serverFlagged: hidden)
            return copy
        }
    }

    let contentHash: String
    let version: String?
    let title: String?
    let sourceType: Int?
    let sourceTypeLabel: String?
    let sourceId: Int?
    let scopeType: Int?
    let scopeId: Int?
    let participantUserId: Int?
    let creditorId: Int?
    let debtorId: Int?
    let summary: [String]?
    /// The same masked scalars `summary` is composed from, kept keyed by their
    /// wire key (`title`, `period`, `due_date`, `creditor_name`, `debtor_name`,
    /// `note`).
    ///
    /// A projection of the one masking pass in `decodeSummary`, never a second
    /// one: `summary` stays the source of truth and every value here has already
    /// been through `maskedSummaryValue(...)`, so a caller cannot reach around
    /// the block rules by reading this instead. What it adds is the *key*, which
    /// the composed "Label: value" line throws away — a document laid out as
    /// discrete rows needs to put the period in the period row rather than
    /// reprinting a sentence that already contains its own label.
    ///
    /// Nil on a payload whose `summary` arrived pre-composed as a flat list:
    /// that shape carries no keys to project, and guessing which line is the
    /// period by parsing the label back out would break the moment a locale
    /// changed its wording. Callers fall back to `summary`.
    let summaryValues: [String: String]?
    let amount: String?
    let amountMinor: Int?
    let currencyCode: String?
    let dueDate: String?
    let acceptanceText: String?
    let checkboxLabel: String?
    let legalNote: String?
    let body: String?
    let bodyFormat: String?
    let documentType: String?
    /// The ONE language this document was collapsed onto before it was hashed
    /// (handoff §0.0.7). Each language hashes differently, so this is what
    /// `content_hash` identifies — the words that were actually in front of the
    /// signer — and it is what the participant-decision POST must pin `X-Locale`
    /// to, whatever language the app has been switched to since.
    ///
    /// Optional because a server older than that deploy sends no such key; the
    /// pin then falls back to the standing header, which is the behaviour that
    /// predates it.
    let displayLocale: String?
    let expense: ExpenseDetails?
    let debt: DebtDetails?
    let pairId: Int?
    let requesterId: Int?
    let reviewerId: Int?
    let targetCurrencyCode: String?
    let targetAmount: String?
    let targetAmountMinor: Int?
    let sourceTotals: [SourceTotal]?
    let sourceItems: [SourceItem]?
    /// Whether ANY party this document names is blocked by the viewer.
    ///
    /// Derived entirely on the client: unlike a debt or a consolidation row, the
    /// document blob carries no `content_hidden` key, because
    /// `BuildObligationAcceptanceDocumentAction::withHash` hashes the payload it
    /// built and `FormatObligationConsolidationProposalAction.php:53` embeds it
    /// untouched — no `maskPayload` call ever reaches inside it.
    ///
    /// Deliberately NOT the masking decision for `summary`. It is the fallback
    /// for values the payload attributes to nobody — `source_items[]`, and any
    /// summary key this build does not know. Everything the document does
    /// attribute is masked against its own author, and the parties' legal names
    /// are not masked at all; see `summaryMasking(...)` and
    /// `maskedSummaryValue(...)`.
    let contentHidden: Bool

    enum CodingKeys: String, CodingKey {
        case version, title, summary, amount, body, expense, debt
        case contentHash = "content_hash"
        case sourceType = "source_type"
        case sourceTypeLabel = "source_type_label"
        case sourceId = "source_id"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case participantUserId = "participant_user_id"
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case amountMinor = "amount_minor"
        case currencyCode = "currency_code"
        case dueDate = "due_date"
        case acceptanceText = "acceptance_text"
        case checkboxLabel = "checkbox_label"
        case legalNote = "legal_note"
        case bodyFormat = "body_format"
        case documentType = "document_type"
        case displayLocale = "display_locale"
        case pairId = "pair_id"
        case requesterId = "requester_id"
        case reviewerId = "reviewer_id"
        case targetCurrencyCode = "target_currency_code"
        case targetAmount = "target_amount"
        case targetAmountMinor = "target_amount_minor"
        case sourceTotals = "source_totals"
        case sourceItems = "source_items"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        contentHash = try container.decode(String.self, forKey: .contentHash)
        version = try container.decodeIfPresent(String.self, forKey: .version)
        title = try container.decodeIfPresent(String.self, forKey: .title)
        sourceType = try container.decodeIfPresent(Int.self, forKey: .sourceType)
        sourceTypeLabel = try container.decodeIfPresent(String.self, forKey: .sourceTypeLabel)
        sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
        scopeType = try container.decodeIfPresent(Int.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        participantUserId = try container.decodeIfPresent(Int.self, forKey: .participantUserId)
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        amount = try container.decodeIfPresent(String.self, forKey: .amount)
        amountMinor = try container.decodeIfPresent(Int.self, forKey: .amountMinor)
        currencyCode = try container.decodeIfPresent(String.self, forKey: .currencyCode)
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        acceptanceText = try container.decodeIfPresent(String.self, forKey: .acceptanceText)
        checkboxLabel = try container.decodeIfPresent(String.self, forKey: .checkboxLabel)
        legalNote = try container.decodeIfPresent(String.self, forKey: .legalNote)
        body = try container.decodeIfPresent(String.self, forKey: .body)
        bodyFormat = try container.decodeIfPresent(String.self, forKey: .bodyFormat)
        documentType = try container.decodeIfPresent(String.self, forKey: .documentType)
        displayLocale = try container.decodeIfPresent(String.self, forKey: .displayLocale)
        expense = try container.decodeIfPresent(ExpenseDetails.self, forKey: .expense)
        debt = try container.decodeIfPresent(DebtDetails.self, forKey: .debt)
        pairId = try container.decodeIfPresent(Int.self, forKey: .pairId)
        requesterId = try container.decodeIfPresent(Int.self, forKey: .requesterId)
        reviewerId = try container.decodeIfPresent(Int.self, forKey: .reviewerId)
        targetCurrencyCode = try container.decodeIfPresent(String.self, forKey: .targetCurrencyCode)
        targetAmount = try container.decodeIfPresent(String.self, forKey: .targetAmount)
        targetAmountMinor = try container.decodeIfPresent(Int.self, forKey: .targetAmountMinor)
        sourceTotals = try container.decodeIfPresent([SourceTotal].self, forKey: .sourceTotals)

        // `hidden` is the WHOLE-DOCUMENT rule: any party this document names is
        // blocked by the viewer. It governs `source_items[]` and nothing else.
        //
        // It used to govern `summary` as well, and that was wrong in both
        // directions on the one screen where being wrong costs the most — the
        // sheet the reader is about to sign:
        //
        //   * it blanked `creditor_name` AND `debtor_name` together, so a reader
        //     who blocked their counterparty was asked to accept an obligation
        //     whose document could no longer say which side of the debt they
        //     were on;
        //   * it blanked `title` on a consolidation proposal THE READER
        //     THEMSELVES composed, the moment they blocked the reviewer.
        //
        // The payload has carried the attribution to fix that all along.
        // `BuildObligationAcceptanceDocumentAction::basePayload` (:170-176)
        // sends `creditor_id`/`debtor_id` (:161-162) beside the two names, and
        // `debt.creator_id`/`expense.creator_id` (:113, :60) beside the
        // title/note/period it copied off that row;
        // `BuildPairObligationConsolidationPreviewAction` sends `requester_id`
        // (:163) beside the title that requester typed. `summaryMasking(...)`
        // reads them; `maskedSummaryValue(...)` applies them per key.
        //
        // `hidden` survives for `source_items[]` because those values genuinely
        // name no author: the titles and periods are selected out of BOTH
        // parties' source obligations with no per-row author id
        // (`BuildPairObligationConsolidationPreviewAction.php:264-291`). Ids the
        // document might state are all consulted, and the viewer's own id among
        // them costs nothing: the server refuses a self-block
        // (`422 moderation.block_self`, handoff §13.8), so it is never in the set.
        //
        // Why masking this CLIENT-side is safe, and why the server deliberately
        // does not: `content_hash` is a SHA-256 over this exact text
        // (`BuildObligationAcceptanceDocumentAction::withHash`), so masking it
        // server-side would invalidate every signature the client echoes back —
        // handoff §13.8.1, last paragraph. The client only ever *carries* that
        // hash: `contentHash` is decoded as a field and handed straight to
        // `ParticipantDecisionRequest.acceptedObligationDocumentHash` /
        // `ConsolidationDecisionRequest.acceptedConsolidationDocumentHash`
        // (`DebtDetailView.swift:201`, `ExpenseDetailView.swift:56`,
        // `PairChatView.swift:756`, `CashLoanAcceptanceSheet.swift:173`), and the
        // app links no hashing library at all — there is no `import CryptoKit`
        // anywhere in the target. Nothing recomputes a hash over `summary`, so
        // redacting it for display cannot break an acceptance. `contentHash`
        // itself is never touched.
        // The parent's `content_hidden` is OR-ed in, not consulted as an
        // alternative: it is the only signal that survives a block made by the
        // OTHER party (see `EnclosingMask`), and the local set is the only one that
        // catches the four surfaces the server does not mask at all (§13.8.1).
        let hidden = Self.anyNamedPartyBlocked(
            partyIds: [
                creditorId,
                debtorId,
                participantUserId,
                requesterId,
                reviewerId,
                debt?.creatorId,
                debt?.recipientId,
                expense?.creatorId,
                expense?.paidByUserId,
            ]
        ) || Self.EnclosingMask.isContentHidden
        contentHidden = hidden
        let decodedSummary = Self.decodeSummary(
            from: container,
            masking: Self.summaryMasking(
                documentType: documentType,
                requesterId: requesterId,
                debt: debt,
                expense: expense,
                anyPartyBlocked: hidden
            )
        )
        summary = decodedSummary.lines
        summaryValues = decodedSummary.values
        // handoff §13.8.1 row 4: `acceptance_document.source_items[].title` is
        // one of the four surfaces the server still returns verbatim. The local
        // `hidden` rather than `self.contentHidden` because a closure may not
        // capture `self` before every stored property is assigned.
        sourceItems = try container.decodeIfPresent([SourceItem].self, forKey: .sourceItems)?
            .map { $0.maskingSourceText(hidden: hidden) }
    }

    /// True when any party this document names is blocked by the viewer.
    ///
    /// The last resort, not the default: it is the right answer only for a value
    /// the payload attributes to nobody. Anything the document DOES attribute is
    /// masked against its own author — see `summaryMasking(...)`.
    private static func anyNamedPartyBlocked(partyIds: [Int?]) -> Bool {
        partyIds.contains { BlockedContentMasking.isAuthorBlocked($0) }
    }

    /// Who wrote each authored value in `summary`, resolved once per document.
    ///
    /// Three decisions rather than one flag, because the two producers attribute
    /// different subsets of the same key set.
    private struct SummaryMasking {
        /// The party who typed `title` and `note` is blocked by the viewer.
        let authoredHidden: Bool
        /// The party who typed `period` is blocked. Separate from
        /// `authoredHidden` because only one of the two producers has a single
        /// author for it.
        let periodHidden: Bool
        /// Fallback for a value this build cannot attribute to anybody.
        let unattributedHidden: Bool

        /// The pre-attribution rule, kept for payloads that carry no author id.
        static func unattributable(_ hidden: Bool) -> SummaryMasking {
            SummaryMasking(
                authoredHidden: hidden,
                periodHidden: hidden,
                unattributedHidden: hidden
            )
        }
    }

    /// The enclosing payload's `content_hidden`, carried across the nested decode.
    ///
    /// Blocking is **symmetric** (handoff §13.8): either side's block suppresses
    /// both directions. But `GET /me/blocks` returns only the ids the VIEWER
    /// blocked, so when the counterparty is the one who blocked, the local set is
    /// empty and every client-side masking decision in this type answers "not
    /// blocked". The server covers that case by stamping `content_hidden` on the
    /// enclosing debt / expense / proposal — and then deliberately does NOT reach
    /// inside `acceptance_document`, because `content_hash` is a SHA-256 over that
    /// exact text and masking it would invalidate the signature the client echoes
    /// back (§13.8.1, last paragraph).
    ///
    /// So the one signal that catches a symmetric block sits on the parent and the
    /// text that leaks sits on the child. This carries the former to the latter.
    ///
    /// A thread dictionary rather than a lock-guarded static like
    /// `BlockedContentMasking.Registry`: that one is a snapshot every decode reads,
    /// whereas this is scoped to one nested decode, and two payloads decoding
    /// concurrently on different threads must not see each other's flag. Decoding
    /// is synchronous, so the value set before `decodeIfPresent` is still the right
    /// one when the nested initialiser reads it.
    enum EnclosingMask {
        private static let key = "QarzQurs.ObligationAcceptanceDocument.enclosingContentHidden"

        static var isContentHidden: Bool {
            Thread.current.threadDictionary[key] as? Bool ?? false
        }

        /// Runs `body` with the enclosing flag visible to any acceptance document
        /// decoded inside it. Restores the previous value rather than clearing, so
        /// a nested payload cannot un-hide the one that contains it.
        static func withContentHidden<T>(_ hidden: Bool, _ body: () throws -> T) rethrows -> T {
            let dictionary = Thread.current.threadDictionary
            let previous = dictionary[key] as? Bool
            dictionary[key] = hidden || (previous ?? false)
            defer {
                if let previous {
                    dictionary[key] = previous
                } else {
                    dictionary.removeObject(forKey: key)
                }
            }
            return try body()
        }
    }

    private static func summaryMasking(
        documentType: String?,
        requesterId: Int?,
        debt: DebtDetails?,
        expense: ExpenseDetails?,
        anyPartyBlocked: Bool
    ) -> SummaryMasking {
        // The obligation-acceptance document copies `summary.title/note/period`
        // straight off ONE debt or expense row
        // (`BuildObligationAcceptanceDocumentAction.php:171-173` ← `:106-108`
        // for a debt, `:53-55` for an expense), so all three have exactly one
        // author: that row's creator, which the same payload already carries in
        // `debt.creator_id` (`:113`) / `expense.creator_id` (`:60`).
        //
        // `document_type` (`:152`) is consulted rather than inferred, and the
        // structural test behind it covers a stored payload from before the key
        // existed — the two shapes are disjoint, only this one carries
        // `debt`/`expense`.
        if documentType != "obligation_consolidation_proposal",
           let rowCreatorId = debt?.creatorId ?? expense?.creatorId {
            // `EnclosingMask` — NOT `anyPartyBlocked`. The parent raises its flag
            // only when it withheld the row's own authored text, and on a debt or
            // an expense every authored field has one author: this creator. So it
            // is exactly this author's signal, and it is the only one that survives
            // a block made by the counterparty.
            //
            // `anyPartyBlocked` would be wrong here and was the defect this file
            // already fixed once: it is true whenever ANY named party is blocked,
            // including when the reader blocked the counterparty and the words on
            // the document are the reader's own.
            let hidden = BlockedContentMasking.isAuthorBlocked(rowCreatorId)
                || EnclosingMask.isContentHidden
            return SummaryMasking(
                authoredHidden: hidden,
                periodHidden: hidden,
                unattributedHidden: anyPartyBlocked
            )
        }

        // The consolidation proposal's `summary.title` is the requester's own
        // typed input — validated on the way in and echoed back into the
        // document (`PreviewPairObligationConsolidationController.php:37` →
        // `BuildPairObligationConsolidationPreviewAction.php:155, :168`) — and
        // the document names them as `requester_id` (`:163`). It sends no `note`
        // key at all (`:167-172`).
        //
        // `summary.period` is deliberately NOT attributed to the requester:
        // `summarizePeriod()` (`:390-420`) folds the `period` of every source
        // obligation into one string, and those rows may have been created by
        // either party, so it keeps the whole-document rule. Over-masking an
        // aggregate is the safe side; a `period` is `nullable|string|max:255`
        // free text (`CreatePairDebtController.php:52`), not a computed date.
        if let requesterId {
            // `EnclosingMask` carries the REQUESTER's signal here, not the row
            // flag: a proposal's `content_hidden` can be raised by the reviewer's
            // `rejection_reason` alone, and blanking the requester's title on that
            // basis is the same over-mask the debt branch above avoids. See what
            // `ConsolidationProposal.init` passes in.
            return SummaryMasking(
                authoredHidden: BlockedContentMasking.isAuthorBlocked(requesterId)
                    || EnclosingMask.isContentHidden,
                periodHidden: anyPartyBlocked,
                unattributedHidden: anyPartyBlocked
            )
        }

        // Neither shape: a payload older than `debt`/`expense` and
        // `requester_id`, or a document type this build predates. Nothing to
        // attribute, so fail closed on the rule that was here before.
        return .unattributable(anyPartyBlocked)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(contentHash, forKey: .contentHash)
        try container.encodeIfPresent(version, forKey: .version)
        try container.encodeIfPresent(title, forKey: .title)
        try container.encodeIfPresent(sourceType, forKey: .sourceType)
        try container.encodeIfPresent(sourceTypeLabel, forKey: .sourceTypeLabel)
        try container.encodeIfPresent(sourceId, forKey: .sourceId)
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encodeIfPresent(scopeId, forKey: .scopeId)
        try container.encodeIfPresent(participantUserId, forKey: .participantUserId)
        try container.encodeIfPresent(creditorId, forKey: .creditorId)
        try container.encodeIfPresent(debtorId, forKey: .debtorId)
        // Round-trip only, and deliberately not sentinel-restored the way
        // `Debt.encode` does it: `summary` is re-emitted as the flat `[String]`
        // list this type decodes into, which is already not the object the hash
        // was taken over, so this blob was never a re-submittable document. What
        // the client actually returns is `contentHash`, a plain string it copies
        // and never recomputes — see `init(from:)`.
        try container.encodeIfPresent(summary, forKey: .summary)
        try container.encodeIfPresent(amount, forKey: .amount)
        try container.encodeIfPresent(amountMinor, forKey: .amountMinor)
        try container.encodeIfPresent(currencyCode, forKey: .currencyCode)
        try container.encodeIfPresent(dueDate, forKey: .dueDate)
        try container.encodeIfPresent(acceptanceText, forKey: .acceptanceText)
        try container.encodeIfPresent(checkboxLabel, forKey: .checkboxLabel)
        try container.encodeIfPresent(legalNote, forKey: .legalNote)
        try container.encodeIfPresent(body, forKey: .body)
        try container.encodeIfPresent(bodyFormat, forKey: .bodyFormat)
        try container.encodeIfPresent(documentType, forKey: .documentType)
        try container.encodeIfPresent(displayLocale, forKey: .displayLocale)
        try container.encodeIfPresent(expense, forKey: .expense)
        try container.encodeIfPresent(debt, forKey: .debt)
        try container.encodeIfPresent(pairId, forKey: .pairId)
        try container.encodeIfPresent(requesterId, forKey: .requesterId)
        try container.encodeIfPresent(reviewerId, forKey: .reviewerId)
        try container.encodeIfPresent(targetCurrencyCode, forKey: .targetCurrencyCode)
        try container.encodeIfPresent(targetAmount, forKey: .targetAmount)
        try container.encodeIfPresent(targetAmountMinor, forKey: .targetAmountMinor)
        try container.encodeIfPresent(sourceTotals, forKey: .sourceTotals)
        try container.encodeIfPresent(sourceItems, forKey: .sourceItems)
    }

    // MARK: - Consent copy
    //
    // Rendered VERBATIM (contract rule 6). There used to be a block here that
    // substituted the app's own catalogue for the server's acceptance sentence,
    // checkbox label and legal note, because
    // `BuildObligationAcceptanceDocumentAction::basePayload` hardcoded all of them
    // in English and a ru/uz user would otherwise have signed English prose.
    //
    // §0.0.7 ends that: the obligation document now comes in uz/ru/en, collapsed
    // onto ONE language before it is hashed, and `content_hash` identifies which
    // words were in front of the signer. Substituting app copy over it would put
    // one set of words on screen and prove agreement to another.
    //
    // The substitution also had to go for a second reason. `displayLegalNote`
    // chose between two variants on `legalization_requested`, and §0.0.14 removed
    // that key from the hashed document — so the `let` binding would have started
    // failing silently and the footnote would have fallen through to the server's
    // sentence with no decode error, no 409 and no log.

    /// The label beside the accept checkbox.
    ///
    /// Falls back to the app's own button copy only when the server sends none —
    /// an empty checkbox is worse than a generic one, and this is the single
    /// string in the block that is not part of what the hash proves when absent.
    var checkboxLabelOrDefault: String {
        checkboxLabel ?? "button_accept_terms".localized
    }

    /// Whether this is the debt/expense acceptance document rather than one of the
    /// other document types that reuse this shape — the consolidation proposal,
    /// whose prose is about replacing several obligations with one.
    private var isObligationAcceptance: Bool {
        documentType == nil || documentType == "obligation_acceptance"
    }

    /// The composed lines and, where the wire shape allows it, the same masked
    /// scalars keyed by their wire key. One pass, two views of the same values —
    /// see `summaryValues`.
    private static func decodeSummary(
        from container: KeyedDecodingContainer<CodingKeys>,
        masking: SummaryMasking
    ) -> (lines: [String]?, values: [String: String]?) {
        guard container.contains(.summary),
              (try? container.decodeNil(forKey: .summary)) != true else {
            return (nil, nil)
        }
        if let summary = try? container.decode([String].self, forKey: .summary) {
            // A pre-composed list gives no key to tell an authored line from an
            // AMOUNT — and this branch used to replace every line with the
            // placeholder, which is the one thing masking may never do. Contract
            // rule 14: a block hides words, never money. A server that started
            // sending `["Amount: 5 000 000 UZS", "Due: 2026-09-01"]` would have
            // had the sum redacted off the document being signed, while the
            // object branch three lines down carefully preserves exactly those
            // values.
            //
            // So the lines are kept. Nothing reaches this branch today — both
            // producers send `summary` as an OBJECT
            // (`BuildObligationAcceptanceDocumentAction.php:170`,
            // `BuildPairObligationConsolidationPreviewAction.php:167`) — and a
            // server that later pre-composes authored text into flat lines is
            // the same server that has to mask it before sending, exactly as
            // `/me/balances` already does. Rule 13 still holds per line: the
            // wire sentinel is never rendered verbatim.
            // No keys to project — see `summaryValues`.
            return (summary.map { BlockedContentMasking.mask($0, isAuthorBlocked: false) ?? $0 }, nil)
        }
        guard let decoder = try? container.superDecoder(forKey: .summary),
              let object = try? decoder.container(keyedBy: AcceptanceSummaryCodingKey.self) else {
            return (nil, nil)
        }

        var values: [String: String] = [:]
        let lines = object.allKeys
            .sorted(by: summaryKeyPrecedes)
            .compactMap { key -> String? in
                guard let raw = decodeSummaryScalar(from: object, forKey: key) else { return nil }
                // Masked ONCE, here, and both views read the result. Composing
                // the line from a separately-masked copy would let the two drift
                // apart, and the row view is the one a reader would quote.
                let masked = maskedSummaryValue(forKey: key.stringValue, raw, masking: masking)
                values[key.stringValue] = masked
                return summaryLine(forKey: key.stringValue, maskedValue: masked)
            }
        return (lines.isEmpty ? nil : lines, values.isEmpty ? nil : values)
    }

    /// JSON object key order is not guaranteed, so the lines have to be ordered by
    /// us. The known keys read in document order (what it is, when, who); anything
    /// this build does not know follows, alphabetically, so the output stays stable.
    private static let summaryKeyOrder = [
        "title",
        "period",
        "due_date",
        "creditor_name",
        "debtor_name",
        "source_items_count",
        "note",
    ]

    private static func summaryKeyPrecedes(
        _ lhs: AcceptanceSummaryCodingKey,
        _ rhs: AcceptanceSummaryCodingKey
    ) -> Bool {
        let left = summaryKeyOrder.firstIndex(of: lhs.stringValue) ?? summaryKeyOrder.count
        let right = summaryKeyOrder.firstIndex(of: rhs.stringValue) ?? summaryKeyOrder.count
        if left != right { return left < right }
        return lhs.stringValue < rhs.stringValue
    }

    /// The summary arrives as wire tokens (`creditor_name`), and title-casing them
    /// rendered pseudo-English labels at every user regardless of language. Known
    /// keys take the app's own localized label; anything unrecognized falls back to
    /// the BARE value rather than being dropped, because `title` and `note` are
    /// user-entered free text carrying the actual meaning of the obligation — a
    /// blank consent document is worse than an unlabelled line.
    ///
    /// Takes the value already masked by `decodeSummary` rather than masking it
    /// again: the composed line and the keyed value must be the same string.
    private static func summaryLine(
        forKey key: String,
        maskedValue value: String
    ) -> String {
        switch key {
        case "title":
            return labelledSummaryLine("label_title", value)
        case "note":
            return labelledSummaryLine("label_note", value)
        case "period":
            return labelledSummaryLine("label_period", value)
        case "due_date":
            return labelledSummaryLine("label_due_date", value)
        case "creditor_name":
            return labelledSummaryLine("label_creditor", value)
        case "debtor_name":
            return labelledSummaryLine("label_debtor", value)
        case "source_items_count":
            // The consolidation preview sends a count, not a phrase, and the count
            // reads as a sentence in all three languages ("Позиций: 2") — a label
            // followed by a bare digit would read as a second title.
            guard let count = Int(value) else { return value }
            return String(format: "meta_items_count".localized, count)
        default:
            return value
        }
    }

    /// Which summary values are somebody's words, WHOSE words they are, and
    /// which are not words at all.
    ///
    /// - `due_date`, `source_items_count`: facts about the row, never masked —
    ///   the same way every amount, status and currency is never masked. A block
    ///   hides words, never money or the dates attached to it (contract rule 14).
    ///
    /// - `creditor_name`, `debtor_name`: **never masked on a block.** This is the
    ///   position `Models/CashLoan.swift:164-174` takes for the same reason, and
    ///   the one this file used to contradict. The document is the instrument the
    ///   reader is about to accept, and `userName()`
    ///   (`BuildObligationAcceptanceDocumentAction.php:199-204`) returns
    ///   `User::$full_name` — the MyID legal name, issued identity rather than
    ///   authored content, and precisely what a person signing has to be able to
    ///   see. Guideline 1.2 is about objectionable text a user typed; blanking a
    ///   party out of a contract answers it by making the contract unreadable,
    ///   and the whole-document flag blanked BOTH parties at once, leaving the
    ///   reader unable to tell which side of the debt they were on. Rule 13 still
    ///   applies, so the sentinel check stays: only the blocked-author arm is
    ///   dropped, and the person placeholder is still what a sentinel resolves to
    ///   so the line reads as a person rather than as a redacted note.
    ///
    /// - `title`, `note`, `period`: genuinely authored free text (`period` is
    ///   `nullable|string|max:255`, `CreatePairDebtController.php:52`), masked
    ///   against the party who actually typed it — see `summaryMasking(...)`.
    private static func maskedSummaryValue(
        forKey key: String,
        _ value: String,
        masking: SummaryMasking
    ) -> String {
        switch key {
        case "due_date", "source_items_count":
            return value
        case "creditor_name", "debtor_name":
            return BlockedContentMasking.maskName(value, isAuthorBlocked: false) ?? value
        case "title", "note":
            return BlockedContentMasking.mask(
                value,
                isAuthorBlocked: masking.authoredHidden
            ) ?? value
        case "period":
            return BlockedContentMasking.mask(
                value,
                isAuthorBlocked: masking.periodHidden
            ) ?? value
        default:
            // Any key a later server adds, which `summaryLine` renders as the
            // BARE value — no label, no attribution — so it is treated as
            // authored by somebody unidentified and takes the whole-document
            // rule. Treating an unknown key as authored is the only safe default.
            return BlockedContentMasking.mask(
                value,
                isAuthorBlocked: masking.unattributedHidden
            ) ?? value
        }
    }

    private static func labelledSummaryLine(_ labelKey: String, _ value: String) -> String {
        "\(labelKey.localized): \(value)"
    }

    private static func decodeSummaryScalar(
        from container: KeyedDecodingContainer<AcceptanceSummaryCodingKey>,
        forKey key: AcceptanceSummaryCodingKey
    ) -> String? {
        if (try? container.decodeNil(forKey: key)) == true { return nil }
        if let value = try? container.decode(String.self, forKey: key) { return value }
        if let value = try? container.decode(Int.self, forKey: key) { return String(value) }
        if let value = try? container.decode(Double.self, forKey: key) { return String(value) }
        if let value = try? container.decode(Bool.self, forKey: key) { return value ? "Yes" : "No" }
        return nil
    }
}

private struct AcceptanceSummaryCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int? = nil

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }
}

enum ParticipantDecisionValue: String, Codable, Hashable {
    case accept
    case reject
}

struct ParticipantDecisionRequest: Encodable, Hashable {
    let decision: ParticipantDecisionValue
    let acceptedObligationDocumentHash: String?
    /// Acceptance evidence, written onto the immutable snapshot row beside the
    /// signature (`RecordObligationAcceptanceSnapshotAction.php:73-77`).
    ///
    /// The four participant-decision controllers read all three from the **body
    /// only** — `DecidePairExpenseParticipantController.php:33-35,47-49` and its
    /// three twins validate `device_id|nullable|string|max:255`,
    /// `app_version|max:50`, `locale|max:12` and pass `$validated[...] ?? null`
    /// straight into `acceptanceMetadata`. Unlike the cash-loan controllers there
    /// is no `X-Device-ID`/`X-App-Version` header fallback, so every acceptance
    /// this app has recorded stored three nulls next to a legally binding consent.
    ///
    /// They sit outside the hashed document
    /// (`BuildObligationAcceptanceDocumentAction.php:188-197` hashes the document
    /// payload, which these are not part of), so adding them cannot move
    /// `content_hash`.
    let deviceId: String?
    let appVersion: String?
    let locale: String?

    // `accepted_obligation_terms` is deliberately absent. It "is validated
    // nowhere and read nowhere. It has never done anything" (handoff §0.0.8);
    // `accepted_obligation_document_hash` is the field that matters.
    enum CodingKeys: String, CodingKey {
        case decision, locale
        case acceptedObligationDocumentHash = "accepted_obligation_document_hash"
        case deviceId = "device_id"
        case appVersion = "app_version"
    }

    /// - Parameter documentLocale: the acceptance document's own `display_locale`.
    ///   Passed rather than re-read from the app, so the evidence row records the
    ///   language the signer actually read — not the language the app happened to
    ///   be in when the POST went out. Nil falls back to the live app language,
    ///   which is what a server too old to send `display_locale` implies anyway.
    static func accept(documentHash: String, documentLocale: String? = nil) -> ParticipantDecisionRequest {
        ParticipantDecisionRequest(
            decision: .accept,
            acceptedObligationDocumentHash: documentHash,
            deviceId: APIClientHeaders.deviceIDValue,
            appVersion: APIClientHeaders.appVersionValue,
            // The same value `X-Locale` carries, so the evidence row and the
            // request log `CorrelateRequests.php:141-145` writes agree on one
            // string instead of disagreeing about what the signer was reading.
            locale: documentLocale ?? APIClientHeaders.localeValue()
        )
    }

    static func reject(documentLocale: String? = nil) -> ParticipantDecisionRequest {
        // A rejection records no acceptance snapshot, but it travels through the
        // same controller and the same request log; sending the evidence keeps one
        // shape for both decisions rather than two.
        ParticipantDecisionRequest(
            decision: .reject,
            acceptedObligationDocumentHash: nil,
            deviceId: APIClientHeaders.deviceIDValue,
            appVersion: APIClientHeaders.appVersionValue,
            locale: documentLocale ?? APIClientHeaders.localeValue()
        )
    }
}

/// The refusals that mean "the document you signed is not the document the server
/// is now serving", and the only ones a refetch can clear.
///
/// This used to fire on its own schedule. `overdue` sat **inside** the hashed
/// payload and its `days_overdue` is derived from `now()`, so the digest of every
/// past-due obligation changed at server UTC midnight: fetch the document one
/// evening, accept the next morning, get a 409. §0.0.14 took `overdue` out of the
/// document, and that clock-driven mismatch is gone.
///
/// The refetch stays, for the two reasons it is still the right answer. §7.3 and
/// §1.4 both still prescribe it — a 409 means "valid request, wrong state;
/// refetch and re-render" — and §0.0.14 itself warns that **every `content_hash`
/// changed** with that deploy, so a screen holding a document fetched before it
/// gets exactly this code once. Note what this does and does not do: it refetches
/// the record so the user is shown the current document, and the user taps Accept
/// again. It never silently re-POSTs a signature.
enum ObligationAcceptanceStaleness {
    static let codes: Set<String> = [
        "obligation_acceptance.document_hash_mismatch",
        "obligation_acceptance.document_hash_required",
        "obligation_acceptance.document_hash_missing"
    ]

    static func requiresDocumentRefetch(_ payload: APIErrorPayload?) -> Bool {
        guard let code = payload?.code else { return false }
        return codes.contains(code)
    }
}

struct DebtParticipantDecisionResult: Decodable, Equatable {
    let debtId: Int

    private enum CodingKeys: String, CodingKey {
        case debtId = "debt_id"
    }
}

struct ExpenseParticipantDecisionResult: Decodable, Equatable {
    let expenseId: Int

    private enum CodingKeys: String, CodingKey {
        case expenseId = "expense_id"
    }
}

/// A cash loan, in either direction of initiation.
///
/// The wire name is still `borrow_request` — the route is
/// `/pairs/{pair}/borrow-requests` — but the record now covers both the borrower
/// asking and the lender recording cash already handed over, told apart by
/// `kind`. Built by `BuildBorrowRequestDataAction.php:38-207`, which is the only
/// serializer for this entity in the backend.
///
/// Two shapes arrive. The detail responses call it with `includeDetails: true`
/// and a `viewerId`, so they carry `cash_handover`, `available_actions`,
/// `action_document`, `agreement_evidence_href` and `obligation`. Pair-history
/// rows call it without details and carry none of those — hence the defaults
/// below, and hence why a screen holding a history row must open the detail
/// before it can offer any action.
struct BorrowRequest: Codable, Identifiable, Hashable {
    let id: Int
    let pairId: Int?
    let creatorId: Int?
    let borrowerId: Int?
    let lenderId: Int?
    /// User-authored. Masked at decode time from the local blocked-id set alone —
    /// see `init(from:)`, and handoff §13.8.1 row 1.
    let title: String
    let note: String?
    /// At least one authored field on this request is withheld from the viewer.
    ///
    /// Locally derived: unlike a debt or a consolidation row this payload has no
    /// `content_hidden` key to decode, because `BuildBorrowRequestDataAction`
    /// never calls `BlockedContentPresenter::maskPayload` at all. Handoff §13.8's
    /// per-author rule still holds — this says *something* here is hidden, not
    /// everything, since the two parties' names are decided separately from the
    /// text.
    let contentHidden: Bool
    let status: Int
    /// The string to render. `status` is what logic branches on.
    let state: String?
    /// `borrow_request` (the borrower asked) or `cash_loan_record` (the lender
    /// recorded cash already given). A record has no decline and no cancel.
    let kind: String?
    let initiationType: Int?
    let loanTermsType: Int?
    let amount: Int
    let currencyCode: String?
    let repayment: CashLoanRepaymentTerms?
    let terms: CashLoanEconomicSummary?
    let borrower: PairUser?
    let lender: PairUser?
    /// Single object or nil — never a list.
    let cashHandover: CashHandover?
    /// What this viewer may do, decided server-side. Empty on history rows,
    /// which is not the same as "nothing is possible".
    let availableActions: [CashLoanAvailableAction]
    /// Present when an acceptance is due from this viewer.
    let actionDocument: CashLoanAcceptanceDocument?
    /// Nil until there is signed evidence to read.
    let agreementEvidenceHref: String?
    /// Nil until the borrower confirms receipt. That confirmation is the only
    /// event that creates it.
    let obligation: ObligationSnapshot?
    let acceptedAt: String?
    let declinedAt: String?
    let fundedAt: String?
    let settledAt: String?
    let createdAt: String?
    let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, title, note, status, state, kind, borrower, lender, obligation, repayment, terms
        case pairId = "pair_id"
        case creatorId = "creator_id"
        case borrowerId = "borrower_id"
        case lenderId = "lender_id"
        case initiationType = "initiation_type"
        case loanTermsType = "loan_terms_type"
        case amount
        case currencyCode = "currency_code"
        case cashHandover = "cash_handover"
        case availableActions = "available_actions"
        case actionDocument = "action_document"
        case agreementEvidenceHref = "agreement_evidence_href"
        case acceptedAt = "accepted_at"
        case declinedAt = "declined_at"
        case fundedAt = "funded_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        pairId = try container.decodeIfPresent(Int.self, forKey: .pairId)
        creatorId = try container.decodeIfPresent(Int.self, forKey: .creatorId)
        borrowerId = try container.decodeIfPresent(Int.self, forKey: .borrowerId)
        lenderId = try container.decodeIfPresent(Int.self, forKey: .lenderId)
        status = try container.decodeFlexibleIntIfPresent(forKey: .status) ?? 0
        state = try container.decodeIfPresent(String.self, forKey: .state)
        kind = try container.decodeIfPresent(String.self, forKey: .kind)

        // The worst of the four §13.8.1 leaks, and the only one that exposes a
        // NAME. `BuildBorrowRequestDataAction::execute` builds this payload by
        // hand and never touches `BlockedContentPresenter`: `title`, `note`,
        // `borrower.full_name` and `lender.full_name` all arrive verbatim and
        // there is no `content_hidden` flag to fall back on. The local blocked-id
        // set is the whole defence here.
        //
        // Who wrote `title`/`note`: `creator_id` when the payload states it, and
        // it always does on the live serializer. The fallback covers a history
        // row from an older deployment that omitted it — a `borrow_request` is
        // written by the borrower asking for money, a `cash_loan_record` by the
        // lender recording cash already handed over
        // (`BorrowRequestInitiationTypeEnum::apiValue`, mirrored by
        // `CashLoanKind` in Models/CashLoan.swift:445-451).
        let textAuthorId = creatorId
            ?? (kind.flatMap(CashLoanKind.init(rawValue:)) == .cashLoanRecord ? lenderId : borrowerId)
        // An EMPTY title stays empty: `PairChatSections` draws the source-type
        // word for a titleless request (`request.title.isEmpty ? … : …`), and a
        // redaction notice in that slot would claim words were hidden that were
        // never typed.
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        title = rawTitle.isEmpty
            ? rawTitle
            : (BlockedContentMasking.maskAuthored(rawTitle, authorId: textAuthorId) ?? rawTitle)
        note = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .note),
            authorId: textAuthorId
        )
        initiationType = try container.decodeFlexibleIntIfPresent(forKey: .initiationType)
        loanTermsType = try container.decodeFlexibleIntIfPresent(forKey: .loanTermsType)
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount) ?? 0
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        repayment = try container.decodeIfPresent(CashLoanRepaymentTerms.self, forKey: .repayment)
        terms = try container.decodeIfPresent(CashLoanEconomicSummary.self, forKey: .terms)
        // Names mask PER PERSON, and that decision lives one level down:
        // `PairUser.init(from:)` (Models/Pair.swift) masks `full_name` against
        // the user's own id, which is exactly the rule here — blocking the
        // borrower must not blank the lender. The nested objects carry
        // `'id' => borrower_id` / `lender_id` (`BuildBorrowRequestDataAction`),
        // so the id it masks against is the right one.
        borrower = try container.decodeIfPresent(PairUser.self, forKey: .borrower)
        lender = try container.decodeIfPresent(PairUser.self, forKey: .lender)
        contentHidden = BlockedContentMasking.isAuthorBlocked(textAuthorId)
            || BlockedContentMasking.isAuthorBlocked(borrowerId ?? borrower?.id)
            || BlockedContentMasking.isAuthorBlocked(lenderId ?? lender?.id)
        cashHandover = try container.decodeIfPresent(CashHandover.self, forKey: .cashHandover)
        availableActions = try container.decodeIfPresent(
            [CashLoanAvailableAction].self,
            forKey: .availableActions
        ) ?? []
        actionDocument = try container.decodeIfPresent(
            CashLoanAcceptanceDocument.self,
            forKey: .actionDocument
        )
        agreementEvidenceHref = try container.decodeIfPresent(String.self, forKey: .agreementEvidenceHref)
        obligation = try container.decodeIfPresent(ObligationSnapshot.self, forKey: .obligation)
        acceptedAt = try container.decodeIfPresent(String.self, forKey: .acceptedAt)
        declinedAt = try container.decodeIfPresent(String.self, forKey: .declinedAt)
        fundedAt = try container.decodeIfPresent(String.self, forKey: .fundedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }

    /// The parsed `state`, or nil for a value this build does not know. Callers
    /// fall back to neutral copy rather than guessing from `status`.
    var loanState: CashLoanState? { state.flatMap(CashLoanState.init(rawValue:)) }

    var loanKind: CashLoanKind? { kind.flatMap(CashLoanKind.init(rawValue:)) }

    /// Actions this build knows how to perform, in the order the server listed
    /// them. An unrecognised code is dropped rather than rendered as a button
    /// that would do nothing.
    var renderableActions: [(action: CashLoanAvailableAction, code: CashLoanActionCode)] {
        availableActions.compactMap { action in
            guard let code = action.known else { return nil }
            return (action, code)
        }
    }

    /// Resolves the id the three handover commands are addressed by. Nil when
    /// there is no handover yet, in which case none of them is offerable.
    var cashHandoverId: Int? { cashHandover?.id }
}

struct BorrowRequestListResponse: Decodable {
    let data: [BorrowRequest]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<BorrowRequest>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct BorrowRequestPayloadResponse: Decodable {
    let data: BorrowRequest

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(BorrowRequest.self, forKey: .data)
        } else {
            data = try BorrowRequest(from: decoder)
        }
    }
}

/// `CreatePairBorrowRequestController.php:32-50`. `currency_code` is required
/// and must be `UZS`; `repayment` is a required object; and `due_date`,
/// `interest`, `interest_rate`, `apr`, `fee` and `penalty` are **prohibited** at
/// the top level — the loan is principal-only by design and sending any of them
/// is a 422, not a silently ignored field.
struct CreateBorrowRequestRequest: Encodable, Hashable {
    static let requiredCurrencyCode = "UZS"

    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let repayment: CashLoanRepaymentInput

    init(
        title: String,
        amount: String,
        note: String?,
        repayment: CashLoanRepaymentInput,
        currencyCode: String = CreateBorrowRequestRequest.requiredCurrencyCode
    ) {
        self.title = title
        self.amount = amount
        self.note = note
        self.currencyCode = currencyCode
        self.repayment = repayment
    }

    enum CodingKeys: String, CodingKey {
        case title, amount, note, repayment
        case currencyCode = "currency_code"
    }
}

struct ConsolidationPreviewRequest: Encodable, Hashable {
    let targetCurrencyCode: String
    let obligationIds: [Int]?
    let dueDate: String?

    enum CodingKeys: String, CodingKey {
        case targetCurrencyCode = "target_currency_code"
        case obligationIds = "obligation_ids"
        case dueDate = "due_date"
    }
}

struct ConsolidationProposal: Decodable, Identifiable, Hashable {
    let id: Int
    let pairId: Int?
    let requesterId: Int?
    let reviewerId: Int?
    let debtorId: Int?
    let creditorId: Int?
    let status: Int?
    let statusLabel: String?
    /// The requester's words: `title` and `period` are theirs, and
    /// `rejectionReason` is the reviewer's. Each is masked against its own
    /// author — see `init(from:)`.
    let title: String?
    let period: String?
    let rejectionReason: String?
    /// At least one authored field on this proposal is withheld from the viewer.
    ///
    /// The server sends this too, but as a single OR over both authors
    /// (`FormatObligationConsolidationProposalAction.php:88-102`), so it can say
    /// that something is hidden and never which thing. It is republished here
    /// for a view that wants to say so, and is deliberately NOT used to decide
    /// any individual field.
    let contentHidden: Bool
    let sourceCurrencyCode: String?
    let targetCurrencyCode: String?
    let sourceTotal: Int?
    let targetTotal: Int?
    let dueDate: String?
    let acceptanceDocument: ObligationAcceptanceDocument?
    let items: [ConsolidationProposalItem]?
    let createdAt: String?
    let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, status, items, title, period
        case rejectionReason = "rejection_reason"
        case contentHidden = "content_hidden"
        case pairId = "pair_id"
        case requesterId = "requester_id"
        case reviewerId = "reviewer_id"
        case debtorId = "debtor_id"
        case creditorId = "creditor_id"
        case statusLabel = "status_label"
        case sourceCurrencyCode = "source_currency_code"
        case targetCurrencyCode = "target_currency_code"
        case sourceTotal = "source_total"
        case targetTotal = "target_total"
        case targetAmount = "target_amount"
        case targetAmountMinor = "target_amount_minor"
        case dueDate = "due_date"
        case acceptanceDocument = "acceptance_document"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(Int.self, forKey: .id) ?? 0
        pairId = try container.decodeIfPresent(Int.self, forKey: .pairId)
        requesterId = try container.decodeIfPresent(Int.self, forKey: .requesterId)
        reviewerId = try container.decodeIfPresent(Int.self, forKey: .reviewerId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        status = try container.decodeFlexibleIntIfPresent(forKey: .status)
        statusLabel = try container.decodeIfPresent(String.self, forKey: .statusLabel)

        // Per-author masking, which on this payload is the whole point: a
        // proposal carries text from BOTH parties — the requester writes `title`
        // and `period`, the reviewer writes `rejection_reason`
        // (`FormatObligationConsolidationProposalAction.php:18-21`) — so blocking
        // one of them must never blank the other's words.
        //
        // The server's `content_hidden` is NOT passed as `serverFlagged` here.
        // That action runs `maskPayload` twice and ORs the two flags (:88-102),
        // so a `true` caused by the reviewer would blank the requester's title.
        // What the server did is already legible per field: it replaced whatever
        // it masked with the sentinel, and `maskAuthored` recognises that on its
        // own. Each field is therefore decided by its own author plus that
        // sentinel; the row flag only feeds `contentHidden` below.
        let rawTitle = try container.decodeIfPresent(String.self, forKey: .title)
        let rawPeriod = try container.decodeIfPresent(String.self, forKey: .period)
        // The server's own per-field evidence that it withheld the REQUESTER's
        // words — the sentinel it substituted — plus the viewer's own block. This,
        // not `content_hidden`, is what the nested acceptance document needs: the
        // row flag can be raised by the reviewer's `rejection_reason` alone, and
        // the document's `summary.title` is the requester's.
        let requesterTextWithheld = BlockedContentMasking.isAuthorBlocked(requesterId)
            || BlockedContentMasking.isSentinel(rawTitle)
            || BlockedContentMasking.isSentinel(rawPeriod)
        title = BlockedContentMasking.maskAuthored(rawTitle, authorId: requesterId)
        period = BlockedContentMasking.maskAuthored(rawPeriod, authorId: requesterId)
        rejectionReason = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .rejectionReason),
            authorId: reviewerId
        )
        let hidden = (Self.decodeFlag(from: container, forKey: .contentHidden) ?? false)
            || BlockedContentMasking.isAuthorBlocked(requesterId)
            || BlockedContentMasking.isAuthorBlocked(reviewerId)
        contentHidden = hidden
        sourceCurrencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .sourceCurrencyCode))
        targetCurrencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .targetCurrencyCode))
        sourceTotal = try container.decodeMinorUnitsIfPresent(forKey: .sourceTotal)
        targetTotal = try container.decodeFlexibleIntIfPresent(forKey: .targetAmountMinor)
            ?? container.decodeMinorUnitsIfPresent(forKey: .targetAmount)
            ?? container.decodeMinorUnitsIfPresent(forKey: .targetTotal)
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        // Same reason as `Debt`: the document repeats this proposal's authored
        // text, and the server cannot mask inside it without breaking the hash.
        // `requesterTextWithheld` rather than `hidden`, for the same reason the
        // per-field masking above refuses the row flag.
        acceptanceDocument = try ObligationAcceptanceDocument.EnclosingMask
            .withContentHidden(requesterTextWithheld) {
                try container.decodeIfPresent(
                    ObligationAcceptanceDocument.self,
                    forKey: .acceptanceDocument
                )
            }
        // handoff §13.8.1 row 4: `items[].title` is one of the four surfaces the
        // server still returns verbatim — the `items` list at
        // `FormatObligationConsolidationProposalAction.php:60-81` is built inside
        // the payload the two `maskPayload` calls run over, but neither names an
        // items key, so the source titles come through untouched.
        //
        // An item names no author of its own, so either party blocked hides all
        // of them. That is not a guess: a proposal has exactly two parties, and
        // every obligation it folds in is a debt between those same two, so the
        // only people who could have titled any of them are the requester and
        // the reviewer. The local `hidden` rather than `self.contentHidden`
        // because a closure may not capture `self` before every stored property
        // is assigned.
        items = try container.decodeIfPresent([ConsolidationProposalItem].self, forKey: .items)?
            .map { $0.maskingSourceText(hidden: hidden) }
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }

    /// Tolerant boolean read, the twin of `Debt.decodeFlag`: `content_hidden` is
    /// a PHP bool on the wire, but a serializer elsewhere could render it as 0/1
    /// or "true", and an unreadable flag must cost the row its redaction hint
    /// rather than the whole proposal.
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
}

struct ConsolidationProposalItem: Decodable, Identifiable, Hashable {
    let id: Int
    let obligationId: Int?
    let sourceType: ObligationSourceType?
    let sourceId: Int?
    /// The folded-in obligation's own title and period, copied off the source row
    /// (`ObligationConsolidationItem::source_title` / `source_period`). Both are
    /// user-authored and neither is masked server-side — handoff §13.8.1, row 4.
    /// The item names no author, so the decision is taken by the enclosing
    /// `ConsolidationProposal`; `private(set)` is what lets it be applied from
    /// `maskingSourceText` without opening a setter to the rest of the app.
    private(set) var title: String?
    let originalAmount: Int?
    let remainingAmount: Int?
    let convertedAmount: Int?
    let currencyCode: String?
    let targetCurrencyCode: String?
    private(set) var period: String?
    let dueDate: String?
    let fxRate: String?

    enum CodingKeys: String, CodingKey {
        case id, period, title
        case obligationId = "obligation_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
        case originalAmount = "original_amount"
        case originalAmountMinor = "original_amount_minor"
        case remainingAmount = "remaining_amount"
        case remainingAmountMinor = "remaining_amount_minor"
        case convertedAmount = "converted_amount"
        case convertedAmountMinor = "converted_amount_minor"
        case currencyCode = "currency_code"
        case originalCurrencyCode = "original_currency_code"
        case targetCurrencyCode = "target_currency_code"
        case dueDate = "due_date"
        case fxRate = "fx_rate"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(Int.self, forKey: .id)
            ?? container.decodeIfPresent(Int.self, forKey: .obligationId)
            ?? 0
        obligationId = try container.decodeIfPresent(Int.self, forKey: .obligationId)
        // Lenient: an unknown source type costs this item its type label, not
        // the consolidation proposal (handoff §19.1).
        sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
        // Sentinel defence only at this level — there is no author id on an item
        // to check the blocked set against. The per-party pass runs in
        // `ConsolidationProposal.init(from:)`.
        title = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .title),
            authorId: nil
        )
        originalAmount = try container.decodeFlexibleIntIfPresent(forKey: .originalAmountMinor)
            ?? container.decodeMinorUnitsIfPresent(forKey: .originalAmount)
        remainingAmount = try container.decodeFlexibleIntIfPresent(forKey: .remainingAmountMinor)
            ?? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)
        convertedAmount = try container.decodeFlexibleIntIfPresent(forKey: .convertedAmountMinor)
            ?? container.decodeMinorUnitsIfPresent(forKey: .convertedAmount)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .originalCurrencyCode)
                ?? container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        targetCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .targetCurrencyCode)
        )
        period = BlockedContentMasking.maskAuthored(
            try container.decodeIfPresent(String.self, forKey: .period),
            authorId: nil
        )
        dueDate = try container.decodeIfPresent(String.self, forKey: .dueDate)
        fxRate = try container.decodeIfPresent(String.self, forKey: .fxRate)
    }

    /// Withholds the two authored strings and nothing else: every amount, the FX
    /// rate, the currency codes and the due date stay exactly as sent, because a
    /// block hides words, never money (contract rule 14).
    fileprivate func maskingSourceText(hidden: Bool) -> ConsolidationProposalItem {
        var copy = self
        copy.title = BlockedContentMasking.maskAuthored(title, authorId: nil, serverFlagged: hidden)
        copy.period = BlockedContentMasking.maskAuthored(period, authorId: nil, serverFlagged: hidden)
        return copy
    }
}

struct ConsolidationProposalPayloadResponse: Decodable {
    let data: ConsolidationProposal

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(ConsolidationProposal.self, forKey: .data)
        } else {
            data = try ConsolidationProposal(from: decoder)
        }
    }
}

struct ConsolidationProposalListResponse: Decodable {
    let data: [ConsolidationProposal]
}

enum ConsolidationDecisionValue: String, Codable, Hashable {
    case accept
    case reject
}

struct ConsolidationDecisionRequest: Encodable, Hashable {
    let decision: ConsolidationDecisionValue
    let acceptedConsolidationTerms: Bool?
    let acceptedConsolidationDocumentHash: String?
    let rejectionReason: String?

    enum CodingKeys: String, CodingKey {
        case decision
        case acceptedConsolidationTerms = "accepted_consolidation_terms"
        case acceptedConsolidationDocumentHash = "accepted_consolidation_document_hash"
        case rejectionReason = "rejection_reason"
    }

    static func accept(documentHash: String) -> ConsolidationDecisionRequest {
        ConsolidationDecisionRequest(
            decision: .accept,
            acceptedConsolidationTerms: true,
            acceptedConsolidationDocumentHash: documentHash,
            rejectionReason: nil
        )
    }

    static func reject(reason: String?) -> ConsolidationDecisionRequest {
        let trimmedReason = reason?.trimmingCharacters(in: .whitespacesAndNewlines)
        return ConsolidationDecisionRequest(
            decision: .reject,
            acceptedConsolidationTerms: nil,
            acceptedConsolidationDocumentHash: nil,
            rejectionReason: trimmedReason?.isEmpty == false ? trimmedReason : nil
        )
    }
}

// Internal rather than fileprivate: the cash-loan models decode the same
// loosely-typed integers (`status`, `initiation_type`) and must tolerate the
// same string/double variants.
extension KeyedDecodingContainer {
    /// Each shape is attempted non-fatally — a plain `try` on the Int branch
    /// would throw the very typeMismatch this exists to tolerate, making the
    /// `"42"` and `42.0` branches unreachable. Same idiom as
    /// `FlexibleListPayload.decodeIntIfPresent` (Models/APIResponse.swift) and
    /// the pair-history decoder (Models/Pair.swift). Absent, null and
    /// unparseable values all answer nil: every caller branches on these ints
    /// leniently (`?? 0` or optional), so garbage costs one field, not the row.
    func decodeFlexibleIntIfPresent(forKey key: Key) throws -> Int? {
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return value
        }
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return Int(value.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let value = try? decodeIfPresent(Double.self, forKey: key) {
            // Only an integral double reads as an int — truncating `42.9`
            // would invent a status. `Int(exactly:)` also refuses the
            // out-of-range values a bare `Int(value)` would trap on.
            return Int(exactly: value)
        }
        return nil
    }
}
