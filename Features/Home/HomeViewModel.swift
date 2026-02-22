import Foundation
import SwiftUI

actor MeBalancesRepository {
    static let shared = MeBalancesRepository()

    private struct RequestKey: Hashable {
        let type: BalanceType
        let page: Int
        let perPage: Int?
    }

    private struct CacheEntry {
        let data: MeBalancesData
        let timestamp: Date
    }

    private var cache: [RequestKey: CacheEntry] = [:]
    private var inFlight: [RequestKey: Task<Result<MeBalancesData, Error>, Never>] = [:]
    private let cacheTTL: TimeInterval = 12
    private var cachedToken: String?

    func fetch(
        type: BalanceType,
        forceRefresh: Bool,
        page: Int = 1,
        perPage: Int? = nil
    ) async -> Result<MeBalancesData, Error> {
        let currentToken = TokenManager.shared.getToken() ?? ""
        if cachedToken != currentToken {
            for task in inFlight.values {
                task.cancel()
            }
            inFlight.removeAll()
            cache.removeAll()
            cachedToken = currentToken
        }

        let normalizedPage = max(page, 1)
        let normalizedPerPage = (perPage ?? 0) > 0 ? perPage : nil
        let key = RequestKey(type: type, page: normalizedPage, perPage: normalizedPerPage)
        let now = Date()

        if !forceRefresh,
           let cached = cache[key],
           now.timeIntervalSince(cached.timestamp) < cacheTTL {
            return .success(cached.data)
        }

        if let task = inFlight[key] {
            return await task.value
        }

        let task = Task<Result<MeBalancesData, Error>, Never> {
            do {
                let response: APIResponse<MeBalancesData> = try await APIClient.shared.request(
                    .meBalances(type: type, page: normalizedPage, perPage: normalizedPerPage)
                )
                return .success(response.data)
            } catch {
                return .failure(error)
            }
        }

        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil

        switch result {
        case .success(let data):
            cache[key] = CacheEntry(data: data, timestamp: Date())
            return .success(data)
        case .failure(let error):
            if let stale = cache[key] {
                return .success(stale.data)
            }
            return .failure(error)
        }
    }
}

@MainActor
class HomeViewModel: ObservableObject {
    @Published var obligations: [Obligation] = []
    @Published private(set) var balanceItemByObligationID: [Int: MeBalanceItem] = [:]
    @Published var isLoadingActivity = false
    @Published var activityErrorMessage: String?
    @Published var stats: HomeStats = HomeStats()

    struct HomeStats {
        var totalBalance: Int = 0
        var totalPay: Int = 0
        var totalReceive: Int = 0
        var payByCurrency: [String: Int] = [:]
        var receiveByCurrency: [String: Int] = [:]
        var overallByViewCurrency: [String: Int] = [:]
        var selectedCurrencyCode: String = "UZS"

        var totalBalanceCurrencyCode: String {
            let normalizedSelected = MoneyCodec.normalizedCurrencyCode(selectedCurrencyCode) ?? "UZS"
            if overallByViewCurrency[normalizedSelected] != nil {
                return normalizedSelected
            }
            if overallByViewCurrency["UZS"] != nil {
                return "UZS"
            }
            if let firstOverallCode = overallByViewCurrency.keys.sorted(by: Self.currencyCodeSort).first {
                return firstOverallCode
            }
            let net = Self.netByCurrency(receive: receiveByCurrency, pay: payByCurrency)
            if let firstNetCode = net.keys.sorted(by: Self.currencyCodeSort).first {
                return firstNetCode
            }
            return normalizedSelected
        }

        var totalBalanceDisplayMinorUnits: Int {
            if let selectedOverall = overallByViewCurrency[totalBalanceCurrencyCode] {
                return selectedOverall
            }
            let net = Self.netByCurrency(receive: receiveByCurrency, pay: payByCurrency)
            if let netAmount = net[totalBalanceCurrencyCode] {
                return netAmount
            }
            return totalBalance
        }

        var receiveSummaryText: String {
            Self.formatByCurrency(receiveByCurrency, fallbackAmount: totalReceive)
        }

        var paySummaryText: String {
            Self.formatByCurrency(payByCurrency, fallbackAmount: totalPay)
        }

        var netByCurrencySummaryText: String? {
            let merged = Self.netByCurrency(receive: receiveByCurrency, pay: payByCurrency)
            guard !merged.isEmpty else { return nil }

            let parts = merged
                .sorted { lhs, rhs in Self.currencyCodeSort(lhs.key, rhs.key) }
                .map { code, amount -> String in
                    let sign = amount > 0 ? "+" : "-"
                    let absoluteAmount = Swift.abs(amount)
                    let text = MoneyCodec.currencyString(fromMinorUnits: absoluteAmount, code: code)
                    return "\(sign)\(text)"
                }

            return parts.joined(separator: " • ")
        }

        var overallByViewSummaryText: String? {
            let primaryCode = totalBalanceCurrencyCode
            let extras = overallByViewCurrency
                .filter { code, amount in
                    code != primaryCode && amount != 0
                }
            guard !extras.isEmpty else { return nil }

            let parts = extras
                .sorted { lhs, rhs in Self.currencyCodeSort(lhs.key, rhs.key) }
                .map { code, amount in
                    "≈ \(MoneyCodec.currencyString(fromMinorUnits: amount, code: code))"
                }
            return parts.joined(separator: " • ")
        }

        private static func formatByCurrency(_ amounts: [String: Int], fallbackAmount: Int) -> String {
            let positive = amounts
                .filter { $0.value > 0 }

            if !positive.isEmpty {
                return positive
                    .sorted { lhs, rhs in currencyCodeSort(lhs.key, rhs.key) }
                    .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }
                    .joined(separator: " + ")
            }

            return MoneyCodec.currencyString(fromMinorUnits: fallbackAmount)
        }

        private static func netByCurrency(receive: [String: Int], pay: [String: Int]) -> [String: Int] {
            var net: [String: Int] = [:]

            for (code, value) in receive where value != 0 {
                net[code, default: 0] += value
            }
            for (code, value) in pay where value != 0 {
                net[code, default: 0] -= value
            }

            return net.filter { $0.value != 0 }
        }

        private static func currencyCodeSort(_ lhs: String, _ rhs: String) -> Bool {
            func rank(_ code: String) -> Int {
                switch code {
                case "USD": return 0
                case "UZS": return 1
                default: return 2
                }
            }

            let lhsRank = rank(lhs)
            let rhsRank = rank(rhs)
            if lhsRank != rhsRank {
                return lhsRank < rhsRank
            }
            return lhs < rhs
        }
    }

    func updateStats(currentUser: User?) {
        calculateStats(currentUser: currentUser)
    }

    func fetchRecentObligations(limit: Int = 6, forceRefresh: Bool = false) async {
        isLoadingActivity = true
        activityErrorMessage = nil

        async let payBalancesResult = fetchBalancesResult(type: .pay, forceRefresh: forceRefresh)
        async let receiveBalancesResult = fetchBalancesResult(type: .receive, forceRefresh: forceRefresh)

        let payBalances = await payBalancesResult
        let receiveBalances = await receiveBalancesResult
        var collectedErrors: [String] = []
        var payBalancesData: MeBalancesData?
        var receiveBalancesData: MeBalancesData?

        let payItems: [MeBalanceItem]
        switch payBalances {
        case .success(let data):
            payBalancesData = data
            payItems = data.items
        case .failure(let error):
            payItems = []
            collectedErrors.append(readableMessage(for: error))
        }

        let receiveItems: [MeBalanceItem]
        switch receiveBalances {
        case .success(let data):
            receiveBalancesData = data
            receiveItems = data.items
        case .failure(let error):
            receiveItems = []
            collectedErrors.append(readableMessage(for: error))
        }

        updateStatsFromGlobalBalanceTotals(payData: payBalancesData, receiveData: receiveBalancesData)

        let merged = makeObligations(payItems: payItems, receiveItems: receiveItems)
        balanceItemByObligationID = merged.itemLookup
        obligations = Array(merged.obligations.prefix(max(limit, 0)))
        activityErrorMessage = obligations.isEmpty ? collectedErrors.first : nil
        isLoadingActivity = false
    }

    private func calculateStats(currentUser: User?) {
        let totalPay = max(currentUser?.currentPay ?? 0, 0)
        let totalReceive = max(currentUser?.currentReceive ?? 0, 0)

        let payByCurrency = (currentUser?.currentPayByCurrency ?? [:])
            .filter { $0.value > 0 }
        let receiveByCurrency = (currentUser?.currentReceiveByCurrency ?? [:])
            .filter { $0.value > 0 }
        let overallByViewCurrency = currentUser?.overallByViewCurrency ?? [:]
        let selectedCurrencyCode = resolveDisplayCurrencyCode(
            preferredCode: preferredHomeCurrencyCode(),
            backendCode: currentUser?.selectedCurrencyCode,
            overallByViewCurrency: overallByViewCurrency,
            payByCurrency: payByCurrency,
            receiveByCurrency: receiveByCurrency
        )

        stats = HomeStats(
            totalBalance: totalReceive - totalPay,
            totalPay: totalPay,
            totalReceive: totalReceive,
            payByCurrency: payByCurrency,
            receiveByCurrency: receiveByCurrency,
            overallByViewCurrency: overallByViewCurrency,
            selectedCurrencyCode: selectedCurrencyCode
        )
    }

    private func updateStatsFromGlobalBalanceTotals(payData: MeBalancesData?, receiveData: MeBalancesData?) {
        let totalsCandidates = [payData?.totals, receiveData?.totals].compactMap { $0 }
        guard let totals = totalsCandidates.first(where: { candidate in
            !candidate.globalTotalsByViewCurrency.isEmpty ||
            !candidate.totalsByViewCurrency.isEmpty ||
            !candidate.globalBalancesByCurrency.isEmpty ||
            !candidate.balancesByCurrency.isEmpty
        }) else {
            return
        }

        let globalViewTotals = totals.globalTotalsByViewCurrency.isEmpty
            ? totals.totalsByViewCurrency
            : totals.globalTotalsByViewCurrency

        var overallByViewCurrency: [String: Int] = [:]
        for (code, values) in globalViewTotals {
            if values.balance != 0 {
                overallByViewCurrency[code] = values.balance
            }
        }

        let globalRows = totals.globalBalancesByCurrency.isEmpty
            ? totals.balancesByCurrency
            : totals.globalBalancesByCurrency

        var payByCurrency: [String: Int] = [:]
        var receiveByCurrency: [String: Int] = [:]
        for row in globalRows {
            guard let code = row.currencyCode else { continue }
            if row.pay > 0 {
                payByCurrency[code] = row.pay
            }
            if row.receive > 0 {
                receiveByCurrency[code] = row.receive
            }
        }

        let resolvedPayByCurrency = payByCurrency.isEmpty ? stats.payByCurrency : payByCurrency
        let resolvedReceiveByCurrency = receiveByCurrency.isEmpty ? stats.receiveByCurrency : receiveByCurrency
        let resolvedOverallByViewCurrency = overallByViewCurrency.isEmpty ? stats.overallByViewCurrency : overallByViewCurrency
        let selectedCurrencyCode = resolveDisplayCurrencyCode(
            preferredCode: preferredHomeCurrencyCode(),
            backendCode: totals.selectedCurrencyCode ?? stats.selectedCurrencyCode,
            overallByViewCurrency: resolvedOverallByViewCurrency,
            payByCurrency: resolvedPayByCurrency,
            receiveByCurrency: resolvedReceiveByCurrency
        )

        let totalPay = resolvedPayByCurrency.values.reduce(0, +)
        let totalReceive = resolvedReceiveByCurrency.values.reduce(0, +)

        stats = HomeStats(
            totalBalance: totalReceive - totalPay,
            totalPay: totalPay,
            totalReceive: totalReceive,
            payByCurrency: resolvedPayByCurrency,
            receiveByCurrency: resolvedReceiveByCurrency,
            overallByViewCurrency: resolvedOverallByViewCurrency,
            selectedCurrencyCode: selectedCurrencyCode
        )
    }

    private func preferredHomeCurrencyCode() -> String? {
        let raw = UserDefaults.standard.string(forKey: "preferred_pay_currency_code")
        guard let normalized = MoneyCodec.normalizedCurrencyCode(raw),
              normalized != "DEFAULT" else {
            return nil
        }
        return normalized
    }

    private func resolveDisplayCurrencyCode(
        preferredCode: String?,
        backendCode: String?,
        overallByViewCurrency: [String: Int],
        payByCurrency: [String: Int],
        receiveByCurrency: [String: Int]
    ) -> String {
        let availableCodes = Set(overallByViewCurrency.keys)
            .union(payByCurrency.keys)
            .union(receiveByCurrency.keys)

        if let preferredCode,
           availableCodes.contains(preferredCode) || overallByViewCurrency.isEmpty {
            return preferredCode
        }

        if let backend = MoneyCodec.normalizedCurrencyCode(backendCode) {
            return backend
        }
        return "UZS"
    }

    private func fetchBalancesResult(type: BalanceType, forceRefresh: Bool) async -> Result<MeBalancesData, Error> {
        await MeBalancesRepository.shared.fetch(type: type, forceRefresh: forceRefresh)
    }

    func balanceItem(for obligationID: Int) -> MeBalanceItem? {
        balanceItemByObligationID[obligationID]
    }

    private func makeObligations(
        payItems: [MeBalanceItem],
        receiveItems: [MeBalanceItem]
    ) -> (obligations: [Obligation], itemLookup: [Int: MeBalanceItem]) {
        let fallbackDate = ISO8601DateFormatter().string(from: Date())

        let payProjections = payItems.enumerated().map { index, item in
            let obligation = item.asObligation(direction: .pay, fallbackId: index + 1, fallbackDate: fallbackDate)
            return (obligation: obligation, item: item)
        }
        let receiveProjections = receiveItems.enumerated().map { index, item in
            let obligation = item.asObligation(direction: .receive, fallbackId: index + 100_000, fallbackDate: fallbackDate)
            return (obligation: obligation, item: item)
        }

        let combined = payProjections + receiveProjections
        let dated = combined.map { projection in
            (
                obligation: projection.obligation,
                item: projection.item,
                createdAt: DateParser.parse(projection.obligation.createdAt) ?? .distantPast
            )
        }

        let sorted = dated
            .sorted { $0.createdAt > $1.createdAt }

        var seenIds = Set<Int>()
        var obligations: [Obligation] = []
        var itemLookup: [Int: MeBalanceItem] = [:]
        for entry in sorted where seenIds.insert(entry.obligation.id).inserted {
            obligations.append(entry.obligation)
            itemLookup[entry.obligation.id] = entry.item
        }

        return (obligations: obligations, itemLookup: itemLookup)
    }

    private func readableMessage(for error: Error) -> String {
        if let apiError = error as? APIError, let message = apiError.errorDescription {
            return message
        }
        return error.localizedDescription
    }
}
