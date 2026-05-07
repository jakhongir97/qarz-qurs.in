
import Foundation
import Swift

@MainActor
class GroupsViewModel: ObservableObject {
    @Published var groups: [AppGroup] = []
    @Published var balanceByGroupId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private typealias CachePayload = SessionScopedListCachePayload<AppGroup>

    private static var cache = SessionScopedValueCache<CachePayload>(ttl: 45)
    private let pageSize = 40
    private let maxPages = 20
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore

    static func clearCache() {
        cache.clear()
    }

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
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
        if SessionScopedListCacheSupport.shouldSkipFetch(
            forceRefresh: forceRefresh,
            hasLoaded: hasLoaded,
            cache: Self.cache,
            tokenStore: tokenStore
        ) {
            return
        }

        isLoading = groups.isEmpty
        errorMessage = nil
        
        do {
            let fetchedGroups = try await fetchAllGroups()
            let hydratedGroups = await enrichGroupsWithDetailBalancesIfNeeded(fetchedGroups)
            let balances = SessionScopedListBalanceSupport.buildById(
                from: hydratedGroups,
                id: \.id,
                owes: { owes(for: $0) },
                gets: { gets(for: $0) }
            )
            self.groups = hydratedGroups
            self.balanceByGroupId = balances
            self.hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(items: hydratedGroups, balancesById: balances),
                to: &Self.cache,
                tokenStore: tokenStore
            )
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
        }
    }
    
    func createGroup(title: String, description: String?) async -> Bool {
        isLoading = true
        errorMessage = nil
        
        do {
            let body: [String: String] = [
                "title": title,
                "description": description ?? ""
            ]
            let response: GroupResponse = try await apiClient.request(.groups(), method: "POST", body: body)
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
                tokenStore: tokenStore
            )
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }

    private func fetchAllGroups() async throws -> [AppGroup] {
        try await PaginationSupport.collectAllPages(pageSize: pageSize, maxPages: maxPages) { page, perPage in
            let response: GroupListResponse = try await apiClient.request(
                .groups(page: page, perPage: perPage)
            )
            return PaginationSupport.Page(
                items: response.data,
                totalCount: response.total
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
        let hydratedGroups = await enrichGroupsWithDetailBalancesIfNeeded(groups)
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
            tokenStore: tokenStore
        )
    }

    private func enrichGroupsWithDetailBalancesIfNeeded(_ sourceGroups: [AppGroup]) async -> [AppGroup] {
        let missingGroupIds = Array(
            Set(
                sourceGroups
                    .filter(needsBalanceHydration(for:))
                    .map(\.id)
            )
        ).sorted()

        guard !missingGroupIds.isEmpty else { return sourceGroups }

        let apiClient = self.apiClient
        let batchSize = 8
        var detailsById: [Int: AppGroup] = [:]

        for start in stride(from: 0, to: missingGroupIds.count, by: batchSize) {
            let end = min(start + batchSize, missingGroupIds.count)
            let batch = Array(missingGroupIds[start..<end])

            await withTaskGroup(of: (Int, AppGroup?).self) { group in
                for groupId in batch {
                    group.addTask {
                        do {
                            let response: GroupResponse = try await apiClient.request(.group(id: groupId))
                            return (groupId, response.data)
                        } catch {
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
        self.hasLoaded = hasLoaded
    }
}
#endif
