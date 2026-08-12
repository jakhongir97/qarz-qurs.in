import Foundation

struct MeBalancesData: Decodable, Hashable {
    let type: BalanceType
    let totals: MeBalanceTotals
    let items: [MeBalanceItem]
    /// The DEPRECATED alias (§0.0.20). It is `count($items)` over the page the
    /// server just capped, so at the cap it is a floor and not a total — which is
    /// exactly why it must keep being decoded rather than deleted: build-50
    /// clients read it for the truncation banner, and every consumer here still
    /// falls back to it against a server that predates `total_count`.
    let itemsCount: Int?
    /// §0.0.20: the real row count behind the whole filtered query, independent of
    /// `limit`. Where this is present the client stops guessing — the hero can
    /// print an exact figure at the 200-row cap, and paging can stop on arithmetic
    /// instead of on "the page came back full, so there is probably more".
    let totalCount: Int?
    /// §0.0.20: the server's own answer to "is there another page?", which is the
    /// only one that is right at the boundary — a page that lands exactly on the
    /// cap is indistinguishable from a truncated one by row count alone.
    let hasMore: Bool?
    let pagination: APIPagination?

    enum CodingKeys: String, CodingKey {
        case type, totals, items, pagination
        case itemsCount = "items_count"
        case totalCount = "total_count"
        case hasMore = "has_more"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        type = try container.decode(BalanceType.self, forKey: .type)
        totals = try container.decodeIfPresent(MeBalanceTotals.self, forKey: .totals) ?? MeBalanceTotals(pay: 0, receive: 0)
        items = try container.decodeIfPresent([MeBalanceItem].self, forKey: .items) ?? []
        itemsCount = Self.decodeIntIfPresent(from: container, forKey: .itemsCount)
        totalCount = Self.decodeIntIfPresent(from: container, forKey: .totalCount)
        // Non-throwing like every other field on this payload: the balance feed is
        // the pay-target picker's only source, and a paging hint is never worth
        // emptying it.
        hasMore = (try? container.decodeIfPresent(Bool.self, forKey: .hasMore)) ?? nil
        pagination = try container.decodeIfPresent(APIPagination.self, forKey: .pagination)
    }

    /// The count to render and to page on: the contracted total where the server
    /// sends it, the deprecated per-page alias otherwise, and the envelope's own
    /// total as the last resort.
    var resolvedTotalCount: Int? {
        totalCount ?? itemsCount ?? pagination?.total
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
        self.payByCurrency = CurrencyMinorUnitsSupport.normalized(from: payByCurrency) ?? [:]
        self.receiveByCurrency = CurrencyMinorUnitsSupport.normalized(from: receiveByCurrency) ?? [:]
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

        let directPayByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(from: container, forKey: .payByCurrency)
        let directReceiveByCurrency = CurrencyMinorUnitsSupport.decodeIfPresent(from: container, forKey: .receiveByCurrency)
        let scopedByCurrency = Self.balanceRowsByCurrencyMaps(from: balancesByCurrency)
        payByCurrency = directPayByCurrency ?? scopedByCurrency.payByCurrency
        receiveByCurrency = directReceiveByCurrency ?? scopedByCurrency.receiveByCurrency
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
