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
        currentUserOwesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserOwesSum)
        currentUserTakesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserTakesSum)
        currentUserOwesByCurrency = Pair.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            forKey: .currentUserOwesByCurrency
        )
        currentUserTakesByCurrency = Pair.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            forKey: .currentUserTakesByCurrency
        )
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
    }

    private static func decodeMinorUnitsByCurrencyIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        forKey key: CodingKeys
    ) -> [String: Int]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        if let stringMap = try? container.decode([String: String].self, forKey: key) {
            return normalizedMinorUnitsByCurrency(from: stringMap)
        }
        if let intMap = try? container.decode([String: Int].self, forKey: key) {
            return normalizedMinorUnitsByCurrency(from: intMap)
        }
        if let doubleMap = try? container.decode([String: Double].self, forKey: key) {
            return normalizedMinorUnitsByCurrency(from: doubleMap)
        }

        return nil
    }

    private static func normalizedMinorUnitsByCurrency(from values: [String: String]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, rawAmount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode),
                  let amount = MoneyCodec.minorUnits(fromMajorString: rawAmount) else {
                continue
            }
            normalized[code] = amount
        }
        return normalized.isEmpty ? nil : normalized
    }

    private static func normalizedMinorUnitsByCurrency(from values: [String: Int]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, amount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = amount
        }
        return normalized.isEmpty ? nil : normalized
    }

    private static func normalizedMinorUnitsByCurrency(from values: [String: Double]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, rawAmount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = MoneyCodec.minorUnits(fromMajorDecimal: Decimal(rawAmount))
        }
        return normalized.isEmpty ? nil : normalized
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

struct PairListResponse: Codable {
    let data: [Pair]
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
