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

enum SettlementStrategy: String, Codable, CaseIterable, Identifiable {
    case simplified
    case pairwise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .simplified:
            return "settlement_strategy_simplified".localized
        case .pairwise:
            return "settlement_strategy_pairwise".localized
        }
    }
}

enum PaymentChannel: String, Codable {
    case direct
    case applePay = "apple_pay"
    case localRedirect = "local_redirect"
    case cashOffline = "cash_offline"
}

enum PaymentMethod: String, Codable {
    case cash

    init(channel _: PaymentChannel?) {
        self = .cash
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
    let settlementStrategy: SettlementStrategy?

    enum CodingKeys: String, CodingKey {
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case settlementStrategy = "settlement_strategy"
    }

    init(
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy? = nil
    ) {
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
        self.settlementStrategy = settlementStrategy
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        try container.encodeIfPresent(settlementStrategy, forKey: .settlementStrategy)
    }
}

struct PayExecuteRequest: Encodable {
    let amount: Int
    let mode: PayMode
    let target: PayTarget?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let settlementStrategy: SettlementStrategy?
    let paymentChannel: PaymentChannel?
    let idempotencyKey: String?

    enum CodingKeys: String, CodingKey {
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case settlementStrategy = "settlement_strategy"
        case paymentMethod = "payment_method"
        case paymentChannel = "payment_channel"
        case idempotencyKey = "idempotency_key"
    }

    init(
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy? = nil,
        paymentChannel: PaymentChannel? = nil,
        idempotencyKey: String?
    ) {
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
        self.settlementStrategy = settlementStrategy
        self.paymentChannel = paymentChannel
        self.idempotencyKey = idempotencyKey
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        try container.encodeIfPresent(settlementStrategy, forKey: .settlementStrategy)
        try container.encode(PaymentMethod(channel: paymentChannel), forKey: .paymentMethod)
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
    let settlementStrategy: SettlementStrategy?

    enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case settlementStrategy = "settlement_strategy"
    }

    init(
        scopeType: PayScopeType,
        scopeId: Int,
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy? = nil
    ) {
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
        self.settlementStrategy = settlementStrategy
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
        try container.encodeIfPresent(settlementStrategy, forKey: .settlementStrategy)

        if let settlementStrategy,
           let strategyKey = PaymentCompatibilityCodingKey(stringValue: "strategy") {
            var compatibilityContainer = encoder.container(keyedBy: PaymentCompatibilityCodingKey.self)
            try compatibilityContainer.encode(settlementStrategy, forKey: strategyKey)
        }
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
    let settlementStrategy: SettlementStrategy?
    let paymentChannel: PaymentChannel?
    let idempotencyKey: String?

    enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case settlementStrategy = "settlement_strategy"
        case paymentMethod = "payment_method"
        case paymentChannel = "payment_channel"
        case idempotencyKey = "idempotency_key"
    }

    init(
        scopeType: PayScopeType,
        scopeId: Int,
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy? = nil,
        paymentChannel: PaymentChannel? = nil,
        idempotencyKey: String?
    ) {
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
        self.settlementStrategy = settlementStrategy
        self.paymentChannel = paymentChannel
        self.idempotencyKey = idempotencyKey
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
        try container.encodeIfPresent(settlementStrategy, forKey: .settlementStrategy)
        try container.encode(PaymentMethod(channel: paymentChannel), forKey: .paymentMethod)
        try container.encodeIfPresent(idempotencyKey, forKey: .idempotencyKey)

        if let settlementStrategy,
           let strategyKey = PaymentCompatibilityCodingKey(stringValue: "strategy") {
            var compatibilityContainer = encoder.container(keyedBy: PaymentCompatibilityCodingKey.self)
            try compatibilityContainer.encode(settlementStrategy, forKey: strategyKey)
        }
    }
}

private struct PaymentCompatibilityCodingKey: CodingKey {
    let stringValue: String
    let intValue: Int?

    init?(stringValue: String) {
        self.stringValue = stringValue
        intValue = nil
    }

    init?(intValue: Int) {
        stringValue = "\(intValue)"
        self.intValue = intValue
    }
}
