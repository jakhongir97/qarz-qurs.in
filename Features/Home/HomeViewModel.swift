import Foundation
import SwiftUI

/// What a balances fetch produced, and where it came from. `snapshotCapturedAt`
/// is non-nil ONLY when the rows were restored from the offline disk snapshot
/// (§7) — the surfaces render the "offlayn — oxirgi holat" banner off it, and
/// nothing restored is ever presented as live.
struct MeBalancesFetchOutcome {
    let data: MeBalancesData
    let snapshotCapturedAt: Date?
}

actor MeBalancesRepository {
    static let shared = MeBalancesRepository()

    /// Only the direction varies. `/me/balances` has no pages, so every caller now
    /// issues the identical request for a given `type`; keying the cache on a page
    /// cursor as well only split one response into several entries and made Home and
    /// the Receive/Pay list fetch the same rows twice.
    private struct RequestKey: Hashable {
        let type: BalanceType
    }

    private struct CacheEntry {
        let data: MeBalancesData
        let timestamp: Date
    }

    private var cache: [RequestKey: CacheEntry] = [:]
    private var inFlight: [RequestKey: Task<Result<(MeBalancesData, Data), Error>, Never>] = [:]
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let cacheTTL: TimeInterval
    /// §7: raw wire bytes per direction, per user. The decoded models are
    /// Decodable-only with heavy normalizing inits, so the BYTES are what
    /// persists — a restore re-runs the exact same decode, and the snapshot can
    /// never drift from the models.
    private let snapshotStore: DiskSnapshotStore
    private var snapshotUserId: Int?
    /// How long a cached page may still stand in for an answer the network failed to
    /// deliver. Much longer than `cacheTTL`, which governs a *successful* read, and
    /// deliberately finite: unbounded, the fallback below went on reporting the
    /// balance from before a payment as a success for the life of the process.
    private static let staleFallbackMaxAge: TimeInterval = 300
    private var cachedToken: String?

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        cacheTTL: TimeInterval = 12,
        snapshotStore: DiskSnapshotStore = .shared
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.cacheTTL = cacheTTL
        self.snapshotStore = snapshotStore
    }

    /// The LedgerStore pattern: the surfaces attach the user id as it becomes
    /// known, because snapshots are refused without one (per-user scoping is
    /// what keeps one account's money out of another's session).
    func attachSession(userId: Int?) {
        snapshotUserId = userId
    }

    /// The two directions are two files; the scope id keeps them apart.
    private static func snapshotScopeId(for type: BalanceType) -> Int {
        type == .pay ? 1 : 2
    }

    /// Session end. The id is actor state on a process-wide singleton, so a
    /// sign-out that left it set had the NEXT account's bytes written into the
    /// previous user's snapshot directory — and that user's file restored as the
    /// new session's "last known state" — for as long as it took the new Home to
    /// call `attachSession`. Cache and in-flight go with it: both belong to a
    /// token that no longer exists.
    func detachSession() {
        snapshotUserId = nil
        for task in inFlight.values {
            task.cancel()
        }
        inFlight.removeAll()
        cache.removeAll()
        cachedToken = nil
    }

    /// The one read path. There used to be a second, `fetch(type:forceRefresh:)`,
    /// that returned `.map(\.data)` and so threw the snapshot marker away — which
    /// is exactly how the Receive/Pay list came to render disk-restored balances
    /// as live money. Every caller takes the outcome, marker included.
    func fetchOutcome(
        type: BalanceType,
        forceRefresh: Bool
    ) async -> Result<MeBalancesFetchOutcome, Error> {
        let requestSession = tokenStore.captureSessionIdentity()
        let currentToken = requestSession.token ?? ""
        if cachedToken != currentToken {
            for task in inFlight.values {
                task.cancel()
            }
            inFlight.removeAll()
            cache.removeAll()
            cachedToken = currentToken
        }

        let key = RequestKey(type: type)
        let now = Date()

        if !forceRefresh,
           let cached = cache[key],
           now.timeIntervalSince(cached.timestamp) < cacheTTL {
            return .success(MeBalancesFetchOutcome(data: cached.data, snapshotCapturedAt: nil))
        }

        if let task = inFlight[key] {
            let result = await task.value
            // Apply the same stale-session fence the originating caller uses below, so a
            // deduplicated caller can't receive a prior session's balances after a fast
            // logout+login.
            guard tokenStore.isCurrentSession(requestSession) else {
                return .failure(APIError.staleSession)
            }
            return result.map { MeBalancesFetchOutcome(data: $0.0, snapshotCapturedAt: nil) }
        }

        let task = Task<Result<(MeBalancesData, Data), Error>, Never> {
            do {
                // Raw bytes first, decoded locally with the same plain decoder
                // `request<T>` uses — behaviorally identical, and the bytes are
                // what the offline snapshot persists (§7).
                let bytes = try await self.apiClient.requestData(
                    .meBalances(type: type, limit: APIEndpoints.meBalancesMaxLimit)
                )
                do {
                    let response = try JSONDecoder().decode(
                        APIResponse<MeBalancesData>.self,
                        from: bytes
                    )
                    return .success((response.data, bytes))
                } catch {
                    // The same mapping request<T> applies, so error surfaces
                    // downstream see the shape they have always seen.
                    return .failure(APIError.decodingError)
                }
            } catch {
                return .failure(error)
            }
        }

        inFlight[key] = task
        let result = await task.value
        // Cleared BEFORE the staleness fence, not after: on the early return the
        // completed task was left in the map forever, and the invariant
        // "inFlight only ever holds running tasks" held only for sessions that
        // happened not to change mid-request.
        inFlight[key] = nil
        guard tokenStore.isCurrentSession(requestSession) else {
            return .failure(APIError.staleSession)
        }

        switch result {
        case .success(let (data, bytes)):
            cache[key] = CacheEntry(data: data, timestamp: Date())
            await snapshotStore.save(
                bytes,
                surface: .balances,
                userId: snapshotUserId,
                scopeId: Self.snapshotScopeId(for: type)
            )
            return .success(MeBalancesFetchOutcome(data: data, snapshotCapturedAt: nil))
        case .failure(let error):
            // A cached page may stand in for a lost network answer, but never for an
            // explicit refresh and never indefinitely. Someone who pulled to refresh
            // right after paying was handed the pre-payment balance as a success —
            // no error, no expiry — and had no way to tell it was not current.
            if !forceRefresh,
               let stale = cache[key],
               Date().timeIntervalSince(stale.timestamp) < Self.staleFallbackMaxAge {
                return .success(MeBalancesFetchOutcome(data: stale.data, snapshotCapturedAt: nil))
            }
            // §7's read slice: with no network at all, the last known state
            // renders — marked with its capture time, never as live, and NEVER
            // written into the memory cache, which would block the next live
            // retry for a TTL.
            if ConnectivityFailure.isOffline(error),
               let snapshot = await snapshotStore.load(
                   Data.self,
                   surface: .balances,
                   userId: snapshotUserId,
                   scopeId: Self.snapshotScopeId(for: type)
               ),
               let restored = try? JSONDecoder().decode(
                   APIResponse<MeBalancesData>.self,
                   from: snapshot.value
               ) {
                return .success(MeBalancesFetchOutcome(
                    data: restored.data,
                    snapshotCapturedAt: snapshot.capturedAt
                ))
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
    /// The typed failure behind `activityErrorMessage` — the same one, since both
    /// come from `collectedErrors.first`. The sentence cannot say what the person
    /// may do next; contract §1 keys that off the HTTP status, so the Recent
    /// Activity banner needs this to drop Retry on a 403 and count a 429 down.
    @Published private(set) var activityErrorPayload: APIErrorPayload?
    @Published var stats: HomeStats = HomeStats()
    /// True once `stats` reflects real data (a fetched user or backend balance totals).
    /// Until then the hero must render a placeholder, not a confident "0 UZS".
    @Published private(set) var hasLoadedStats = false
    /// Set when the very first stats load fails with nothing to show; surfaced inside the hero.
    @Published private(set) var statsErrorMessage: String?
    /// Backend-reported total open item counts (items_count of /me/balances), NOT the
    /// truncated recent-obligations projection. Nil means the backend did not report
    /// one *or* that this direction's request failed on the last load — either way the
    /// hero must fall back to its unnumbered label rather than reuse a stale figure.
    @Published private(set) var payItemsTotalCount: Int?
    @Published private(set) var receiveItemsTotalCount: Int?
    /// §7: non-nil when the rows on screen were restored from the offline disk
    /// snapshot. Cleared the moment live data lands. HomeView renders the
    /// "offlayn — oxirgi holat" banner from it.
    @Published private(set) var balancesSnapshotCapturedAt: Date?
    private let balancesRepository: MeBalancesRepository
    private let tokenStore: SessionTokenStore

    init(
        balancesRepository: MeBalancesRepository = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared
    ) {
        self.balancesRepository = balancesRepository
        self.tokenStore = tokenStore
    }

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
            if let firstOverallCode = overallByViewCurrency.keys.sorted(by: CurrencyDisplaySupport.codeSort).first {
                return firstOverallCode
            }
            let net = Self.netByCurrency(receive: receiveByCurrency, pay: payByCurrency)
            if let firstNetCode = net.keys.sorted(by: CurrencyDisplaySupport.codeSort).first {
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
            Self.formatByCurrency(
                receiveByCurrency,
                fallbackAmount: totalReceive,
                fallbackCurrencyCode: selectedCurrencyCode
            )
        }

        var paySummaryText: String {
            Self.formatByCurrency(
                payByCurrency,
                fallbackAmount: totalPay,
                fallbackCurrencyCode: selectedCurrencyCode
            )
        }

        var netByCurrencySummaryText: String? {
            let merged = Self.netByCurrency(receive: receiveByCurrency, pay: payByCurrency)
            return MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: merged)
        }

        /// True when the headline figure is a conversion rather than money the user
        /// actually holds.
        ///
        /// Every `global_totals_by_view_currency` entry is the WHOLE portfolio expressed
        /// in that view currency, converted server-side at the day's CBU rate. So the
        /// entry is exact only when the portfolio is already denominated in that one
        /// currency; the moment any other currency is held, the figure moves with the
        /// rate while the debts behind it never changed. The hero has to say so — an
        /// unqualified headline that drifts day to day reads as the app losing track of
        /// the money.
        var totalBalanceIsConverted: Bool {
            isConvertedFigure(currencyCode: totalBalanceCurrencyCode)
        }

        func isConvertedFigure(currencyCode: String) -> Bool {
            let held = Set(payByCurrency.keys).union(receiveByCurrency.keys)
            return !held.subtracting([currencyCode]).isEmpty
        }

        var overallByViewSummaryText: String? {
            let primaryCode = totalBalanceCurrencyCode
            let extras = overallByViewCurrency
                .filter { code, amount in
                    code != primaryCode && amount != 0
                }
            guard !extras.isEmpty else { return nil }

            let parts = extras
                .sorted { lhs, rhs in CurrencyDisplaySupport.codeSort(lhs.key, rhs.key) }
                .map { code, amount in
                    let text = MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
                    // The "≈" belongs on converted figures only. A secondary line that
                    // names the user's single held currency IS the exact, settleable
                    // amount, and marking that one as approximate while the headline
                    // conversion stood bare put the qualifier on exactly the wrong line.
                    return isConvertedFigure(currencyCode: code) ? "≈ \(text)" : text
                }
            return parts.joined(separator: " • ")
        }

        private static func formatByCurrency(
            _ amounts: [String: Int],
            fallbackAmount: Int,
            fallbackCurrencyCode: String
        ) -> String {
            let positive = amounts
                .filter { $0.value > 0 }

            if !positive.isEmpty {
                return positive
                    .sorted { lhs, rhs in CurrencyDisplaySupport.codeSort(lhs.key, rhs.key) }
                    .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }
                    .joined(separator: " + ")
            }

            return MoneyCodec.currencyString(
                fromMinorUnits: fallbackAmount,
                code: MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode) ?? "UZS"
            )
        }

        private static func netByCurrency(receive: [String: Int], pay: [String: Int]) -> [String: Int] {
            MoneyChatBalanceSupport.netByCurrency(
                takesByCurrency: receive,
                owesByCurrency: pay
            )
        }

    }

    func updateStats(currentUser: User?) {
        calculateStats(currentUser: currentUser)
    }

    func fetchRecentObligations(limit: Int = 6, forceRefresh: Bool = false) async {
        let requestSession = tokenStore.captureSessionIdentity()
        isLoadingActivity = true
        activityErrorMessage = nil
        activityErrorPayload = nil

        async let payBalancesResult = fetchBalancesResult(type: .pay, forceRefresh: forceRefresh)
        async let receiveBalancesResult = fetchBalancesResult(type: .receive, forceRefresh: forceRefresh)

        let payBalances = await payBalancesResult
        let receiveBalances = await receiveBalancesResult
        guard tokenStore.isCurrentSession(requestSession) else { return }
        // Sentence and payload travel together: whichever failure ends up being
        // shown, the banner must be able to read its status. Collecting only the
        // sentence is what left every Home failure with a live Retry button.
        var collectedErrors: [(message: String, payload: APIErrorPayload?)] = []
        var payBalancesData: MeBalancesData?
        var receiveBalancesData: MeBalancesData?

        var snapshotCapturedAt: Date?

        let payItems: [MeBalanceItem]
        switch payBalances {
        case .success(let outcome):
            payBalancesData = outcome.data
            payItems = outcome.data.items
            snapshotCapturedAt = outcome.snapshotCapturedAt ?? snapshotCapturedAt
        case .failure(let error):
            payItems = []
            if let failure = Self.reportableFailure(for: error) {
                collectedErrors.append(failure)
            }
        }

        let receiveItems: [MeBalanceItem]
        switch receiveBalances {
        case .success(let outcome):
            receiveBalancesData = outcome.data
            receiveItems = outcome.data.items
            snapshotCapturedAt = outcome.snapshotCapturedAt ?? snapshotCapturedAt
        case .failure(let error):
            receiveItems = []
            if let failure = Self.reportableFailure(for: error) {
                collectedErrors.append(failure)
            }
        }

        // Either direction restored from disk marks the whole surface; two live
        // directions clear it. Restored data never satisfies `hasLoadedStats` —
        // the LedgerStore latch lesson.
        balancesSnapshotCapturedAt = snapshotCapturedAt

        updateStatsFromGlobalBalanceTotals(payData: payBalancesData, receiveData: receiveBalancesData)

        // Assigned unconditionally, including to nil. These used to be written only
        // inside `if let`, so a direction that failed kept the count from its last
        // success and the hero went on announcing "8 to receive" over a list that had
        // just lost every receive row. A counter must never outlive its data.
        payItemsTotalCount = Self.exactItemCount(from: payBalancesData)
        receiveItemsTotalCount = Self.exactItemCount(from: receiveBalancesData)

        if (payBalancesData != nil || receiveBalancesData != nil), snapshotCapturedAt == nil {
            hasLoadedStats = true
            statsErrorMessage = nil
        } else if !hasLoadedStats {
            statsErrorMessage = snapshotCapturedAt == nil ? collectedErrors.first?.message : nil
        }

        let merged = ObligationProjectionSupport.makeObligations(
            payItems: payItems,
            receiveItems: receiveItems
        )
        balanceItemByObligationID = merged.itemLookup
        obligations = Array(merged.obligations.prefix(max(limit, 0)))
        // Published whenever ANY direction failed, not only when the merge came out
        // empty. Pay and receive are fetched independently: if receive fails and pay
        // succeeds, the list is non-empty and used to be presented as a complete
        // ledger, which reads as "nobody owes you anything". Both fields are reset at
        // the top of every fetch, so a successful retry clears the banner on its own —
        // the partial state is never latched anywhere that outlives the next load.
        activityErrorMessage = collectedErrors.first?.message
        activityErrorPayload = collectedErrors.first?.payload
        isLoadingActivity = false
    }

    /// The identity 403 is a gate, not a failure to print.
    ///
    /// `IdentityReadOnlyBanner` at the top of Home already carries the standing
    /// explanation, and MyID is raised only when a user action is waiting on it —
    /// so resolving this code into a red RECENT ACTIVITY banner said the same
    /// thing a second time, in the grammar of something having gone wrong. Worse,
    /// the banner takes the branch that would otherwise render the empty state, so
    /// against a pre-deploy server (where `/me/balances` still sits inside
    /// `identity.verified`) a phone-only session lost the notebook call to action —
    /// the one thing on this screen that works without MyID — and was handed a
    /// demand for identity documents in its place. That is the shape of the
    /// 5.1.1(v) rejection, on the landing screen.
    ///
    /// Sentence and payload are filtered together: a live 403 payload sitting
    /// behind a nil sentence is the trap that gives the next reader a Retry with
    /// nothing to say. Same rule as `ActivityViewModel.messageUnlessIdentityGate`.
    private static func reportableFailure(
        for error: Error
    ) -> (message: String, payload: APIErrorPayload?)? {
        let payload = APIErrorPayload.from(error)
        guard payload?.code != "identity.verification_required" else { return nil }
        return (message: ErrorMessageResolver.readableMessage(for: error), payload: payload)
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

        if currentUser != nil {
            hasLoadedStats = true
            statsErrorMessage = nil
        }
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
        CurrencyPreferences.preferredPayCurrencyCodeFromDefaults()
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

    /// §0.0.20's `total_count` is the row count behind the whole filtered query,
    /// independent of `limit`, so it is exact at the cap and is taken as-is. That
    /// is the point of the field: the hero can print "412 to pay" on a ledger the
    /// list below it had to cut.
    ///
    /// The deprecated `items_count` is not the same number. The backend computes it
    /// as `count($items)` over the page it just capped at `meBalancesMaxLimit`, so
    /// at the cap it is a floor and not a total. The hero would render it as an
    /// exact figure ("200 to pay") while the balance list and Activity, one tap
    /// away, both state that the ledger was cut off — so on that path the count is
    /// still dropped at the cap, and the hero falls back to its unnumbered label
    /// instead of letting the three screens contradict each other.
    private static func exactItemCount(from data: MeBalancesData?) -> Int? {
        if let totalCount = data?.totalCount {
            return totalCount
        }
        guard let count = data.flatMap({ $0.itemsCount ?? $0.pagination?.total }) else { return nil }
        return count >= APIEndpoints.meBalancesMaxLimit ? nil : count
    }

    private func fetchBalancesResult(
        type: BalanceType,
        forceRefresh: Bool
    ) async -> Result<MeBalancesFetchOutcome, Error> {
        await balancesRepository.attachSession(userId: sessionUserIdForSnapshots)
        return await balancesRepository.fetchOutcome(type: type, forceRefresh: forceRefresh)
    }

    /// The id snapshots are scoped by. Kept on the view model (set from the
    /// surfaces via `attachSession`) because the repository holds only a token.
    private var sessionUserIdForSnapshots: Int?

    func attachSession(userId: Int?) {
        sessionUserIdForSnapshots = userId
    }

    func balanceItem(for obligationID: Int) -> MeBalanceItem? {
        balanceItemByObligationID[obligationID]
    }
}

#if DEBUG
extension HomeViewModel {
    func applyDebugSnapshot(
        obligations: [Obligation] = [],
        balanceItemByObligationID: [Int: MeBalanceItem] = [:],
        isLoadingActivity: Bool = false,
        activityErrorMessage: String? = nil,
        stats: HomeStats = HomeStats(),
        hasLoadedStats: Bool = true,
        statsErrorMessage: String? = nil,
        payItemsTotalCount: Int? = nil,
        receiveItemsTotalCount: Int? = nil
    ) {
        self.obligations = obligations
        self.balanceItemByObligationID = balanceItemByObligationID
        self.isLoadingActivity = isLoadingActivity
        self.activityErrorMessage = activityErrorMessage
        // A seeded sentence never came from a server, so it carries no status —
        // leaving a real payload behind would give it someone else's recovery.
        self.activityErrorPayload = nil
        self.stats = stats
        self.hasLoadedStats = hasLoadedStats
        self.statsErrorMessage = statsErrorMessage
        self.payItemsTotalCount = payItemsTotalCount
        self.receiveItemsTotalCount = receiveItemsTotalCount
    }
}
#endif
