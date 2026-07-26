import Foundation

enum APIEnumValue: Decodable, Hashable {
    case int(Int)
    case double(Double)
    case bool(Bool)
    case string(String)
    case object([String: APIEnumValue])
    case array([APIEnumValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            self = .null
            return
        }
        if let intValue = try? container.decode(Int.self) {
            self = .int(intValue)
            return
        }
        if let doubleValue = try? container.decode(Double.self) {
            self = .double(doubleValue)
            return
        }
        if let boolValue = try? container.decode(Bool.self) {
            self = .bool(boolValue)
            return
        }
        if let stringValue = try? container.decode(String.self) {
            self = .string(stringValue)
            return
        }
        if let objectValue = try? container.decode([String: APIEnumValue].self) {
            self = .object(objectValue)
            return
        }
        if let arrayValue = try? container.decode([APIEnumValue].self) {
            self = .array(arrayValue)
            return
        }
        throw DecodingError.typeMismatch(
            APIEnumValue.self,
            DecodingError.Context(codingPath: decoder.codingPath, debugDescription: "Unsupported enum value type")
        )
    }

    var displayText: String {
        switch self {
        case .int(let value): return "\(value)"
        case .double(let value):
            let rounded = value.rounded()
            if rounded == value {
                return "\(Int(rounded))"
            }
            return "\(value)"
        case .bool(let value): return value ? "true" : "false"
        case .string(let value): return value
        case .null: return "null"
        case .array(let values):
            guard !values.isEmpty else { return "[]" }
            let optionRows = values.compactMap { $0.enumOptionRow }
            if optionRows.count == values.count {
                return optionRows.joined(separator: ", ")
            }
            return "Array(\(values.count))"
        case .object(let values):
            if let optionRow = self.enumOptionRow {
                return optionRow
            }

            let primitivePairs = values
                .filter { $0.value.isPrimitive }
                .map { key, value in (key, value.displayText) }
                .sorted { $0.0 < $1.0 }

            if !primitivePairs.isEmpty, primitivePairs.count == values.count {
                return primitivePairs.map { "\($0): \($1)" }.joined(separator: ", ")
            }

            return "Object(\(values.count))"
        }
    }

    var rawStringValue: String? {
        if case .string(let value) = self {
            return value
        }
        return nil
    }

    var boolValue: Bool? {
        if case .bool(let value) = self {
            return value
        }
        return nil
    }

    func currencyCodeCandidates() -> [String] {
        var result = Set<String>()
        collectCurrencyCodeCandidates(into: &result)
        return result.sorted()
    }

    private func collectCurrencyCodeCandidates(into result: inout Set<String>) {
        switch self {
        case .string(let value):
            if let normalized = MoneyCodec.normalizedCurrencyCode(value),
               APIEnumValue.isCurrencyCode(normalized) {
                result.insert(normalized)
            }
        case .object(let values):
            for (key, value) in values {
                if let normalized = MoneyCodec.normalizedCurrencyCode(key),
                   APIEnumValue.isCurrencyCode(normalized) {
                    result.insert(normalized)
                }
                value.collectCurrencyCodeCandidates(into: &result)
            }

            let directFields = ["key", "code", "value", "label"]
            for field in directFields {
                if let stringValue = values[field]?.rawStringValue,
                   let normalized = MoneyCodec.normalizedCurrencyCode(stringValue),
                   APIEnumValue.isCurrencyCode(normalized) {
                    result.insert(normalized)
                }
            }
        case .array(let values):
            for value in values {
                value.collectCurrencyCodeCandidates(into: &result)
            }
        case .int, .double, .bool, .null:
            break
        }
    }

    private static func isCurrencyCode(_ value: String) -> Bool {
        value.range(of: "^[A-Z]{3}$", options: .regularExpression) != nil
    }

    private var isPrimitive: Bool {
        switch self {
        case .int, .double, .bool, .string, .null:
            return true
        case .object, .array:
            return false
        }
    }

    private var enumOptionRow: String? {
        guard case .object(let values) = self else { return nil }

        let key = values["key"]?.stringText
        let label = values["label"]?.stringText
        let raw = values["value"]?.displayText

        if let key, let raw {
            return "\(key)=\(raw)"
        }
        if let label, let raw {
            return "\(label)=\(raw)"
        }
        if let key {
            return key
        }
        if let label {
            return label
        }
        return nil
    }

    private var stringText: String? {
        if case .string(let value) = self {
            return value
        }
        return nil
    }
}

/// Verified against dev @93c693a (`app/Domain/Shared/Actions/GetEnumsAction.php`):
/// `/enums` emits no top-level `features` node at all, and its `payments.features`
/// node carries exactly one key — `direct_enabled`. `cash_payment_recovery_enabled`,
/// `obligation_consolidation.enabled` and `activity_export.csv_enabled` appear
/// nowhere in the source. The decoding below stays — it is the shape the
/// contract promises, and it is what will arrive when the server catches up —
/// but nothing may hide a working surface behind a flag the server never sends.
/// The Activity CSV export used to do exactly that and was invisible in
/// production as a result.
///
/// So the default for an absent flag is decided per capability, by whether the
/// server actually enforces anything:
///   - `direct_enabled` is really sent and really enforced
///     (`EnsurePaymentFeatureEnabledAction` throws 503), so absence fails closed.
///   - cash payment recovery is enforced nowhere: `routes/api.php` registers
///     confirm/cancel/dispute on `/cash-payment-requests/{id}` with no feature
///     middleware, and the surface it guards on the client only re-displays
///     requests the app already holds. Absence therefore means "available", not
///     "off" — pinning it off left the Activity badge permanently at zero while
///     the inbox below it listed rows.
struct AppCapabilities: Decodable, Equatable {
    let paymentsDirectEnabled: Bool
    let cashPaymentRecoveryEnabled: Bool
    let obligationConsolidationEnabled: Bool
    let activityCSVExportEnabled: Bool

    /// No usable `/enums` answer. Everything the server gates fails closed; cash
    /// payment recovery does not, and must not blink off just because a response
    /// that never mentions it failed to arrive.
    static let unavailable = AppCapabilities(
        paymentsDirectEnabled: false,
        cashPaymentRecoveryEnabled: true,
        obligationConsolidationEnabled: false,
        activityCSVExportEnabled: false
    )

    private enum CodingKeys: String, CodingKey {
        case payments
        case obligationConsolidation = "obligation_consolidation"
        case activityExport = "activity_export"
    }

    private struct PaymentFeatures: Decodable {
        let directEnabled: Bool?
        let cashPaymentRecoveryEnabled: Bool?

        private enum CodingKeys: String, CodingKey {
            case directEnabled = "direct_enabled"
            case cashPaymentRecoveryEnabled = "cash_payment_recovery_enabled"
        }
    }

    private struct ToggleFeature: Decodable {
        let enabled: Bool?
    }

    private struct ActivityExportFeatures: Decodable {
        let csvEnabled: Bool?

        private enum CodingKeys: String, CodingKey {
            case csvEnabled = "csv_enabled"
        }
    }

    init(
        paymentsDirectEnabled: Bool,
        cashPaymentRecoveryEnabled: Bool,
        obligationConsolidationEnabled: Bool,
        activityCSVExportEnabled: Bool
    ) {
        self.paymentsDirectEnabled = paymentsDirectEnabled
        self.cashPaymentRecoveryEnabled = cashPaymentRecoveryEnabled
        self.obligationConsolidationEnabled = obligationConsolidationEnabled
        self.activityCSVExportEnabled = activityCSVExportEnabled
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let paymentFeatures = try container.decodeIfPresent(PaymentFeatures.self, forKey: .payments)
        paymentsDirectEnabled = paymentFeatures?.directEnabled ?? false
        // Absent means available here — see the type comment. An explicit `false`
        // from a future server still switches the surface off.
        cashPaymentRecoveryEnabled = paymentFeatures?.cashPaymentRecoveryEnabled ?? true
        obligationConsolidationEnabled = try container.decodeIfPresent(ToggleFeature.self, forKey: .obligationConsolidation)?.enabled ?? false
        let activityExport = try container.decodeIfPresent(ActivityExportFeatures.self, forKey: .activityExport)
        activityCSVExportEnabled = activityExport?.csvEnabled ?? false
    }
}

struct AppEnumsResponse: Decodable {
    let shared: [String: APIEnumValue]?
    let debts: [String: APIEnumValue]?
    let expenses: [String: APIEnumValue]?
    let groups: [String: APIEnumValue]?
    let scopeType: APIEnumValue?
    let expenseBundles: [String: APIEnumValue]?
    let payments: [String: APIEnumValue]?
    let users: [String: APIEnumValue]?
    let features: AppCapabilities?

    enum CodingKeys: String, CodingKey {
        case shared, debts, expenses, groups, payments, users, features
        case scopeType = "scope_type"
        case expenseBundles = "expense_bundles"
    }
}

extension AppEnumsResponse {
    var resolvedCapabilities: AppCapabilities {
        if let features {
            return features
        }

        guard case .object(let paymentFeatures) = payments?["features"],
              let directEnabled = paymentFeatures["direct_enabled"]?.boolValue else {
            return .unavailable
        }

        // This is the branch every live response takes: dev @93c693a sends
        // `payments.features.direct_enabled` and nothing else, so the other three
        // flags are decided here, not by the server.
        return AppCapabilities(
            paymentsDirectEnabled: directEnabled,
            cashPaymentRecoveryEnabled: true,
            obligationConsolidationEnabled: false,
            activityCSVExportEnabled: false
        )
    }

    var currencyCodes: [String] {
        if let currencyNode = shared?["currency_code"] {
            let directCodes = currencyNode.currencyCodeCandidates()
            if !directCodes.isEmpty {
                return directCodes
            }
        }

        let fallbackCodes = (shared ?? [:]).values
            .flatMap { $0.currencyCodeCandidates() }
        return Array(Set(fallbackCodes)).sorted()
    }
}
