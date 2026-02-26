import Foundation

@MainActor
class PairsViewModel: ObservableObject {
    @Published var pairs: [Pair] = []
    @Published var balanceByPairId: [Int: (owes: Int, gets: Int)] = [:]
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private static var cachedPairs: [Pair] = []
    private static var cachedBalanceByPairId: [Int: (owes: Int, gets: Int)] = [:]
    private static var cacheTimestamp: Date?
    private static var cacheSessionSignature: String?
    private static let cacheTTL: TimeInterval = 45
    private let pageSize = 40
    private let maxPages = 20
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore

    static func clearCache() {
        cachedPairs = []
        cachedBalanceByPairId = [:]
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
        if cacheBelongsToActiveSession(), !Self.cachedPairs.isEmpty {
            pairs = Self.cachedPairs
            balanceByPairId = Self.cachedBalanceByPairId
            hasLoaded = true
        }
    }

    func fetchPairs(forceRefresh: Bool = false) async {
        if !forceRefresh,
           hasLoaded,
           cacheBelongsToActiveSession(),
           let cacheTimestamp = Self.cacheTimestamp,
           Date().timeIntervalSince(cacheTimestamp) < Self.cacheTTL {
            return
        }

        isLoading = pairs.isEmpty
        errorMessage = nil
        do {
            let allPairs = try await fetchAllPairs()
            let balances = buildBalances(from: allPairs)
            pairs = allPairs
            balanceByPairId = balances
            hasLoaded = true
            Self.cachedPairs = allPairs
            Self.cachedBalanceByPairId = balances
            Self.cacheTimestamp = Date()
            Self.cacheSessionSignature = activeSessionSignature()
            isLoading = false
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
        }
    }

    func createPair(with userId: Int) async -> Pair? {
        isLoading = true
        errorMessage = nil
        do {
            let response: PairEnvelope = try await apiClient.request(.pairWith(userId: userId), method: "POST")
            if let existingIndex = pairs.firstIndex(where: { $0.id == response.pair.id }) {
                pairs[existingIndex] = response.pair
            } else {
                pairs.insert(response.pair, at: 0)
            }
            balanceByPairId = buildBalances(from: pairs)
            hasLoaded = true
            Self.cachedPairs = pairs
            Self.cachedBalanceByPairId = balanceByPairId
            Self.cacheTimestamp = Date()
            Self.cacheSessionSignature = activeSessionSignature()
            isLoading = false
            return pairs.first(where: { $0.id == response.pair.id })
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private func buildBalances(from pairs: [Pair]) -> [Int: (owes: Int, gets: Int)] {
        var balances: [Int: (owes: Int, gets: Int)] = [:]
        for pair in pairs {
            if let balance = makeBalance(owes: pair.currentUserOwesSum, gets: pair.currentUserTakesSum) {
                balances[pair.id] = balance
            }
        }
        return balances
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

    private func makeBalance(owes: Int?, gets: Int?) -> (owes: Int, gets: Int)? {
        guard owes != nil || gets != nil else { return nil }
        return (max(owes ?? 0, 0), max(gets ?? 0, 0))
    }
}
