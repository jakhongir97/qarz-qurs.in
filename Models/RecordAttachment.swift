import Foundation

/// One photo pinned to a money record (backend spec §6): a receipt, a handover
/// shot, the market stall's notebook page. Existence (the count) rides record
/// payloads; content only ever arrives through the signed-URL redirect.
struct RecordAttachment: Codable, Identifiable, Hashable {
    /// The server's own attachable vocabulary (§6). Raw strings on the wire.
    enum AttachableType: String, Codable, Hashable {
        case debt
        case expense
        case ledgerEntry = "ledger_entry"
        case receipt
    }

    let id: Int
    let ownerId: Int?
    private let attachableTypeRaw: String?
    let attachableId: Int?
    let mime: String?
    let bytes: Int?
    let createdAt: String?

    var attachableType: AttachableType? {
        attachableTypeRaw.flatMap(AttachableType.init(rawValue:))
    }

    enum CodingKeys: String, CodingKey {
        case id
        case ownerId = "owner_id"
        case attachableTypeRaw = "attachable_type"
        case attachableId = "attachable_id"
        case mime
        case bytes
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        ownerId = try? container.decodeIfPresent(Int.self, forKey: .ownerId)
        attachableTypeRaw = try? container.decodeIfPresent(String.self, forKey: .attachableTypeRaw)
        attachableId = try? container.decodeIfPresent(Int.self, forKey: .attachableId)
        mime = try? container.decodeIfPresent(String.self, forKey: .mime)
        bytes = try? container.decodeIfPresent(Int.self, forKey: .bytes)
        createdAt = try? container.decodeIfPresent(String.self, forKey: .createdAt)
    }

    init(
        id: Int,
        ownerId: Int? = nil,
        attachableType: AttachableType?,
        attachableId: Int? = nil,
        mime: String? = "image/jpeg",
        bytes: Int? = nil,
        createdAt: String? = nil
    ) {
        self.id = id
        self.ownerId = ownerId
        self.attachableTypeRaw = attachableType?.rawValue
        self.attachableId = attachableId
        self.mime = mime
        self.bytes = bytes
        self.createdAt = createdAt
    }
}

/// The list shape for a record's attachments; lenient like every list.
struct RecordAttachmentsPage: Decodable {
    let items: [RecordAttachment]

    enum CodingKeys: String, CodingKey {
        case items
        case data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = LenientArrayDecoding.decode(RecordAttachment.self, from: container, forKey: .items)
            ?? LenientArrayDecoding.decode(RecordAttachment.self, from: container, forKey: .data)
            ?? []
    }
}
