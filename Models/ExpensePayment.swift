import Foundation

struct ExpensePayment: Codable, Identifiable, Hashable {
    let id: Int
    let payerId: Int
    let amount: Int
    let paidAt: String?
    let allocations: [ExpensePaymentAllocation]

    enum CodingKeys: String, CodingKey {
        case id, amount, allocations
        case payerId = "payer_id"
        case paidAt = "paid_at"
    }
}

struct ExpensePaymentAllocation: Codable, Identifiable, Hashable {
    let obligationId: Int
    let debtorId: Int
    let creditorId: Int
    let amount: Int

    var id: Int { obligationId }

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case debtorId = "debtor_id"
        case creditorId = "creditor_id"
        case amount
    }
}
