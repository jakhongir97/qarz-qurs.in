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

    @Test("Opened notification is buffered until route handler is registered")
    func testOpenedNotificationRouteIsBufferedUntilHandlerRegistration() {
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: makePushDefaults(),
            appEnvironment: "sandbox"
        )

        manager.handleOpenedNotification(userInfo: [
            "data": [
                "type": "expense.created",
                "scope_type": "group",
                "scope_id": 42,
                "entity_type": "expense",
                "entity_id": 7001
            ]
        ])

        var receivedRoute: PushNotificationRoute?
        manager.setOpenedNotificationHandler { route in
            receivedRoute = route
        }

        #expect(receivedRoute?.context == .group(42))
        #expect(receivedRoute?.eventType == "expense.created")
        #expect(receivedRoute?.entity?.kind == .expense)
        #expect(receivedRoute?.entity?.id == 7001)
    }

    @Test("Opened notification immediately routes when handler already exists")
    func testOpenedNotificationRoutesImmediatelyWhenHandlerIsRegistered() {
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: makePushDefaults(),
            appEnvironment: "sandbox"
        )

        var receivedRoute: PushNotificationRoute?
        manager.setOpenedNotificationHandler { route in
            receivedRoute = route
        }

        manager.handleOpenedNotification(userInfo: [
            "data": [
                "type": "debt.finalized",
                "scope_type": "pair",
                "scope_id": 11,
                "entity_type": "debt",
                "entity_id": 91
            ]
        ])

        #expect(receivedRoute?.context == .pair(11))
        #expect(receivedRoute?.eventType == "debt.finalized")
        #expect(receivedRoute?.entity?.kind == .debt)
        #expect(receivedRoute?.entity?.id == 91)
    }

    @Test("Opened notification ignores self-authored routes")
    func testOpenedNotificationIgnoresSelfAuthoredRoutes() {
        let defaults = makePushDefaults()
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: defaults,
            appEnvironment: "sandbox"
        )
        manager.syncCurrentUserId(12)

        var receivedRoute: PushNotificationRoute?
        manager.setOpenedNotificationHandler { route in
            receivedRoute = route
        }

        manager.handleOpenedNotification(userInfo: [
            "data": [
                "type": "expense.created",
                "scope_type": "pair",
                "scope_id": 33,
                "entity_type": "expense",
                "entity_id": 71,
                "actor_id": 12
            ]
        ])

        #expect(receivedRoute == nil)
    }

    @Test("Duplicate opened notifications route only once")
    func testDuplicateOpenedNotificationRoutesOnlyOnce() {
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: makePushDefaults(),
            appEnvironment: "sandbox"
        )

        var receivedRoutes: [PushNotificationRoute] = []
        manager.setOpenedNotificationHandler { route in
            receivedRoutes.append(route)
        }

        let userInfo: [AnyHashable: Any] = [
            "data": [
                "type": "debt.finalized",
                "scope_type": "pair",
                "scope_id": 11,
                "entity_type": "debt",
                "entity_id": 91,
                "actor_id": 3,
                "at": "2026-03-15T18:00:00Z"
            ]
        ]

        manager.handleOpenedNotification(userInfo: userInfo)
        manager.handleOpenedNotification(userInfo: userInfo)

        #expect(receivedRoutes.count == 1)
    }

    @Test("Foreground notification publishes realtime fallback update")
    func testForegroundNotificationPublishesRealtimeFallbackUpdate() {
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: makePushDefaults(),
            appEnvironment: "sandbox"
        )

        var capturedEvent: ScopeUpdatedEvent?
        let observer = NotificationCenter.default.addObserver(
            forName: .realtimeScopeUpdated,
            object: nil,
            queue: nil
        ) { notification in
            capturedEvent = notification.object as? ScopeUpdatedEvent
        }
        defer {
            NotificationCenter.default.removeObserver(observer)
        }

        let options = manager.handleForegroundNotification(userInfo: [
            "data": [
                "type": "expense_bundle.finalized",
                "scope_type": "group",
                "scope_id": 8,
                "entity_type": "expense_bundle",
                "entity_id": 15,
                "actor_id": 3
            ]
        ])

        #expect(options.contains(.banner))
        #expect(capturedEvent?.scopeType == .group)
        #expect(capturedEvent?.scopeId == 8)
        #expect(capturedEvent?.entityType == "expense_bundle")
        #expect(capturedEvent?.entityId == 15)
        #expect(capturedEvent?.actorId == 3)
    }

    @Test("Foreground self-authored notification is suppressed")
    func testForegroundSelfAuthoredNotificationIsSuppressed() {
        let defaults = makePushDefaults()
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: defaults,
            appEnvironment: "sandbox"
        )
        manager.syncCurrentUserId(21)

        var capturedEvent: ScopeUpdatedEvent?
        let observer = NotificationCenter.default.addObserver(
            forName: .realtimeScopeUpdated,
            object: nil,
            queue: nil
        ) { notification in
            capturedEvent = notification.object as? ScopeUpdatedEvent
        }
        defer {
            NotificationCenter.default.removeObserver(observer)
        }

        let options = manager.handleForegroundNotification(userInfo: [
            "data": [
                "type": "expense.created",
                "scope_type": "pair",
                "scope_id": 4,
                "entity_type": "expense",
                "entity_id": 44,
                "actor_id": 21
            ]
        ])

        #expect(options.isEmpty)
        #expect(capturedEvent == nil)
    }

    @Test("Background notification returns new data for non-self route")
    func testBackgroundNotificationPublishesRealtimeFallbackUpdate() {
        let tokenStore = PushNotificationTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_push_network_request")
        }
        let manager = PushNotificationManager(
            tokenStore: tokenStore,
            apiClient: apiClient,
            defaults: makePushDefaults(),
            appEnvironment: "sandbox"
        )

        let result = manager.handleBackgroundNotification(userInfo: [
            "data": [
                "type": "payment.executed",
                "scope_type": "group",
                "scope_id": 99,
                "entity_type": "payment",
                "entity_id": 501,
                "actor_id": 7
            ]
        ])

        #expect(result == .newData)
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
