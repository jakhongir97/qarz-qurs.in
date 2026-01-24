
import Foundation

struct ExpenseBundle: Codable, Identifiable, Hashable {
    let id: Int
    let groupId: Int
    let creatorId: Int
    let title: String
    let note: String?
    let status: BundleStatus
    let finalizedAt: String?
    let createdAt: String
    let expenses: [Expense]?
    
    enum CodingKeys: String, CodingKey {
        case id, title, note, status, expenses
        case groupId = "group_id"
        case creatorId = "creator_id"
        case finalizedAt = "finalized_at"
        case createdAt = "created_at"
    }
}

enum BundleStatus: Int, Codable {
    case open = 1
    case finalized = 2
    case archived = 3
    
    var title: String {
        switch self {
        case .open: return "Open"
        case .finalized: return "Finalized"
        case .archived: return "Archived"
        }
    }
}

struct BundleListResponse: Codable {
    let data: [ExpenseBundle]
}

struct BundleResponse: Codable {
    let data: ExpenseBundle
}
