import Foundation
import Testing
@testable import Qarz_Qurs

private final class NotEncodableObject {}

@Suite("APIClient Error Mapping and JSON Body Encoding")
struct APIClientTests {
    @Test("APIError errorDescription matches cases")
    func testAPIErrorDescriptions() {
        #expect(APIError.invalidURL.errorDescription == "invalid_url".localized)
        #expect(APIError.noData.errorDescription == "no_data".localized)
        #expect(APIError.decodingError.errorDescription == "decoding_error".localized)
        #expect(APIError.unauthorized.errorDescription == "session_expired".localized)
        #expect(APIError.serverError("foo").errorDescription == "foo")
    }

    @Test("AnyEncodable recursively encodes nested dictionaries, arrays, and null")
    func testAnyEncodableNestedEncoding() throws {
        let payload: [String: Any] = [
            "title": "Lunch",
            "amount": 12.5,
            "meta": [
                "flags": [true, false],
                "participants": [
                    ["id": 1, "share": 60],
                    ["id": 2, "share": 40]
                ],
                "note": NSNull()
            ]
        ]

        let data = try JSONEncoder().encode(AnyEncodable(payload))
        let root = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        let meta = try #require(root["meta"] as? [String: Any])
        let flags = try #require(meta["flags"] as? [Bool])
        let participants = try #require(meta["participants"] as? [[String: Any]])
        let secondParticipant = try #require(participants.dropFirst().first)

        #expect(root["title"] as? String == "Lunch")
        #expect(root["amount"] as? Double == 12.5)
        #expect(flags == [true, false])
        #expect(participants.count == 2)
        #expect(secondParticipant["share"] as? Int == 40)
        #expect(meta["note"] is NSNull)
    }

    @Test("AnyEncodable fails fast for unsupported values")
    func testAnyEncodableUnsupportedValue() {
        let payload: [String: Any] = [
            "unsupported": NotEncodableObject()
        ]

        do {
            _ = try JSONEncoder().encode(AnyEncodable(payload))
            Issue.record("Expected AnyEncodable to throw for unsupported payload values.")
        } catch {}
    }
}

@Suite("APITools ViewModel Network Behavior")
@MainActor
struct APIToolsViewModelNetworkTests {
    @Test("resetDatabase blocks on production servers")
    func testResetDatabaseBlockedOnProduction() async throws {
        let stub = APIToolsHTTPStub()
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = APIToolsViewModel(
            apiClient: apiClient,
            isProductionServer: { true }
        )

        await viewModel.resetDatabase()

        #expect(viewModel.infoMessage == nil)
        #expect(viewModel.errorMessage == "DB reset is blocked on production servers.")
        #expect(await stub.capturedRequests().isEmpty)
    }

    @Test("resetDatabase posts to endpoint with injected API client")
    func testResetDatabaseUsesInjectedClient() async throws {
        let stub = APIToolsHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = APIToolsViewModel(
            apiClient: apiClient,
            isProductionServer: { false }
        )

        await viewModel.resetDatabase()

        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.infoMessage == "System DB reset endpoint executed.")

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/system/db-reset")
    }
}

@Suite("APIClient Authorization and Unauthorized Handling")
struct APIClientAuthorizationTests {
    @Test("request adds Authorization header from injected token store")
    func testRequestAddsAuthorizationHeader() async throws {
        let stub = APIToolsHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])
        let tokenStore = APIClientTokenStoreStub(token: "jwt-test-token")
        let apiClient = APIClient(tokenStore: tokenStore) { request in
            try await stub.respond(to: request)
        }

        let _: APIClientEmptyPayload = try await apiClient.request(.me)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer jwt-test-token")
    }

    @Test("requestVoid clears token and throws unauthorized on 401")
    func testRequestVoidClearsTokenOnUnauthorized() async throws {
        let stub = APIToolsHTTPStub()
        await stub.enqueue(statusCode: 401, jsonObject: ["message": "session_expired"])
        let tokenStore = APIClientTokenStoreStub(token: "expired-token")
        let apiClient = APIClient(tokenStore: tokenStore) { request in
            try await stub.respond(to: request)
        }

        do {
            try await apiClient.requestVoid(.logout, method: "POST")
            Issue.record("Expected requestVoid to throw APIError.unauthorized on 401 response.")
        } catch APIError.unauthorized {
            // Expected path.
        } catch {
            Issue.record("Expected APIError.unauthorized, got \(error).")
        }

        #expect(tokenStore.clearTokenCallCount == 1)
        #expect(tokenStore.getToken() == nil)
    }
}

private struct APIClientEmptyPayload: Decodable {}

private actor APIToolsHTTPStub {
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

private final class APIClientTokenStoreStub: SessionTokenStore {
    private(set) var token: String?
    private(set) var clearTokenCallCount = 0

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
        clearTokenCallCount += 1
        token = nil
    }
}
