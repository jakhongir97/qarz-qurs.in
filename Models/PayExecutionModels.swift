import Foundation

struct PayAllocation: Codable, Identifiable, Hashable {
    let obligationId: Int
    let sourceType: ObligationSourceType
    let sourceId: Int
    let sourceTitle: String?
    let creditorId: Int
    let remainingBefore: Int
    let allocateAmount: Int
    let remainingAfter: Int

    var id: Int { obligationId }

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
        case sourceTitle = "source_title"
        case creditorId = "creditor_id"
        case remainingBefore = "remaining_before"
        case allocateAmount = "allocate_amount"
        case remainingAfter = "remaining_after"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        sourceType = try container.decode(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decode(Int.self, forKey: .sourceId)
        sourceTitle = try container.decodeIfPresent(String.self, forKey: .sourceTitle)
        creditorId = try container.decode(Int.self, forKey: .creditorId)
        remainingBefore = try container.decodeMinorUnits(forKey: .remainingBefore)
        allocateAmount = try container.decodeMinorUnits(forKey: .allocateAmount)
        remainingAfter = try container.decodeMinorUnits(forKey: .remainingAfter)
    }
}

struct PayPreviewResult: Codable, Hashable {
    let allocations: [PayAllocation]
    let totalAllocated: Int
    let amountLeft: Int
    let requestedPayAmount: Int?
    let totalAllocatedPayAmount: Int?
    let amountLeftPayAmount: Int?
    let sourceCurrencyCode: String?
    let payCurrencyCode: String?
    let fxRate: String?
    let reviewToken: String
    let reviewExpiresAt: String

    enum CodingKeys: String, CodingKey {
        case allocations
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
        case requestedPayAmount = "requested_pay_amount"
        case totalAllocatedPayAmount = "total_allocated_pay_amount"
        case amountLeftPayAmount = "amount_left_pay_amount"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
        case fxRate = "fx_rate"
        case reviewToken = "review_token"
        case reviewExpiresAt = "review_expires_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        allocations = try container.decodeIfPresent([PayAllocation].self, forKey: .allocations) ?? []
        totalAllocated = try container.decodeMinorUnits(forKey: .totalAllocated)
        amountLeft = try container.decodeMinorUnits(forKey: .amountLeft)
        requestedPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedPayAmount)
        totalAllocatedPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .totalAllocatedPayAmount)
        amountLeftPayAmount = try container.decodeMinorUnitsIfPresent(forKey: .amountLeftPayAmount)
        sourceCurrencyCode = Self.decodeStringOrNumber(container: container, key: .sourceCurrencyCode)
        payCurrencyCode = Self.decodeStringOrNumber(container: container, key: .payCurrencyCode)
        fxRate = Self.decodeStringOrNumber(container: container, key: .fxRate)
        reviewToken = try container.decode(String.self, forKey: .reviewToken)
        reviewExpiresAt = try container.decode(String.self, forKey: .reviewExpiresAt)
    }

    private static func decodeStringOrNumber(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> String? {
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            let normalized = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return normalized.isEmpty ? nil : normalized
        }
        if let decimalValue = try? container.decodeIfPresent(Decimal.self, forKey: key) {
            return NSDecimalNumber(decimal: decimalValue).stringValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return String(intValue)
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return formattedNumberString(from: doubleValue)
        }
        return nil
    }

    private static func formattedNumberString(from value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 12
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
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
    let cashPaymentRequests: [CashPaymentRequest]?

    enum CodingKeys: String, CodingKey {
        case success, status, message, allocations, executed
        case cashPaymentRequests = "cash_payment_requests"
        case requestedAmount = "requested_amount"
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
    }

    init(
        success: Bool?,
        status: String?,
        message: String?,
        requestedAmount: Int?,
        totalAllocated: Int?,
        amountLeft: Int?,
        allocations: [PayAllocation]?,
        executed: [PaymentExecution]?,
        cashPaymentRequests: [CashPaymentRequest]?
    ) {
        self.success = success
        self.status = status
        self.message = message
        self.requestedAmount = requestedAmount
        self.totalAllocated = totalAllocated
        self.amountLeft = amountLeft
        self.allocations = allocations
        self.executed = executed
        self.cashPaymentRequests = cashPaymentRequests
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        success = try container.decodeIfPresent(Bool.self, forKey: .success)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        message = try container.decodeIfPresent(String.self, forKey: .message)
        requestedAmount = try container.decodeMinorUnitsIfPresent(forKey: .requestedAmount)
        totalAllocated = try container.decodeMinorUnitsIfPresent(forKey: .totalAllocated)
        amountLeft = try container.decodeMinorUnitsIfPresent(forKey: .amountLeft)
        allocations = try container.decodeIfPresent([PayAllocation].self, forKey: .allocations)
        executed = try container.decodeIfPresent([PaymentExecution].self, forKey: .executed)
        cashPaymentRequests = try container.decodeIfPresent([CashPaymentRequest].self, forKey: .cashPaymentRequests)
    }

    func replacingCashPaymentRequests(_ requests: [CashPaymentRequest]) -> PayExecutionResult {
        PayExecutionResult(
            success: success,
            status: status,
            message: message,
            requestedAmount: requestedAmount,
            totalAllocated: totalAllocated,
            amountLeft: amountLeft,
            allocations: allocations,
            executed: executed,
            cashPaymentRequests: requests
        )
    }
}

struct CashPaymentRequest: Codable, Identifiable, Hashable {
    let id: Int
    let status: String?
    let payerId: Int?
    let receiverId: Int?
    let amount: Int?
    let currencyCode: String?
    let tenderAmount: Int?
    let tenderCurrencyCode: String?
    let reviewedFxRate: String?
    let scopeType: PayScopeType?
    let scopeId: Int?
    let createdAt: String?
    let updatedAt: String?
    let confirmedAt: String?
    let cancelledAt: String?
    let disputedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, status, amount
        case payerId = "payer_id"
        case receiverId = "receiver_id"
        case currencyCode = "currency_code"
        case tenderAmount = "tender_amount"
        case tenderCurrencyCode = "tender_currency_code"
        case reviewedFxRate = "reviewed_fx_rate"
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
        case confirmedAt = "confirmed_at"
        case cancelledAt = "cancelled_at"
        case disputedAt = "disputed_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        status = try container.decodeFlexibleStringIfPresent(forKey: .status)
        payerId = try container.decodeIfPresent(Int.self, forKey: .payerId)
        receiverId = try container.decodeIfPresent(Int.self, forKey: .receiverId)
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        currencyCode = MoneyCodec.normalizedCurrencyCode(try container.decodeIfPresent(String.self, forKey: .currencyCode))
        tenderAmount = try container.decodeMinorUnitsIfPresent(forKey: .tenderAmount)
        tenderCurrencyCode = MoneyCodec.normalizedCurrencyCode(
            try container.decodeIfPresent(String.self, forKey: .tenderCurrencyCode)
        )
        reviewedFxRate = try container.decodeFlexibleStringIfPresent(forKey: .reviewedFxRate)
        scopeType = try container.decodeIfPresent(PayScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try container.decodeIfPresent(String.self, forKey: .updatedAt)
        confirmedAt = try container.decodeIfPresent(String.self, forKey: .confirmedAt)
        cancelledAt = try container.decodeIfPresent(String.self, forKey: .cancelledAt)
        disputedAt = try container.decodeIfPresent(String.self, forKey: .disputedAt)
    }
}

struct CashPaymentRequestResponse: Decodable {
    let data: CashPaymentRequest

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(CashPaymentRequest.self, forKey: .data)
        } else {
            data = try CashPaymentRequest(from: decoder)
        }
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

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        paymentId = try container.decode(Int.self, forKey: .paymentId)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        payerId = try container.decode(Int.self, forKey: .payerId)
        amount = try container.decodeMinorUnits(forKey: .amount)
        paidAt = try container.decodeIfPresent(String.self, forKey: .paidAt)
        obligationAmount = try container.decodeMinorUnitsIfPresent(forKey: .obligationAmount)
        obligationAmountPaid = try container.decodeMinorUnitsIfPresent(forKey: .obligationAmountPaid)
        obligationRemaining = try container.decodeMinorUnitsIfPresent(forKey: .obligationRemaining)
        obligationStatus = try container.decodeIfPresent(Int.self, forKey: .obligationStatus)
        idempotencyKey = try container.decodeIfPresent(String.self, forKey: .idempotencyKey)
    }
}

private extension KeyedDecodingContainer {
    func decodeFlexibleStringIfPresent(forKey key: Key) throws -> String? {
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return String(value)
        }
        if let value = try? decodeIfPresent(Double.self, forKey: key) {
            return PayPreviewResultDecodeSupport.formattedNumberString(from: value)
        }
        return nil
    }
}

private enum PayPreviewResultDecodeSupport {
    static func formattedNumberString(from value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 12
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }
}
