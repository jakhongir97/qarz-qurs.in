import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("SessionScopedValueCache")
struct SessionScopedValueCacheTests {
    @Test("returns value for same session before TTL expiry")
    func testValueIfValidForSameSession() {
        var cache = SessionScopedValueCache<Int>(ttl: 60)
        let tokenStore = SessionScopedValueCacheTokenStoreStub(token: "session-a")
        let now = Date()

        cache.save(42, tokenStore: tokenStore, now: now)

        #expect(cache.valueIfSessionMatches(tokenStore: tokenStore) == 42)
        #expect(cache.valueIfValid(tokenStore: tokenStore, now: now.addingTimeInterval(10)) == 42)
    }

    @Test("returns nil when session token changes")
    func testValueInvalidWhenSessionChanges() {
        var cache = SessionScopedValueCache<Int>(ttl: 60)
        let tokenStore = SessionScopedValueCacheTokenStoreStub(token: "session-a")
        let now = Date()

        cache.save(42, tokenStore: tokenStore, now: now)
        tokenStore.saveToken("session-b")

        #expect(cache.valueIfSessionMatches(tokenStore: tokenStore) == nil)
        #expect(cache.valueIfValid(tokenStore: tokenStore, now: now.addingTimeInterval(10)) == nil)
    }

    @Test("returns nil after TTL expiry")
    func testValueInvalidAfterTTL() {
        var cache = SessionScopedValueCache<Int>(ttl: 5)
        let tokenStore = SessionScopedValueCacheTokenStoreStub(token: "session-a")
        let now = Date()

        cache.save(42, tokenStore: tokenStore, now: now)

        #expect(cache.valueIfValid(tokenStore: tokenStore, now: now.addingTimeInterval(6)) == nil)
    }
}

private final class SessionScopedValueCacheTokenStoreStub: SessionTokenStore {
    private var token: String?

    init(token: String? = nil) {
        self.token = token
    }

    var isLoggedIn: Bool {
        token != nil
    }

    func saveToken(_ token: String) {
        self.token = token
    }

    func getToken() -> String? {
        token
    }

    func clearToken() {
        token = nil
    }
}
