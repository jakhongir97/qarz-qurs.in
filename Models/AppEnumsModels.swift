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
                // A map KEY counts as a currency only when it is not one of the
                // envelope's own field names. `EnumHelpers::toArray` ships every
                // enum row as `{"value": …, "key": …, "label": …}`, and `"key"`
                // upper-cases to `KEY` — three letters, which is the entire test
                // `isCurrencyCode` applies. So the currency picker was picking up
                // a phantom `KEY` from every enum row in the payload, not just
                // from `shared.currency_code`.
                if !APIEnumValue.structuralFieldNames.contains(key.lowercased()),
                   let normalized = MoneyCodec.normalizedCurrencyCode(key),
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

    /// The keys an enum envelope uses for its own structure, which must never be
    /// mistaken for the data inside it. Kept as a set rather than folded into
    /// `isCurrencyCode` because the two ask different questions: "does this look
    /// like a currency" and "is this a field name".
    fileprivate static let structuralFieldNames: Set<String> = [
        "key", "value", "label", "code", "name", "id", "title", "type"
    ]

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

// MARK: - Runtime feature flags (the `/enums` wire shape)

/// The top-level `features` node on `GET /enums`, exactly as it arrives.
///
/// Verified against dev @892c3bc, `app/Domain/Shared/Actions/GetEnumsAction.php:98-115`,
/// which emits it unconditionally on every response:
///
/// ```json
/// "features": {
///   "payments": { "direct_enabled": true },
///   "obligation_consolidation": { "enabled": false }
/// }
/// ```
///
/// Both flags resolve through `FeatureFlagResolver::enabled()`, which reads the
/// `feature_flags` table behind a one-minute cache and falls back to config
/// (`config/payments.php`, `config/obligations.php:20-23`). An operator flipping a
/// switch in the admin panel therefore changes the answer about a minute later,
/// mid-session, with no release on either side — nothing here may be decided at build
/// time. Handoff §15.1 is explicit that **any capability added later appears under
/// `features` and nowhere else**; `payments.features.*` is a frozen deprecated alias.
///
/// Every leaf is `Bool?` and every node optional on purpose. This type is decoded
/// inside the same `apiClient.request(.enums)` that carries the 76-entry currency
/// catalogue (`AppState.fetchCapabilities`), so a single thrown key would blank the
/// currency picker along with the flags. `init(from:)` below degrades every malformed
/// shape to `nil` rather than throwing, and unknown keys are ignored outright — a
/// shipped build must survive a node that has grown a third flag.
struct AppFeatureFlags: Decodable, Equatable {
    let payments: PaymentFlags?
    let obligationConsolidation: ToggleFlag?
    let activityExport: ActivityExportFlags?

    private enum CodingKeys: String, CodingKey {
        case payments
        case obligationConsolidation = "obligation_consolidation"
        case activityExport = "activity_export"
    }

    /// `features.payments`. `direct_enabled` is `GetEnumsAction.php:110`;
    /// `cash_payment_recovery_enabled` is sent by no server on either path — see
    /// `AppCapabilities` for why it still defaults ON.
    struct PaymentFlags: Decodable, Equatable {
        let directEnabled: Bool?
        let cashPaymentRecoveryEnabled: Bool?

        private enum CodingKeys: String, CodingKey {
            case directEnabled = "direct_enabled"
            case cashPaymentRecoveryEnabled = "cash_payment_recovery_enabled"
        }
    }

    /// The bare `{ "enabled": … }` shape that `features.obligation_consolidation`
    /// uses (`GetEnumsAction.php:112-114`).
    struct ToggleFlag: Decodable, Equatable {
        let enabled: Bool?
    }

    /// `features.activity_export`. Not emitted by dev @892c3bc; kept because the
    /// contract names the shape and an absent node costs nothing to decode.
    struct ActivityExportFlags: Decodable, Equatable {
        let csvEnabled: Bool?

        private enum CodingKeys: String, CodingKey {
            case csvEnabled = "csv_enabled"
        }
    }

    init(from decoder: Decoder) throws {
        // `"features": null` never reaches here — the synthesized `decodeIfPresent`
        // on `AppEnumsResponse` already answers nil for it. `"features": 3` and
        // `"features": []` do reach here, and `container(keyedBy:)` throws on both.
        // That throw would propagate straight out of `apiClient.request(.enums)` and
        // take `serverEnums`, `capabilities` AND `currencyCodes` down in one go
        // (`AppState.fetchCapabilities` catches at the request, not per node), so it
        // is swallowed: an unreadable node means "no flags stated", which the
        // resolver turns into the deprecated alias and then per-capability defaults.
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            payments = nil
            obligationConsolidation = nil
            activityExport = nil
            return
        }

        // Per-node `try?` for the same reason one level down: a `direct_enabled` that
        // ever arrives as `"true"` must cost only `features.payments`, not the node
        // and not the currency list. `try?` flattens the double optional.
        payments = try? container.decodeIfPresent(PaymentFlags.self, forKey: .payments)
        obligationConsolidation = try? container.decodeIfPresent(ToggleFlag.self, forKey: .obligationConsolidation)
        activityExport = try? container.decodeIfPresent(ActivityExportFlags.self, forKey: .activityExport)
    }
}

// MARK: - Resolved capabilities

/// Every runtime capability resolved to a definite answer — what the UI actually
/// gates on. Built only by `AppEnumsResponse.resolvedCapabilities`, which owns the
/// precedence rule (`features` node → deprecated alias → default, flag by flag).
///
/// The default for an absent flag is decided per capability, by whether the server
/// enforces anything:
///   - `direct_enabled` is really sent (on both the node and the alias) and really
///     enforced — `EnsurePaymentFeatureEnabledAction::ensureDirectPaymentsEnabled()`
///     throws 503 `payments.direct.disabled` — so absence fails closed.
///   - cash payment recovery is enforced nowhere: `routes/api.php` registers
///     confirm/cancel/dispute on `/cash-payment-requests/{id}` with no feature
///     middleware, `GetEnumsAction` names no such key under either path, and the
///     surface it guards on the client only re-displays requests the app already
///     holds. Absence therefore means "available", not "off" — pinning it off left
///     the Activity badge permanently at zero while the inbox below it listed rows.
///   - obligation consolidation is now stated on the wire, at
///     `features.obligation_consolidation.enabled` (`GetEnumsAction.php:112-114`).
///     That flag is the primary signal and it replaces the old inference. It is also
///     still enforced per request: `EnsureObligationConsolidationEnabledAction`
///     throws a 404 `obligation_consolidation.disabled` (localized as
///     `error_code_consolidation_disabled`) from the preview builder, the list, the
///     show and the decision, and propose inherits it because
///     `CreatePairObligationConsolidationProposalAction` runs through the same
///     preview builder. That 404 stays wired as a veto rather than as the source of
///     truth: `capabilities` is only re-read at login and on `/me`, while the
///     server's answer can change within a minute of an admin toggle.
///   - activity CSV export is stated by no server and gated by no route. Its only
///     client surface stopped reading this flag (`ActivityView`) because a flag
///     nobody sends had kept the Export button permanently hidden.
struct AppCapabilities: Equatable {
    let paymentsDirectEnabled: Bool
    let cashPaymentRecoveryEnabled: Bool
    let obligationConsolidationEnabled: Bool
    let activityCSVExportEnabled: Bool

    /// No usable `/enums` answer: the pre-login value, and where a failed or
    /// superseded refresh lands (`AppState.fetchCapabilities`). Every launch starts
    /// here — `capabilities` is not persisted — so this is what the first frame after
    /// a cold launch renders against.
    ///
    /// `paymentsDirectEnabled` OFF: the flag is really sent on both paths, so not
    /// having it is a fault, and the route answers 503 regardless.
    ///
    /// `cashPaymentRecoveryEnabled` ON: the server gates it NOWHERE —
    /// confirm/cancel/dispute on `/cash-payment-requests/{id}` carry no feature
    /// middleware — so an absent flag means "available".
    ///
    /// `obligationConsolidationEnabled` OFF, and that is a fact rather than a guess:
    /// the server's own default is off (`config/obligations.php:22`,
    /// `OBLIGATION_CONSOLIDATION_ENABLED` defaults false; `config/admin.php:89-94`
    /// registers the admin flag with `'default' => false`) and
    /// `EnsureObligationConsolidationEnabledAction` refuses with a 404. Defaulting it
    /// on would light up a propose entry point that can only ever fail.
    ///
    /// Read this as a floor, not as an answer. A pair screen that has already seen a
    /// 200 from the consolidation list must not be re-hidden by one transient
    /// `/enums` failure, which is the second reason the 404 handling in
    /// `PairDetailViewModel` survives the migration to the flag.
    static let unavailable = AppCapabilities(
        paymentsDirectEnabled: false,
        cashPaymentRecoveryEnabled: true,
        obligationConsolidationEnabled: false,
        activityCSVExportEnabled: false
    )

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
}

struct AppEnumsResponse: Decodable {
    let borrowRequests: [String: APIEnumValue]?
    let shared: [String: APIEnumValue]?
    let debts: [String: APIEnumValue]?
    let expenses: [String: APIEnumValue]?
    let groups: [String: APIEnumValue]?
    let scopeType: APIEnumValue?
    let expenseBundles: [String: APIEnumValue]?
    let payments: [String: APIEnumValue]?
    let users: [String: APIEnumValue]?
    /// The top-level capability node. Optional because a server older than
    /// `GetEnumsAction.php:108` omits it entirely, and the app must still run — see
    /// `resolvedCapabilities` for what fills the gap.
    let features: AppFeatureFlags?

    enum CodingKeys: String, CodingKey {
        case shared, debts, expenses, groups, payments, users, features
        case borrowRequests = "borrow_requests"
        case scopeType = "scope_type"
        case expenseBundles = "expense_bundles"
    }
}

extension AppEnumsResponse {
    /// Precedence, per handoff §15.1: the top-level `features` node first, the
    /// deprecated `payments.features.*` alias second, the per-capability default last.
    ///
    /// Resolved flag by flag rather than "whole node wins", deliberately. The node and
    /// the alias are two independent JSON paths that a deploy can move apart:
    /// `GetEnumsAction.php:89-93` and `:108-111` happen to call the same
    /// `directPaymentsEnabled()` today, but under whole-node precedence a `features`
    /// node that ever arrived without `features.payments` would silently resolve
    /// `paymentsDirectEnabled` to false — and all nine `PayFlowView` presentations in
    /// the app would then render `PayFlowUnavailableScreen` with no error, no retry
    /// and no log. Falling through to the alias per flag makes that unreachable, and
    /// costs nothing while both paths agree.
    var resolvedCapabilities: AppCapabilities {
        AppCapabilities(
            paymentsDirectEnabled: features?.payments?.directEnabled
                ?? legacyPaymentFeatures?["direct_enabled"]?.boolValue
                ?? false,
            cashPaymentRecoveryEnabled: features?.payments?.cashPaymentRecoveryEnabled
                ?? legacyPaymentFeatures?["cash_payment_recovery_enabled"]?.boolValue
                ?? true,
            // No alias has ever existed for these two, and none ever will: they are
            // `features`-only, which is the entire point of the node (handoff §15.1 —
            // "any capability added later will appear under `features` and nowhere
            // else"). Consolidation used to be inferred from whether
            // `/pairs/{id}/obligation-consolidations` answered 200 or 404
            // `obligation_consolidation.disabled`; this line is what retires that as
            // the primary signal. `PairDetailViewModel` keeps the 404 as a veto only.
            obligationConsolidationEnabled: features?.obligationConsolidation?.enabled ?? false,
            activityCSVExportEnabled: features?.activityExport?.csvEnabled ?? false
        )
    }

    /// The `payments.features` object — the DEPRECATED ALIAS path.
    ///
    /// Still emitted at `GetEnumsAction.php:89-93`, carrying the same value as
    /// `features.payments.direct_enabled` and kept there in so many words "because
    /// clients already read this path". It is a read-only fallback for servers older
    /// than the `features` node, and for a `features` node that arrives partial. Never
    /// add a capability here — new flags live under `features` only.
    ///
    /// Typed loosely because `payments` is an enum family (`[String: APIEnumValue]`),
    /// not a feature struct: the same dictionary also carries `mode`, `method` and
    /// `cash_request_status`.
    private var legacyPaymentFeatures: [String: APIEnumValue]? {
        guard case .object(let paymentFeatures) = payments?["features"] else {
            return nil
        }
        return paymentFeatures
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
