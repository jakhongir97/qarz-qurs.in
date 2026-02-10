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

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        payerId = try container.decode(Int.self, forKey: .payerId)
        amount = try container.decodeMinorUnits(forKey: .amount)
        paidAt = try container.decodeIfPresent(String.self, forKey: .paidAt)
        allocations = try container.decodeIfPresent([ExpensePaymentAllocation].self, forKey: .allocations) ?? []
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

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        debtorId = try container.decode(Int.self, forKey: .debtorId)
        creditorId = try container.decode(Int.self, forKey: .creditorId)
        amount = try container.decodeMinorUnits(forKey: .amount)
    }
}
