import Foundation

/// A creditor's record that cash arrived (backend spec §4) — the missing half
/// of FLOW-01: today only the payer can start settlement, and every collector
/// (shopkeeper, landlord, treasurer) is the party being PAID.
///
/// Status integers are §4.1's own enum and deliberately do NOT match
/// `CashPaymentRequest`'s (there 3=CANCELLED, 4=DISPUTED, 5=EXPIRED). Never
/// copy values across the two models; never share a decoder.
///
/// Every field except `id` decodes tolerantly (the §19.1 rule): an unknown
/// status costs its pill, never the row or the list.
struct CashReceipt: Codable, Identifiable, Hashable {
    enum Status: Int, Codable, Hashable {
        case pending = 1
        case confirmed = 2
        case disputed = 3
        case autoFinalized = 4
    }

    /// Which side of this receipt the reader is on (§0.0.19): "the same row is
    /// 'you recorded this' to one side and 'confirm or dispute' to the other,
    /// and it decides which card you draw."
    ///
    /// The server answers this per request, so it is right even before `/me`
    /// has landed — which is why it leads over comparing `receiver_id` /
    /// `payer_id` against `currentUser?.id` below.
    enum ViewerRole: String, Codable, Hashable {
        case receiver
        case payer
    }

    let id: Int
    let receiverId: Int?
    let payerId: Int?
    let viewerRole: ViewerRole?
    let amountMinor: Int?
    let currency: String?
    private let statusRaw: Int?
    let expiresAt: String?
    let createdAt: String?
    /// Names when the server sends them; both surfaces fall back to their own
    /// counterparty resolution when absent.
    let receiverName: String?
    let payerName: String?
    let note: String?

    var status: Status? {
        statusRaw.flatMap(Status.init(rawValue:))
    }

    /// PENDING is the only state the payer may act on. An unknown status is
    /// deliberately not actionable: confirming a state this build cannot name
    /// invites a 409 the user cannot interpret.
    var isAwaitingPayer: Bool {
        status == .pending
    }

    var isTerminal: Bool {
        switch status {
        case .confirmed, .disputed, .autoFinalized:
            return true
        case .pending, .none:
            return false
        }
    }

    /// Whether the reader is the PAYER — the side that confirms or disputes.
    ///
    /// `viewer_role` is the server's own answer and needs no `/me`, so it wins.
    /// The id comparison stays as the fallback for a deploy that predates
    /// §0.0.19, and it answers **false** when either side is unknown: letting
    /// `nil == nil` pass for a match is how a cold start (before `currentUser`
    /// lands) used to hand the reader the other party's card.
    func isViewerPayer(currentUserId: Int?) -> Bool {
        if let viewerRole { return viewerRole == .payer }
        guard let currentUserId, let payerId else { return false }
        return payerId == currentUserId
    }

    /// Whether the reader is the RECEIVER — the side that recorded this. Same
    /// precedence and same nil rule as `isViewerPayer`.
    func isViewerReceiver(currentUserId: Int?) -> Bool {
        if let viewerRole { return viewerRole == .receiver }
        guard let currentUserId, let receiverId else { return false }
        return receiverId == currentUserId
    }

    enum CodingKeys: String, CodingKey {
        case id
        case receiverId = "receiver_id"
        case payerId = "payer_id"
        case viewerRole = "viewer_role"
        case amountMinor = "amount_minor"
        case currency
        case statusRaw = "status"
        case expiresAt = "expires_at"
        case createdAt = "created_at"
        case receiverName = "receiver_name"
        case payerName = "payer_name"
        case note
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        receiverId = try? container.decodeIfPresent(Int.self, forKey: .receiverId)
        payerId = try? container.decodeIfPresent(Int.self, forKey: .payerId)
        // A role word this build cannot name costs the hint, not the row: the
        // surfaces fall back to the id comparison exactly as they did before.
        viewerRole = try? container.decodeIfPresent(ViewerRole.self, forKey: .viewerRole)
        amountMinor = try? container.decodeIfPresent(Int.self, forKey: .amountMinor)
        currency = try? container.decodeIfPresent(String.self, forKey: .currency)
        statusRaw = try? container.decodeIfPresent(Int.self, forKey: .statusRaw)
        expiresAt = try? container.decodeIfPresent(String.self, forKey: .expiresAt)
        createdAt = try? container.decodeIfPresent(String.self, forKey: .createdAt)
        // Profile names are self-authored UGC and the note is the dispute
        // reason: both pass the ONE masking registry at decode time, exactly
        // like every other decoder (contract rule 13 covers the sentinel).
        // A receipt from someone the viewer blocked stays actionable — a
        // block hides words, never money — but under the placeholder name.
        receiverName = BlockedContentMasking.maskAuthoredName(
            (try? container.decodeIfPresent(String.self, forKey: .receiverName)) ?? nil,
            authorId: receiverId
        )
        payerName = BlockedContentMasking.maskAuthoredName(
            (try? container.decodeIfPresent(String.self, forKey: .payerName)) ?? nil,
            authorId: payerId
        )
        // Authored by the PAYER, not the recorder: `note` is the dispute reason
        // (§0.0.19 behaviour 3, renamed from `dispute_note` in §0.0.22), and the
        // dispute is the payer's move — there is deliberately no recorder-side
        // cancel. Checking it against `receiverId` blanked the payer's own words
        // whenever the recorder was blocked, and let a blocked payer's words
        // through unmasked.
        note = BlockedContentMasking.maskAuthored(
            (try? container.decodeIfPresent(String.self, forKey: .note)) ?? nil,
            authorId: payerId
        )
    }

    init(
        id: Int,
        receiverId: Int? = nil,
        payerId: Int? = nil,
        viewerRole: ViewerRole? = nil,
        amountMinor: Int? = nil,
        currency: String? = "UZS",
        status: Status? = .pending,
        expiresAt: String? = nil,
        createdAt: String? = nil,
        receiverName: String? = nil,
        payerName: String? = nil,
        note: String? = nil
    ) {
        self.id = id
        self.receiverId = receiverId
        self.payerId = payerId
        self.viewerRole = viewerRole
        self.amountMinor = amountMinor
        self.currency = currency
        self.statusRaw = status?.rawValue
        self.expiresAt = expiresAt
        self.createdAt = createdAt
        self.receiverName = receiverName
        self.payerName = payerName
        self.note = note
    }
}

/// The §1.6 keyset page for `GET /me/receipts`.
struct CashReceiptsPage: Decodable {
    let items: [CashReceipt]
    let hasMore: Bool
    let totalCount: Int?

    enum CodingKeys: String, CodingKey {
        case items
        case data
        case hasMore = "has_more"
        case totalCount = "total_count"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = LenientArrayDecoding.decode(CashReceipt.self, from: container, forKey: .items)
            ?? LenientArrayDecoding.decode(CashReceipt.self, from: container, forKey: .data)
            ?? []
        hasMore = (try? container.decodeIfPresent(Bool.self, forKey: .hasMore)) ?? false
        totalCount = try? container.decodeIfPresent(Int.self, forKey: .totalCount)
    }
}

/// One line of the allocation preview — which obligation a recorded receipt
/// would reduce, by how much. Wholly lenient: the preview is advisory display
/// and a shape this build cannot read costs the breakdown, not the sheet.
struct CashReceiptAllocation: Decodable, Hashable, Identifiable {
    let obligationId: Int?
    let sourceType: Int?
    let sourceId: Int?
    let title: String?
    let amountMinor: Int?

    var id: String {
        "\(obligationId ?? 0)-\(sourceType ?? 0)-\(sourceId ?? 0)-\(amountMinor ?? 0)"
    }

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
        case title
        case amountMinor = "amount_minor"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try? container.decodeIfPresent(Int.self, forKey: .obligationId)
        sourceType = try? container.decodeIfPresent(Int.self, forKey: .sourceType)
        sourceId = try? container.decodeIfPresent(Int.self, forKey: .sourceId)
        // Money titles follow the balance-row policy: the server's sentinel
        // converts to the placeholder (a viewer-side block never hides money
        // rows), and the literal wire marker must never reach a label.
        title = BlockedContentMasking.maskAuthored(
            (try? container.decodeIfPresent(String.self, forKey: .title)) ?? nil,
            authorId: nil
        )
        amountMinor = try? container.decodeIfPresent(Int.self, forKey: .amountMinor)
    }
}

/// `POST /receipts/preview` — the same body, no side effects.
struct CashReceiptPreview: Decodable {
    let amountMinor: Int?
    /// What the receipt could NOT allocate, because the payer does not owe that
    /// much. `PreviewCashReceiptController` returns a partial allocation as a
    /// clean 200 and `RecordCashReceiptAction` then stores "what was actually
    /// allocated, not what was asked for" — so without this figure a receipt for
    /// more than the open debts records less than was typed, unannounced.
    let amountLeftMinor: Int?
    let currency: String?
    let allocations: [CashReceiptAllocation]

    enum CodingKeys: String, CodingKey {
        case data
        case amountMinor = "amount_minor"
        case totalAllocatedMinor = "total_allocated_minor"
        case amountLeftMinor = "amount_left_minor"
        case currency
        case allocations
    }

    init(from decoder: Decoder) throws {
        // Tolerate both the bare shape and the {data:{…}} envelope.
        let outer = try decoder.container(keyedBy: CodingKeys.self)
        let container = (try? outer.nestedContainer(keyedBy: CodingKeys.self, forKey: .data)) ?? outer
        // `amount_minor` is the contractual headline; `total_allocated_minor` is
        // the same figure under the web client's name, so it stands in if the
        // headline ever goes missing.
        amountMinor = ((try? container.decodeIfPresent(Int.self, forKey: .amountMinor)) ?? nil)
            ?? ((try? container.decodeIfPresent(Int.self, forKey: .totalAllocatedMinor)) ?? nil)
        amountLeftMinor = try? container.decodeIfPresent(Int.self, forKey: .amountLeftMinor)
        currency = try? container.decodeIfPresent(String.self, forKey: .currency)
        allocations = LenientArrayDecoding.decode(
            CashReceiptAllocation.self,
            from: container,
            forKey: .allocations
        ) ?? []
    }
}

/// Body of `POST /receipts` and `POST /receipts/preview` (backend §4.2).
///
/// `counterparty_user_id` is required; the scope/source filters mirror `/pay`'s
/// names and types exactly (§0.0.10's rule: the parameters that produced a
/// figure on screen are the parameters that act on it). **Deliberate divergence
/// from `/pay`: this contract takes integer `amount_minor`, never `/pay`'s
/// grandfathered major-unit decimal string. Do not copy `PayRequest`'s rules.**
struct CreateCashReceiptRequest: Encodable {
    let counterpartyUserId: Int
    let amountMinor: Int
    var scopeType: Int?
    var scopeId: Int?
    var sourceType: Int?
    var sourceId: Int?

    enum CodingKeys: String, CodingKey {
        case counterpartyUserId = "counterparty_user_id"
        case amountMinor = "amount_minor"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
    }

    /// The idempotency intent, fingerprinted on the same five-filter rule as
    /// `/pay`'s `ExecuteRequestFingerprint` — versioned prefix and all, so a
    /// wire-shape change can retire persisted keys. `formToken` scopes the
    /// intent to one sheet: retries replay, a deliberate identical second
    /// recording is its own intent (the §4 ledger lesson).
    func intent(formToken: String) -> String {
        var parts: [String] = ["receipt-create", "v1", formToken]
        parts.append(String(counterpartyUserId))
        parts.append(String(amountMinor))
        parts.append(scopeType.map(String.init) ?? "-")
        parts.append(scopeId.map(String.init) ?? "-")
        parts.append(sourceType.map(String.init) ?? "-")
        parts.append(sourceId.map(String.init) ?? "-")
        return parts.joined(separator: "|")
    }
}

/// Body of `POST /receipts/{id}/dispute` — the payer's own words, optional.
struct DisputeCashReceiptRequest: Encodable {
    let note: String?
}
