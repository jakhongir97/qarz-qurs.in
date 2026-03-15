import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Push Notification Manager Backend Contract")
@MainActor
struct PushNotificationManagerTests {
    @Test("APNs registration sync uses latest device register endpoint and payload")
    func testDeviceRegistrationUsesLatestBackendContract() async throws {
        let stub = PushNotificationsHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: ["data": ["id": 1]])

        let defaults = makePushDefaults()
        let tokenStore = PushNotificationTokenStoreStub(token: "jwt-token")
        let apiClient = APIClient(tokenStore: tokenStore) { request in
            try await stub.respond(to: request)
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: defaults,
            appEnvironment: "sandbox"
        )

        manager.didRegisterForRemoteNotifications(deviceToken: Data(repeating: 0xAB, count: 16))
        let request = try await waitForFirstRequest(from: stub)
        let body = try decodePushRequestJSON(request)

        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/me/devices/register")
        #expect(body["device_token"] as? String == String(repeating: "ab", count: 16))
        #expect(body["platform"] as? String == "ios")
        #expect(body["app_env"] as? String == "sandbox")
        #expect(body["environment"] == nil)
        #expect(body["provider"] == nil)
        #expect(body["topic"] == nil)
    }

    @Test("Session teardown uses latest device unregister endpoint and payload")
    func testDeviceUnregisterUsesLatestBackendContract() async throws {
        let stub = PushNotificationsHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: ["data": ["success": true]])

        let defaults = makePushDefaults()
        defaults.set(String(repeating: "cd", count: 16), forKey: "apns_device_token")

        let tokenStore = PushNotificationTokenStoreStub(token: "jwt-token")
        let apiClient = APIClient(tokenStore: tokenStore) { request in
            try await stub.respond(to: request)
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: defaults,
            appEnvironment: "sandbox"
        )

        await manager.handleSessionWillEnd()
        let request = try await waitForFirstRequest(from: stub)
        let body = try decodePushRequestJSON(request)

        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/me/devices/unregister")
        #expect(body["device_token"] as? String == String(repeating: "cd", count: 16))
        #expect(body.keys.sorted() == ["device_token"])
    }

    @Test("Development app environment is normalized to sandbox")
    func testDevelopmentEnvironmentIsNormalizedForBackendContract() async throws {
        let stub = PushNotificationsHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: ["data": ["id": 1]])

        let defaults = makePushDefaults()
        let tokenStore = PushNotificationTokenStoreStub(token: "jwt-token")
        let apiClient = APIClient(tokenStore: tokenStore) { request in
            try await stub.respond(to: request)
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: defaults,
            appEnvironment: "development"
        )

        manager.didRegisterForRemoteNotifications(deviceToken: Data(repeating: 0xEF, count: 16))
        let request = try await waitForFirstRequest(from: stub)
        let body = try decodePushRequestJSON(request)

        #expect(body["app_env"] as? String == "sandbox")
    }
}

private actor PushNotificationsHTTPStub {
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

private final class PushNotificationTokenStoreStub: SessionTokenStore {
    private var token: String?

    init(token: String?) {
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

private func makePushDefaults() -> UserDefaults {
    let suiteName = "PushNotificationManagerTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

private func decodePushRequestJSON(_ request: URLRequest) throws -> [String: Any] {
    let data = try #require(request.httpBody)
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

@MainActor
private func waitForFirstRequest(
    from stub: PushNotificationsHTTPStub,
    timeoutNanoseconds: UInt64 = 1_000_000_000,
    stepNanoseconds: UInt64 = 10_000_000
) async throws -> URLRequest {
    let deadline = DispatchTime.now().uptimeNanoseconds + timeoutNanoseconds
    while DispatchTime.now().uptimeNanoseconds < deadline {
        if let request = await stub.capturedRequests().first {
            return request
        }
        try await Task.sleep(nanoseconds: stepNanoseconds)
    }

    Issue.record("Timed out waiting for push notification HTTP request.")
    throw APIError.serverError("timed_out_waiting_for_push_request")
}
