import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("MeBalancesRepository Caching and Fallback")
struct MeBalancesRepositoryTests {
    @Test("uses injected API client and serves cached page when not force refreshed")
    func testUsesInjectedClientAndCacheHit() async throws {
        let stub = RepositoryHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(type: .pay, payMinor: 1_000, receiveMinor: 0)
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)

        let first = try resolveSuccess(await repository.fetch(type: .pay, forceRefresh: false, page: 1, perPage: 20))
        let second = try resolveSuccess(await repository.fetch(type: .pay, forceRefresh: false, page: 1, perPage: 20))

        #expect(first.totals.pay == 1_000)
        #expect(second.totals.pay == 1_000)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/me/balances")

        let queryItems = URLComponents(
            url: try #require(request.url),
            resolvingAgainstBaseURL: false
        )?.queryItems ?? []
        #expect(queryValue("type", in: queryItems) == "pay")
        #expect(queryValue("page", in: queryItems) == "1")
        #expect(queryValue("per_page", in: queryItems) == "20")
    }

    @Test("force refresh bypasses cache and re-requests backend")
    func testForceRefreshBypassesCache() async throws {
        let stub = RepositoryHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(type: .pay, payMinor: 1_000, receiveMinor: 0)
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(type: .pay, payMinor: 2_500, receiveMinor: 0)
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)

        let cached = try resolveSuccess(await repository.fetch(type: .pay, forceRefresh: false, page: 1, perPage: 20))
        let refreshed = try resolveSuccess(await repository.fetch(type: .pay, forceRefresh: true, page: 1, perPage: 20))

        #expect(cached.totals.pay == 1_000)
        #expect(refreshed.totals.pay == 2_500)
        #expect((await stub.capturedRequests()).count == 2)
    }

    @Test("returns stale cache when refresh request fails")
    func testReturnsStaleDataOnRefreshFailure() async throws {
        let stub = RepositoryHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(type: .receive, payMinor: 0, receiveMinor: 3_000)
        )
        await stub.enqueue(
            statusCode: 500,
            jsonObject: [
                "message": "server_down"
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(apiClient: apiClient, cacheTTL: 60)

        let initial = try resolveSuccess(await repository.fetch(type: .receive, forceRefresh: false, page: 1, perPage: 20))
        let staleAfterFailure = try resolveSuccess(await repository.fetch(type: .receive, forceRefresh: true, page: 1, perPage: 20))

        #expect(initial.totals.receive == 3_000)
        #expect(staleAfterFailure.totals.receive == 3_000)
        #expect((await stub.capturedRequests()).count == 2)
    }

    @Test("clears cache when injected session token changes")
    func testClearsCacheWhenSessionTokenChanges() async throws {
        let stub = RepositoryHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(type: .pay, payMinor: 1_000, receiveMinor: 0)
        )
        await stub.enqueue(
            statusCode: 200,
            jsonObject: balancesPayload(type: .pay, payMinor: 2_500, receiveMinor: 0)
        )

        let tokenStore = RepositorySessionTokenStoreStub(token: "session-a")
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let repository = MeBalancesRepository(
            apiClient: apiClient,
            tokenStore: tokenStore,
            cacheTTL: 60
        )

        let first = try resolveSuccess(await repository.fetch(type: .pay, forceRefresh: false, page: 1, perPage: 20))
        tokenStore.saveToken("session-b")
        let second = try resolveSuccess(await repository.fetch(type: .pay, forceRefresh: false, page: 1, perPage: 20))

        #expect(first.totals.pay == 1_000)
        #expect(second.totals.pay == 2_500)
        #expect((await stub.capturedRequests()).count == 2)
    }

    private func resolveSuccess(_ result: Result<MeBalancesData, Error>) throws -> MeBalancesData {
        switch result {
        case .success(let data):
            return data
        case .failure(let error):
            throw error
        }
    }

    private func queryValue(_ name: String, in items: [URLQueryItem]) -> String? {
        items.first(where: { $0.name == name })?.value
    }

    private func balancesPayload(type: BalanceType, payMinor: Int, receiveMinor: Int) -> [String: Any] {
        [
            "data": [
                "type": type.rawValue,
                "totals": [
                    "pay": payMinor,
                    "receive": receiveMinor
                ],
                "items": [],
                "items_count": 0
            ]
        ]
    }
}

private actor RepositoryHTTPStub {
    private struct StubbedResponse {
        let statusCode: Int
        let jsonObject: Any
    }

    private var queue: [StubbedResponse] = []
    private var requests: [URLRequest] = []

    func enqueue(statusCode: Int, jsonObject: Any) {
        queue.append(StubbedResponse(statusCode: statusCode, jsonObject: jsonObject))
    }

    func respond(to request: URLRequest) throws -> (Data, URLResponse) {
        requests.append(request)

        let response = queue.isEmpty
            ? StubbedResponse(statusCode: 500, jsonObject: ["message": "missing_stub_response"])
            : queue.removeFirst()

        let payload = try JSONSerialization.data(withJSONObject: response.jsonObject)
        let url = request.url ?? URL(string: "http://localhost:8000/api/fallback")!
        let urlResponse = try #require(
            HTTPURLResponse(
                url: url,
                statusCode: response.statusCode,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )
        )

        return (payload, urlResponse)
    }

    func capturedRequests() -> [URLRequest] {
        requests
    }
}

private final class RepositorySessionTokenStoreStub: SessionTokenStore {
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
