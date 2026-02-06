import Foundation

enum PayMode: String, Codable {
    case all
    case target
}

struct PayTarget: Codable, Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int

    enum CodingKeys: String, CodingKey {
        case sourceType = "source_type"
        case sourceId = "source_id"
    }
}

struct PayPreviewRequest: Codable {
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
}

struct PayExecuteRequest: Codable {
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
    let idempotencyKey: String?

    enum CodingKeys: String, CodingKey {
        case amount, mode, target
        case idempotencyKey = "idempotency_key"
    }
}

struct PayAllocation: Codable, Identifiable, Hashable {
    let obligationId: Int
    let sourceType: ObligationSourceType
    let sourceId: Int
    let creditorId: Int
    let remainingBefore: Int
    let allocateAmount: Int
    let remainingAfter: Int

    var id: Int { obligationId }

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
        case creditorId = "creditor_id"
        case remainingBefore = "remaining_before"
        case allocateAmount = "allocate_amount"
        case remainingAfter = "remaining_after"
    }
}

struct PayPreviewResult: Codable, Hashable {
    let allocations: [PayAllocation]
    let totalAllocated: Int
    let amountLeft: Int

    enum CodingKeys: String, CodingKey {
        case allocations
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
    }
}

struct PayExecutionResult: Codable, Hashable {
    let success: Bool?
    let status: String?
    let message: String?
    let requestedAmount: Int?
    let totalAllocated: Int?
    let amountLeft: Int?
    let allocations: [PayAllocation]?
    let executed: [PaymentExecution]?

    enum CodingKeys: String, CodingKey {
        case success, status, message, allocations, executed
        case requestedAmount = "requested_amount"
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
    }
}

struct PaymentExecution: Codable, Hashable, Identifiable {
    let paymentId: Int
    let obligationId: Int
    let payerId: Int
    let amount: Int
    let paidAt: String?
    let obligationAmount: Int?
    let obligationAmountPaid: Int?
    let obligationRemaining: Int?
    let obligationStatus: Int?
    let idempotencyKey: String?

    var id: Int { paymentId }

    enum CodingKeys: String, CodingKey {
        case paymentId = "payment_id"
        case obligationId = "obligation_id"
        case payerId = "payer_id"
        case amount
        case paidAt = "paid_at"
        case obligationAmount = "obligation_amount"
        case obligationAmountPaid = "obligation_amount_paid"
        case obligationRemaining = "obligation_remaining"
        case obligationStatus = "obligation_status"
        case idempotencyKey = "idempotency_key"
    }
}
