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
