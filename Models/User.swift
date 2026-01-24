
import Foundation

// MARK: - Auth

struct LoginResponse: Codable {
    let token: String
    let user: User
}

struct OTPRequestResponse: Codable {
    let message: String
    let phone: String?
}

// MARK: - User

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let phone: String?
    let firstName: String?
    let lastName: String?
    let role: String?
    let status: UserStatus?
    
    enum CodingKeys: String, CodingKey {
        case id, phone, role, status
        case firstName = "first_name"
        case lastName = "last_name"
    }
    
    var fullName: String {
        [firstName, lastName].compactMap { $0 }.joined(separator: " ")
    }
    
    // For manual init if needed
    init(id: Int, phone: String?, firstName: String?, lastName: String?, role: String?, status: UserStatus?) {
        self.id = id
        self.phone = phone
        self.firstName = firstName
        self.lastName = lastName
        self.role = role
        self.status = status
    }
}

struct UserListResponse: Codable {
    let data: [User]
    let total: Int
}
