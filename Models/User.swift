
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
    let currentPayByCurrency: [String: Int]?
    let currentReceiveByCurrency: [String: Int]?
    let overallByViewCurrency: [String: Int]?
    let selectedCurrencyCode: String?
    
    enum CodingKeys: String, CodingKey {
        case id, phone, role, status
        case firstName = "first_name"
        case lastName = "last_name"
        case currentPay = "current_pay"
        case currentReceive = "current_receive"
        case currentPayByCurrency = "current_pay_by_currency"
        case currentReceiveByCurrency = "current_receive_by_currency"
        case overallByViewCurrency = "overall_by_view_currency"
        case totalsByCurrency = "totals_by_currency"
        case balance
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(Int.self, forKey: .id)
        phone = try container.decodeIfPresent(String.self, forKey: .phone)
        firstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        role = try container.decodeIfPresent(String.self, forKey: .role)
        status = try container.decodeIfPresent(UserStatus.self, forKey: .status)
        let balanceSnapshot = try container.decodeIfPresent(BalanceSnapshot.self, forKey: .balance)

        let directCurrentPay = try container.decodeMinorUnitsIfPresent(forKey: .currentPay)
        let directCurrentReceive = try container.decodeMinorUnitsIfPresent(forKey: .currentReceive)
        let directCurrentPayByCurrency = Self.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            key: .currentPayByCurrency
        )
        let directCurrentReceiveByCurrency = Self.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            key: .currentReceiveByCurrency
        )
        let directOverallByViewCurrency = Self.decodeMinorUnitsByCurrencyIfPresent(
            container: container,
            key: .overallByViewCurrency
        )
        let overallByTotalsByCurrency = Self.decodeOverallByTotalsByCurrencyIfPresent(
            container: container,
            key: .totalsByCurrency
        )

        let selectedTotalsEntry = balanceSnapshot?.selectedTotalsByViewCurrencyEntry
        let nonMixedByCurrency = balanceSnapshot?.balancesByCurrencyMaps

        currentPay = directCurrentPay ?? selectedTotalsEntry?.pay
        currentReceive = directCurrentReceive ?? selectedTotalsEntry?.receive
        currentPayByCurrency = directCurrentPayByCurrency ?? nonMixedByCurrency?.payByCurrency
        currentReceiveByCurrency = directCurrentReceiveByCurrency ?? nonMixedByCurrency?.receiveByCurrency
        overallByViewCurrency = directOverallByViewCurrency
            ?? balanceSnapshot?.overallByViewCurrency
            ?? overallByTotalsByCurrency
        selectedCurrencyCode = balanceSnapshot?.selectedCurrencyCode
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(phone, forKey: .phone)
        try container.encodeIfPresent(firstName, forKey: .firstName)
        try container.encodeIfPresent(lastName, forKey: .lastName)
        try container.encodeIfPresent(role, forKey: .role)
        try container.encodeIfPresent(status, forKey: .status)
        try container.encodeMinorUnitsIfPresent(currentPay, forKey: .currentPay)
        try container.encodeMinorUnitsIfPresent(currentReceive, forKey: .currentReceive)
        try container.encodeIfPresent(currentPayByCurrency, forKey: .currentPayByCurrency)
        try container.encodeIfPresent(currentReceiveByCurrency, forKey: .currentReceiveByCurrency)
        try container.encodeIfPresent(overallByViewCurrency, forKey: .overallByViewCurrency)
    }

    private static func decodeMinorUnitsByCurrencyIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [String: Int]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        if let stringMap = try? container.decode([String: String].self, forKey: key) {
            return normalizedMinorUnitsByCurrency(from: stringMap)
        }
        if let intMap = try? container.decode([String: Int].self, forKey: key) {
            return normalizedMinorUnitsByCurrency(from: intMap)
        }
        if let doubleMap = try? container.decode([String: Double].self, forKey: key) {
            return normalizedMinorUnitsByCurrency(from: doubleMap)
        }

        return nil
    }

    private static func decodeOverallByTotalsByCurrencyIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [String: Int]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        guard let totalsByCurrency = try? container.decode([String: TotalsByCurrencyEntry].self, forKey: key),
              !totalsByCurrency.isEmpty else {
            return nil
        }

        var overall: [String: Int] = [:]
        for (rawCode, entry) in totalsByCurrency {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            let net = entry.receive - entry.pay
            if net != 0 {
                overall[code] = net
            }
        }
        return overall.isEmpty ? nil : overall
    }

    private static func normalizedMinorUnitsByCurrency(from values: [String: String]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, rawAmount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode),
                  let amount = MoneyCodec.minorUnits(fromMajorString: rawAmount) else {
                continue
            }
            normalized[code] = amount
        }
        return normalized.isEmpty ? nil : normalized
    }

    private static func normalizedMinorUnitsByCurrency(from values: [String: Int]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, amount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = amount
        }
        return normalized.isEmpty ? nil : normalized
    }

    private static func normalizedMinorUnitsByCurrency(from values: [String: Double]) -> [String: Int]? {
        var normalized: [String: Int] = [:]
        for (rawCode, rawAmount) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = MoneyCodec.minorUnits(fromMajorDecimal: Decimal(rawAmount))
        }
        return normalized.isEmpty ? nil : normalized
    }

    private struct TotalsByCurrencyEntry: Decodable {
        let pay: Int
        let receive: Int

        enum CodingKeys: String, CodingKey {
            case pay, receive
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
        }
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
        currentReceive: Int? = nil,
        currentPayByCurrency: [String: Int]? = nil,
        currentReceiveByCurrency: [String: Int]? = nil,
        overallByViewCurrency: [String: Int]? = nil,
        selectedCurrencyCode: String? = nil
    ) {
        self.id = id
        self.phone = phone
        self.firstName = firstName
        self.lastName = lastName
        self.role = role
        self.status = status
        self.currentPay = currentPay
        self.currentReceive = currentReceive
        self.currentPayByCurrency = currentPayByCurrency
        self.currentReceiveByCurrency = currentReceiveByCurrency
        self.overallByViewCurrency = overallByViewCurrency
        self.selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(selectedCurrencyCode)
    }

    private struct BalanceSnapshot: Decodable {
        let selectedCurrencyCode: String?
        let totalsByViewCurrency: [String: ViewTotals]
        let balancesByCurrency: [BalanceByCurrencyRow]

        enum CodingKeys: String, CodingKey {
            case selectedCurrencyCode = "selected_currency_code"
            case totalsByViewCurrency = "totals_by_view_currency"
            case balancesByCurrency = "balances_by_currency"
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let raw = try container.decodeIfPresent(String.self, forKey: .selectedCurrencyCode) {
                selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(raw)
            } else {
                selectedCurrencyCode = nil
            }

            totalsByViewCurrency = Self.decodeTotalsByViewCurrency(from: container, key: .totalsByViewCurrency)
            balancesByCurrency = Self.decodeBalancesByCurrency(from: container, key: .balancesByCurrency)
        }

        var selectedTotalsByViewCurrencyEntry: ViewTotals? {
            if let selectedCurrencyCode,
               let selected = totalsByViewCurrency[selectedCurrencyCode] {
                return selected
            }
            if let uzs = totalsByViewCurrency["UZS"] {
                return uzs
            }
            return totalsByViewCurrency
                .sorted { lhs, rhs in lhs.key < rhs.key }
                .first?
                .value
        }

        var overallByViewCurrency: [String: Int]? {
            var result: [String: Int] = [:]
            for (code, totals) in totalsByViewCurrency {
                if totals.balance != 0 {
                    result[code] = totals.balance
                }
            }
            return result.isEmpty ? nil : result
        }

        var balancesByCurrencyMaps: (payByCurrency: [String: Int], receiveByCurrency: [String: Int])? {
            var payByCurrency: [String: Int] = [:]
            var receiveByCurrency: [String: Int] = [:]

            for row in balancesByCurrency {
                guard let code = row.currencyCode else { continue }
                payByCurrency[code] = row.pay
                receiveByCurrency[code] = row.receive
            }

            if payByCurrency.isEmpty && receiveByCurrency.isEmpty {
                return nil
            }

            return (payByCurrency, receiveByCurrency)
        }

        private static func decodeTotalsByViewCurrency(
            from container: KeyedDecodingContainer<CodingKeys>,
            key: CodingKeys
        ) -> [String: ViewTotals] {
            guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
                return [:]
            }

            guard let rawMap = try? container.decode([String: ViewTotals].self, forKey: key) else {
                return [:]
            }

            var normalized: [String: ViewTotals] = [:]
            for (rawCode, totals) in rawMap {
                guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
                normalized[code] = totals
            }
            return normalized
        }

        private static func decodeBalancesByCurrency(
            from container: KeyedDecodingContainer<CodingKeys>,
            key: CodingKeys
        ) -> [BalanceByCurrencyRow] {
            guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
                return []
            }

            if let rows = try? container.decode([BalanceByCurrencyRow].self, forKey: key) {
                return rows
            }

            if let map = try? container.decode([String: ViewTotals].self, forKey: key) {
                return map.compactMap { rawCode, totals in
                    guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { return nil }
                    return BalanceByCurrencyRow(currencyCode: code, pay: totals.pay, receive: totals.receive, balance: totals.balance)
                }
            }

            return []
        }
    }

    private struct ViewTotals: Decodable {
        let pay: Int
        let receive: Int
        let balance: Int

        enum CodingKeys: String, CodingKey {
            case pay, receive, balance
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
            balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
        }
    }

    private struct BalanceByCurrencyRow: Decodable {
        let currencyCode: String?
        let pay: Int
        let receive: Int
        let balance: Int

        enum CodingKeys: String, CodingKey {
            case currencyCode = "currency_code"
            case pay, receive, balance
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let rawCode = try container.decodeIfPresent(String.self, forKey: .currencyCode) {
                currencyCode = MoneyCodec.normalizedCurrencyCode(rawCode)
            } else {
                currencyCode = nil
            }
            pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
            receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
            balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
        }

        init(currencyCode: String, pay: Int, receive: Int, balance: Int) {
            self.currencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode)
            self.pay = pay
            self.receive = receive
            self.balance = balance
        }
    }
}

struct UserListResponse: Codable {
    let data: [User]
    let total: Int
}
