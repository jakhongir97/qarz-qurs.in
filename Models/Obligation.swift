
import Foundation

// MARK: - Obligation

struct Obligation: Codable, Identifiable, Hashable {
    let id: Int
    let sourceType: ObligationSourceType
    let sourceId: Int
    let scopeId: Int?
    let payerId: Int?
    let recipientId: Int?
    let amount: String
    let status: ObligationStatus
    let createdAt: String
    
    enum CodingKeys: String, CodingKey {
        case id, amount, status
        case sourceType = "source_type"
        case sourceId = "source_id"
        case scopeId = "scope_id"
        case payerId = "payer_id"
        case recipientId = "recipient_id"
        case createdAt = "created_at"
    }
}

enum ObligationSourceType: Int, Codable {
    case debt = 1
    case expense = 2
    case expenseBundle = 3
    
    var title: String {
        switch self {
        case .debt: return "Debt"
        case .expense: return "Expense"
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
