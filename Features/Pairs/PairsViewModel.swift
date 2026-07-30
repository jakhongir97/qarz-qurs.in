import Combine
import Foundation

/// Client-side, per-device relationship state for 1:1 money chats. Muting and
/// archiving are a way to step back from a conversation WITHOUT deleting the
/// shared ledger: nothing is sent to the backend, the obligations stay intact
/// on both sides, and clearing the flag brings the chat straight back. A true
/// "leave / delete relationship" needs a backend endpoint (see deferredNotes).
@MainActor
final class PairChatLocalStateStore: ObservableObject {
    static let shared = PairChatLocalStateStore()

    /// Muted pairs stay in the ledger but the user has asked not to be nudged by
    /// this conversation. Archived pairs are hidden from the active chat list.
    @Published private(set) var mutedPairIds: Set<Int>
    @Published private(set) var archivedPairIds: Set<Int>

    private let defaults: UserDefaults
    private let mutedKey = "pairs.muted_pair_ids.v1"
    private let archivedKey = "pairs.archived_pair_ids.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        mutedPairIds = Set((defaults.array(forKey: mutedKey) as? [Int]) ?? [])
        archivedPairIds = Set((defaults.array(forKey: archivedKey) as? [Int]) ?? [])
    }

    func isMuted(_ pairId: Int) -> Bool { mutedPairIds.contains(pairId) }
    func isArchived(_ pairId: Int) -> Bool { archivedPairIds.contains(pairId) }

    func setMuted(_ muted: Bool, for pairId: Int) {
        if muted { mutedPairIds.insert(pairId) } else { mutedPairIds.remove(pairId) }
        defaults.set(Array(mutedPairIds), forKey: mutedKey)
    }

    func toggleMuted(for pairId: Int) { setMuted(!isMuted(pairId), for: pairId) }

    func setArchived(_ archived: Bool, for pairId: Int) {
        if archived { archivedPairIds.insert(pairId) } else { archivedPairIds.remove(pairId) }
        defaults.set(Array(archivedPairIds), forKey: archivedKey)
    }

    func toggleArchived(for pairId: Int) { setArchived(!isArchived(pairId), for: pairId) }

    /// Both keys are device-wide, not namespaced by user, so a session that ends
    /// has to take them with it. Left behind, one account's decisions applied to
    /// the next account signed in on this device — and the pair the two of them
    /// share carries the same id, so the new user's chat was simply missing from
    /// the list with nothing on screen to explain it.
    func clearForSessionEnd() {
        mutedPairIds = []
        archivedPairIds = []
        defaults.removeObject(forKey: mutedKey)
        defaults.removeObject(forKey: archivedKey)
    }
}

@MainActor
class PairsViewModel: ObservableObject {
    @Published var pairs: [Pair] = []
    @Published var balanceByPairId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`. Contract §1 keys the recovery
    /// affordance off the HTTP status, not off the sentence, so a screen holding
    /// only the sentence would keep offering Retry on a 403 the server will
    /// refuse forever and on a 429 whose window has not run out.
    @Published private(set) var errorPayload: APIErrorPayload?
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

    /// The full, unfiltered set of pairs. `pairs` is the archive-filtered
    /// projection the UI binds to; every mutation goes through `applyPairs`.
    private var allPairs: [Pair] = []
    private let localState: PairChatLocalStateStore
    private var localStateCancellable: AnyCancellable?

    static func clearCache() {
        cache.clear()
        Task {
            await PairSnapshotRepository.shared.clear()
        }
    }

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        snapshotRepository: PairSnapshotRepository = .shared,
        localState: PairChatLocalStateStore? = nil
    ) {
        let localState = localState ?? .shared
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.snapshotRepository = snapshotRepository
        self.localState = localState
        // Re-project the visible list whenever the user archives/un-archives a
        // pair from the chat detail so the change lands in the list live.
        localStateCancellable = localState.$archivedPairIds
            .sink { [weak self] _ in self?.reprojectVisiblePairs() }
        if let cached = SessionScopedListCacheSupport.restoredValue(
            from: Self.cache,
            tokenStore: tokenStore,
            isUsable: { !$0.items.isEmpty }
        ) {
            applyPairs(cached.items)
            balanceByPairId = cached.balancesById
            hasLoaded = true
            Task { await hydrateMissingPairBalancesIfNeeded() }
        }
    }

    /// Hides archived pairs from the active chat list while keeping every pair
    /// (and its ledger) in `allPairs` so un-archiving is a pure client action.
    private func reprojectVisiblePairs() {
        pairs = allPairs.filter { !localState.isArchived($0.id) }
    }

    private func applyPairs(_ list: [Pair]) {
        allPairs = list
        reprojectVisiblePairs()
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
        isLoading = allPairs.isEmpty
        errorMessage = nil
        errorPayload = nil
        do {
            let fetchedPairs = try await fetchAllPairs()
            let hydratedPairs = await enrichPairsWithDetailBalancesIfNeeded(
                fetchedPairs,
                forceRefresh: forceRefresh
            )
            guard tokenStore.isCurrentSession(requestSession) else { return }
            let balances = SessionScopedListBalanceSupport.buildById(
                from: hydratedPairs,
                id: \.id,
                owes: { $0.currentUserOwesSum },
                gets: { $0.currentUserTakesSum }
            )
            applyPairs(hydratedPairs)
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
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
        }
    }

    func createPair(with userId: Int) async -> Pair? {
        let requestSession = tokenStore.captureSessionIdentity()
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        do {
            let response: PairEnvelope = try await apiClient.request(.pairWith(userId: userId), method: "POST")
            guard tokenStore.isCurrentSession(requestSession) else { return nil }
            if let existingIndex = allPairs.firstIndex(where: { $0.id == response.pair.id }) {
                allPairs[existingIndex] = response.pair
            } else {
                allPairs.insert(response.pair, at: 0)
            }
            // Opening (or re-opening) a chat is an act of re-engagement, so it
            // brings the pair back out of the archive.
            localState.setArchived(false, for: response.pair.id)
            balanceByPairId = SessionScopedListBalanceSupport.buildById(
                from: allPairs,
                id: \.id,
                owes: { $0.currentUserOwesSum },
                gets: { $0.currentUserTakesSum }
            )
            hasLoaded = true
            reprojectVisiblePairs()
            SessionScopedListCacheSupport.save(
                CachePayload(items: allPairs, balancesById: balanceByPairId),
                to: &Self.cache,
                session: requestSession
            )
            isLoading = false
            return allPairs.first(where: { $0.id == response.pair.id })
        } catch {
            guard tokenStore.isCurrentSession(requestSession) else { return nil }
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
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
        let hydratedPairs = await enrichPairsWithDetailBalancesIfNeeded(allPairs, forceRefresh: false)
        guard tokenStore.isCurrentSession(requestSession) else { return }
        guard hydratedPairs != allPairs else { return }

        let balances = SessionScopedListBalanceSupport.buildById(
            from: hydratedPairs,
            id: \.id,
            owes: { $0.currentUserOwesSum },
            gets: { $0.currentUserTakesSum }
        )
        applyPairs(hydratedPairs)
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
        applyPairs(pairs)
        self.balanceByPairId = balanceByPairId
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        // A seeded sentence never came from a server, so it carries no status —
        // leaving a real payload behind would give it someone else's recovery.
        self.errorPayload = nil
        self.hasLoaded = hasLoaded
    }
}
#endif
