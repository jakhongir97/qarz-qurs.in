import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Contacts and Users ViewModel Network Behavior")
@MainActor
struct ContactsAndUsersViewModelNetworkTests {
    @Test("fetchContacts uses injected API client")
    func testFetchContactsUsesInjectedClient() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 1,
                        "first_name": "Ali",
                        "last_name": "Valiyev",
                        "phone": "998901112233"
                    ]
                ],
                "total": 1
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ContactsViewModel(
            apiClient: apiClient,
            phoneCollector: { [] }
        )

        await viewModel.fetchContacts()

        #expect(viewModel.contacts.map(\.id) == [1])
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/contacts")
    }

    @Test("syncDeviceContacts posts phones and refreshes contacts list")
    func testSyncDeviceContactsPostsPhonesAndRefreshes() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 10,
                        "first_name": "Dilshod",
                        "last_name": "Karimov",
                        "phone": "998997001122"
                    ],
                    [
                        "id": 11,
                        "first_name": "Nodira",
                        "last_name": "Saidova",
                        "phone": "998933334455"
                    ]
                ],
                "total": 2
            ]
        )

        var collectorCalled = false
        let phones = ["998901234567", "998909998877"]
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ContactsViewModel(
            apiClient: apiClient,
            phoneCollector: {
                collectorCalled = true
                return phones
            }
        )

        let success = await viewModel.syncDeviceContacts()

        #expect(success)
        #expect(collectorCalled)
        #expect(viewModel.contacts.map(\.id) == [10, 11])
        #expect(viewModel.errorMessage == nil)
        #expect(viewModel.syncStatusMessage != nil)

        let requests = await stub.capturedRequests()
        #expect(requests.count == 2)
        #expect(requests[0].httpMethod == "POST")
        #expect(requests[0].url?.path == "/api/contacts/sync")
        #expect(requests[1].httpMethod == "GET")
        #expect(requests[1].url?.path == "/api/contacts")

        let syncBody = try requestJSON(from: requests[0])
        let bodyPhones = (syncBody["phones"] as? [String]) ?? []
        #expect(bodyPhones == phones)
    }

    @Test("inviteContact posts phone and stores invite link")
    func testInviteContactPostsPhone() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "invite_link": "https://example.com/invite/abc"
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = ContactsViewModel(
            apiClient: apiClient,
            phoneCollector: { [] }
        )

        let success = await viewModel.inviteContact(phone: "998901234567")

        #expect(success)
        #expect(viewModel.inviteLink == "https://example.com/invite/abc")
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/contacts/invite")
        let body = try requestJSON(from: request)
        #expect(body["phone"] as? String == "998901234567")
    }

    @Test("fetchUsers uses injected API client")
    func testFetchUsersUsesInjectedClient() async throws {
        let stub = ContactsUsersHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "data": [
                    [
                        "id": 88,
                        "first_name": "Jamshid",
                        "last_name": "Yusupov"
                    ]
                ],
                "total": 1
            ]
        )

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = UsersViewModel(apiClient: apiClient)

        await viewModel.fetchUsers()

        #expect(viewModel.users.map(\.id) == [88])
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/users")
    }

    private func requestJSON(from request: URLRequest) throws -> [String: Any] {
        let data = try #require(request.httpBody)
        return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
}

private actor ContactsUsersHTTPStub {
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

@Suite("AppState Session Dependency Behavior")
@MainActor
struct AppStateSessionDependencyTests {
    @Test("login stores token and starts session dependencies")
    func testLoginUsesInjectedDependencies() async throws {
        let tokenStore = SessionTokenStoreStub()
        let pushManager = SessionPushManagerStub()
        let realtimeService = SessionRealtimeServiceStub()
        let defaults = makeIsolatedDefaults(prefix: "AppState")
        let appState = AppState(
            apiClient: APIClient { _ in throw APIError.serverError("unexpected_request") },
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: realtimeService,
            defaults: defaults
        )

        let user = User(
            id: 42,
            phone: "998900001122",
            firstName: "Test",
            lastName: "User",
            role: nil,
            status: nil
        )
        appState.login(token: "token-42", user: user)
        await settleAsync()

        #expect(tokenStore.savedTokens == ["token-42"])
        #expect(pushManager.activationCount == 1)
        #expect(realtimeService.startCalls == [.init(userId: 42, token: "token-42")])
        #expect(appState.isLoggedIn)
        #expect(appState.currentUser?.id == 42)
        #expect(appState.isOnboardingComplete)
    }

    @Test("pending onboarding bootstrap keeps the session staged and skips authenticated dependencies")
    func testPendingOnboardingBootstrapSkipsAuthenticatedDependencies() {
        let tokenStore = SessionTokenStoreStub()
        tokenStore.token = "pending-token"
        let pushManager = SessionPushManagerStub()
        let realtimeService = SessionRealtimeServiceStub()
        let defaults = makeIsolatedDefaults(prefix: "AppState")
        defaults.set(false, forKey: "onboarding_completed")
        defaults.set(4, forKey: "auth_onboarding_step")

        let appState = AppState(
            apiClient: APIClient { _ in throw APIError.serverError("unexpected_request") },
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: realtimeService,
            defaults: defaults
        )

        #expect(appState.sessionState == .onboarding(resumeStep: 4, user: nil))
        #expect(appState.isLoggedIn)
        #expect(!appState.isOnboardingComplete)
        #expect(!appState.shouldShowMainTabs)
        #expect(!appState.requiresAuthenticatedSession)
        #expect(pushManager.activationCount == 0)
        #expect(realtimeService.startCalls.isEmpty)
    }

    @Test("logout posts endpoint and clears local session state")
    func testLogoutUsesInjectedDependencies() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(statusCode: 200, jsonObject: [:])

        let tokenStore = SessionTokenStoreStub()
        let pushManager = SessionPushManagerStub()
        let realtimeService = SessionRealtimeServiceStub()
        let defaults = makeIsolatedDefaults(prefix: "AppState")
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let appState = AppState(
            apiClient: apiClient,
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: realtimeService,
            defaults: defaults
        )

        let user = User(
            id: 8,
            phone: "998900001122",
            firstName: "Test",
            lastName: "User",
            role: nil,
            status: nil
        )
        appState.login(token: "session-token", user: user)

        await appState.logout()

        #expect(pushManager.sessionEndCount == 1)
        #expect(realtimeService.stopCount == 1)
        #expect(tokenStore.clearCount == 1)
        #expect(!appState.isLoggedIn)
        #expect(appState.currentUser == nil)
        #expect(!appState.isOnboardingComplete)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/logout")
    }

    @Test("fetchMe during onboarding updates the user without activating realtime or push")
    func testFetchMeDuringOnboardingSkipsAuthenticatedDependencies() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "id": 77,
                "phone": "998901112233",
                "first_name": "Dilshod",
                "last_name": "Karimov"
            ]
        )

        let tokenStore = SessionTokenStoreStub()
        tokenStore.token = "token-77"
        let pushManager = SessionPushManagerStub()
        let realtimeService = SessionRealtimeServiceStub()
        let defaults = makeIsolatedDefaults(prefix: "AppState")
        defaults.set(false, forKey: "onboarding_completed")
        defaults.set(3, forKey: "auth_onboarding_step")
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let appState = AppState(
            apiClient: apiClient,
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: realtimeService,
            defaults: defaults
        )

        appState.fetchMe(force: true)
        await waitUntil {
            appState.currentUser?.id == 77
        }

        #expect(appState.currentUser?.id == 77)
        #expect(appState.sessionState == .onboarding(resumeStep: 3, user: appState.currentUser))
        #expect(pushManager.activationCount == 0)
        #expect(realtimeService.startCalls.isEmpty)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/me")
    }

    @Test("fetchMe uses injected API client then activates realtime and push")
    func testFetchMeUsesInjectedDependencies() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "id": 77,
                "phone": "998901112233",
                "first_name": "Dilshod",
                "last_name": "Karimov"
            ]
        )

        let tokenStore = SessionTokenStoreStub()
        tokenStore.token = "token-77"
        let pushManager = SessionPushManagerStub()
        let realtimeService = SessionRealtimeServiceStub()
        let defaults = makeIsolatedDefaults(prefix: "AppState")
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let appState = AppState(
            apiClient: apiClient,
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: realtimeService,
            defaults: defaults
        )
        await waitUntil {
            appState.currentUser?.id == 77 &&
            pushManager.activationCount == 1 &&
            realtimeService.startCalls == [.init(userId: 77, token: "token-77")]
        }

        #expect(appState.currentUser?.id == 77)
        #expect(pushManager.activationCount == 1)
        #expect(realtimeService.startCalls == [.init(userId: 77, token: "token-77")])

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/me")
    }
}

@Suite("AuthViewModel Dependency and Network Behavior")
@MainActor
struct AuthViewModelDependencyBehaviorTests {
    @Test("requestOTP posts normalized phone and advances to step 2")
    func testRequestOTPUsesInjectedClient() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "message": "otp_sent",
                "phone": "998901234567"
            ]
        )

        let tokenStore = SessionTokenStoreStub()
        let defaults = makeIsolatedDefaults(prefix: "Auth")
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = AuthViewModel(
            apiClient: apiClient,
            tokenStore: tokenStore,
            defaults: defaults
        )
        viewModel.phone = "901234567"

        await viewModel.requestOTP()

        #expect(viewModel.currentStep == 2)
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/auth/request-otp")
        let body = try decodeRequestJSON(request)
        #expect(body["phone"] as? String == "998901234567")
    }

    @Test("verifyOTP saves token and advances to profile step when name is missing")
    func testVerifyOTPSavesTokenAndMovesToProfileStep() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "token": "jwt-123",
                "user": [
                    "id": 18,
                    "phone": "998901234567"
                ]
            ]
        )

        let tokenStore = SessionTokenStoreStub()
        let authDefaults = makeIsolatedDefaults(prefix: "Auth")
        let appState = AppState(
            apiClient: APIClient { _ in throw APIError.serverError("unexpected_request") },
            tokenStore: tokenStore,
            pushManager: SessionPushManagerStub(),
            realtimeService: SessionRealtimeServiceStub(),
            defaults: makeIsolatedDefaults(prefix: "AppState")
        )
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = AuthViewModel(
            apiClient: apiClient,
            tokenStore: tokenStore,
            defaults: authDefaults
        )
        viewModel.phone = "901234567"
        viewModel.otpCode = "123456"

        await viewModel.verifyOTP(appState: appState)

        #expect(tokenStore.savedTokens == ["jwt-123"])
        #expect(appState.currentUser?.id == 18)
        #expect(!appState.isOnboardingComplete)
        #expect(appState.sessionState == .onboarding(resumeStep: 3, user: appState.currentUser))
        #expect(!appState.requiresAuthenticatedSession)
        #expect(viewModel.currentStep == 3)
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path == "/api/auth/verify-otp")
        let body = try decodeRequestJSON(request)
        #expect(body["phone"] as? String == "998901234567")
        #expect(body["code"] as? String == "123456")
    }

    @Test("verifyOTP resumes at contacts step when the backend user already has a name")
    func testVerifyOTPWithExistingNameMovesToContactsStep() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "token": "jwt-456",
                "user": [
                    "id": 29,
                    "phone": "998901234567",
                    "first_name": "Laylo",
                    "last_name": "Karimova"
                ]
            ]
        )

        let tokenStore = SessionTokenStoreStub()
        let appState = AppState(
            apiClient: APIClient { _ in throw APIError.serverError("unexpected_request") },
            tokenStore: tokenStore,
            pushManager: SessionPushManagerStub(),
            realtimeService: SessionRealtimeServiceStub(),
            defaults: makeIsolatedDefaults(prefix: "AppState")
        )
        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = AuthViewModel(
            apiClient: apiClient,
            tokenStore: tokenStore,
            defaults: makeIsolatedDefaults(prefix: "Auth")
        )
        viewModel.phone = "901234567"
        viewModel.otpCode = "123456"

        await viewModel.verifyOTP(appState: appState)

        #expect(tokenStore.savedTokens == ["jwt-456"])
        #expect(appState.currentUser?.id == 29)
        #expect(appState.sessionState == .onboarding(resumeStep: 4, user: appState.currentUser))
        #expect(!appState.requiresAuthenticatedSession)
        #expect(viewModel.currentStep == 4)
        #expect(viewModel.fullName == "Laylo Karimova")
        #expect(viewModel.errorMessage == nil)
    }

    @Test("completeAuth fetches user with injected client and activates app session")
    func testCompleteAuthUsesInjectedClientAndAppStateLogin() async throws {
        let stub = SessionHTTPStub()
        await stub.enqueue(
            statusCode: 200,
            jsonObject: [
                "id": 55,
                "phone": "998901998877",
                "first_name": "Jamshid",
                "last_name": "Karimov"
            ]
        )

        let sharedTokenStore = SessionTokenStoreStub()
        let pushManager = SessionPushManagerStub()
        let realtimeService = SessionRealtimeServiceStub()
        let appState = AppState(
            apiClient: APIClient { _ in throw APIError.serverError("unexpected_request") },
            tokenStore: sharedTokenStore,
            pushManager: pushManager,
            realtimeService: realtimeService,
            defaults: makeIsolatedDefaults(prefix: "AppState")
        )
        sharedTokenStore.token = "session-55"

        let apiClient = APIClient { request in
            try await stub.respond(to: request)
        }
        let viewModel = AuthViewModel(
            apiClient: apiClient,
            tokenStore: sharedTokenStore,
            defaults: makeIsolatedDefaults(prefix: "Auth")
        )

        await viewModel.completeAuth(appState: appState, didSyncContacts: true)
        await settleAsync()

        #expect(appState.isLoggedIn)
        #expect(appState.currentUser?.id == 55)
        #expect(appState.sessionState == .authenticated(user: appState.currentUser))
        #expect(appState.requiresAuthenticatedSession)
        #expect(appState.shouldShowMainTabs)
        #expect(pushManager.activationCount == 1)
        #expect(realtimeService.startCalls == [.init(userId: 55, token: "session-55")])
        #expect(viewModel.errorMessage == nil)

        let request = try #require(await stub.capturedRequests().first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.path == "/api/me")
    }
}

private actor SessionHTTPStub {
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

private final class SessionTokenStoreStub: SessionTokenStore {
    var token: String?
    var savedTokens: [String] = []
    var clearCount = 0

    var isLoggedIn: Bool {
        token != nil
    }

    func saveToken(_ token: String) {
        self.token = token
        savedTokens.append(token)
    }

    func getToken() -> String? {
        token
    }

    func clearToken() {
        clearCount += 1
        token = nil
    }
}

private final class SessionPushManagerStub: PushNotificationControlling {
    var activationCount = 0
    var sessionEndCount = 0

    func handleSessionActivated() {
        activationCount += 1
    }

    func handleSessionWillEnd() async {
        sessionEndCount += 1
    }

    func syncCurrentUserId(_ userId: Int?) {}

    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void) {}
}

@MainActor
private final class SessionRealtimeServiceStub: RealtimeControlling {
    struct StartCall: Equatable {
        let userId: Int
        let token: String
    }

    var startCalls: [StartCall] = []
    var stopCount = 0

    func start(userId: Int, token: String) {
        startCalls.append(StartCall(userId: userId, token: token))
    }

    func stop() {
        stopCount += 1
    }
}

private func makeIsolatedDefaults(prefix: String) -> UserDefaults {
    let suiteName = "\(prefix)DependencyTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

private func decodeRequestJSON(_ request: URLRequest) throws -> [String: Any] {
    let data = try #require(request.httpBody)
    return try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
}

private func settleAsync() async {
    try? await Task.sleep(nanoseconds: 50_000_000)
}

@MainActor
private func waitUntil(
    timeoutNanoseconds: UInt64 = 1_000_000_000,
    stepNanoseconds: UInt64 = 10_000_000,
    condition: () -> Bool
) async {
    let deadline = DispatchTime.now().uptimeNanoseconds + timeoutNanoseconds
    while DispatchTime.now().uptimeNanoseconds < deadline {
        if condition() {
            return
        }
        try? await Task.sleep(nanoseconds: stepNanoseconds)
    }
}
