
import Foundation
import Swift
import Combine

protocol PushNotificationControlling: AnyObject {
    func handleSessionActivated()
    func handleSessionWillEnd() async
    func syncCurrentUserId(_ userId: Int?)
    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void)
}

extension PushNotificationManager: PushNotificationControlling {}

protocol RealtimeControlling: AnyObject {
    @MainActor
    func start(userId: Int, token: String)

    @MainActor
    func stop()
}

extension RealtimeService: RealtimeControlling {}

enum AppSessionState: Equatable {
    case signedOut
    case onboarding(resumeStep: Int, user: User?)
    case authenticated(user: User?)

    var isLoggedIn: Bool {
        switch self {
        case .signedOut:
            false
        case .onboarding, .authenticated:
            true
        }
    }

    var isOnboardingComplete: Bool {
        switch self {
        case .authenticated:
            true
        case .signedOut, .onboarding:
            false
        }
    }

    var currentUser: User? {
        switch self {
        case .signedOut:
            nil
        case let .onboarding(_, user), let .authenticated(user):
            user
        }
    }

    var onboardingResumeStep: Int? {
        switch self {
        case let .onboarding(resumeStep, _):
            resumeStep
        case .signedOut, .authenticated:
            nil
        }
    }

    var shouldShowMainTabs: Bool {
        isOnboardingComplete
    }

    var requiresAuthenticatedSession: Bool {
        isOnboardingComplete
    }

    func updatingUser(_ user: User?) -> AppSessionState {
        switch self {
        case .signedOut:
            .signedOut
        case let .onboarding(resumeStep, _):
            .onboarding(resumeStep: resumeStep, user: user)
        case .authenticated:
            .authenticated(user: user)
        }
    }
}

@MainActor
class AppState: ObservableObject {
    @Published private(set) var sessionState: AppSessionState
    @Published private(set) var isLoggedIn: Bool = false
    @Published private(set) var isOnboardingComplete: Bool = false
    @Published private(set) var currentUser: User?
    @Published var isLaunchHeroActive: Bool = false
    @Published var shouldShowContactsSyncReminder: Bool = false
    @Published private(set) var pendingChatNavigation: PendingChatNavigation?
    @Published private(set) var activePushRoutingContext: ScopeContext?

    private let apiClient: APIClient
    private let tokenStore: SessionTokenStore
    private let pushManager: PushNotificationControlling
    private let realtimeService: RealtimeControlling
    private let defaults: UserDefaults

    private static let onboardingCompleteKey = "onboarding_completed"
    private static let onboardingStepKey = "auth_onboarding_step"
    private let contactsSyncSkippedKey = "contacts_sync_skipped"
    private let contactsSyncRemindAtKey = "contacts_sync_remind_at"
    private let meRefreshThrottleSeconds: TimeInterval = 6
    private var isFetchingMe = false
    private var lastMeRefreshAt: Date?
    
    init(
        apiClient: APIClient = .shared,
        tokenStore: SessionTokenStore = TokenManager.shared,
        pushManager: PushNotificationControlling = PushNotificationManager.shared,
        realtimeService: RealtimeControlling? = nil,
        defaults: UserDefaults = .standard
    ) {
        let initialSessionState = Self.resolveInitialSessionState(
            isLoggedIn: tokenStore.isLoggedIn,
            defaults: defaults
        )

        self.apiClient = apiClient
        self.tokenStore = tokenStore
        self.pushManager = pushManager
        self.realtimeService = realtimeService ?? RealtimeService.shared
        self.defaults = defaults
        self.sessionState = initialSessionState
        self.isLoggedIn = initialSessionState.isLoggedIn
        self.isOnboardingComplete = initialSessionState.isOnboardingComplete
        self.currentUser = initialSessionState.currentUser
        refreshContactsSyncReminder()
        pushManager.setOpenedNotificationHandler { [weak self] route in
            self?.requestNavigation(to: route)
        }

        if initialSessionState.requiresAuthenticatedSession {
            fetchMe(force: true)
        }
    }

    var onboardingResumeStep: Int? {
        sessionState.onboardingResumeStep
    }

    var shouldShowMainTabs: Bool {
        sessionState.shouldShowMainTabs
    }

    var requiresAuthenticatedSession: Bool {
        sessionState.requiresAuthenticatedSession
    }

    func login(token: String, user: User) {
        tokenStore.saveToken(token)
        startRealtime(for: user, token: token)
        pushManager.syncCurrentUserId(user.id)
        pushManager.handleSessionActivated()
        resetSessionScopedCaches()
        applySessionState(.authenticated(user: user))
        defaults.set(true, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        refreshContactsSyncReminder()
    }

    func beginOnboardingSession(token: String, user: User, resumeStep: Int) {
        let normalizedStep = Self.normalizedOnboardingResumeStep(resumeStep)
        tokenStore.saveToken(token)
        resetSessionScopedCaches()
        applySessionState(.onboarding(resumeStep: normalizedStep, user: user))
        defaults.set(false, forKey: Self.onboardingCompleteKey)
        defaults.set(normalizedStep, forKey: Self.onboardingStepKey)
        pendingChatNavigation = nil
        activePushRoutingContext = nil
        refreshContactsSyncReminder()
        Analytics.track("auth_onboarding_incomplete", properties: ["resume_step": "\(normalizedStep)"])
    }

    func markOnboardingStep(_ step: Int) {
        let normalizedStep = max(step, 1)
        defaults.set(normalizedStep, forKey: Self.onboardingStepKey)

        if case .onboarding = sessionState {
            applySessionState(.onboarding(resumeStep: normalizedStep, user: currentUser))
        }

        Analytics.track("auth_onboarding_step", properties: ["step": "\(normalizedStep)"])
    }

    func updateSessionUser(_ user: User) {
        applySessionState(sessionState.updatingUser(user))
    }

    func debugSeedAuthenticatedSession(user: User) {
        applySessionState(.authenticated(user: user))
    }

    func logout() async {
        await pushManager.handleSessionWillEnd()
        pushManager.syncCurrentUserId(nil)
        await stopRealtime()

        do {
            try await apiClient.requestVoid(.logout, method: "POST")
        } catch {
            print("Logout API failed: \(error)")
        }

        clearLocalSessionState()
    }

    func updateName(firstName: String, lastName: String) async -> Bool {
        do {
            let body = ["first_name": firstName, "last_name": lastName]
            let response: APIResponse<User> = try await apiClient.request(.updateName, method: "PUT", body: body)
            updateSessionUser(response.data)
            return true
        } catch {
            print("Failed to update name: \(error)")
            return false
        }
    }
    
    func deleteAccount() async -> Bool {
        do {
            await pushManager.handleSessionWillEnd()
            pushManager.syncCurrentUserId(nil)
            try await apiClient.requestVoid(.deleteAccount, method: "DELETE")
            await stopRealtime()
            clearLocalSessionState()
            return true
        } catch {
            print("Failed to delete account: \(error)")
            return false
        }
    }
    
    func acceptInvite(token: String) async -> InviteAcceptOutcome {
        do {
            let body = ["token": token]
            let payload = try await apiClient.requestData(.acceptInvite, method: "POST", body: body)
            let context = ScopeContextResolver.resolveContext(from: payload)
            return InviteAcceptOutcome(success: true, context: context)
        } catch {
            print("Failed to accept invite: \(error)")
            return InviteAcceptOutcome(success: false, context: nil)
        }
    }

    func requestNavigation(to route: PushNotificationRoute) {
        pendingChatNavigation = PendingChatNavigation(route: route)
    }

    func requestNavigation(to context: ScopeContext) {
        requestNavigation(to: PushNotificationRoute(context: context))
    }

    func consumePendingChatNavigation(id: UUID) {
        guard pendingChatNavigation?.id == id else { return }
        pendingChatNavigation = nil
    }

    func setActivePushRoutingContext(_ context: ScopeContext?) {
        activePushRoutingContext = context
    }
    
    func fetchMe(force: Bool = false) {
        Task {
            await fetchMeNow(force: force)
        }
    }

    func setContactsSyncStatus(synced: Bool) {
        if synced {
            defaults.set(false, forKey: contactsSyncSkippedKey)
            defaults.removeObject(forKey: contactsSyncRemindAtKey)
        } else {
            defaults.set(true, forKey: contactsSyncSkippedKey)
            let remindAt = Date().addingTimeInterval(2 * 24 * 60 * 60)
            defaults.set(remindAt, forKey: contactsSyncRemindAtKey)
        }
        refreshContactsSyncReminder()
        Analytics.track("contacts_sync_status", properties: ["synced": synced ? "true" : "false"])
    }

    func snoozeContactsSyncReminder(days: Int = 7) {
        let remindAt = Date().addingTimeInterval(TimeInterval(days) * 24 * 60 * 60)
        defaults.set(remindAt, forKey: contactsSyncRemindAtKey)
        refreshContactsSyncReminder()
        Analytics.track("contacts_sync_snoozed", properties: ["days": "\(max(days, 1))"])
    }

    func refreshContactsSyncReminder() {
        guard isLoggedIn, isOnboardingComplete else {
            shouldShowContactsSyncReminder = false
            return
        }

        let skipped = defaults.bool(forKey: contactsSyncSkippedKey)
        guard skipped else {
            shouldShowContactsSyncReminder = false
            return
        }

        if let remindAt = defaults.object(forKey: contactsSyncRemindAtKey) as? Date,
           Date() < remindAt {
            shouldShowContactsSyncReminder = false
            return
        }

        shouldShowContactsSyncReminder = true
    }

    private func clearContactsSyncReminder() {
        defaults.set(false, forKey: contactsSyncSkippedKey)
        defaults.removeObject(forKey: contactsSyncRemindAtKey)
        shouldShowContactsSyncReminder = false
    }

    private func applySessionState(_ newState: AppSessionState) {
        sessionState = newState
        isLoggedIn = newState.isLoggedIn
        isOnboardingComplete = newState.isOnboardingComplete
        currentUser = newState.currentUser
    }

    private func clearLocalSessionState() {
        tokenStore.clearToken()
        resetSessionScopedCaches()
        applySessionState(.signedOut)
        defaults.set(false, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        clearContactsSyncReminder()
        isFetchingMe = false
        lastMeRefreshAt = nil
        pendingChatNavigation = nil
        activePushRoutingContext = nil
    }

    private func resetSessionScopedCaches() {
        GroupsViewModel.clearCache()
        PairsViewModel.clearCache()
    }

    private func clearOnboardingProgress() {
        defaults.removeObject(forKey: Self.onboardingStepKey)
    }

    private func startRealtime(for user: User, token explicitToken: String? = nil) {
        let resolvedToken = (explicitToken ?? tokenStore.getToken())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token = resolvedToken, !token.isEmpty else {
            return
        }

        realtimeService.start(userId: user.id, token: token)
    }

    private func stopRealtime() async {
        realtimeService.stop()
    }

    private func fetchMeNow(force: Bool) async {
        if isFetchingMe {
            return
        }

        if !force,
           let lastRefresh = lastMeRefreshAt,
           Date().timeIntervalSince(lastRefresh) < meRefreshThrottleSeconds {
            return
        }

        isFetchingMe = true
        defer { isFetchingMe = false }

        do {
            let user: User = try await apiClient.request(.me)
            updateSessionUser(user)
            lastMeRefreshAt = Date()

            guard sessionState.requiresAuthenticatedSession else {
                return
            }

            pushManager.syncCurrentUserId(user.id)
            startRealtime(for: user)
            pushManager.handleSessionActivated()
        } catch {
            print("Failed to fetch user: \(error)")
            // If unauthorized, token might be invalid.
            if case APIError.unauthorized = error {
                await logout()
            }
        }
    }

    private static func resolveInitialSessionState(
        isLoggedIn: Bool,
        defaults: UserDefaults
    ) -> AppSessionState {
        if defaults.object(forKey: onboardingCompleteKey) == nil {
            defaults.set(isLoggedIn, forKey: onboardingCompleteKey)
        }

        guard isLoggedIn else {
            return .signedOut
        }

        if defaults.bool(forKey: onboardingCompleteKey) {
            return .authenticated(user: nil)
        }

        return .onboarding(
            resumeStep: normalizedOnboardingResumeStep(defaults.integer(forKey: onboardingStepKey)),
            user: nil
        )
    }

    private static func normalizedOnboardingResumeStep(_ step: Int) -> Int {
        (3...4).contains(step) ? step : 3
    }
}

struct InviteAcceptOutcome {
    let success: Bool
    let context: ScopeContext?
}

struct PendingChatNavigation: Equatable, Identifiable {
    let id: UUID
    let route: PushNotificationRoute

    var context: ScopeContext {
        route.context
    }

    var entity: PushNotificationEntity? {
        route.entity
    }

    init(id: UUID = UUID(), route: PushNotificationRoute) {
        self.id = id
        self.route = route
    }

    init(id: UUID = UUID(), context: ScopeContext) {
        self.init(id: id, route: PushNotificationRoute(context: context))
    }
}
