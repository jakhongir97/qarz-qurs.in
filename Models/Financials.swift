
import Foundation

// MARK: - Debt Mode

enum DebtMode: Int, Codable, CaseIterable {
    case collectOnly = 1
    case repayExact = 2
    
    var title: String {
        switch self {
        case .collectOnly: return "Collect Only"
        case .repayExact: return "Repay Exact"
        }
    }
}

// MARK: - Expense

struct Expense: Codable, Identifiable, Hashable {
    let id: Int
    let groupId: Int
    let creatorId: Int
    let bundleId: Int?
    let title: String
    let note: String?
    let status: ExpenseStatus
    let splitType: SplitType
    let plannedAmount: Int
    let totalPaid: Int
    
    enum CodingKeys: String, CodingKey {
        case id, title, note, status
        case groupId = "group_id"
        case creatorId = "creator_id"
        case bundleId = "bundle_id"
        case splitType = "split_type"
        case plannedAmount = "planned_amount"
        case totalPaid = "total_paid"
    }
}

struct ExpenseListResponse: Codable {
    let data: [Expense]
}

struct ExpenseResponse: Codable {
    let data: Expense
}

// MARK: - Debt

struct Debt: Codable, Identifiable, Hashable {
    let id: Int
    let groupId: Int
    let creatorId: Int
    let borrowerId: Int
    let title: String
    let note: String?
    let mode: DebtMode
    let splitType: SplitType
    let perMemberAmount: String?
    let targetAmount: String?
    let status: DebtStatus
    let finalizedAmount: String?
    let finalizedAt: String?
    let participants: [DebtParticipant]?
    let contributions: [DebtContribution]?
    let repayments: [DebtRepayment]?
    
    enum CodingKeys: String, CodingKey {
        case id, title, note, status, mode
        case groupId = "group_id"
        case creatorId = "creator_id"
        case borrowerId = "borrower_id"
        case splitType = "split_type"
        case perMemberAmount = "per_member_amount"
        case targetAmount = "target_amount"
        case finalizedAmount = "finalized_amount"
        case finalizedAt = "finalized_at"
        case participants, contributions, repayments
    }
}

struct DebtParticipant: Codable, Identifiable, Hashable {
    var id: Int { userId }
    let userId: Int
    let plannedAmount: String?
    let status: ParticipantStatus
    
    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case plannedAmount = "planned_amount"
        case status
    }
}

struct DebtContribution: Codable, Identifiable, Hashable {
    let id: Int
    let payerId: Int
    let amount: Double
    let paidAt: String
    
    enum CodingKeys: String, CodingKey {
        case id, amount
        case payerId = "payer_id"
        case paidAt = "paid_at"
    }
}

struct DebtRepayment: Codable, Identifiable, Hashable {
    let id: Int
    let payerId: Int
    let creditorId: Int
    let amount: Double
    let paidAt: String
    
    enum CodingKeys: String, CodingKey {
        case id, amount
        case payerId = "payer_id"
        case creditorId = "creditor_id"
        case paidAt = "paid_at"
    }
}

enum ParticipantStatus: Int, Codable {
    case pending = 1
    case accepted = 2
    case rejected = 3
    case fulfilled = 4
}

struct DebtListResponse: Codable {
    let data: [Debt]
}

struct DebtResponse: Codable {
    let data: Debt
}
