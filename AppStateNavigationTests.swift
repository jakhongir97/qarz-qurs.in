import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("App State Push Navigation")
@MainActor
struct AppStateNavigationTests {
    @Test("Opened push route becomes pending chat navigation")
    func testPushOpensPendingChatNavigation() throws {
        let pushManager = AppStatePushManagerStub()
        let tokenStore = AppStateTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_request")
        }

        let appState = AppState(
            apiClient: apiClient,
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: AppStateRealtimeStub(),
            defaults: makeAppStateDefaults()
        )

        pushManager.open(
            PushNotificationRoute(
                context: .pair(11),
                eventType: "expense.created",
                entity: PushNotificationEntity(rawType: "expense", id: 91)
            )
        )

        let pending = try #require(appState.pendingChatNavigation)
        #expect(pending.context == .pair(11))
        #expect(pending.route.eventType == "expense.created")
        #expect(pending.entity?.kind == .expense)
        #expect(pending.entity?.id == 91)
    }

    @Test("Login and logout sync the push manager's current user id")
    func testSessionLifecycleSyncsCurrentUserIdToPushManager() async {
        let pushManager = AppStatePushManagerStub()
        let tokenStore = AppStateTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_request")
        }

        let appState = AppState(
            apiClient: apiClient,
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: AppStateRealtimeStub(),
            defaults: makeAppStateDefaults()
        )

        let user = User(
            id: 77,
            phone: "+998901112233",
            firstName: "Aziza",
            lastName: "Nematova",
            role: "member",
            status: .active
        )

        appState.login(token: "session-token", user: user)
        #expect(pushManager.syncedUserIds.last == 77)

        await appState.logout()
        #expect(pushManager.syncedUserIds == [77, nil])
    }

    @Test("Consuming pending chat navigation clears only matching request")
    func testConsumePendingChatNavigation() throws {
        let pushManager = AppStatePushManagerStub()
        let tokenStore = AppStateTokenStoreStub(token: nil)
        let apiClient = APIClient(tokenStore: tokenStore) { _ in
            throw APIError.serverError("unexpected_request")
        }

        let appState = AppState(
            apiClient: apiClient,
            tokenStore: tokenStore,
            pushManager: pushManager,
            realtimeService: AppStateRealtimeStub(),
            defaults: makeAppStateDefaults()
        )

        let pending = PendingChatNavigation(
            id: UUID(),
            route: PushNotificationRoute(
                context: .group(42),
                eventType: "expense_bundle.finalized",
                entity: PushNotificationEntity(rawType: "expense_bundle", id: 15)
            )
        )
        appState.requestNavigation(to: pending.route)
        let issued = try #require(appState.pendingChatNavigation)

        appState.consumePendingChatNavigation(id: UUID())
        #expect(appState.pendingChatNavigation == issued)

        appState.consumePendingChatNavigation(id: issued.id)
        #expect(appState.pendingChatNavigation == nil)
    }
}

private final class AppStatePushManagerStub: @preconcurrency PushNotificationControlling {
    private var openedNotificationHandler: ((PushNotificationRoute) -> Void)?
    private(set) var syncedUserIds: [Int?] = []

    @MainActor
    func handleSessionActivated() {}

    @MainActor
    func handleSessionWillEnd() async {}

    @MainActor
    func syncCurrentUserId(_ userId: Int?) {
        syncedUserIds.append(userId)
    }

    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void) {
        openedNotificationHandler = handler
    }

    @MainActor
    func open(_ route: PushNotificationRoute) {
        openedNotificationHandler?(route)
    }
}

@MainActor
private final class AppStateRealtimeStub: RealtimeControlling {
    func start(userId: Int, token: String) {}
    func stop() {}
}

private final class AppStateTokenStoreStub: SessionTokenStore {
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

private func makeAppStateDefaults() -> UserDefaults {
    let suiteName = "AppStateNavigationTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}
