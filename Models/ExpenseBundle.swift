
import Foundation

struct ExpenseBundle: Codable, Identifiable, Hashable {
    let id: Int
    let groupId: Int
    let creatorId: Int
    let title: String
    let note: String?
    let status: BundleStatus
    let finalizedAt: String?
    let settledAt: String?
    let createdAt: String
    let expenses: [Expense]?
    let summary: BundleSummary?
    
    enum CodingKeys: String, CodingKey {
        case id, title, note, status, expenses, summary
        case groupId = "group_id"
        case creatorId = "creator_id"
        case finalizedAt = "finalized_at"
        case settledAt = "settled_at"
        case createdAt = "created_at"
    }
}

struct BundleSummary: Codable, Hashable {
    let expensesCount: Int
    let totalPlannedAmount: Int
    let totalPaid: Int
    let currencyCode: String?

    enum CodingKeys: String, CodingKey {
        case expensesCount = "expenses_count"
        case totalPlannedAmount = "total_planned_amount"
        case totalPaid = "total_paid"
        case currencyCode = "currency_code"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        expensesCount = try container.decodeIfPresent(Int.self, forKey: .expensesCount) ?? 0
        totalPlannedAmount = try container.decodeMinorUnits(forKey: .totalPlannedAmount)
        totalPaid = try container.decodeMinorUnits(forKey: .totalPaid)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
    }
}

enum BundleStatus: Int, Codable {
    case draft = 1
    case finalized = 2
    case settled = 3

    init(from decoder: Decoder) throws {
        let raw = try decodeEnumRawValue(from: decoder)
        if let intValue = raw.intValue, let mapped = BundleStatus(rawValue: intValue) {
            self = mapped
            return
        }
        if let stringValue = raw.stringValue {
            switch normalizedEnumKey(stringValue) {
            case "DRAFT":
                self = .draft
                return
            case "ACTIVE", "FINALIZED":
                self = .finalized
                return
            case "SETTLED":
                self = .settled
                return
            default:
                break
            }
        }
        throw DecodingError.typeMismatch(
            BundleStatus.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported expense bundle status value.")
        )
    }
    
    var title: String {
        switch self {
        case .draft: return "Draft"
        case .finalized: return "Finalized"
        case .settled: return "Settled"
        }
    }
}

struct BundleListResponse: Codable {
    let data: [ExpenseBundle]
}

struct BundleResponse: Codable {
    let data: ExpenseBundle
}
