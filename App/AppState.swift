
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
        isLoggedIn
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
    @Published private(set) var isAcceptingLegalDocuments: Bool = false
    @Published private(set) var legalAcceptanceError: String?
    @Published private(set) var accountDeletionErrorMessage: String?
    @Published private(set) var pendingChatNavigation: PendingChatNavigation?
    @Published private(set) var activePushRoutingContext: ScopeContext?
    @Published private(set) var capabilities = AppCapabilities.unavailable
    /// Two-sided cash settlements waiting on someone's confirmation. Hoisted here so the
    /// tab bar can badge Activity and Home can surface an inbox row — otherwise the
    /// receiver never learns money is waiting on them unless they open Activity.
    @Published private(set) var pendingCashPaymentRequestCount: Int = 0
    /// Count of conversations with unsettled balances, reported by the Chats feature
    /// (see ChatsListSupport.unsettledChatCount) so the Chats tab can carry a badge.
    @Published private(set) var unsettledChatCount: Int = 0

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
    private var activatedPushUserId: Int?
    private var realtimeStartedUserId: Int?
    private var realtimeStartedToken: String?
    private var sessionRevision: UInt = 0
    private var cancellables = Set<AnyCancellable>()
    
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
        NotificationCenter.default.publisher(for: .apiSessionExpired)
            .sink { [weak self] _ in
                Task { @MainActor in
                    await self?.handleSessionExpired()
                }
            }
            .store(in: &cancellables)

        if initialSessionState.isLoggedIn {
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

    var requiredLegalDocuments: [LegalDocument] {
        currentUser?.legal?.requiredDocuments ?? []
    }

    var requiresLegalAcceptance: Bool {
        currentUser?.legal?.acceptanceRequired == true && !requiredLegalDocuments.isEmpty
    }

    @discardableResult
    func login(token: String, user: User) -> Bool {
        guard tokenStore.saveToken(token) else { return false }
        sessionRevision &+= 1
        capabilities = .unavailable
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
        activateSessionServices(for: user, token: token)
        resetSessionScopedCaches()
        applySessionState(.authenticated(user: user))
        lastMeRefreshAt = Date()
        defaults.set(true, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        refreshContactsSyncReminder()
        refreshCapabilities()
        return true
    }

    @discardableResult
    func beginOnboardingSession(token: String, user: User, resumeStep: Int) -> Bool {
        let normalizedStep = Self.normalizedOnboardingResumeStep(resumeStep)
        guard tokenStore.saveToken(token) else { return false }
        sessionRevision &+= 1
        capabilities = .unavailable
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
        activateSessionServices(for: user, token: token)
        resetSessionScopedCaches()
        applySessionState(.onboarding(resumeStep: normalizedStep, user: user))
        lastMeRefreshAt = Date()
        defaults.set(false, forKey: Self.onboardingCompleteKey)
        defaults.set(normalizedStep, forKey: Self.onboardingStepKey)
        pendingChatNavigation = nil
        activePushRoutingContext = nil
        refreshContactsSyncReminder()
        Analytics.track("auth_onboarding_incomplete", properties: ["resume_step": "\(normalizedStep)"])
        refreshCapabilities()
        return true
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

    func acceptRequiredLegalDocuments() async -> Bool {
        let documents = requiredLegalDocuments
        guard !documents.isEmpty else { return false }

        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        isAcceptingLegalDocuments = true
        legalAcceptanceError = nil
        defer {
            if isCurrentSession(revision: requestRevision, identity: requestSession) {
                isAcceptingLegalDocuments = false
            }
        }

        do {
            let request = LegalAcceptanceRequest(
                acceptedLegalDocuments: documents.map(\.acceptedRequest)
            )
            try await apiClient.requestVoid(.legalAcceptances, method: "POST", body: request)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            await fetchMeNow(force: true)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            Analytics.track("legal_reacceptance_completed")
            return true
        } catch {
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            legalAcceptanceError = ErrorMessageResolver.readableMessage(for: error)
            Analytics.track("legal_reacceptance_failed")
            return false
        }
    }

    func debugSeedAuthenticatedSession(user: User) {
        applySessionState(.authenticated(user: user))
    }

    func logout() async {
        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        await pushManager.handleSessionWillEnd()
        guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
        pushManager.syncCurrentUserId(nil)
        await stopRealtime()
        guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }

        do {
            try await apiClient.requestVoid(.logout, method: "POST")
        } catch {
#if DEBUG
            print("Logout API failed: \(error)")
#endif
        }

        guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
        clearLocalSessionState()
    }

    func updateName(firstName: String, lastName: String) async -> Bool {
        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        do {
            let body = ["first_name": firstName, "last_name": lastName]
            let response: APIResponse<User> = try await apiClient.request(.updateName, method: "PUT", body: body)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            updateSessionUser(response.data)
            return true
        } catch {
#if DEBUG
            print("Failed to update name: \(error)")
#endif
            return false
        }
    }
    
    func deleteAccount() async -> Bool {
        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        accountDeletionErrorMessage = nil
        do {
            await pushManager.handleSessionWillEnd()
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            pushManager.syncCurrentUserId(nil)
            try await apiClient.requestVoid(.deleteAccount, method: "DELETE")
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            await stopRealtime()
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return false }
            clearLocalSessionState()
            return true
        } catch {
#if DEBUG
            print("Failed to delete account: \(error)")
#endif
            // The user just confirmed a destructive action; failing silently
            // reads as success. Surface why it was refused (e.g. open debts).
            accountDeletionErrorMessage = ErrorMessageResolver.readableMessage(for: error)
            return false
        }
    }
    
    func acceptInvite(token: String) async -> InviteAcceptOutcome {
        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        do {
            let body = ["token": token]
            let payload = try await apiClient.requestData(.acceptInvite, method: "POST", body: body)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else {
                return InviteAcceptOutcome(success: false, context: nil)
            }
            let context = ScopeContextResolver.resolveContext(from: payload)
            return InviteAcceptOutcome(success: true, context: context)
        } catch {
#if DEBUG
            print("Failed to accept invite: \(error)")
#endif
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

    func refreshCapabilities() {
        Task {
            await fetchCapabilities()
        }
    }

    func setUnsettledChatCount(_ count: Int) {
        unsettledChatCount = max(count, 0)
    }

    func refreshPendingCashPaymentRequestCount() {
        Task {
            await refreshPendingCashPaymentRequestCountNow()
        }
    }

    private func refreshPendingCashPaymentRequestCountNow() async {
        guard sessionState.isLoggedIn, capabilities.cashPaymentRecoveryEnabled else {
            pendingCashPaymentRequestCount = 0
            return
        }

        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()

        do {
            let response: FlexibleListPayload<CashPaymentRequest> = try await apiClient.request(
                .meCashPaymentRequests(page: 1, perPage: 100)
            )
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            pendingCashPaymentRequestCount = response.pagination?.total ?? response.items.count
        } catch {
            // The badge is a passive signal; keep the last known count on a failed refresh.
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
#if DEBUG
            print("Failed to refresh pending cash payment request count: \(error)")
#endif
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
        sessionRevision &+= 1
        tokenStore.clearToken()
        resetSessionScopedCaches()
        applySessionState(.signedOut)
        defaults.set(false, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        clearContactsSyncReminder()
        isFetchingMe = false
        lastMeRefreshAt = nil
        activatedPushUserId = nil
        realtimeStartedUserId = nil
        realtimeStartedToken = nil
        pendingChatNavigation = nil
        activePushRoutingContext = nil
        capabilities = .unavailable
        pendingCashPaymentRequestCount = 0
        unsettledChatCount = 0
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
    }

    private func resetSessionScopedCaches() {
        GroupsViewModel.clearCache()
        PairsViewModel.clearCache()
    }

    private func clearOnboardingProgress() {
        defaults.removeObject(forKey: Self.onboardingStepKey)
    }

    private func activateSessionServices(for user: User, token explicitToken: String? = nil) {
        pushManager.syncCurrentUserId(user.id)
        startRealtime(for: user, token: explicitToken)

        guard activatedPushUserId != user.id else {
            return
        }

        activatedPushUserId = user.id
        pushManager.handleSessionActivated()
    }

    private func startRealtime(for user: User, token explicitToken: String? = nil) {
        let resolvedToken = (explicitToken ?? tokenStore.getToken())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token = resolvedToken, !token.isEmpty else {
            return
        }

        guard realtimeStartedUserId != user.id || realtimeStartedToken != token else {
            return
        }

        realtimeStartedUserId = user.id
        realtimeStartedToken = token
        realtimeService.start(userId: user.id, token: token)
    }

    private func stopRealtime() async {
        realtimeService.stop()
        realtimeStartedUserId = nil
        realtimeStartedToken = nil
    }

    private func handleSessionExpired(expectedRevision: UInt? = nil) async {
        if let expectedRevision, sessionRevision != expectedRevision { return }
        guard sessionState.isLoggedIn else { return }
        guard !tokenStore.captureSessionIdentity().isAuthenticated else { return }
        let requestRevision = sessionRevision
        await pushManager.handleSessionWillEnd()
        guard sessionRevision == requestRevision,
              !tokenStore.captureSessionIdentity().isAuthenticated else { return }
        pushManager.syncCurrentUserId(nil)
        await stopRealtime()
        guard sessionRevision == requestRevision,
              !tokenStore.captureSessionIdentity().isAuthenticated else { return }
        clearLocalSessionState()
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

        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        isFetchingMe = true
        defer { isFetchingMe = false }

        do {
            let user: User = try await apiClient.request(.me)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            updateSessionUser(user)
            lastMeRefreshAt = Date()

            guard sessionState.isLoggedIn else {
                return
            }

            activateSessionServices(for: user)
            await fetchCapabilities(expectedRevision: requestRevision)
        } catch {
            guard sessionRevision == requestRevision else { return }
            if case APIError.unauthorized = error {
                await handleSessionExpired(expectedRevision: requestRevision)
                return
            }
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
#if DEBUG
            print("Failed to fetch user: \(error)")
#endif
        }
    }

    private func fetchCapabilities(expectedRevision: UInt? = nil) async {
        let requestRevision = expectedRevision ?? sessionRevision
        guard sessionRevision == requestRevision else { return }
        let requestSession = tokenStore.captureSessionIdentity()
        guard sessionState.isLoggedIn else {
            capabilities = .unavailable
            return
        }

        do {
            let response: AppEnumsResponse = try await apiClient.request(.enums)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            capabilities = response.resolvedCapabilities
        } catch {
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            capabilities = .unavailable
#if DEBUG
            print("Failed to fetch app capabilities: \(error)")
#endif
        }
    }

    private func isCurrentSession(revision: UInt, identity: SessionIdentitySnapshot) -> Bool {
        sessionRevision == revision && tokenStore.isCurrentSession(identity)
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
        (5...6).contains(step) ? step : 5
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
