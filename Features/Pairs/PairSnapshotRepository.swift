import Foundation

actor PairSnapshotRepository {
    static let shared = PairSnapshotRepository()

    private struct CacheEntry {
        let pair: Pair
        let timestamp: Date
    }

    private var cache: [Int: CacheEntry] = [:]
    private var inFlight: [Int: Task<Result<Pair, Error>, Never>] = [:]
    private var cachedToken: String?
    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let cacheTTL: TimeInterval

    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        cacheTTL: TimeInterval = 30
    ) {
        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.cacheTTL = cacheTTL
    }

    func clear() {
        for task in inFlight.values {
            task.cancel()
        }
        inFlight.removeAll()
        cache.removeAll()
        cachedToken = nil
    }

    func fetchPair(id: Int, forceRefresh: Bool = false) async -> Result<Pair, Error> {
        resetIfSessionChanged()
        let requestSession = tokenStore.captureSessionIdentity()

        let now = Date()
        if !forceRefresh,
           let cached = cache[id],
           now.timeIntervalSince(cached.timestamp) < cacheTTL {
            return .success(cached.pair)
        }

        if let task = inFlight[id] {
            let result = await task.value
            // Match the originating caller's stale-session fence (below) on the deduped path.
            guard tokenStore.isCurrentSession(requestSession) else {
                return .failure(APIError.staleSession)
            }
            return result
        }

        let task = Task<Result<Pair, Error>, Never> {
            do {
                let response: PairEnvelope = try await self.apiClient.request(.pair(id: id))
                return .success(response.pair)
            } catch {
                return .failure(error)
            }
        }

        inFlight[id] = task
        let result = await task.value
        // Cleared BEFORE the staleness fence — see HomeViewModel's snapshot actor.
        inFlight[id] = nil
        guard tokenStore.isCurrentSession(requestSession) else {
            return .failure(APIError.staleSession)
        }

        switch result {
        case .success(let pair):
            cache[id] = CacheEntry(pair: pair, timestamp: Date())
            return .success(pair)
        case .failure(let error):
            if let stale = cache[id] {
                return .success(stale.pair)
            }
            return .failure(error)
        }
    }

    private func resetIfSessionChanged() {
        let token = tokenStore.getToken()?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard cachedToken != token else { return }

        for task in inFlight.values {
            task.cancel()
        }
        inFlight.removeAll()
        cache.removeAll()
        cachedToken = token
    }
}
