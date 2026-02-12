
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

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ObligationSourceType(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "DEBT":
                self = .debt
                return
            case "EXPENSE":
                self = .expense
                return
            case "EXPENSE_BUNDLE", "BUNDLE", "EXPENSEBUNDLE":
                self = .expenseBundle
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ObligationSourceType.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported obligation source type value.")
        )
    }
    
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

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = ObligationStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "OPEN":
                self = .open
                return
            case "SETTLED":
                self = .settled
                return
            case "CLOSED":
                self = .closed
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            ObligationStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported obligation status value.")
        )
    }
    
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
