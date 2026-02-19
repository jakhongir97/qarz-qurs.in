
import Foundation

// MARK: - Group

struct AppGroup: Codable, Identifiable, Hashable {
    let id: Int
    let title: String
    let description: String?
    let status: GroupStatus
    let ownerId: Int
    let currentUserOwesSum: Int?
    let currentUserTakesSum: Int?
    let currentUserOwesByCurrency: [String: Int]?
    let currentUserTakesByCurrency: [String: Int]?
    let currentUserObligations: GroupCurrentUserObligations?
    let createdAt: String?
    let members: [GroupMember]? // Optional summary
    
    enum CodingKeys: String, CodingKey {
        case id, title, description, status, members
        case ownerId = "owner_id"
        case currentUserOwesSum = "current_user_owes_sum"
        case currentUserTakesSum = "current_user_takes_sum"
        case currentUserOwesByCurrency = "current_user_owes_by_currency"
        case currentUserTakesByCurrency = "current_user_takes_by_currency"
        case currentUserObligations = "current_user_obligations"
        case createdAt = "created_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        description = try container.decodeIfPresent(String.self, forKey: .description)
        status = try container.decodeIfPresent(GroupStatus.self, forKey: .status) ?? .active
        ownerId = try container.decodeIfPresent(Int.self, forKey: .ownerId) ?? 0
        currentUserOwesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserOwesSum)
        currentUserTakesSum = try container.decodeMinorUnitsIfPresent(forKey: .currentUserTakesSum)
        currentUserOwesByCurrency = AppGroup.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            forKey: .currentUserOwesByCurrency
        )
        currentUserTakesByCurrency = AppGroup.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            forKey: .currentUserTakesByCurrency
        )
        currentUserObligations = try container.decodeIfPresent(GroupCurrentUserObligations.self, forKey: .currentUserObligations)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        members = try container.decodeIfPresent([GroupMember].self, forKey: .members)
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

struct GroupCurrentUserObligations: Codable, Hashable {
    let takes: Int?
    let owes: Int?

    private enum CodingKeys: String, CodingKey {
        case takes, owes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        takes = try container.decodeMinorUnitsIfPresent(forKey: .takes)
        owes = try container.decodeMinorUnitsIfPresent(forKey: .owes)
    }
}

struct GroupListResponse: Codable {
    let data: [AppGroup]
    let current_page: Int?
    let total: Int?
}

struct GroupResponse: Codable {
    let data: AppGroup
}

// MARK: - Group Member

struct GroupMember: Codable, Identifiable, Hashable {
    let userId: Int
    let fullName: String?
    let firstName: String?
    let lastName: String?
    let role: GroupRole
    let status: MemberStatus
    let joinedAt: String?
    
    // Since API returns flat structure for member lists mostly
    // We might need to map user info if included, but per spec "members" list returns:
    // { user_id, role, status, joined_at }
    
    var id: Int { userId } // Identifiable conformation
    
    enum CodingKeys: String, CodingKey {
        case role, status
        case userId = "user_id"
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
        case joinedAt = "joined_at"
        case user
    }

    enum UserKeys: String, CodingKey {
        case id
        case fullName = "full_name"
        case firstName = "first_name"
        case lastName = "last_name"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let userContainer = try? container.nestedContainer(keyedBy: UserKeys.self, forKey: .user)

        let directUserId = Self.decodeIntIfPresent(from: container, forKey: .userId)
        let nestedUserId = userContainer.flatMap { Self.decodeIntIfPresent(from: $0, forKey: .id) }
        userId = directUserId ?? nestedUserId ?? 0

        let directFullName = try container.decodeIfPresent(String.self, forKey: .fullName)
        let nestedFullName = try userContainer?.decodeIfPresent(String.self, forKey: .fullName)

        let directFirstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        let directLastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        let nestedFirstName = try userContainer?.decodeIfPresent(String.self, forKey: .firstName)
        let nestedLastName = try userContainer?.decodeIfPresent(String.self, forKey: .lastName)

        firstName = Self.cleanNamePart(directFirstName) ?? Self.cleanNamePart(nestedFirstName)
        lastName = Self.cleanNamePart(directLastName) ?? Self.cleanNamePart(nestedLastName)
        fullName = Self.composeFullName(
            preferredFullName: directFullName ?? nestedFullName,
            firstName: firstName,
            lastName: lastName
        )

        role = (try? container.decode(GroupRole.self, forKey: .role)) ?? .member
        status = (try? container.decode(MemberStatus.self, forKey: .status)) ?? .active
        joinedAt = try container.decodeIfPresent(String.self, forKey: .joinedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(userId, forKey: .userId)
        try container.encodeIfPresent(fullName, forKey: .fullName)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encode(role, forKey: .role)
        try container.encode(status, forKey: .status)
        try container.encodeIfPresent(joinedAt, forKey: .joinedAt)
    }

    var resolvedFullName: String? {
        Self.composeFullName(
            preferredFullName: fullName,
            firstName: firstName,
            lastName: lastName
        )
    }

    private static func cleanNamePart(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func composeFullName(
        preferredFullName: String?,
        firstName: String?,
        lastName: String?
    ) -> String? {
        if let preferred = cleanNamePart(preferredFullName) {
            return preferred
        }

        let parts = [firstName, lastName].compactMap { cleanNamePart($0) }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " ")
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let value = try? container.decodeIfPresent(Int.self, forKey: key) {
            return value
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

struct GroupMemberListResponse: Codable {
    let data: [GroupMember]
}

struct AddedMembersResponse: Codable {
    let data: AddedMembersData
}

struct AddedMembersData: Codable {
    let added: [GroupMember]
    let failed: [FailedMember]?
}

struct FailedMember: Codable {
    let userId: Int
    let message: String
    let code: String
    
    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case message, code
    }
}
