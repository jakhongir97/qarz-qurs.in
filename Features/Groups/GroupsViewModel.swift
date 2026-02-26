
import Foundation
import Swift

@MainActor
class GroupsViewModel: ObservableObject {
    @Published var groups: [AppGroup] = []
    @Published var balanceByGroupId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private struct CachePayload {
        let groups: [AppGroup]
        let balanceByGroupId: [Int: (owes: Int, gets: Int)]
    }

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
            isUsable: { !$0.groups.isEmpty }
        ) {
            groups = cached.groups
            balanceByGroupId = cached.balanceByGroupId
            hasLoaded = true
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
            let balances = buildBalances(from: fetchedGroups)
            self.groups = fetchedGroups
            self.balanceByGroupId = balances
            self.hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(groups: fetchedGroups, balanceByGroupId: balances),
                to: &Self.cache,
                tokenStore: tokenStore
            )
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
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
            if let balance = makeBalance(owes: owes(for: response.data), gets: gets(for: response.data)) {
                balanceByGroupId[response.data.id] = balance
            }
            self.hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(groups: self.groups, balanceByGroupId: balanceByGroupId),
                to: &Self.cache,
                tokenStore: tokenStore
            )
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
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

    private func buildBalances(from groups: [AppGroup]) -> [Int: (owes: Int, gets: Int)] {
        var balances: [Int: (owes: Int, gets: Int)] = [:]
        for group in groups {
            if let balance = makeBalance(owes: owes(for: group), gets: gets(for: group)) {
                balances[group.id] = balance
            }
        }
        return balances
    }

    private func makeBalance(owes: Int?, gets: Int?) -> (owes: Int, gets: Int)? {
        guard owes != nil || gets != nil else { return nil }
        return (max(owes ?? 0, 0), max(gets ?? 0, 0))
    }

    private func owes(for group: AppGroup) -> Int? {
        group.currentUserOwesSum ?? group.currentUserObligations?.owes
    }

    private func gets(for group: AppGroup) -> Int? {
        group.currentUserTakesSum ?? group.currentUserObligations?.takes
    }
}
