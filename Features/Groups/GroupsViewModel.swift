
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
            let balances = SessionScopedListBalanceSupport.buildById(
                from: fetchedGroups,
                id: \.id,
                owes: { owes(for: $0) },
                gets: { gets(for: $0) }
            )
            self.groups = fetchedGroups
            self.balanceByGroupId = balances
            self.hasLoaded = true
            SessionScopedListCacheSupport.save(
                CachePayload(items: fetchedGroups, balancesById: balances),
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

    private func owes(for group: AppGroup) -> Int? {
        group.currentUserOwesSum ?? group.currentUserObligations?.owes
    }

    private func gets(for group: AppGroup) -> Int? {
        group.currentUserTakesSum ?? group.currentUserObligations?.takes
    }
}
