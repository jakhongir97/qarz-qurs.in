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
    private static let cacheTTL: TimeInterval = 45
    private let pageSize = 40
    private let maxPages = 20

    static func clearCache() {
        cachedPairs = []
        cachedBalanceByPairId = [:]
        cacheTimestamp = nil
    }

    init() {
        if !Self.cachedPairs.isEmpty {
            pairs = Self.cachedPairs
            balanceByPairId = Self.cachedBalanceByPairId
            hasLoaded = true
        }
    }

    func fetchPairs(forceRefresh: Bool = false) async {
        if !forceRefresh,
           hasLoaded,
           let cacheTimestamp = Self.cacheTimestamp,
           Date().timeIntervalSince(cacheTimestamp) < Self.cacheTTL {
            return
        }

        isLoading = pairs.isEmpty
        errorMessage = nil
        do {
            let allPairs = try await fetchAllPairs()
            let enriched = await enrichPairs(allPairs)
            pairs = enriched.pairs
            balanceByPairId = enriched.balances
            hasLoaded = true
            Self.cachedPairs = enriched.pairs
            Self.cachedBalanceByPairId = enriched.balances
            Self.cacheTimestamp = Date()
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
            let response: PairEnvelope = try await APIClient.shared.request(.pairWith(userId: userId), method: "POST")
            if !pairs.contains(where: { $0.id == response.pair.id }) {
                pairs.insert(response.pair, at: 0)
            }
            let enriched = await enrichPairs(pairs)
            pairs = enriched.pairs
            balanceByPairId = enriched.balances
            hasLoaded = true
            Self.cachedPairs = pairs
            Self.cachedBalanceByPairId = balanceByPairId
            Self.cacheTimestamp = Date()
            isLoading = false
            return pairs.first(where: { $0.id == response.pair.id })
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return nil
        }
    }

    private func enrichPairs(_ pairs: [Pair]) async -> (pairs: [Pair], balances: [Int: (owes: Int, gets: Int)]) {
        var enrichedPairs: [Pair] = []
        var balances: [Int: (owes: Int, gets: Int)] = [:]

        for pair in pairs {
            var detailedPair = pair
            do {
                let response: PairEnvelope = try await APIClient.shared.request(.pair(id: pair.id))
                detailedPair = response.pair
            } catch {
                detailedPair = pair
            }

            enrichedPairs.append(detailedPair)

            if let balance = makeBalance(owes: detailedPair.currentUserOwesSum, gets: detailedPair.currentUserTakesSum) {
                balances[detailedPair.id] = balance
                continue
            }

            do {
                let dueResponse: APIResponse<PairDueSummary> = try await APIClient.shared.request(.pairDue(pairId: detailedPair.id))
                let due = max(dueResponse.data.totalDue, 0)
                balances[detailedPair.id] = (owes: due, gets: 0)
            } catch {
                continue
            }
        }

        return (enrichedPairs, balances)
    }

    private func fetchAllPairs() async throws -> [Pair] {
        var merged: [Pair] = []
        var seenIDs = Set<Int>()
        var page = 1

        while page <= maxPages {
            let response: PairListResponse = try await APIClient.shared.request(
                .pairs(page: page, perPage: pageSize)
            )
            let appendedCount = appendUnique(response.data, to: &merged, seenIDs: &seenIDs)
            let hasMore = resolveHasMore(
                pagination: response.pagination,
                fetchedCount: response.data.count,
                appendedCount: appendedCount,
                page: page
            )
            if !hasMore {
                break
            }
            page += 1
        }

        return merged
    }

    private func appendUnique(
        _ incoming: [Pair],
        to target: inout [Pair],
        seenIDs: inout Set<Int>
    ) -> Int {
        var appended = 0
        for pair in incoming where seenIDs.insert(pair.id).inserted {
            target.append(pair)
            appended += 1
        }
        return appended
    }

    private func resolveHasMore(
        pagination: APIPagination?,
        fetchedCount: Int,
        appendedCount: Int,
        page: Int
    ) -> Bool {
        if let pagination {
            return pagination.hasMorePages
        }
        if page > 1, appendedCount == 0 {
            return false
        }
        return fetchedCount >= pageSize && fetchedCount > 0
    }

    private func makeBalance(owes: Int?, gets: Int?) -> (owes: Int, gets: Int)? {
        guard owes != nil || gets != nil else { return nil }
        return (max(owes ?? 0, 0), max(gets ?? 0, 0))
    }
}
