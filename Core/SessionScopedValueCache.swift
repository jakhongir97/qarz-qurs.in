import Foundation

struct SessionScopedValueCache<Value> {
    private let ttl: TimeInterval
    private var value: Value?
    private var timestamp: Date?
    private var sessionSignature: String?

    init(ttl: TimeInterval) {
        self.ttl = ttl
    }

    mutating func clear() {
        value = nil
        timestamp = nil
        sessionSignature = nil
    }

    mutating func save(_ value: Value, tokenStore: SessionTokenStore, now: Date = Date()) {
        self.value = value
        self.timestamp = now
        self.sessionSignature = Self.signature(for: tokenStore)
    }

    func valueIfSessionMatches(tokenStore: SessionTokenStore) -> Value? {
        guard sessionSignature == Self.signature(for: tokenStore) else { return nil }
        return value
    }

    func valueIfValid(tokenStore: SessionTokenStore, now: Date = Date()) -> Value? {
        guard let value else { return nil }
        guard let timestamp else { return nil }
        guard sessionSignature == Self.signature(for: tokenStore) else { return nil }
        guard now.timeIntervalSince(timestamp) < ttl else { return nil }
        return value
    }

    private static func signature(for tokenStore: SessionTokenStore) -> String {
        let token = tokenStore.getToken()?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !token.isEmpty else { return "__no_token__" }
        return String(token.hashValue)
    }
}

enum SessionScopedListCacheSupport {
    static func restoredValue<Payload>(
        from cache: SessionScopedValueCache<Payload>,
        tokenStore: SessionTokenStore,
        isUsable: (Payload) -> Bool
    ) -> Payload? {
        guard let cached = cache.valueIfSessionMatches(tokenStore: tokenStore),
              isUsable(cached) else {
            return nil
        }
        return cached
    }

    static func shouldSkipFetch<Payload>(
        forceRefresh: Bool,
        hasLoaded: Bool,
        cache: SessionScopedValueCache<Payload>,
        tokenStore: SessionTokenStore
    ) -> Bool {
        guard !forceRefresh, hasLoaded else { return false }
        return cache.valueIfValid(tokenStore: tokenStore) != nil
    }

    static func save<Payload>(
        _ payload: Payload,
        to cache: inout SessionScopedValueCache<Payload>,
        tokenStore: SessionTokenStore
    ) {
        cache.save(payload, tokenStore: tokenStore)
    }
}
