import Foundation

enum PayMode: String, Codable {
    case all
    case target

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let stringValue = try? container.decode(String.self) {
            switch normalizedEnumKey(stringValue) {
            case "ALL":
                self = .all
                return
            case "TARGET":
                self = .target
                return
            default:
                break
            }
        }

        throw DecodingError.typeMismatch(
            PayMode.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported pay mode value.")
        )
    }
}

enum PayScopeType: String, Codable {
    case group
    case pair

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let stringValue = try? container.decode(String.self) {
            switch normalizedEnumKey(stringValue) {
            case "GROUP":
                self = .group
                return
            case "PAIR":
                self = .pair
                return
            default:
                break
            }
        }

        throw DecodingError.typeMismatch(
            PayScopeType.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported pay scope type value.")
        )
    }

    init(scope: ScopeContext) {
        switch scope {
        case .group:
            self = .group
        case .pair:
            self = .pair
        }
    }
}

struct PayTarget: Codable, Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int

    enum CodingKeys: String, CodingKey {
        case sourceType = "source_type"
        case sourceId = "source_id"
    }
}

struct PayPreviewRequest: Encodable {
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    enum CodingKeys: String, CodingKey {
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
    }
}

struct PayExecuteRequest: Encodable {
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let idempotencyKey: String?

    enum CodingKeys: String, CodingKey {
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case idempotencyKey = "idempotency_key"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        try container.encodeIfPresent(idempotencyKey, forKey: .idempotencyKey)
    }
}

struct UnifiedPayPreviewRequest: Encodable {
    let scopeType: PayScopeType
    let scopeId: Int
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encodeMinorUnitsIfPresent(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
    }
}

struct UnifiedPayExecuteRequest: Encodable {
    let scopeType: PayScopeType
    let scopeId: Int
    let amount: Int?
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let idempotencyKey: String?

    enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case idempotencyKey = "idempotency_key"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encodeMinorUnitsIfPresent(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        try container.encodeIfPresent(idempotencyKey, forKey: .idempotencyKey)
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

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try container.decode(Int.self, forKey: .obligationId)
        sourceType = try container.decode(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decode(Int.self, forKey: .sourceId)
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
    let sourceCurrencyCode: String?
    let payCurrencyCode: String?
    let fxRate: String?

    enum CodingKeys: String, CodingKey {
        case allocations
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
        case fxRate = "fx_rate"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        allocations = try container.decodeIfPresent([PayAllocation].self, forKey: .allocations) ?? []
        totalAllocated = try container.decodeMinorUnits(forKey: .totalAllocated)
        amountLeft = try container.decodeMinorUnits(forKey: .amountLeft)
        sourceCurrencyCode = Self.decodeStringOrNumber(container: container, key: .sourceCurrencyCode)
        payCurrencyCode = Self.decodeStringOrNumber(container: container, key: .payCurrencyCode)
        fxRate = Self.decodeStringOrNumber(container: container, key: .fxRate)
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

    enum CodingKeys: String, CodingKey {
        case success, status, message, allocations, executed
        case requestedAmount = "requested_amount"
        case totalAllocated = "total_allocated"
        case amountLeft = "amount_left"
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

enum ExternalPaymentMethod: String, Codable, CaseIterable, Hashable {
    case applePay = "apple_pay"
    case localRedirect = "local_redirect"

    var title: String {
        switch self {
        case .applePay:
            return "Apple Pay"
        case .localRedirect:
            return "Local Redirect"
        }
    }
}

struct PaymentIntentRequest: Encodable {
    let method: ExternalPaymentMethod
    let scopeType: PayScopeType
    let scopeId: Int
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    enum CodingKeys: String, CodingKey {
        case method, mode, target
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(method, forKey: .method)
        try container.encode(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
    }
}

struct ApplePayIntentRequest: Encodable {
    let scopeType: PayScopeType
    let scopeId: Int
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    enum CodingKeys: String, CodingKey {
        case mode, target
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
    }
}

struct ExternalPaymentIntent: Decodable, Hashable, Identifiable {
    let id: String
    let method: ExternalPaymentMethod?
    let status: String?
    let mode: PayMode?
    let scopeType: PayScopeType?
    let scopeId: Int?
    let amount: Int?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let nextAction: ExternalPaymentNextAction?

    enum CodingKeys: String, CodingKey {
        case id
        case paymentId = "payment_id"
        case method
        case status
        case mode
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case nextAction = "next_action"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        let decodedId =
            Self.decodeStringOrNumber(from: container, key: .id)
            ?? Self.decodeStringOrNumber(from: container, key: .paymentId)
        guard let decodedId else {
            throw DecodingError.dataCorruptedError(
                forKey: .id,
                in: container,
                debugDescription: "External payment intent id is missing."
            )
        }
        id = decodedId
        method = Self.decodeMethod(from: container)
        status = Self.decodeStringOrNumber(from: container, key: .status)
        mode = try container.decodeIfPresent(PayMode.self, forKey: .mode)
        scopeType = try container.decodeIfPresent(PayScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        payCurrencyCode = Self.decodeStringOrNumber(from: container, key: .payCurrencyCode)
        sourceCurrencyCode = Self.decodeStringOrNumber(from: container, key: .sourceCurrencyCode)
        nextAction = try container.decodeIfPresent(ExternalPaymentNextAction.self, forKey: .nextAction)
    }

    private static func decodeMethod(from container: KeyedDecodingContainer<CodingKeys>) -> ExternalPaymentMethod? {
        if let typed = try? container.decodeIfPresent(ExternalPaymentMethod.self, forKey: .method) {
            return typed
        }

        guard let raw = decodeStringOrNumber(from: container, key: .method) else {
            return nil
        }

        switch normalizedEnumKey(raw) {
        case "APPLE_PAY", "APPLEPAY":
            return .applePay
        case "LOCAL_REDIRECT", "LOCALREDIRECT":
            return .localRedirect
        default:
            return nil
        }
    }

    private static func decodeStringOrNumber(
        from container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> String? {
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            let normalized = stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            return normalized.isEmpty ? nil : normalized
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return String(intValue)
        }
        if let decimalValue = try? container.decodeIfPresent(Decimal.self, forKey: key) {
            return NSDecimalNumber(decimal: decimalValue).stringValue
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return String(doubleValue)
        }
        return nil
    }
}

struct ExternalPaymentNextAction: Decodable, Hashable {
    let type: String?
    let url: String?
    let payload: [String: APIEnumValue]

    var resolvedURLString: String? {
        if let url {
            return url
        }

        let candidateKeys = [
            "url",
            "redirect_url",
            "redirectUrl",
            "next_url",
            "nextUrl",
            "deeplink",
            "deep_link"
        ]

        for key in candidateKeys {
            if let value = payload[key] {
                if let string = ExternalPaymentNextAction.extractString(from: value) {
                    return string
                }
            }
        }

        if let nested = payload["data"] ?? payload["payload"] {
            return ExternalPaymentNextAction.extractURLFromNested(value: nested)
        }

        return nil
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: DynamicCodingKey.self)
        var collectedPayload: [String: APIEnumValue] = [:]

        for key in container.allKeys {
            if let value = try? container.decode(APIEnumValue.self, forKey: key) {
                collectedPayload[key.stringValue] = value
            }
        }

        payload = collectedPayload
        if let typeValue = collectedPayload["type"] {
            type = ExternalPaymentNextAction.extractString(from: typeValue)
        } else {
            type = nil
        }

        if let directURLValue = collectedPayload["url"] {
            url = ExternalPaymentNextAction.extractString(from: directURLValue)
        } else {
            url = nil
        }
    }

    private static func extractString(from value: APIEnumValue) -> String? {
        if let string = value.rawStringValue {
            let normalized = string.trimmingCharacters(in: .whitespacesAndNewlines)
            return normalized.isEmpty ? nil : normalized
        }

        switch value {
        case .int(let intValue):
            return String(intValue)
        case .double(let doubleValue):
            return String(doubleValue)
        default:
            return nil
        }
    }

    private static func extractURLFromNested(value: APIEnumValue) -> String? {
        switch value {
        case .object(let object):
            let candidateKeys = [
                "url",
                "redirect_url",
                "redirectUrl",
                "next_url",
                "nextUrl",
                "deeplink",
                "deep_link"
            ]
            for key in candidateKeys {
                if let nestedValue = object[key],
                   let resolved = extractString(from: nestedValue) {
                    return resolved
                }
            }
            return nil
        default:
            return nil
        }
    }
}

private struct DynamicCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        self.intValue = nil
    }

    init?(intValue: Int) {
        self.stringValue = "\(intValue)"
        self.intValue = intValue
    }
}
