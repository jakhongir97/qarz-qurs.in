
import Foundation

// MARK: - Obligation

struct Obligation: Codable, Identifiable, Hashable {
    let id: Int
    let sourceType: ObligationSourceType
    let sourceId: Int
    let groupId: Int
    let payerId: Int
    let recipientId: Int
    let amount: String
    let status: ObligationStatus
    let createdAt: String
    
    enum CodingKeys: String, CodingKey {
        case id, amount, status
        case sourceType = "source_type"
        case sourceId = "source_id"
        case groupId = "group_id"
        case payerId = "payer_id"
        case recipientId = "recipient_id"
        case createdAt = "created_at"
    }
}

enum ObligationSourceType: Int, Codable {
    case expense = 1
    case debt = 2
    case expenseBundle = 3
    
    var title: String {
        switch self {
        case .expense: return "Expense"
        case .debt: return "Debt"
        case .expenseBundle: return "Expense Bundle"
        }
    }
}

enum ObligationStatus: Int, Codable {
    case open = 1
    case settled = 2
    case closed = 3
    
    var title: String {
        switch self {
        case .open: return "Open"
        case .settled: return "Settled"
        case .closed: return "Closed"
        }
    }
}

struct ObligationListResponse: Codable {
    let data: [Obligation]
    let total: Int?
}
