import Foundation

struct SessionScopedValueCache<Value> {
    private let ttl: TimeInterval
    private var value: Value?
    private var timestamp: Date?
    private var sessionIdentity: SessionIdentitySnapshot?

    init(ttl: TimeInterval) {
        self.ttl = ttl
    }

    mutating func clear() {
        value = nil
        timestamp = nil
        sessionIdentity = nil
    }

    mutating func save(_ value: Value, tokenStore: SessionTokenStore, now: Date = Date()) {
        save(value, session: tokenStore.captureSessionIdentity(), now: now)
    }

    mutating func save(_ value: Value, session: SessionIdentitySnapshot, now: Date = Date()) {
        self.value = value
        self.timestamp = now
        self.sessionIdentity = session
    }

    func valueIfSessionMatches(tokenStore: SessionTokenStore) -> Value? {
        guard sessionIdentity == tokenStore.captureSessionIdentity() else { return nil }
        return value
    }

    func valueIfValid(tokenStore: SessionTokenStore, now: Date = Date()) -> Value? {
        guard let value else { return nil }
        guard let timestamp else { return nil }
        guard sessionIdentity == tokenStore.captureSessionIdentity() else { return nil }
        guard now.timeIntervalSince(timestamp) < ttl else { return nil }
        return value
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

    static func save<Payload>(
        _ payload: Payload,
        to cache: inout SessionScopedValueCache<Payload>,
        session: SessionIdentitySnapshot
    ) {
        cache.save(payload, session: session)
    }
}

struct SessionScopedListCachePayload<Item> {
    let items: [Item]
    let balancesById: [Int: (owes: Int, gets: Int)]
}

enum SessionScopedListBalanceSupport {
    static func buildById<Item>(
        from items: [Item],
        id: (Item) -> Int,
        owes: (Item) -> Int?,
        gets: (Item) -> Int?
    ) -> [Int: (owes: Int, gets: Int)] {
        var balances: [Int: (owes: Int, gets: Int)] = [:]
        for item in items {
            if let balance = makeBalance(owes: owes(item), gets: gets(item)) {
                balances[id(item)] = balance
            }
        }
        return balances
    }

    static func makeBalance(owes: Int?, gets: Int?) -> (owes: Int, gets: Int)? {
        guard owes != nil || gets != nil else { return nil }
        return (max(owes ?? 0, 0), max(gets ?? 0, 0))
    }
}
