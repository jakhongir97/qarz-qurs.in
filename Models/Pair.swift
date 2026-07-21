import Foundation

struct Pair: Codable, Identifiable, Hashable {
    let id: Int
    let userMinId: Int?
    let userMaxId: Int?
    let other: PairUser?
    let users: [PairUser]?
    let currentUserOwesSum: Int?
    let currentUserTakesSum: Int?
    let currentUserOwesByCurrency: [String: Int]?
    let currentUserTakesByCurrency: [String: Int]?
    let currentUserObligations: PairCurrentUserObligations?
    let createdAt: String?
    let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, other, users
        case userMinId = "user_min_id"
        case userMaxId = "user_max_id"
        case currentUserOwesSum = "current_user_owes_sum"
        case currentUserTakesSum = "current_user_takes_sum"
        case currentUserOwesByCurrency = "current_user_owes_by_currency"
        case currentUserTakesByCurrency = "current_user_takes_by_currency"
        case currentUserObligations = "current_user_obligations"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        userMinId = try container.decodeIfPresent(Int.self, forKey: .userMinId)
        userMaxId = try container.decodeIfPresent(Int.self, forKey: .userMaxId)
        other = try container.decodeIfPresent(PairUser.self, forKey: .other)
        users = try container.decodeIfPresent([PairUser].self, forKey: .users)
        currentUserObligations = try container.decodeIfPresent(
            PairCurrentUserObligations.self,
            forKey: .currentUserObligations
        )
        currentUserOwesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserOwesSum)
            ?? currentUserObligations?.owes
        currentUserTakesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserTakesSum)
            ?? currentUserObligations?.takes
        let topLevelOwesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentUserOwesByCurrency
        )
        let topLevelTakesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .currentUserTakesByCurrency
        )
        currentUserOwesByCurrency = topLevelOwesByCurrency ?? currentUserObligations?.owesByCurrency
        currentUserTakesByCurrency = topLevelTakesByCurrency ?? currentUserObligations?.takesByCurrency
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }
}

struct PairCurrentUserObligations: Codable, Hashable {
    let takes: Int?
    let owes: Int?
    let currencyCode: String?
    let takesByCurrency: [String: Int]?
    let owesByCurrency: [String: Int]?

    private enum CodingKeys: String, CodingKey {
        case takes, owes
        case currencyCode = "currency_code"
        case takesByCurrency = "takes_by_currency"
        case owesByCurrency = "owes_by_currency"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        takes = try container.decodeMinorUnitsIfPresent(forKey: .takes)
        owes = try container.decodeMinorUnitsIfPresent(forKey: .owes)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        takesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .takesByCurrency
        )
        owesByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(
            from: container,
            forKey: .owesByCurrency
        )
    }
}

struct PairUser: Codable, Hashable, Identifiable {
    let id: Int
    let fullName: String?

    enum CodingKeys: String, CodingKey {
        case id
        case fullName = "full_name"
    }
}

struct PairListResponse: Decodable {
    let data: [Pair]
    let pagination: APIPagination?

    init(from decoder: Decoder) throws {
        let payload = try FlexibleListPayload<Pair>(from: decoder)
        data = payload.items
        pagination = payload.pagination
    }
}

struct PairEnvelope: Codable {
    let pair: Pair
}

struct PairDueSummary: Codable, Hashable {
    let pairId: Int
    let actorId: Int
    let otherUserId: Int
    let totalDue: Int

    enum CodingKeys: String, CodingKey {
        case pairId = "pair_id"
        case actorId = "actor_id"
        case otherUserId = "other_user_id"
        case totalDue = "total_due"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pairId = try container.decode(Int.self, forKey: .pairId)
        actorId = try container.decode(Int.self, forKey: .actorId)
        otherUserId = try container.decode(Int.self, forKey: .otherUserId)
        totalDue = try container.decodeMinorUnits(forKey: .totalDue)
    }
}

struct PairHistoryResponse: Decodable {
    let pair: Pair?
    let due: PairDueSummary?
    let data: [PairHistoryItem]
    let pagination: PairHistoryPagination?

    private enum CodingKeys: String, CodingKey {
        case pair
        case due
        case data
        case pagination
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pair = try container.decodeIfPresent(Pair.self, forKey: .pair)
        due = try container.decodeIfPresent(PairDueSummary.self, forKey: .due)
        data = try container.decode([PairHistoryItem].self, forKey: .data)
        pagination = try container.decodeIfPresent(PairHistoryPagination.self, forKey: .pagination)
    }
}

struct PairHistoryPagination: Decodable, Hashable {
    let limit: Int?
    let nextCursor: String?
    let hasMore: Bool
    let total: Int?

    private enum CodingKeys: String, CodingKey {
        case limit
        case nextCursor = "next_cursor"
        case hasMore = "has_more"
        case total
        case hasMorePages = "has_more_pages"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        limit = Self.decodeIntIfPresent(from: container, forKey: .limit)
        nextCursor = try container.decodeIfPresent(String.self, forKey: .nextCursor)
        total = Self.decodeIntIfPresent(from: container, forKey: .total)
        hasMore = Self.decodeBoolIfPresent(from: container, forKey: .hasMore)
            ?? Self.decodeBoolIfPresent(from: container, forKey: .hasMorePages)
            ?? (nextCursor?.isEmpty == false)
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }

    private static func decodeBoolIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Bool? {
        if let boolValue = try? container.decodeIfPresent(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue != 0
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            switch stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes":
                return true
            case "0", "false", "no":
                return false
            default:
                return nil
            }
        }
        return nil
    }
}

struct PairHistoryItem: Decodable, Identifiable, Hashable {
    let type: String
    let id: Int
    let pairId: Int?
    let eventAt: String?
    let detailUrl: String?
    let title: String
    let amount: Int?
    let currencyCode: String?
    let status: Int?
    let statusLabel: String?
    let borrowRequest: BorrowRequest?
    let cashPaymentRequest: CashPaymentRequest?

    var stableId: String { "\(normalizedType)-\(id)-\(eventAt ?? "")" }

    var logicalId: String { "\(normalizedType)-\(id)" }

    var normalizedType: String {
        type
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .lowercased()
    }

    var canOpenDetail: Bool {
        normalizedType == "expense" ||
            normalizedType == "debt" ||
            normalizedType == "obligation_consolidation"
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case id
        case pairId = "pair_id"
        case eventAt = "event_at"
        case detailUrl = "detail_url"
        case title
        case amount
        case currencyCode = "currency_code"
        case status
        case statusLabel = "status_label"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedType = try container.decode(String.self, forKey: .type)
        type = decodedType
        id = try container.decode(Int.self, forKey: .id)
        pairId = try container.decodeIfPresent(Int.self, forKey: .pairId)
        eventAt = try container.decode(String.self, forKey: .eventAt)
        detailUrl = try container.decodeIfPresent(String.self, forKey: .detailUrl)
        // Cash-payment history entries currently have no title; the UI supplies a type-based fallback.
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        currencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .currencyCode)
        )
        status = Self.decodeFlexibleIntIfPresent(from: container, forKey: .status)
        statusLabel = try container.decodeIfPresent(String.self, forKey: .statusLabel)
        let normalizedType = decodedType
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .lowercased()
        borrowRequest = normalizedType == "borrow_request"
            ? try BorrowRequest(from: decoder)
            : nil
        cashPaymentRequest = normalizedType == "cash_payment_request"
            ? try CashPaymentRequest(from: decoder)
            : nil
    }

    private static func decodeFlexibleIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }
}
