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
