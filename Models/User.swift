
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

struct APIPagination: Decodable, Hashable {
    let currentPage: Int
    let perPage: Int
    let lastPage: Int
    let total: Int?
    let from: Int?
    let to: Int?
    let hasMorePages: Bool

    enum CodingKeys: String, CodingKey {
        case currentPage = "current_page"
        case perPage = "per_page"
        case lastPage = "last_page"
        case total
        case from
        case to
        case hasMorePages = "has_more_pages"
    }

    init(
        currentPage: Int,
        perPage: Int,
        lastPage: Int,
        total: Int?,
        from: Int?,
        to: Int?,
        hasMorePages: Bool? = nil
    ) {
        let normalizedCurrentPage = max(currentPage, 1)
        let normalizedLastPage = max(lastPage, normalizedCurrentPage)

        self.currentPage = normalizedCurrentPage
        self.perPage = max(perPage, 0)
        self.lastPage = normalizedLastPage
        self.total = total
        self.from = from
        self.to = to
        self.hasMorePages = hasMorePages ?? (normalizedCurrentPage < normalizedLastPage)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        currentPage = max(Self.decodeIntIfPresent(from: container, forKey: .currentPage) ?? 1, 1)
        perPage = max(Self.decodeIntIfPresent(from: container, forKey: .perPage) ?? 0, 0)
        let decodedLastPage = Self.decodeIntIfPresent(from: container, forKey: .lastPage)
        total = Self.decodeIntIfPresent(from: container, forKey: .total)
        from = Self.decodeIntIfPresent(from: container, forKey: .from)
        to = Self.decodeIntIfPresent(from: container, forKey: .to)
        if let decodedLastPage, decodedLastPage > 0 {
            lastPage = max(decodedLastPage, currentPage)
        } else if let total, perPage > 0 {
            let computedLastPage = Int(ceil(Double(total) / Double(perPage)))
            lastPage = max(computedLastPage, currentPage)
        } else {
            lastPage = currentPage
        }

        let explicitHasMore = Self.decodeBoolIfPresent(from: container, forKey: .hasMorePages)
        hasMorePages = explicitHasMore ?? (currentPage < lastPage)
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }

    private static func decodeBoolIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Bool? {
        if let boolValue = try? container.decodeIfPresent(Bool.self, forKey: key) {
            return boolValue
        }
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue != 0
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            switch stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes":
                return true
            case "0", "false", "no":
                return false
            default:
                return nil
            }
        }
        return nil
    }
}

// MARK: - Me Balances

struct MeBalancesData: Decodable, Hashable {
    let type: BalanceType
    let totals: MeBalanceTotals
    let items: [MeBalanceItem]
    let itemsCount: Int?
    let pagination: APIPagination?

    enum CodingKeys: String, CodingKey {
        case type, totals, items, pagination
        case itemsCount = "items_count"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(BalanceType.self, forKey: .type)
        totals = try container.decodeIfPresent(MeBalanceTotals.self, forKey: .totals) ?? MeBalanceTotals(pay: 0, receive: 0)
        items = try container.decodeIfPresent([MeBalanceItem].self, forKey: .items) ?? []
        itemsCount = Self.decodeIntIfPresent(from: container, forKey: .itemsCount)
        pagination = try container.decodeIfPresent(APIPagination.self, forKey: .pagination)
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }
}

struct MeBalanceTotals: Decodable, Hashable {
    let pay: Int
    let receive: Int
    let payByCurrency: [String: Int]
    let receiveByCurrency: [String: Int]
    let selectedCurrencyCode: String?
    let totalsByViewCurrency: [String: MeBalanceViewTotals]
    let balancesByCurrency: [MeBalanceByCurrencyRow]
    let globalTotalsByViewCurrency: [String: MeBalanceViewTotals]
    let globalBalancesByCurrency: [MeBalanceByCurrencyRow]

    enum CodingKeys: String, CodingKey {
        case pay, receive
        case payByCurrency = "pay_by_currency"
        case receiveByCurrency = "receive_by_currency"
        case selectedCurrencyCode = "selected_currency_code"
        case totalsByViewCurrency = "totals_by_view_currency"
        case balancesByCurrency = "balances_by_currency"
        case globalTotalsByViewCurrency = "global_totals_by_view_currency"
        case globalBalancesByCurrency = "global_balances_by_currency"
    }

    init(
        pay: Int,
        receive: Int,
        payByCurrency: [String: Int] = [:],
        receiveByCurrency: [String: Int] = [:],
        selectedCurrencyCode: String? = nil,
        totalsByViewCurrency: [String: MeBalanceViewTotals] = [:],
        balancesByCurrency: [MeBalanceByCurrencyRow] = [],
        globalTotalsByViewCurrency: [String: MeBalanceViewTotals] = [:],
        globalBalancesByCurrency: [MeBalanceByCurrencyRow] = []
    ) {
        self.pay = pay
        self.receive = receive
        self.payByCurrency = Self.normalizedMinorUnitsByCurrency(from: payByCurrency) ?? [:]
        self.receiveByCurrency = Self.normalizedMinorUnitsByCurrency(from: receiveByCurrency) ?? [:]
        self.selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(selectedCurrencyCode)
        self.totalsByViewCurrency = Self.normalizedViewTotalsByCurrency(totalsByViewCurrency)
        self.balancesByCurrency = Self.normalizedBalanceRowsByCurrency(balancesByCurrency)
        self.globalTotalsByViewCurrency = Self.normalizedViewTotalsByCurrency(globalTotalsByViewCurrency)
        self.globalBalancesByCurrency = Self.normalizedBalanceRowsByCurrency(globalBalancesByCurrency)
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let rawSelectedCurrencyCode = try container.decodeIfPresent(String.self, forKey: .selectedCurrencyCode) {
            selectedCurrencyCode = MoneyCodec.normalizedCurrencyCode(rawSelectedCurrencyCode)
        } else {
            selectedCurrencyCode = nil
        }

        totalsByViewCurrency = Self.decodeViewTotalsMapIfPresent(container: container, key: .totalsByViewCurrency) ?? [:]
        balancesByCurrency = Self.decodeBalanceRowsIfPresent(container: container, key: .balancesByCurrency) ?? []
        globalTotalsByViewCurrency = Self.decodeViewTotalsMapIfPresent(container: container, key: .globalTotalsByViewCurrency) ?? [:]
        globalBalancesByCurrency = Self.decodeBalanceRowsIfPresent(container: container, key: .globalBalancesByCurrency) ?? []

        let directPay = try container.decodeMinorUnitsIfPresent(forKey: .pay)
        let directReceive = try container.decodeMinorUnitsIfPresent(forKey: .receive)
        let selectedViewTotals = Self.selectedViewTotalsEntry(
            selectedCurrencyCode: selectedCurrencyCode,
            totalsByViewCurrency: totalsByViewCurrency
        )
        pay = directPay ?? selectedViewTotals?.pay ?? 0
        receive = directReceive ?? selectedViewTotals?.receive ?? 0

        let directPayByCurrency = Self.decodeMinorUnitsByCurrencyIfPresent(container: container, key: .payByCurrency)
        let directReceiveByCurrency = Self.decodeMinorUnitsByCurrencyIfPresent(container: container, key: .receiveByCurrency)
        let scopedByCurrency = Self.balanceRowsByCurrencyMaps(from: balancesByCurrency)
        payByCurrency = directPayByCurrency ?? scopedByCurrency.payByCurrency
        receiveByCurrency = directReceiveByCurrency ?? scopedByCurrency.receiveByCurrency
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

    private static func decodeViewTotalsMapIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [String: MeBalanceViewTotals]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        if let typed = try? container.decode([String: MeBalanceViewTotals].self, forKey: key) {
            let normalized = normalizedViewTotalsByCurrency(typed)
            return normalized.isEmpty ? nil : normalized
        }

        if let stringMap = try? container.decode([String: [String: String]].self, forKey: key) {
            var normalized: [String: MeBalanceViewTotals] = [:]
            for (rawCode, rawTotals) in stringMap {
                guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
                let pay = MoneyCodec.minorUnits(fromMajorString: rawTotals["pay"] ?? "") ?? 0
                let receive = MoneyCodec.minorUnits(fromMajorString: rawTotals["receive"] ?? "") ?? 0
                let balance = MoneyCodec.minorUnits(fromMajorString: rawTotals["balance"] ?? "") ?? (receive - pay)
                normalized[code] = MeBalanceViewTotals(pay: pay, receive: receive, balance: balance)
            }
            return normalized.isEmpty ? nil : normalized
        }

        return nil
    }

    private static func decodeBalanceRowsIfPresent(
        container: KeyedDecodingContainer<CodingKeys>,
        key: CodingKeys
    ) -> [MeBalanceByCurrencyRow]? {
        guard container.contains(key), (try? container.decodeNil(forKey: key)) == false else {
            return nil
        }

        if let rows = try? container.decode([MeBalanceByCurrencyRow].self, forKey: key) {
            let normalized = normalizedBalanceRowsByCurrency(rows)
            return normalized.isEmpty ? nil : normalized
        }

        if let map = try? container.decode([String: MeBalanceViewTotals].self, forKey: key) {
            let rows: [MeBalanceByCurrencyRow] = map.compactMap { rawCode, totals in
                guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { return nil }
                return MeBalanceByCurrencyRow(currencyCode: code, pay: totals.pay, receive: totals.receive, balance: totals.balance)
            }
            return rows.isEmpty ? nil : rows
        }

        if let map = try? container.decode([String: [String: String]].self, forKey: key) {
            let rows: [MeBalanceByCurrencyRow] = map.compactMap { rawCode, rawTotals -> MeBalanceByCurrencyRow? in
                guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { return nil }
                let pay = MoneyCodec.minorUnits(fromMajorString: rawTotals["pay"] ?? "") ?? 0
                let receive = MoneyCodec.minorUnits(fromMajorString: rawTotals["receive"] ?? "") ?? 0
                let balance = MoneyCodec.minorUnits(fromMajorString: rawTotals["balance"] ?? "") ?? (receive - pay)
                return MeBalanceByCurrencyRow(currencyCode: code, pay: pay, receive: receive, balance: balance)
            }
            return rows.isEmpty ? nil : rows
        }

        return nil
    }

    private static func selectedViewTotalsEntry(
        selectedCurrencyCode: String?,
        totalsByViewCurrency: [String: MeBalanceViewTotals]
    ) -> MeBalanceViewTotals? {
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

    private static func balanceRowsByCurrencyMaps(
        from rows: [MeBalanceByCurrencyRow]
    ) -> (payByCurrency: [String: Int], receiveByCurrency: [String: Int]) {
        var payByCurrency: [String: Int] = [:]
        var receiveByCurrency: [String: Int] = [:]

        for row in rows {
            guard let code = row.currencyCode else { continue }
            payByCurrency[code] = row.pay
            receiveByCurrency[code] = row.receive
        }

        return (
            payByCurrency: payByCurrency,
            receiveByCurrency: receiveByCurrency
        )
    }

    private static func normalizedViewTotalsByCurrency(
        _ values: [String: MeBalanceViewTotals]
    ) -> [String: MeBalanceViewTotals] {
        var normalized: [String: MeBalanceViewTotals] = [:]
        for (rawCode, totals) in values {
            guard let code = MoneyCodec.normalizedCurrencyCode(rawCode) else { continue }
            normalized[code] = totals
        }
        return normalized
    }

    private static func normalizedBalanceRowsByCurrency(
        _ rows: [MeBalanceByCurrencyRow]
    ) -> [MeBalanceByCurrencyRow] {
        var seen = Set<String>()
        var normalized: [MeBalanceByCurrencyRow] = []

        for row in rows {
            guard let rawCode = row.currencyCode,
                  let code = MoneyCodec.normalizedCurrencyCode(rawCode) else {
                continue
            }
            if seen.insert(code).inserted {
                normalized.append(
                    MeBalanceByCurrencyRow(
                        currencyCode: code,
                        pay: row.pay,
                        receive: row.receive,
                        balance: row.balance
                    )
                )
            }
        }

        return normalized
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
}

struct MeBalanceViewTotals: Decodable, Hashable {
    let pay: Int
    let receive: Int
    let balance: Int

    enum CodingKeys: String, CodingKey {
        case pay, receive, balance
    }

    init(pay: Int, receive: Int, balance: Int) {
        self.pay = pay
        self.receive = receive
        self.balance = balance
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
        receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
        balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
    }
}

struct MeBalanceByCurrencyRow: Decodable, Hashable {
    let currencyCode: String?
    let pay: Int
    let receive: Int
    let balance: Int

    enum CodingKeys: String, CodingKey {
        case currencyCode = "currency_code"
        case pay, receive, balance
    }

    init(currencyCode: String, pay: Int, receive: Int, balance: Int) {
        self.currencyCode = MoneyCodec.normalizedCurrencyCode(currencyCode)
        self.pay = pay
        self.receive = receive
        self.balance = balance
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if let raw = try container.decodeIfPresent(String.self, forKey: .currencyCode) {
            currencyCode = MoneyCodec.normalizedCurrencyCode(raw)
        } else {
            currencyCode = nil
        }
        pay = try container.decodeMinorUnitsIfPresent(forKey: .pay) ?? 0
        receive = try container.decodeMinorUnitsIfPresent(forKey: .receive) ?? 0
        balance = (try? container.decodeMinorUnitsIfPresent(forKey: .balance)) ?? (receive - pay)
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
    let currencyCode: String?
    let sourceCurrencyCode: String?
    let payCurrencyCode: String?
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
        case currencyCode = "currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
        case scopeTypeRaw = "scope_type"
        case scopeIdRaw = "scope_id"
        case status
        case createdAt = "created_at"
    }

    enum SourceKeys: String, CodingKey {
        case type, id, title
        case currencyCode = "currency_code"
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
        case currencyCode = "currency_code"
        case sourceCurrencyCode = "source_currency_code"
        case payCurrencyCode = "pay_currency_code"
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
        obligationId = Self.decodeIntIfPresent(from: container, forKey: .obligationId)
        balanceType = try container.decodeIfPresent(BalanceType.self, forKey: .balanceType)
        title = try container.decodeIfPresent(String.self, forKey: .title)

        let sourceContainer = try? container.nestedContainer(keyedBy: SourceKeys.self, forKey: .source)
        let sourceCurrencyFromSourceContainer: String?
        if let sourceContainer {
            sourceType = MeBalanceItem.decodeSourceType(from: sourceContainer)
            sourceId = Self.decodeIntIfPresent(from: sourceContainer, forKey: .id)
            sourceTitle = try sourceContainer.decodeIfPresent(String.self, forKey: .title)
            sourceCurrencyFromSourceContainer = Self.decodeCurrencyCodeIfPresent(
                from: sourceContainer,
                forKey: .currencyCode
            )
        } else {
            sourceType = try container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
            sourceId = Self.decodeIntIfPresent(from: container, forKey: .sourceId)
            sourceTitle = nil
            sourceCurrencyFromSourceContainer = nil
        }

        let scopeContainer = try? container.nestedContainer(keyedBy: ScopeKeys.self, forKey: .scope)
        if let scopeContainer {
            scopeType = MeBalanceItem.decodeScopeType(from: scopeContainer)
            scopeId = Self.decodeIntIfPresent(from: scopeContainer, forKey: .id)
            scopeTitle = try scopeContainer.decodeIfPresent(String.self, forKey: .title)
        } else {
            scopeType = try container.decodeIfPresent(ScopeType.self, forKey: .scopeTypeRaw)
            scopeId = Self.decodeIntIfPresent(from: container, forKey: .scopeIdRaw)
            scopeTitle = nil
        }

        let counterpartyContainer = try? container.nestedContainer(keyedBy: CounterpartyKeys.self, forKey: .counterparty)
        if let counterpartyContainer {
            counterpartyUserId = Self.decodeIntIfPresent(from: counterpartyContainer, forKey: .userId)
            counterpartyFullName = try counterpartyContainer.decodeIfPresent(String.self, forKey: .fullName)
        } else {
            counterpartyUserId = nil
            counterpartyFullName = nil
        }

        let amountsContainer = try? container.nestedContainer(keyedBy: AmountsKeys.self, forKey: .amounts)
        let amountsCurrencyCode: String?
        let amountsSourceCurrencyCode: String?
        let amountsPayCurrencyCode: String?
        if let amountsContainer {
            totalAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .total)
            paidAmount = try amountsContainer.decodeMinorUnitsIfPresent(forKey: .paid)
            remainingAmount =
                (try? amountsContainer.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
            amountsCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .currencyCode)
            amountsSourceCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .sourceCurrencyCode)
            amountsPayCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: amountsContainer, forKey: .payCurrencyCode)
        } else {
            totalAmount = nil
            paidAmount = nil
            remainingAmount =
                (try? container.decodeMinorUnitsIfPresent(forKey: .remainingAmount)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .remaining)) ??
                (try? container.decodeMinorUnitsIfPresent(forKey: .amountLeft))
            amountsCurrencyCode = nil
            amountsSourceCurrencyCode = nil
            amountsPayCurrencyCode = nil
        }

        amount =
            (try? container.decodeMinorUnitsIfPresent(forKey: .amount)) ??
            totalAmount ??
            remainingAmount
        let topCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .currencyCode)
        let topSourceCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .sourceCurrencyCode)
        let topPayCurrencyCode = Self.decodeCurrencyCodeIfPresent(from: container, forKey: .payCurrencyCode)
        currencyCode = amountsCurrencyCode
            ?? sourceCurrencyFromSourceContainer
            ?? topCurrencyCode
        sourceCurrencyCode = amountsSourceCurrencyCode
            ?? topSourceCurrencyCode
            ?? currencyCode
        payCurrencyCode = amountsPayCurrencyCode
            ?? topPayCurrencyCode
        status = try container.decodeIfPresent(ObligationStatus.self, forKey: .status)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
    }

    private static func decodeIntIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> Int? {
        if let intValue = try? container.decodeIfPresent(Int.self, forKey: key) {
            return intValue
        }
        if let stringValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return Int(stringValue.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if let doubleValue = try? container.decodeIfPresent(Double.self, forKey: key) {
            return Int(doubleValue)
        }
        return nil
    }

    private static func decodeCurrencyCodeIfPresent<K: CodingKey>(
        from container: KeyedDecodingContainer<K>,
        forKey key: K
    ) -> String? {
        if let rawValue = try? container.decodeIfPresent(String.self, forKey: key) {
            return MoneyCodec.normalizedCurrencyCode(rawValue)
        }
        return nil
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
    var displayCurrencyCode: String? {
        MoneyCodec.normalizedCurrencyCode(currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(sourceCurrencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(payCurrencyCode)
    }

    var quickPayResolvedSourceType: ObligationSourceType? {
        if let sourceType {
            return sourceType
        }

        let normalizedParts = [sourceTitle, title]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map {
                $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                    .lowercased()
            }

        guard !normalizedParts.isEmpty else {
            return nil
        }

        let haystack = normalizedParts.joined(separator: " ")
        if haystack.contains("debt") || haystack.contains("loan") || haystack.contains("qarz") {
            return .debt
        }
        if haystack.contains("bundle") || haystack.contains("expense_bundle") {
            return .expenseBundle
        }
        if haystack.contains("expense") || haystack.contains("xarajat") {
            return .expense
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

        let obligationIdBase: Int
        if let backendObligationId = obligationId, backendObligationId > 0 {
            obligationIdBase = backendObligationId
        } else {
            let normalizedSourceId = max(resolvedSourceId, 0)
            let sourceBasedId = (resolvedType.rawValue * 1_000_000) + normalizedSourceId
            let normalizedFallbackId = max(fallbackId, 1)
            obligationIdBase = sourceBasedId + normalizedFallbackId
        }

        let obligationId = direction == .pay ? obligationIdBase : obligationIdBase + 500_000_000

        return Obligation(
            id: obligationId,
            sourceType: resolvedType,
            sourceId: resolvedSourceId,
            scopeId: nil,
            payerId: nil,
            recipientId: nil,
            amount: MoneyCodec.decimalString(fromMinorUnits: signedAmount),
            currencyCode: displayCurrencyCode,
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
