
import Foundation
import Swift

@MainActor
class GroupsViewModel: ObservableObject {
    @Published var groups: [AppGroup] = []
    @Published var balanceByGroupId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    /// The typed failure behind `errorMessage`. Contract §1 keys the recovery
    /// affordance off the HTTP status, not off the sentence, so a screen holding
    /// only the sentence would keep offering Retry on a 403 the server will
    /// refuse forever and on a 429 whose window has not run out.
    @Published private(set) var errorPayload: APIErrorPayload?
    /// Wire field names the server's content filter refused on the last write.
    ///
    /// `CreateGroupRequest` screens `title` and `description` alike ("Both fields
    /// are read by every other member, so both are screened"), and the refusal
    /// carries no top-level `code` — only `errors.<field>[0]` (handoff §0.3 S5).
    /// Without the field map the form names neither of the two.
    @Published var objectionableFields: Set<String> = []
    @Published private(set) var hasLoaded = false

    private typealias CachePayload = SessionScopedListCachePayload<AppGroup>

    private static var cache = SessionScopedValueCache<CachePayload>(ttl: 45)
    private let pageSize = 40
    private let maxPages = 20
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let snapshotRepository: GroupSnapshotRepository
    private let minimumForcedRefreshInterval: TimeInterval = 1.5
    private var isFetchingGroups = false
    private var queuedForcedRefresh = false
    private var lastFetchFinishedAt: Date?

    static func clearCache() {
        cache.clear()
        GroupTitleCache.clear()
        Task {
            await GroupSnapshotRepository.shared.clear()
        }
    }

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        snapshotRepository: GroupSnapshotRepository = .shared
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.snapshotRepository = snapshotRepository
        if let cached = SessionScopedListCacheSupport.restoredValue(
            from: Self.cache,
            tokenStore: tokenStore,
            isUsable: { !$0.items.isEmpty }
        ) {
            groups = cached.items
            balanceByGroupId = cached.balancesById
            hasLoaded = true
            Task { await hydrateMissingGroupBalancesIfNeeded() }
        }
    }
    
    func fetchGroups(forceRefresh: Bool = false) async {
        if isFetchingGroups {
            queuedForcedRefresh = queuedForcedRefresh || forceRefresh
            return
        }

        var nextForceRefresh = forceRefresh
        repeat {
            queuedForcedRefresh = false
            isFetchingGroups = true
            await performFetchGroups(forceRefresh: nextForceRefresh)
            isFetchingGroups = false
            nextForceRefresh = queuedForcedRefresh
        } while queuedForcedRefresh
    }

    private func performFetchGroups(forceRefresh: Bool) async {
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
        isLoading = groups.isEmpty
        errorMessage = nil
        errorPayload = nil

        do {
            let fetchedGroups = try await fetchAllGroups()
            let hydratedGroups = await enrichGroupsWithDetailBalancesIfNeeded(
                fetchedGroups,
                forceRefresh: forceRefresh
            )
            guard tokenStore.isCurrentSession(requestSession) else { return }
            let balances = SessionScopedListBalanceSupport.buildById(
                from: hydratedGroups,
                id: \.id,
                owes: { owes(for: $0) },
                gets: { gets(for: $0) }
            )
            self.groups = hydratedGroups
            self.balanceByGroupId = balances
            self.hasLoaded = true
            GroupTitleCache.record(hydratedGroups)
            SessionScopedListCacheSupport.save(
                CachePayload(items: hydratedGroups, balancesById: balances),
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

    /// Returns the created group so the caller can continue into it — a new
    /// group with nobody in it is a dead end if creation just dismisses.
    @discardableResult
    func createGroup(title: String, description: String?) async -> AppGroup? {
        let requestSession = tokenStore.captureSessionIdentity()
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        objectionableFields = []

        do {
            let body: [String: String] = [
                "title": title,
                "description": description ?? ""
            ]
            let response: GroupResponse = try await apiClient.request(.groups(), method: "POST", body: body)
            guard tokenStore.isCurrentSession(requestSession) else { return nil }
            self.groups.insert(response.data, at: 0)
            if let balance = SessionScopedListBalanceSupport.makeBalance(
                owes: owes(for: response.data),
                gets: gets(for: response.data)
            ) {
                balanceByGroupId[response.data.id] = balance
            }
            self.hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(items: self.groups, balancesById: balanceByGroupId),
                to: &Self.cache,
                session: requestSession
            )
            GroupTitleCache.record(response.data)
            isLoading = false
            return response.data
        } catch {
            guard tokenStore.isCurrentSession(requestSession) else { return nil }
            isLoading = false
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
            errorPayload = APIErrorPayload.from(error)
            objectionableFields = Set(ErrorMessageResolver.objectionableFields(in: error))
            return nil
        }
    }

    private func fetchAllGroups() async throws -> [AppGroup] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: GroupListResponse = try await apiClient.request(
                .groups(page: page, perPage: perPage)
            )
            // `PaginatorResponse::format` nests `has_more_pages` alongside `total`
            // (wepay dev, PaginatorResponse.php:29-40), so the server's own "there is
            // another page" answer is what stops the loop now, instead of the
            // page-size guess that ran while every top-level reading decoded nil.
            //
            // `totalCount:` is deliberately NOT passed: `collectAllPages` prefers it
            // and skips `resolveHasMore` entirely when it is set, which would leave
            // `has_more_pages` unread all over again. The total is still available on
            // `response.total` for anything that wants the count itself.
            return PaginationSupport.Page(
                items: response.data,
                pagination: response.pagination
            )
        }
    }

    private func owes(for group: AppGroup) -> Int? {
        group.currentUserOwesSum ?? group.currentUserObligations?.owes
    }

    private func gets(for group: AppGroup) -> Int? {
        group.currentUserTakesSum ?? group.currentUserObligations?.takes
    }

    private func hydrateMissingGroupBalancesIfNeeded() async {
        let requestSession = tokenStore.captureSessionIdentity()
        let hydratedGroups = await enrichGroupsWithDetailBalancesIfNeeded(groups, forceRefresh: false)
        guard tokenStore.isCurrentSession(requestSession) else { return }
        guard hydratedGroups != groups else { return }

        let balances = SessionScopedListBalanceSupport.buildById(
            from: hydratedGroups,
            id: \.id,
            owes: { owes(for: $0) },
            gets: { gets(for: $0) }
        )
        groups = hydratedGroups
        balanceByGroupId = balances
        SessionScopedListCacheSupport.save(
            CachePayload(items: hydratedGroups, balancesById: balances),
            to: &Self.cache,
            session: requestSession
        )
    }

    private func enrichGroupsWithDetailBalancesIfNeeded(
        _ sourceGroups: [AppGroup],
        forceRefresh: Bool
    ) async -> [AppGroup] {
        let missingGroupIds = Array(
            Set(
                sourceGroups
                    .filter(needsBalanceHydration(for:))
                    .map(\.id)
            )
        ).sorted()

        guard !missingGroupIds.isEmpty else { return sourceGroups }

        let snapshotRepository = self.snapshotRepository
        let batchSize = 8
        var detailsById: [Int: AppGroup] = [:]

        for start in stride(from: 0, to: missingGroupIds.count, by: batchSize) {
            let end = min(start + batchSize, missingGroupIds.count)
            let batch = Array(missingGroupIds[start..<end])

            await withTaskGroup(of: (Int, AppGroup?).self) { group in
                for groupId in batch {
                    group.addTask {
                        switch await snapshotRepository.fetchGroup(id: groupId, forceRefresh: forceRefresh) {
                        case .success(let detailedGroup):
                            return (groupId, detailedGroup)
                        case .failure:
                            return (groupId, nil)
                        }
                    }
                }

                for await (groupId, detailedGroup) in group {
                    if let detailedGroup {
                        detailsById[groupId] = detailedGroup
                    }
                }
            }
        }

        guard !detailsById.isEmpty else { return sourceGroups }
        return sourceGroups.map { detailsById[$0.id] ?? $0 }
    }

    private func shouldThrottleForcedRefresh(_ forceRefresh: Bool) -> Bool {
        guard forceRefresh,
              hasLoaded,
              let lastFetchFinishedAt else {
            return false
        }
        return Date().timeIntervalSince(lastFetchFinishedAt) < minimumForcedRefreshInterval
    }

    private func needsBalanceHydration(for group: AppGroup) -> Bool {
        let hasScalarBalance = owes(for: group) != nil || gets(for: group) != nil
        let hasCurrencyBalance =
            !(group.currentUserOwesByCurrency?.isEmpty ?? true) ||
            !(group.currentUserTakesByCurrency?.isEmpty ?? true)
        return !(hasScalarBalance || hasCurrencyBalance)
    }
}

#if DEBUG
extension GroupsViewModel {
    func applyDebugSnapshot(
        groups: [AppGroup],
        balanceByGroupId: [Int: (owes: Int, gets: Int)] = [:],
        isLoading: Bool = false,
        errorMessage: String? = nil,
        hasLoaded: Bool = true
    ) {
        self.groups = groups
        self.balanceByGroupId = balanceByGroupId
        self.isLoading = isLoading
        self.errorMessage = errorMessage
        // A seeded sentence never came from a server, so it carries no status —
        // leaving a real payload behind would give it someone else's recovery.
        self.errorPayload = nil
        self.hasLoaded = hasLoaded
    }
}
#endif
