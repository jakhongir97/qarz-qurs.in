
import Foundation
import Swift

@MainActor
class GroupsViewModel: ObservableObject {
    @Published var groups: [AppGroup] = []
    @Published var balanceByGroupId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading: Bool = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private static var cachedGroups: [AppGroup] = []
    private static var cachedBalanceByGroupId: [Int: (owes: Int, gets: Int)] = [:]
    private static var cacheTimestamp: Date?
    private static var cacheSessionSignature: String?
    private static let cacheTTL: TimeInterval = 45
    private let pageSize = 40
    private let maxPages = 20
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore

    static func clearCache() {
        cachedGroups = []
        cachedBalanceByGroupId = [:]
        cacheTimestamp = nil
        cacheSessionSignature = nil
    }

    private func activeSessionSignature() -> String {
        let token = tokenStore.getToken()?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !token.isEmpty else { return "__no_token__" }
        return String(token.hashValue)
    }

    private func cacheBelongsToActiveSession() -> Bool {
        Self.cacheSessionSignature == activeSessionSignature()
    }

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        if cacheBelongsToActiveSession(), !Self.cachedGroups.isEmpty {
            groups = Self.cachedGroups
            balanceByGroupId = Self.cachedBalanceByGroupId
            hasLoaded = true
        }
    }
    
    func fetchGroups(forceRefresh: Bool = false) async {
        if !forceRefresh,
           hasLoaded,
           cacheBelongsToActiveSession(),
           let cacheTimestamp = Self.cacheTimestamp,
           Date().timeIntervalSince(cacheTimestamp) < Self.cacheTTL {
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
            Self.cachedGroups = fetchedGroups
            Self.cachedBalanceByGroupId = balances
            Self.cacheTimestamp = Date()
            Self.cacheSessionSignature = activeSessionSignature()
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
            Self.cachedGroups = self.groups
            Self.cachedBalanceByGroupId = balanceByGroupId
            Self.cacheTimestamp = Date()
            Self.cacheSessionSignature = activeSessionSignature()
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
