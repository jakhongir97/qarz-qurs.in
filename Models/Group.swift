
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
    let currentUserObligations: GroupCurrentUserObligations?
    let createdAt: String?
    let members: [GroupMember]? // Optional summary
    
    enum CodingKeys: String, CodingKey {
        case id, title, description, status, members
        case ownerId = "owner_id"
        case currentUserOwesSum = "current_user_owes_sum"
        case currentUserTakesSum = "current_user_takes_sum"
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
        currentUserObligations = try container.decodeIfPresent(GroupCurrentUserObligations.self, forKey: .currentUserObligations)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        members = try container.decodeIfPresent([GroupMember].self, forKey: .members)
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
        case joinedAt = "joined_at"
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
