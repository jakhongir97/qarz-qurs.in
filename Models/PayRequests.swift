import Foundation

/// Which obligations the payer means, as a **client-side** question.
///
/// This used to travel on the wire as `mode: "all" | "target"`. It no longer
/// does: `POST /pay` deleted the field and now **422s** on it (handoff §0.0.10),
/// because it only ever said whether `target` was meant to be read — something
/// the presence of `source_type` says by itself. Worse, `mode: "all"` sent
/// alongside a target used to drop the target silently and pay *everything* the
/// user owed in that scope, so the server made the failure loud on purpose.
///
/// The distinction is still real on screen — "settle this one debt" against
/// "settle up here" — so the type survives as the segmented control's binding
/// and as the thing that decides whether the request carries `source_type` /
/// `source_id` at all. Deliberately **not** `Codable`: nothing may put it back
/// on the wire.
enum PayMode: String, Hashable, CaseIterable {
    case all
    case target
}

enum PaymentChannel: String, Codable {
    case cashOffline = "cash_offline"
}

enum PaymentMethod: String, Codable {
    case cash
}

/// The scope word as `/pay` responses have historically spelled it.
///
/// Requests no longer use this — `scope_type` on the way *out* is now the
/// integer `ScopeType` (`1` group / `2` pair), matching `ScopeTypeEnum` and
/// matching `GET /me/balances` (handoff §0.0.10). It stays for the way *in*,
/// where `CashPaymentRequest` and the pair history have carried both spellings
/// across deploys, and a tolerant read costs nothing.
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

// MARK: - The filter set both pay endpoints take

/// The five filters `POST /pay` and `POST /pay/preview` narrow with, carrying the
/// same names and the same types `GET /me/balances` already gives them (handoff
/// §0.0.10, §10.0, contract rule 7).
///
/// Every one is optional and every one only ever *narrows*: the set being
/// filtered is fixed — the open obligations the caller owes — so no combination
/// can reach past the caller's own debts. Sending none of them settles everything
/// the user owes anybody, which is why this type is never built by hand: it comes
/// from `PayOperationInput`, which is built from the same query that rendered the
/// figure on screen.
///
/// Two pairings are all-or-nothing and the server answers a **422** rather than
/// half-applying a filter: `scope_type` with `scope_id`, and `source_type` with
/// `source_id`. `init` below cannot express half of either.
struct PaySelectionFilters: Hashable {
    /// The integer form (`1` group / `2` pair). It was the string `"pair"` /
    /// `"group"` on the old unified endpoint.
    let scopeType: ScopeType?
    let scopeId: Int?
    /// Only debts owed **to this person** — and, uniquely among these filters,
    /// across every scope the two share at once. Naming no scope asserts nothing
    /// about membership, which is what makes this the way to settle a debt in a
    /// group the payer has since left.
    let counterpartyUserId: Int?
    let sourceType: ObligationSourceType?
    let sourceId: Int?

    static let none = PaySelectionFilters(scope: nil, counterpartyUserId: nil, target: nil)

    init(scope: ScopeContext?, counterpartyUserId: Int?, target: PayTarget?) {
        scopeType = scope?.scopeType
        scopeId = scope?.id
        self.counterpartyUserId = counterpartyUserId
        sourceType = target?.sourceType
        sourceId = target?.sourceId
    }

    /// Whether anything except the scope narrows this selection.
    ///
    /// The one caller that matters is the retry after a scoped call is refused
    /// because the payer has left the group (handoff §0.0.10). Dropping the scope
    /// is only safe when something else still names what to pay — otherwise the
    /// "fallback" would widen the selection from one group to *everything the
    /// user owes anybody* and settle debts they never chose.
    var hasNonScopeFilter: Bool {
        counterpartyUserId != nil || (sourceType != nil && sourceId != nil)
    }

    /// The same selection with the scope removed. See `hasNonScopeFilter` for why
    /// this must never be taken unguarded.
    var droppingScope: PaySelectionFilters {
        PaySelectionFilters(
            scope: nil,
            counterpartyUserId: counterpartyUserId,
            target: sourceType.flatMap { type in
                sourceId.map { PayTarget(sourceType: type, sourceId: $0) }
            }
        )
    }

    /// A deterministic identity for these filters, safe to persist — see
    /// `ExecuteRequestFingerprint.stableKey`, which is where it is used.
    var stableKey: String {
        let scopeTypeKey: String = scopeType.map { String($0.rawValue) } ?? "-"
        let scopeIdKey: String = scopeId.map { String($0) } ?? "-"
        let counterpartyKey: String = counterpartyUserId.map { String($0) } ?? "-"
        let sourceTypeKey: String = sourceType.map { String($0.rawValue) } ?? "-"
        let sourceIdKey: String = sourceId.map { String($0) } ?? "-"
        let parts: [String] = [scopeTypeKey, scopeIdKey, counterpartyKey, sourceTypeKey, sourceIdKey]
        return parts.joined(separator: ":")
    }

    fileprivate enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case counterpartyUserId = "counterparty_user_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
    }

    /// Encoded into the caller's own container, because these five sit at the top
    /// level of the pay body rather than under a key of their own. `target: {…}`
    /// was the nested shape and it is now rejected outright.
    fileprivate func encode(into container: inout KeyedEncodingContainer<CodingKeys>) throws {
        try container.encodeIfPresent(scopeType, forKey: .scopeType)
        try container.encodeIfPresent(scopeId, forKey: .scopeId)
        try container.encodeIfPresent(counterpartyUserId, forKey: .counterpartyUserId)
        try container.encodeIfPresent(sourceType, forKey: .sourceType)
        try container.encodeIfPresent(sourceId, forKey: .sourceId)
    }
}

/// `data.selection` — the filters the server actually applied, `null` for each
/// one the client omitted (handoff §0.0.10).
///
/// Present on both the preview and the execute response, and worth reading:
/// it is the only thing that confirms the call did what the screen said it
/// would, which matters most in exactly the case the field was added for — a
/// settle-up that spans a pair and a group and returns more than one cash
/// request.
struct PaySelectionEcho: Codable, Hashable {
    let scopeType: ScopeType?
    let scopeId: Int?
    let counterpartyUserId: Int?
    let sourceType: ObligationSourceType?
    let sourceId: Int?

    enum CodingKeys: String, CodingKey {
        case scopeType = "scope_type"
        case scopeId = "scope_id"
        case counterpartyUserId = "counterparty_user_id"
        case sourceType = "source_type"
        case sourceId = "source_id"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Lenient on both enums (contract rule 1): an echo this build cannot name
        // must cost the echo its label, never the payer their receipt.
        scopeType = try? container.decodeIfPresent(ScopeType.self, forKey: .scopeType)
        scopeId = try container.decodeIfPresent(Int.self, forKey: .scopeId)
        counterpartyUserId = try container.decodeIfPresent(Int.self, forKey: .counterpartyUserId)
        sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
        sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
    }

    /// Whether the server narrowed by the same things the client asked it to.
    ///
    /// A mismatch is not a money error by itself — nothing is written until the
    /// receiver confirms — but it means the screen and the request disagreed, and
    /// the payer is the only one who can see both.
    func matches(_ filters: PaySelectionFilters) -> Bool {
        scopeType == filters.scopeType
            && scopeId == filters.scopeId
            && counterpartyUserId == filters.counterpartyUserId
            && sourceType == filters.sourceType
            && sourceId == filters.sourceId
    }
}

// MARK: - Requests

struct UnifiedPayPreviewRequest: Encodable {
    let filters: PaySelectionFilters
    /// **Optional since §0.0.10** — omit it to settle all of what the filters
    /// selected. Sent as a decimal string with two places, and a sub-unit amount
    /// in a currency that has none (`"1000.55"` in UZS) is now refused with
    /// `422 amount.sub_unit_not_allowed`, exactly as on debts and expenses.
    let amount: Int?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: PaySelectionFilters.CodingKeys.self)
        try filters.encode(into: &container)

        var body = encoder.container(keyedBy: PayBodyKeys.self)
        try body.encodeMinorUnitsIfPresent(amount, forKey: .amount)
        try body.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try body.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
    }
}

struct UnifiedPayExecuteRequest: Encodable {
    let filters: PaySelectionFilters
    let amount: Int?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?
    let paymentChannel: PaymentChannel
    /// Optional on the wire but always sent. **Looked up per payer, globally,
    /// since §0.0.10** — it had to be, because one call can now open requests in
    /// several scopes and a retry that searched only one would have found half of
    /// its own earlier attempt and duplicated the other half.
    ///
    /// The consequence is that a key identifies a *request*, not a selection:
    /// reusing one for a different selection replays the original and pays
    /// nothing new. `ExecuteIdempotencyStore` keys on the full fingerprint for
    /// exactly this reason.
    let idempotencyKey: String

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: PaySelectionFilters.CodingKeys.self)
        try filters.encode(into: &container)

        var body = encoder.container(keyedBy: PayBodyKeys.self)
        try body.encodeMinorUnitsIfPresent(amount, forKey: .amount)
        try body.encodeIfPresent(payCurrencyCode, forKey: .payCurrencyCode)
        try body.encodeIfPresent(sourceCurrencyCode, forKey: .sourceCurrencyCode)
        switch paymentChannel {
        case .cashOffline:
            // Optional since §0.0.8 and defaulting to `cash` — the only method
            // this product has — but still validated, so it is stated rather
            // than left to the default.
            try body.encode(PaymentMethod.cash, forKey: .paymentMethod)
        }
        try body.encode(idempotencyKey, forKey: .idempotencyKey)
    }
}

/// The non-filter half of a pay body. `mode` and `target` are deliberately
/// absent: both are now rejected with a 422 rather than ignored (§0.0.10).
enum PayBodyKeys: String, CodingKey {
    case amount
    case payCurrencyCode = "pay_currency_code"
    case sourceCurrencyCode = "source_currency_code"
    case paymentMethod = "payment_method"
    case idempotencyKey = "idempotency_key"
}
