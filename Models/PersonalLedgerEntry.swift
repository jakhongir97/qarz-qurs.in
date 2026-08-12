import Foundation

/// Which way the money runs on a notebook entry, in the server's own integers
/// (backend spec §3.1). Decoded leniently: a value this build does not know
/// costs the direction caption, never the row.
enum LedgerDirection: Int, Codable, Hashable, CaseIterable {
    case theyOweMe = 1
    case iOweThem = 2
}

/// One row of the user's private notebook (backend spec §3, Cut 1).
///
/// NOT an obligation: nothing here is signed, carries no acceptance document,
/// and the named counterparty never learns the entry exists. Status semantics
/// (spec §3.1): 1 UNCONFIRMED is the living entry; 4 SETTLED and 5 VOID are
/// terminal; 2 CLAIM_PENDING and 3 CONVERTED belong to Cut 2 and decode here
/// only so a flag-flipped server can never break the list.
///
/// Every field except `id` decodes tolerantly (`try?` per field — the §19.1
/// rule): one bad row must never empty the notebook, and an unknown status or
/// direction costs its caption, not the screen.
/// `Codable`, not merely `Decodable`: the offline snapshot store (§7) writes
/// these rows back out. `encode(to:)` synthesizes from the same CodingKeys the
/// tolerant decoder reads, so a round trip through disk is lossless.
struct PersonalLedgerEntry: Codable, Identifiable, Hashable {
    enum Status: Int, Codable, Hashable {
        case unconfirmed = 1
        case claimPending = 2
        case converted = 3
        case settled = 4
        case void = 5
    }

    let id: Int
    let counterpartyName: String?
    let counterpartyPhone: String?
    private let directionRaw: Int?
    let amountMinor: Int?
    let currency: String?
    let settledMinor: Int?
    let dueDate: String?
    let note: String?
    private let statusRaw: Int?
    let createdAt: String?
    let updatedAt: String?
    /// The token that survives a lost 201 (§0.0.23). Minted on this phone for
    /// every locally-written row and echoed back verbatim on the server's copy,
    /// so a row whose upload succeeded while the response never arrived is
    /// recognised on the next launch instead of posted a second time. Nil on
    /// anything the server authored on its own.
    let clientRef: String?

    var direction: LedgerDirection? {
        directionRaw.flatMap(LedgerDirection.init(rawValue:))
    }

    var status: Status? {
        statusRaw.flatMap(Status.init(rawValue:))
    }

    /// The living, act-on-able state. An UNKNOWN status is deliberately not
    /// open: settle/void/edit against a state this build cannot name invites
    /// 409s the user cannot interpret.
    var isOpen: Bool {
        status == .unconfirmed
    }

    var remainingMinor: Int {
        max((amountMinor ?? 0) - (settledMinor ?? 0), 0)
    }

    enum CodingKeys: String, CodingKey {
        case id
        case counterpartyName = "counterparty_name"
        case counterpartyPhone = "counterparty_phone"
        case directionRaw = "direction"
        case amountMinor = "amount_minor"
        case currency
        case settledMinor = "settled_minor"
        case dueDate = "due_date"
        case note
        case statusRaw = "status"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case clientRef = "client_ref"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        counterpartyName = try? container.decodeIfPresent(String.self, forKey: .counterpartyName)
        counterpartyPhone = try? container.decodeIfPresent(String.self, forKey: .counterpartyPhone)
        directionRaw = try? container.decodeIfPresent(Int.self, forKey: .directionRaw)
        amountMinor = try? container.decodeIfPresent(Int.self, forKey: .amountMinor)
        currency = try? container.decodeIfPresent(String.self, forKey: .currency)
        settledMinor = try? container.decodeIfPresent(Int.self, forKey: .settledMinor)
        dueDate = try? container.decodeIfPresent(String.self, forKey: .dueDate)
        note = try? container.decodeIfPresent(String.self, forKey: .note)
        statusRaw = try? container.decodeIfPresent(Int.self, forKey: .statusRaw)
        createdAt = try? container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try? container.decodeIfPresent(String.self, forKey: .updatedAt)
        clientRef = try? container.decodeIfPresent(String.self, forKey: .clientRef)
    }

    init(
        id: Int,
        counterpartyName: String?,
        counterpartyPhone: String? = nil,
        direction: LedgerDirection? = .theyOweMe,
        amountMinor: Int?,
        currency: String? = "UZS",
        settledMinor: Int? = 0,
        dueDate: String? = nil,
        note: String? = nil,
        status: Status? = .unconfirmed,
        createdAt: String? = nil,
        updatedAt: String? = nil,
        // Last, and defaulted: `LocalLedgerNotebook` and the fixtures call this
        // initializer positionally, and a new parameter anywhere earlier would
        // break every one of them for a field only the migration path fills.
        clientRef: String? = nil
    ) {
        self.id = id
        self.counterpartyName = counterpartyName
        self.counterpartyPhone = counterpartyPhone
        self.directionRaw = direction?.rawValue
        self.amountMinor = amountMinor
        self.currency = currency
        self.settledMinor = settledMinor
        self.dueDate = dueDate
        self.note = note
        self.statusRaw = status?.rawValue
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.clientRef = clientRef
    }
}

/// The §1.6 keyset page: `{items, has_more, total_count}`. Items decode through
/// the lenient path; `has_more` and `total_count` tolerate absence (an older or
/// newer server must never blank the notebook).
struct PersonalLedgerEntriesPage: Decodable {
    let items: [PersonalLedgerEntry]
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
        items = LenientArrayDecoding.decode(PersonalLedgerEntry.self, from: container, forKey: .items)
            ?? LenientArrayDecoding.decode(PersonalLedgerEntry.self, from: container, forKey: .data)
            ?? []
        hasMore = (try? container.decodeIfPresent(Bool.self, forKey: .hasMore)) ?? false
        totalCount = try? container.decodeIfPresent(Int.self, forKey: .totalCount)
    }
}

/// Body of `POST /me/ledger-entries` (spec §3.2). Amounts are integer minor
/// units on this contract — the §1.8 rule for every NEW route; never the major
/// decimal string `POST /pay` grandfathers.
///
/// Two shapes, two initializers, and that is the whole enforcement mechanism for
/// §0.0.23. `init(counterpartyName:…)` is the live create and cannot name the
/// four migration fields at all; `init(migrating:)` is the replay of a row that
/// was written on this phone and fills them together. The server accepts
/// `settled_minor` and `status` ONLY alongside `client_created_at` (§0.0.23 —
/// without it they are silently ignored), so binding them to one construction
/// site is what makes it impossible for a live create to post itself
/// pre-settled. Nil optionals are dropped by the synthesized encoder, so no
/// hand-written `encode(to:)` is needed to keep them off a live body.
struct CreateLedgerEntryRequest: Encodable {
    let counterpartyName: String
    let counterpartyPhone: String?
    let direction: Int
    let amountMinor: Int
    let currency: String
    let dueDate: String?
    let note: String?
    /// ISO-8601. Becomes the row's `created_at`, so a note written in May does
    /// not resurface as today (§0.0.23).
    let clientCreatedAt: String?
    /// Opaque, ≤64 chars, echoed back on the entry.
    let clientRef: String?
    let settledMinor: Int?
    /// 1, 4 or 5 only — the three states a locally-held row can be in.
    let status: Int?

    enum CodingKeys: String, CodingKey {
        case counterpartyName = "counterparty_name"
        case counterpartyPhone = "counterparty_phone"
        case direction
        case amountMinor = "amount_minor"
        case currency
        case dueDate = "due_date"
        case note
        case clientCreatedAt = "client_created_at"
        case clientRef = "client_ref"
        case settledMinor = "settled_minor"
        case status
    }

    /// A create the user is making right now.
    init(
        counterpartyName: String,
        counterpartyPhone: String?,
        direction: Int,
        amountMinor: Int,
        currency: String,
        dueDate: String?,
        note: String?
    ) {
        self.counterpartyName = counterpartyName
        self.counterpartyPhone = counterpartyPhone
        self.direction = direction
        self.amountMinor = amountMinor
        self.currency = currency
        self.dueDate = dueDate
        self.note = note
        self.clientCreatedAt = nil
        self.clientRef = nil
        self.settledMinor = nil
        self.status = nil
    }

    /// The §0.0.23 replay of one on-device row, settled state and original date
    /// included, in a single call instead of three.
    ///
    /// Failable rather than lenient: a row missing the name, the amount or its
    /// own `created_at` cannot be replayed faithfully, and the honest outcome is
    /// to leave it on the phone — where it still renders and still works —
    /// rather than to upload a distorted copy that the user can never correct
    /// back. `created_at` is also the field that licenses `settled_minor` and
    /// `status`, so its absence disqualifies the whole row, not just the date.
    init?(migrating entry: PersonalLedgerEntry) {
        guard let counterpartyName = entry.counterpartyName, !counterpartyName.isEmpty,
              let amountMinor = entry.amountMinor, amountMinor > 0,
              let clientCreatedAt = entry.createdAt, !clientCreatedAt.isEmpty else {
            return nil
        }
        self.counterpartyName = counterpartyName
        self.counterpartyPhone = entry.counterpartyPhone
        self.direction = (entry.direction ?? .theyOweMe).rawValue
        self.amountMinor = amountMinor
        self.currency = entry.currency ?? "UZS"
        self.dueDate = entry.dueDate
        self.note = entry.note
        self.clientCreatedAt = clientCreatedAt
        self.clientRef = entry.clientRef.map { String($0.prefix(64)) }
        // Clamped to the amount because that is the server's own bound
        // (`settled_minor` ≤ `amount_minor`); a file hand-edited or written by
        // an older build must not turn a replay into a 422 the user cannot see.
        self.settledMinor = min(max(entry.settledMinor ?? 0, 0), amountMinor)
        switch entry.status {
        case .unconfirmed, .settled, .void:
            self.status = entry.status?.rawValue
        default:
            // 2 CLAIM_PENDING and 3 CONVERTED are not accepted here and cannot
            // occur on a row this phone authored. Omitting the key lets the
            // server apply its own default rather than refusing the row.
            self.status = nil
        }
    }
}

/// Body of `PATCH /me/ledger-entries/{id}` — any §3.1 writable field; only
/// status-1 entries accept it (else 409 `ledger.not_editable`).
///
/// The three nullable fields are encoded as EXPLICIT nulls rather than omitted.
/// Swift's synthesized encoder skips a nil optional entirely, which the server
/// reads as "not supplied" — so clearing a due date, a note or a phone number
/// in the edit form silently kept the old value, and the local due-date
/// reminder went on firing for a date the user had just deleted. The form
/// always shows every field, so sending the whole record is the honest shape.
struct UpdateLedgerEntryRequest: Encodable {
    var counterpartyName: String?
    var counterpartyPhone: String?
    var direction: Int?
    var amountMinor: Int?
    var currency: String?
    var dueDate: String?
    var note: String?

    enum CodingKeys: String, CodingKey {
        case counterpartyName = "counterparty_name"
        case counterpartyPhone = "counterparty_phone"
        case direction
        case amountMinor = "amount_minor"
        case currency
        case dueDate = "due_date"
        case note
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        // Required-by-the-form fields: omitted when absent, never nulled.
        try container.encodeIfPresent(counterpartyName, forKey: .counterpartyName)
        try container.encodeIfPresent(direction, forKey: .direction)
        try container.encodeIfPresent(amountMinor, forKey: .amountMinor)
        try container.encodeIfPresent(currency, forKey: .currency)

        // Clearable fields: an explicit null IS the instruction.
        if let counterpartyPhone {
            try container.encode(counterpartyPhone, forKey: .counterpartyPhone)
        } else {
            try container.encodeNil(forKey: .counterpartyPhone)
        }
        if let dueDate {
            try container.encode(dueDate, forKey: .dueDate)
        } else {
            try container.encodeNil(forKey: .dueDate)
        }
        if let note {
            try container.encode(note, forKey: .note)
        } else {
            try container.encodeNil(forKey: .note)
        }
    }
}

/// Body of `POST /me/ledger-entries/{id}/settle`. Nil amount = the server's
/// default, the full remainder.
struct SettleLedgerEntryRequest: Encodable {
    let amountMinor: Int?

    enum CodingKeys: String, CodingKey {
        case amountMinor = "amount_minor"
    }
}
