import Foundation

/// Group names already seen, by id. A detail screen pushed from a named row
/// reads it so the title never degrades to the generic "Group" while the
/// snapshot loads — the user tapped "Studio Board", not "Group".
/// Written by the main-actor view models, read while rendering: main thread only.
/// Isolated so the compiler keeps that true instead of the comment.
@MainActor
enum GroupTitleCache {
    private static var titlesById: [Int: String] = [:]

    static func title(for groupId: Int) -> String? {
        titlesById[groupId]
    }

    static func record(_ group: AppGroup) {
        let trimmed = group.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        titlesById[group.id] = trimmed
    }

    static func record(_ groups: [AppGroup]) {
        for group in groups {
            record(group)
        }
    }

    static func clear() {
        titlesById.removeAll()
    }
}

actor GroupSnapshotRepository {
    static let shared = GroupSnapshotRepository()

    private struct CacheEntry {
        let group: AppGroup
        let timestamp: Date
    }

    private var cache: [Int: CacheEntry] = [:]
    private var inFlight: [Int: Task<Result<AppGroup, Error>, Never>] = [:]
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

    func fetchGroup(id: Int, forceRefresh: Bool = false) async -> Result<AppGroup, Error> {
        resetIfSessionChanged()
        let requestSession = tokenStore.captureSessionIdentity()

        let now = Date()
        if !forceRefresh,
           let cached = cache[id],
           now.timeIntervalSince(cached.timestamp) < cacheTTL {
            return .success(cached.group)
        }

        if let task = inFlight[id] {
            let result = await task.value
            // Match the originating caller's stale-session fence (below) on the deduped path.
            guard tokenStore.isCurrentSession(requestSession) else {
                return .failure(APIError.staleSession)
            }
            return result
        }

        let task = Task<Result<AppGroup, Error>, Never> {
            do {
                let response: GroupResponse = try await self.apiClient.request(.group(id: id))
                return .success(response.data)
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
        case .success(let group):
            cache[id] = CacheEntry(group: group, timestamp: Date())
            return .success(group)
        case .failure(let error):
            if let stale = cache[id] {
                return .success(stale.group)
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
