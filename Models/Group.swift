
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
        currentUserObligations = try container.decodeIfPresent(GroupCurrentUserObligations.self, forKey: .currentUserObligations)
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
        members = try container.decodeIfPresent([GroupMember].self, forKey: .members)
    }
}

struct GroupCurrentUserObligations: Codable, Hashable {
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
        let preferred = cleanNamePart(preferredFullName)
        let parts = [firstName, lastName].compactMap { cleanNamePart($0) }
        let combined = parts.isEmpty ? nil : parts.joined(separator: " ")

        if let preferred, let combined {
            // Some payloads provide a one-word full_name (often surname only)
            // while first_name/last_name are both available.
            if preferredWordCount(preferred) < preferredWordCount(combined) {
                return combined
            }
            return preferred
        }

        return preferred ?? combined
    }

    private static func preferredWordCount(_ value: String) -> Int {
        value.split(whereSeparator: \.isWhitespace).count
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
