import Foundation

@MainActor
class PairsViewModel: ObservableObject {
    @Published var pairs: [Pair] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published private(set) var hasLoaded = false

    private static var cachedPairs: [Pair] = []
    private static var cacheTimestamp: Date?
    private static let cacheTTL: TimeInterval = 45

    init() {
        if !Self.cachedPairs.isEmpty {
            pairs = Self.cachedPairs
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
            let response: PairListResponse = try await APIClient.shared.request(.pairs)
            pairs = response.data
            hasLoaded = true
            Self.cachedPairs = response.data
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
            hasLoaded = true
            Self.cachedPairs = pairs
            Self.cacheTimestamp = Date()
            isLoading = false
            return response.pair
        } catch {
            isLoading = false
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
