import Foundation

@MainActor
class PairsViewModel: ObservableObject {
    @Published var pairs: [Pair] = []
    @Published var balanceByPairId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private typealias CachePayload = SessionScopedListCachePayload<Pair>

    private static var cache = SessionScopedValueCache<CachePayload>(ttl: 45)
    private let pageSize = 40
    private let maxPages = 20
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let snapshotRepository: PairSnapshotRepository
    private let minimumForcedRefreshInterval: TimeInterval = 1.5
    private var isFetchingPairs = false
    private var queuedForcedRefresh = false
    private var lastFetchFinishedAt: Date?

    static func clearCache() {
        cache.clear()
        Task {
            await PairSnapshotRepository.shared.clear()
        }
    }

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        snapshotRepository: PairSnapshotRepository = .shared
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.snapshotRepository = snapshotRepository
        if let cached = SessionScopedListCacheSupport.restoredValue(
            from: Self.cache,
            tokenStore: tokenStore,
            isUsable: { !$0.items.isEmpty }
        ) {
            pairs = cached.items
            balanceByPairId = cached.balancesById
            hasLoaded = true
            Task { await hydrateMissingPairBalancesIfNeeded() }
        }
    }

    func fetchPairs(forceRefresh: Bool = false) async {
        if isFetchingPairs {
            queuedForcedRefresh = queuedForcedRefresh || forceRefresh
            return
        }

        var nextForceRefresh = forceRefresh
        repeat {
            queuedForcedRefresh = false
            isFetchingPairs = true
            await performFetchPairs(forceRefresh: nextForceRefresh)
            isFetchingPairs = false
            nextForceRefresh = queuedForcedRefresh
        } while queuedForcedRefresh
    }

    private func performFetchPairs(forceRefresh: Bool) async {
        if shouldThrottleForcedRefresh(forceRefresh) {
            return
        }

        if SessionScopedListCacheSupport.shouldSkipFetch(
            forceRefresh: forceRefresh,
            hasLoaded: hasLoaded,
            cache: Self.cache,
            tokenStore: tokenStore
        ) {
            return
        }

        let requestSession = tokenStore.captureSessionIdentity()
        isLoading = pairs.isEmpty
        errorMessage = nil
        do {
            let allPairs = try await fetchAllPairs()
            let hydratedPairs = await enrichPairsWithDetailBalancesIfNeeded(
                allPairs,
                forceRefresh: forceRefresh
            )
            guard tokenStore.isCurrentSession(requestSession) else { return }
            let balances = SessionScopedListBalanceSupport.buildById(
                from: hydratedPairs,
                id: \.id,
                owes: { $0.currentUserOwesSum },
                gets: { $0.currentUserTakesSum }
            )
            pairs = hydratedPairs
            balanceByPairId = balances
            hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(items: hydratedPairs, balancesById: balances),
                to: &Self.cache,
                session: requestSession
            )
            isLoading = false
            lastFetchFinishedAt = Date()
        } catch {
            guard tokenStore.isCurrentSession(requestSession) else { return }
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }

    func createPair(with userId: Int) async -> Pair? {
        let requestSession = tokenStore.captureSessionIdentity()
        isLoading = true
        errorMessage = nil
        do {
            let response: PairEnvelope = try await apiClient.request(.pairWith(userId: userId), method: "POST")
            guard tokenStore.isCurrentSession(requestSession) else { return nil }
            if let existingIndex = pairs.firstIndex(where: { $0.id == response.pair.id }) {
                pairs[existingIndex] = response.pair
            } else {
                pairs.insert(response.pair, at: 0)
            }
            balanceByPairId = SessionScopedListBalanceSupport.buildById(
                from: pairs,
                id: \.id,
                owes: { $0.currentUserOwesSum },
                gets: { $0.currentUserTakesSum }
            )
            hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(items: pairs, balancesById: balanceByPairId),
                to: &Self.cache,
                session: requestSession
            )
            isLoading = false
            return pairs.first(where: { $0.id == response.pair.id })
        } catch {
            guard tokenStore.isCurrentSession(requestSession) else { return nil }
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return nil
        }
    }

    private func fetchAllPairs() async throws -> [Pair] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: PairListResponse = try await apiClient.request(
                .pairs(page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    private func hydrateMissingPairBalancesIfNeeded() async {
        let requestSession = tokenStore.captureSessionIdentity()
        let hydratedPairs = await enrichPairsWithDetailBalancesIfNeeded(pairs, forceRefresh: false)
        guard tokenStore.isCurrentSession(requestSession) else { return }
        guard hydratedPairs != pairs else { return }

        let balances = SessionScopedListBalanceSupport.buildById(
            from: hydratedPairs,
            id: \.id,
            owes: { $0.currentUserOwesSum },
            gets: { $0.currentUserTakesSum }
        )
        pairs = hydratedPairs
        balanceByPairId = balances
        SessionScopedListCacheSupport.save(
            CachePayload(items: hydratedPairs, balancesById: balances),
            to: &Self.cache,
            session: requestSession
        )
    }

    private func enrichPairsWithDetailBalancesIfNeeded(
        _ sourcePairs: [Pair],
        forceRefresh: Bool
    ) async -> [Pair] {
        let missingPairIds = Array(
            Set(
                sourcePairs
                    .filter(needsBalanceHydration(for:))
                    .map(\.id)
            )
        ).sorted()

        guard !missingPairIds.isEmpty else { return sourcePairs }

        let snapshotRepository = self.snapshotRepository
        let batchSize = 8
        var detailsById: [Int: Pair] = [:]

        for start in stride(from: 0, to: missingPairIds.count, by: batchSize) {
            let end = min(start + batchSize, missingPairIds.count)
            let batch = Array(missingPairIds[start..<end])

            await withTaskGroup(of: (Int, Pair?).self) { group in
                for pairId in batch {
                    group.addTask {
                        switch await snapshotRepository.fetchPair(id: pairId, forceRefresh: forceRefresh) {
                        case .success(let pair):
                            return (pairId, pair)
                        case .failure:
                            return (pairId, nil)
                        }
                    }
                }

                for await (pairId, pair) in group {
                    if let pair {
                        detailsById[pairId] = pair
                    }
                }
            }
        }

        guard !detailsById.isEmpty else { return sourcePairs }
        return sourcePairs.map { detailsById[$0.id] ?? $0 }
    }

    private func shouldThrottleForcedRefresh(_ forceRefresh: Bool) -> Bool {
        guard forceRefresh,
              hasLoaded,
              let lastFetchFinishedAt else {
            return false
        }
        return Date().timeIntervalSince(lastFetchFinishedAt) < minimumForcedRefreshInterval
    }

    private func needsBalanceHydration(for pair: Pair) -> Bool {
        let hasScalarBalance = pair.currentUserOwesSum != nil || pair.currentUserTakesSum != nil
        let hasCurrencyBalance =
            !(pair.currentUserOwesByCurrency?.isEmpty ?? true) ||
            !(pair.currentUserTakesByCurrency?.isEmpty ?? true)
        return !(hasScalarBalance || hasCurrencyBalance)
    }
}

#if DEBUG
extension PairsViewModel {
    func applyDebugSnapshot(
        pairs: [Pair],
        balanceByPairId: [Int: (owes: Int, gets: Int)] = [:],
        isLoading: Bool = false,
        errorMessage: String? = nil,
        hasLoaded: Bool = true
    ) {
        self.pairs = pairs
        self.balanceByPairId = balanceByPairId
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        self.hasLoaded = hasLoaded
    }
}
#endif
