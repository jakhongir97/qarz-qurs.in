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

enum PaymentChannel: String, Codable {
    case cashOffline = "cash_offline"
}

enum PaymentMethod: String, Codable {
    case cash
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
        if let intValue = try? container.decode(Int.self) {
            switch intValue {
            case 1:
                self = .group
                return
            case 2:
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

    init(
        scopeType: PayScopeType,
        scopeId: Int,
        amount: Int?,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) {
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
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
    let paymentChannel: PaymentChannel
    let idempotencyKey: String

    // Exactly the keys POST /pay validates — scope, method, mode, amount, the two
    // currency codes, target and the uuid idempotency key. There is no
    // review-token concept on the server, so sending one only ever added a key
    // the validator drops.
    enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount, mode, target
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case paymentMethod = "payment_method"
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
        paymentChannel: PaymentChannel,
        idempotencyKey: String
    ) {
        self.scopeType = scopeType
        self.scopeId = scopeId
        self.amount = amount
        self.mode = mode
        self.target = target
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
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
        switch paymentChannel {
        case .cashOffline:
            try container.encode(PaymentMethod.cash, forKey: .paymentMethod)
        }
        try container.encode(idempotencyKey, forKey: .idempotencyKey)
    }
}
