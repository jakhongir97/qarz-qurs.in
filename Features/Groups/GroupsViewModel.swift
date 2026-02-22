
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
    private static let cacheTTL: TimeInterval = 45

    static func clearCache() {
        cachedGroups = []
        cachedBalanceByGroupId = [:]
        cacheTimestamp = nil
    }

    init() {
        if !Self.cachedGroups.isEmpty {
            groups = Self.cachedGroups
            balanceByGroupId = Self.cachedBalanceByGroupId
            hasLoaded = true
        }
    }
    
    func fetchGroups(forceRefresh: Bool = false) async {
        if !forceRefresh,
           hasLoaded,
           let cacheTimestamp = Self.cacheTimestamp,
           Date().timeIntervalSince(cacheTimestamp) < Self.cacheTTL {
            return
        }

        isLoading = groups.isEmpty
        errorMessage = nil
        
        do {
            let response: GroupListResponse = try await APIClient.shared.request(.groups())
            let enriched = await enrichGroups(response.data)
            self.groups = enriched.groups
            self.balanceByGroupId = enriched.balances
            self.hasLoaded = true
            Self.cachedGroups = enriched.groups
            Self.cachedBalanceByGroupId = enriched.balances
            Self.cacheTimestamp = Date()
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
            let response: GroupResponse = try await APIClient.shared.request(.groups(), method: "POST", body: body)
            self.groups.insert(response.data, at: 0)
            if let balance = makeBalance(owes: owes(for: response.data), gets: gets(for: response.data)) {
                balanceByGroupId[response.data.id] = balance
            }
            self.hasLoaded = true
            Self.cachedGroups = self.groups
            Self.cachedBalanceByGroupId = balanceByGroupId
            Self.cacheTimestamp = Date()
            isLoading = false
            return true
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return false
        }
    }

    private func enrichGroups(_ groups: [AppGroup]) async -> (groups: [AppGroup], balances: [Int: (owes: Int, gets: Int)]) {
        var enrichedGroups: [AppGroup] = []
        var balances: [Int: (owes: Int, gets: Int)] = [:]

        for group in groups {
            do {
                let response: GroupResponse = try await APIClient.shared.request(.group(id: group.id))
                let detailed = response.data
                enrichedGroups.append(detailed)
                if let balance = makeBalance(owes: owes(for: detailed), gets: gets(for: detailed)) {
                    balances[detailed.id] = balance
                }
            } catch {
                enrichedGroups.append(group)
                if let balance = makeBalance(owes: owes(for: group), gets: gets(for: group)) {
                    balances[group.id] = balance
                }
            }
        }

        return (enrichedGroups, balances)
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
