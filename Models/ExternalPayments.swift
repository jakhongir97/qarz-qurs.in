import Foundation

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
    let settlementStrategy: SettlementStrategy?

    enum CodingKeys: String, CodingKey {
        case method, mode, target
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case settlementStrategy = "settlement_strategy"
    }

    init(
        method: ExternalPaymentMethod,
        scopeType: PayScopeType,
        scopeId: Int,
        amount: Int,
        mode: PayMode,
        target: PayTarget?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?,
        settlementStrategy: SettlementStrategy? = nil
    ) {
        self.method = method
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
        try container.encode(method, forKey: .method)
        try container.encode(scopeType, forKey: .scopeType)
        try container.encode(scopeId, forKey: .scopeId)
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        try container.encodeIfPresent(settlementStrategy, forKey: .settlementStrategy)

        if let payCurrencyCode,
           let currencyCodeKey = DynamicCodingKey(stringValue: "currency_code") {
            var compatibilityContainer = encoder.container(keyedBy: DynamicCodingKey.self)
            try compatibilityContainer.encode(payCurrencyCode, forKey: currencyCodeKey)
        }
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
    let settlementStrategy: SettlementStrategy?

    enum CodingKeys: String, CodingKey {
        case mode, target
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case amount
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case settlementStrategy = "settlement_strategy"
    }

    init(
        scopeType: PayScopeType,
        scopeId: Int,
        amount: Int,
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
        try container.encodeMinorUnits(amount, forKey: .amount)
        try container.encode(mode, forKey: .mode)
        try container.encodeIfPresent(target, forKey: .target)
        try container.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try container.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        try container.encodeIfPresent(settlementStrategy, forKey: .settlementStrategy)

        if let payCurrencyCode,
           let currencyCodeKey = DynamicCodingKey(stringValue: "currency_code") {
            var compatibilityContainer = encoder.container(keyedBy: DynamicCodingKey.self)
            try compatibilityContainer.encode(payCurrencyCode, forKey: currencyCodeKey)
        }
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
    let providerIntentId: String?
    let clientSecret: String?
    let publishableKey: String?
    let merchantLabel: String?
    let countryCode: String?
    let failureMessage: String?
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
        case currencyCode = "currency_code"
        case payCurrencyCode = "pay_currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case providerIntentId = "provider_intent_id"
        case clientSecret = "client_secret"
        case publishableKey = "publishable_key"
        case merchantLabel = "merchant_label"
        case countryCode = "country_code"
        case failureMessage = "failure_message"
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
        payCurrencyCode =
            Self.decodeStringOrNumber(from: container, key: .payCurrencyCode)
            ?? Self.decodeStringOrNumber(from: container, key: .currencyCode)
        sourceCurrencyCode = Self.decodeStringOrNumber(from: container, key: .sourceCurrencyCode)
        providerIntentId = Self.decodeStringOrNumber(from: container, key: .providerIntentId)
        clientSecret = Self.decodeStringOrNumber(from: container, key: .clientSecret)
        publishableKey = Self.decodeStringOrNumber(from: container, key: .publishableKey)
        merchantLabel = Self.decodeStringOrNumber(from: container, key: .merchantLabel)
        countryCode = Self.decodeStringOrNumber(from: container, key: .countryCode)
        failureMessage = Self.decodeStringOrNumber(from: container, key: .failureMessage)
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
