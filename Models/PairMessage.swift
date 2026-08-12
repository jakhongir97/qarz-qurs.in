import Foundation

/// One text message in a 1:1 money thread (backend spec §7). Messages are UGC
/// under the App Store 1.2 regime: the body runs through the SAME decode-time
/// masking registry pass as every other authored field — one registry, never a
/// second masking implementation — and every bubble carries Report.
struct PairMessage: Decodable, Identifiable, Hashable {
    let id: Int
    let pairId: Int?
    let senderId: Int?
    let body: String?
    let contentHidden: Bool
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case pairId = "pair_id"
        case senderId = "sender_id"
        case body
        case contentHidden = "content_hidden"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        pairId = try? container.decodeIfPresent(Int.self, forKey: .pairId)
        senderId = try? container.decodeIfPresent(Int.self, forKey: .senderId)
        contentHidden = (try? container.decode(Bool.self, forKey: .contentHidden)) ?? false
        let rawBody = (try? container.decodeIfPresent(String.self, forKey: .body)) ?? nil
        // The one decode-time masking pass (§13.8.1's defensive rule): the
        // server's sentinel wins, and the local blocked set catches what the
        // presenter's known holes leak.
        body = BlockedContentMasking.maskAuthored(
            rawBody,
            authorId: senderId,
            serverFlagged: contentHidden
        )
        createdAt = try? container.decodeIfPresent(String.self, forKey: .createdAt)
    }

    init(id: Int, pairId: Int?, senderId: Int?, body: String?, createdAt: String?) {
        self.id = id
        self.pairId = pairId
        self.senderId = senderId
        self.body = body
        self.contentHidden = false
        self.createdAt = createdAt
    }
}

/// The §1.6 keyset page for `GET /pairs/{pair}/messages`.
struct PairMessagesPage: Decodable {
    let items: [PairMessage]
    let hasMore: Bool

    enum CodingKeys: String, CodingKey {
        case items
        case data
        case hasMore = "has_more"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        items = LenientArrayDecoding.decode(PairMessage.self, from: container, forKey: .items)
            ?? LenientArrayDecoding.decode(PairMessage.self, from: container, forKey: .data)
            ?? []
        hasMore = (try? container.decodeIfPresent(Bool.self, forKey: .hasMore)) ?? false
    }
}
