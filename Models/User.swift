
import Foundation

// MARK: - Auth

struct LoginResponse: Codable {
    let token: String
    let user: User
}

struct OTPRequestResponse: Codable {
    let message: String
    let phone: String?
}

// MARK: - User

struct User: Codable, Identifiable, Hashable {
    let id: Int
    let phone: String?
    let firstName: String?
    let lastName: String?
    let role: String?
    let status: UserStatus?
    let currentPay: Int?
    let currentReceive: Int?
    
    enum CodingKeys: String, CodingKey {
        case id, phone, role, status
        case firstName = "first_name"
        case lastName = "last_name"
        case currentPay = "current_pay"
        case currentReceive = "current_receive"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        phone = try container.decodeIfPresent(String.self, forKey: .phone)
        firstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        role = try container.decodeIfPresent(String.self, forKey: .role)
        status = try container.decodeIfPresent(UserStatus.self, forKey: .status)
        currentPay = try container.decodeMinorUnitsIfPresent(forKey: .currentPay)
        currentReceive = try container.decodeMinorUnitsIfPresent(forKey: .currentReceive)
    }
    
    var fullName: String {
        [firstName, lastName].compactMap { $0 }.joined(separator: " ")
    }
    
    // For manual init if needed
    init(
        id: Int,
        phone: String?,
        firstName: String?,
        lastName: String?,
        role: String?,
        status: UserStatus?,
        currentPay: Int? = nil,
        currentReceive: Int? = nil
    ) {
        self.id = id
        self.phone = phone
        self.firstName = firstName
        self.lastName = lastName
        self.role = role
        self.status = status
        self.currentPay = currentPay
        self.currentReceive = currentReceive
    }
}

struct UserListResponse: Codable {
    let data: [User]
    let total: Int
}

// MARK: - Me Balances

struct MeBalancesData: Decodable, Hashable {
    let type: BalanceType
    let totals: MeBalanceTotals
    let items: [MeBalanceItem]

    enum CodingKeys: String, CodingKey {
        case type, totals, items
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(BalanceType.self, forKey: .type)
        totals = try container.decodeIfPresent(MeBalanceTotals.self, forKey: .totals) ?? MeBalanceTotals(pay: 0, receive: 0)
        items = try container.decodeIfPresent([MeBalanceItem].self, forKey: .items) ?? []
    }
}

struct MeBalanceTotals: Decodable, Hashable {
    let pay: Int
    let receive: Int

    enum CodingKeys: String, CodingKey {
        case pay, receive
    }

    init(pay: Int, receive: Int) {
        self.pay = pay
        self.receive = receive
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
        receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
    }
}

struct MeBalanceItem: Decodable, Hashable, Identifiable {
    let obligationId: Int?
    let balanceType: BalanceType?
    let title: String?
    let sourceTitle: String?
    let scopeType: ScopeType?
    let scopeId: Int?
    let scopeTitle: String?
    let counterpartyUserId: Int?
    let counterpartyFullName: String?
    let totalAmount: Int?
    let paidAmount: Int?
    let sourceType: ObligationSourceType?
    let sourceId: Int?
    let amount: Int?
    let remainingAmount: Int?
    let status: ObligationStatus?
    let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case obligationId = "obligation_id"
        case balanceType = "type"
        case title
        case source
        case scope
        case counterparty
        case amounts
        case sourceType = "source_type"
        case sourceId = "source_id"
        case amount
        case remainingAmount = "remaining_amount"
        case remaining
        case amountLeft = "amount_left"
        case status
        case createdAt = "created_at"
    }

    enum SourceKeys: String, CodingKey {
        case type, id, title
    }

    enum ScopeKeys: String, CodingKey {
        case type, id, title
    }

    enum CounterpartyKeys: String, CodingKey {
        case userId = "user_id"
        case fullName = "full_name"
    }

    enum AmountsKeys: String, CodingKey {
        case total
        case remaining
        case paid
    }

    var id: String {
        if let obligationId {
            return "\(balanceType?.rawValue ?? "unknown")-\(obligationId)"
        }
        let typePart = sourceType.map { "\($0.rawValue)" } ?? "0"
        let sourcePart = sourceId.map { "\($0)" } ?? "0"
        return "\(balanceType?.rawValue ?? "unknown")-\(typePart)-\(sourcePart)-\(createdAt ?? "na")-\(amount ?? 0)-\(remainingAmount ?? 0)"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        obligationId = try container.decodeIfPresent(Int.self, forKey: .obligationId)
        balanceType = try container.decodeIfPresent(BalanceType.self, forKey: .balanceType)
        title = try container.decodeIfPresent(String.self, forKey: .title)

        let sourceContainer = try? container.nestedContainer(keyedBy: SourceKeys.self, forKey: .source)
        if let sourceContainer {
            sourceType = MeBalanceItem.decodeSourceType(from: sourceContainer)
            sourceId = try sourceContainer.decodeIfPresent(Int.self, forKey: .id)
            sourceTitle = try sourceContainer.decodeIfPresent(String.self, forKey: .title)
        } else {
            sourceType = try container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
            sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
            sourceTitle = nil
        }

        let scopeContainer = try? container.nestedContainer(keyedBy: ScopeKeys.self, forKey: .scope)
        if let scopeContainer {
            scopeType = MeBalanceItem.decodeScopeType(from: scopeContainer)
            scopeId = try scopeContainer.decodeIfPresent(Int.self, forKey: .id)
            scopeTitle = try scopeContainer.decodeIfPresent(String.self, forKey: .title)
        } else {
            scopeType = nil
            scopeId = nil
            scopeTitle = nil
        }

        let counterpartyContainer = try? container.nestedContainer(keyedBy: CounterpartyKeys.self, forKey: .counterparty)
        if let counterpartyContainer {
            counterpartyUserId = try counterpartyContainer.decodeIfPresent(Int.self, forKey: .userId)
            counterpartyFullName = try counterpartyContainer.decodeIfPresent(String.self, forKey: .fullName)
        } else {
            counterpartyUserId = nil
            counterpartyFullName = nil
        }

        let amountsContainer = try? container.nestedContainer(keyedBy: AmountsKeys.self, forKey: .amounts)
        if let amountsContainer {
            totalAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .total)
            paidAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .paid)
            remainingAmount =
                (try? amountsContainer.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
        } else {
            totalAmount = nil
            paidAmount = nil
            remainingAmount =
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
        }

        amount =
            (try? container.decodeMinorUnitsIfPresent(forKey: .amount)) ??
            totalAmount ??
            remainingAmount
        status = try container.decodeIfPresent(ObligationStatus.self, forKey: .status)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
    }

    private static func decodeSourceType(from container: KeyedDecodingContainer<SourceKeys>) -> ObligationSourceType? {
        if let typed = try? container.decode(ObligationSourceType.self, forKey: .type) {
            return typed
        }
        if let rawInt = try? container.decode(Int.self, forKey: .type) {
            return ObligationSourceType(rawValue: rawInt)
        }
        if let rawString = try? container.decode(String.self, forKey: .type) {
            if let asInt = Int(rawString), let mapped = ObligationSourceType(rawValue: asInt) {
                return mapped
            }
            switch rawString.lowercased() {
            case "debt":
                return .debt
            case "expense":
                return .expense
            case "expense_bundle", "bundle", "expensebundle":
                return .expenseBundle
            default:
                return nil
            }
        }
        return nil
    }

    private static func decodeScopeType(from container: KeyedDecodingContainer<ScopeKeys>) -> ScopeType? {
        if let typed = try? container.decode(ScopeType.self, forKey: .type) {
            return typed
        }
        if let rawInt = try? container.decode(Int.self, forKey: .type) {
            return ScopeType(rawValue: rawInt)
        }
        if let rawString = try? container.decode(String.self, forKey: .type) {
            switch rawString.lowercased() {
            case "group":
                return .group
            case "pair":
                return .pair
            default:
                return nil
            }
        }
        return nil
    }
}

extension MeBalanceItem {
    func asObligation(direction: BalanceType, fallbackId: Int, fallbackDate: String) -> Obligation {
        let resolvedType = sourceType ?? .debt
        let resolvedSourceId = sourceId ?? fallbackId
        let rawAmount = remainingAmount ?? amount ?? 0
        let signedAmount = direction == .pay ? -abs(rawAmount) : abs(rawAmount)
        let obligationIdBase = (resolvedType.rawValue * 1_000_000) + resolvedSourceId
        let obligationId = direction == .pay ? obligationIdBase : obligationIdBase + 500_000_000

        return Obligation(
            id: obligationId,
            sourceType: resolvedType,
            sourceId: resolvedSourceId,
            scopeId: nil,
            payerId: nil,
            recipientId: nil,
            amount: MoneyCodec.decimalString(fromMinorUnits: signedAmount),
            status: status ?? .open,
            createdAt: createdAt ?? fallbackDate
        )
    }
}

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

struct AppEnumsResponse: Decodable {
    let shared: [String: APIEnumValue]?
    let debts: [String: APIEnumValue]?
    let expenses: [String: APIEnumValue]?
    let groups: [String: APIEnumValue]?
    let scopeType: APIEnumValue?
    let expenseBundles: [String: APIEnumValue]?
    let payments: [String: APIEnumValue]?
    let users: [String: APIEnumValue]?

    enum CodingKeys: String, CodingKey {
        case shared, debts, expenses, groups, payments, users
        case scopeType = "scope_type"
        case expenseBundles = "expense_bundles"
    }
}

extension AppEnumsResponse {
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
