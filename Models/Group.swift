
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
}

struct GroupCurrentUserObligations: Codable, Hashable {
    let takes: Int?
    let owes: Int?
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
