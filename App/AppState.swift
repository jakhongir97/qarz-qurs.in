
import Foundation
import Swift
import Combine

protocol PushNotificationControlling: AnyObject {
    func handleSessionActivated()
    func handleSessionWillEnd(unregisterFromBackend: Bool) async
    func syncCurrentUserId(_ userId: Int?)
    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void)
}

extension PushNotificationControlling {
    func handleSessionWillEnd() async {
        await handleSessionWillEnd(unregisterFromBackend: true)
    }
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
struct IdentityVerificationRequest: Identifiable {
    let id = UUID()
    let onVerified: @MainActor () -> Void
}

enum IdentityProfileState: Equatable {
    case checking
    case required
    case review
    case verified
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
    @Published var identityVerificationRequest: IdentityVerificationRequest?
    @Published private(set) var hasTrustedMyIDCompletion = false
    /// True while an identity-gated tap is parked waiting on a `/me` re-check.
    /// The gate at `awaitFreshIdentityResolution` drops every further tap until
    /// the parked one resolves, so the surfaces that raise those taps — the
    /// Profile Verify row and the chat action bars — need to be able to show
    /// that something is in flight rather than appearing simply dead.
    @Published private(set) var isResolvingIdentity = false
    /// Set only by a `identity.verification_required` 403, which no wepay route
    /// emits (@7d7e9f7 has no `verified.identity` middleware and no identification
    /// check on any money route — every one is `auth:sanctum` only). Speculative
    /// today: it stays false for the whole life of a session.
    @Published private(set) var isIdentityVerificationForcedByServer = false
    @Published private(set) var capabilities = AppCapabilities.unavailable
    @Published private(set) var serverEnums: AppEnumsResponse?
    /// Cash settlements waiting on **this** user's confirmation. Hoisted here so the tab
    /// bar can badge Activity and Home can surface an inbox row — otherwise the receiver
    /// never learns money is waiting on them unless they open Activity.
    ///
    /// Read this before wiring anything else to it: on dev @93c693a it is structurally
    /// always 0. The only moment the client is ever handed a `CashPaymentRequest` is the
    /// `POST /pay` response, where this user is by definition the *payer*, and there is
    /// no route that lists the requests awaiting a receiver. So the receiver's device is
    /// never told the handover exists, and the filter below can never match.
    ///
    /// Widening the filter to include the payer's own outgoing rows would make the number
    /// move, but it would be the wrong number: it would badge the tab bar and light up
    /// Home's pending-cash banner the instant *you* finish paying cash, nagging you about
    /// your own payment. The count stays receiver-only and stays honest; the fix is a
    /// listing route, not a looser predicate.
    @Published private(set) var pendingCashPaymentRequestCount: Int = 0
    /// The latest server snapshot plus rows just returned by `POST /pay`. Persisted
    /// per user so a pending handover is still visible before the first refresh.
    private var adoptedCashPaymentRequests: [CashPaymentRequest] = [] {
        didSet { persistAdoptedCashPaymentRequests() }
    }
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
    private static let adoptedCashPaymentRequestsKeyPrefix = "adopted_cash_payment_requests_v1_"
    private let contactsSyncSkippedKey = "contacts_sync_skipped"
    private let contactsSyncRemindAtKey = "contacts_sync_remind_at"
    private let meRefreshThrottleSeconds: TimeInterval = 6
    private var isFetchingMe = false
    private var shouldRefetchMeAfterCurrentRequest = false
    private var lastMeRefreshAt: Date?
    private var activatedPushUserId: Int?
    private var activatedPushToken: String?
    private var realtimeStartedUserId: Int?
    private var realtimeStartedToken: String?
    private var actionAfterIdentityVerification: (@MainActor () -> Void)?
    private var actionAwaitingIdentityResolution: (@MainActor () -> Void)? {
        didSet { isResolvingIdentity = actionAwaitingIdentityResolution != nil }
    }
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
        NotificationCenter.default.publisher(for: .apiIdentityVerificationRequired)
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.handleServerIdentityVerificationRequired()
                }
            }
            .store(in: &cancellables)

        if let userId = initialSessionState.currentUser?.id {
            restoreAdoptedCashPaymentRequests(for: userId)
        }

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

    var identityAccessState: IdentityAccessState {
        guard sessionState.isLoggedIn else { return .unknown }
        if isIdentityVerificationForcedByServer {
            return .required
        }
        if hasTrustedMyIDCompletion {
            return .verified
        }
        return currentUser?.identityAccessState ?? .unknown
    }

    var isIdentityVerified: Bool {
        identityAccessState == .verified
    }

    /// The MyID gate, and it is entirely this app's own policy. wepay @7d7e9f7
    /// protects every money route with `auth:sanctum` alone; the single
    /// identification check in its whole domain layer is the display-name lock. So
    /// what this returns decides the gate on its own — nothing downstream will
    /// re-refuse an unverified account, and nothing downstream will let one through
    /// either. Loosening it is a product decision, not a backend change.
    var requiresIdentityVerification: Bool {
        identityAccessState == .required
    }

    /// Profile is intentionally stricter than route access. A status-only user
    /// snapshot cannot earn the badge; either rich `/me` proof or this token's
    /// successful MyID-completion response is required.
    var identityProfileState: IdentityProfileState {
        if isIdentityVerificationForcedByServer {
            return .required
        }
        if hasTrustedMyIDCompletion {
            return .verified
        }
        switch identityAccessState {
        case .unknown:
            return .checking
        case .required:
            return .required
        case .verified:
            return currentUser?.hasStrongMyIDProof == true ? .verified : .review
        }
    }

    var requiredLegalDocuments: [LegalDocument] {
        currentUser?.legal?.requiredDocuments ?? []
    }

    var requiresLegalAcceptance: Bool {
        sessionState.isOnboardingComplete
            && currentUser?.legal?.acceptanceRequired == true
            && !requiredLegalDocuments.isEmpty
    }

    @discardableResult
    func login(token: String, user: User) -> Bool {
        guard tokenStore.saveToken(token) else { return false }
        sessionRevision &+= 1
        capabilities = .unavailable
        serverEnums = nil
        hasTrustedMyIDCompletion = false
        isIdentityVerificationForcedByServer = false
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
        activateSessionServices(for: user, token: token, isOnboardingComplete: true)
        resetSessionScopedCaches()
        applySessionState(.authenticated(user: user))
        lastMeRefreshAt = Date()
        defaults.set(true, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        // A push tapped while signed out captured a route that then deep-linked
        // the NEXT account into the previous account's conversation, which errors.
        // `beginOnboardingSession` has always cleared these; `login` did not.
        pendingChatNavigation = nil
        activePushRoutingContext = nil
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
        serverEnums = nil
        hasTrustedMyIDCompletion = false
        isIdentityVerificationForcedByServer = false
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
        activateSessionServices(for: user, token: token, isOnboardingComplete: false)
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
        let normalizedStep = Self.normalizedOnboardingResumeStep(step)
        defaults.set(normalizedStep, forKey: Self.onboardingStepKey)

        if case .onboarding = sessionState {
            applySessionState(.onboarding(resumeStep: normalizedStep, user: currentUser))
        }

        Analytics.track("auth_onboarding_step", properties: ["step": "\(normalizedStep)"])
    }

    func updateSessionUser(_ user: User) {
        applySessionState(sessionState.updatingUser(user))
    }

    /// Runs a protected action now for a verified account, or once after MyID succeeds.
    /// Only one user-initiated action can be pending because only one verification sheet
    /// can be on screen; repeated server fallbacks must not replace that original intent.
    func performAfterIdentityVerification(
        _ action: @escaping @MainActor () -> Void
    ) {
        guard sessionState.isLoggedIn else { return }
        switch identityAccessState {
        case .verified:
            action()
        case .required:
            // A protected action started by the user must not trust a cached
            // denial either; only a fresh 403 takes the immediate path below.
            awaitFreshIdentityResolution(action)
        case .unknown:
            // A cold authenticated launch has a token before it has `/me`.
            // Resolve that server state before deciding whether MyID is needed.
            awaitFreshIdentityResolution(action)
        }
    }

    func requestIdentityVerification() {
        // Profile's Verify row can be rendered from a cached `/me`. Recheck the
        // server even when that cache says required so an already-verified user
        // never starts MyID again.
        awaitFreshIdentityResolution {}
    }

    /// Unreachable against the current backend — see
    /// `isIdentityVerificationForcedByServer`. The MyID gate this app enforces is a
    /// client policy; this entry point exists for a server boundary that would
    /// outrank it, not because one is in place.
    func handleServerIdentityVerificationRequired() {
        guard sessionState.isLoggedIn else { return }
        // A 403 from a current authenticated request outranks cached completion
        // trust and any stale verified `/me` snapshot.
        hasTrustedMyIDCompletion = false
        isIdentityVerificationForcedByServer = true
        let pendingAction = actionAwaitingIdentityResolution
        actionAwaitingIdentityResolution = nil
        presentIdentityVerificationRequest(pendingAction ?? {})
        fetchMe(force: true)
    }

    func finishIdentityVerification() {
        actionAfterIdentityVerification = identityVerificationRequest?.onVerified
        identityVerificationRequest = nil
        Analytics.track("identity_verification_completed")
    }

    /// A successful completion response is authoritative even though its compact
    /// `user` object omits the PINFL/provider fields returned by `/me`. Trust that
    /// result for this token-backed session so a transient `/me` failure cannot ask
    /// the user to repeat MyID. A server-side 403 is what invalidates this trust;
    /// a lagging `/me` response must not undo a completion that just succeeded.
    func recordSuccessfulMyIDCompletion() {
        isIdentityVerificationForcedByServer = false
        hasTrustedMyIDCompletion = true
    }

    func cancelIdentityVerification() {
        guard identityVerificationRequest != nil || actionAwaitingIdentityResolution != nil else { return }
        identityVerificationRequest = nil
        actionAfterIdentityVerification = nil
        actionAwaitingIdentityResolution = nil
        Analytics.track("identity_verification_cancelled")
    }

    func identityVerificationSheetDidDismiss() {
        let action = actionAfterIdentityVerification
        actionAfterIdentityVerification = nil
        action?()
    }

    private func presentIdentityVerificationRequest(
        _ action: @escaping @MainActor () -> Void
    ) {
        guard identityVerificationRequest == nil else { return }
        identityVerificationRequest = IdentityVerificationRequest(onVerified: action)
        Analytics.track("identity_verification_requested")
    }

    private func awaitFreshIdentityResolution(
        _ action: @escaping @MainActor () -> Void
    ) {
        guard sessionState.isLoggedIn,
              identityVerificationRequest == nil,
              actionAwaitingIdentityResolution == nil else { return }
        actionAwaitingIdentityResolution = action
        if isFetchingMe {
            // The active response predates this decision. Queue a new snapshot
            // synchronously so it cannot resolve the pending action first.
            shouldRefetchMeAfterCurrentRequest = true
        } else {
            fetchMe(force: true)
        }
    }

    private func resolveActionAwaitingIdentityState() {
        guard let action = actionAwaitingIdentityResolution else { return }
        actionAwaitingIdentityResolution = nil
        switch identityAccessState {
        case .verified:
            action()
        case .required:
            presentIdentityVerificationRequest(action)
        case .unknown:
            // No cached decision to fall back on (no `currentUser` at all, e.g.
            // a cold launch whose `/me` failed). Dropping the tap here is what
            // made Verify, Pay and Create silently do nothing, so it runs.
            //
            // This used to be justified by "the server enforces it anyway". It does
            // not: no wepay route checks identification, so nothing downstream will
            // stop an unverified account here. Running the action is still the right
            // call — the gate is this app's own policy and a state it cannot read is
            // not a refusal — but it is a policy decision, not a server backstop.
            action()
        }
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
            legalAcceptanceError = ErrorMessageResolver.visibleMessage(for: error)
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

    /// Saves the name contacts see. `first_name`/`last_name` are the MyID legal name and
    /// are immutable once verified — sending them next to `display_name` is read as an
    /// attempt on the legal name and answered with `409 identity.name_locked` — so only
    /// `display_name` goes up. Returns `nil` on success, otherwise the reason to show:
    /// a bare `false` left the caller with nothing to say.
    func updateName(displayName: String) async -> String? {
        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        do {
            let body = ["display_name": displayName]
            let response: APIResponse<User> = try await apiClient.request(.updateName, method: "PUT", body: body)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else {
                return ErrorMessageResolver.fallbackMessage
            }
            // `PUT /me/name` answers with a trimmed user — no identification, legal or
            // balance block — so adopting it wholesale would blank everything the rest
            // of the app reads off `currentUser`. Merge the field that changed.
            updateSessionUser(currentUser?.withDisplayName(response.data.displayName) ?? response.data)
            return nil
        } catch {
#if DEBUG
            print("Failed to update name: \(error)")
#endif
            return ErrorMessageResolver.readableMessage(for: error)
        }
    }
    
    func deleteAccount() async -> Bool {
        let requestRevision = sessionRevision
        let requestSession = tokenStore.captureSessionIdentity()
        accountDeletionErrorMessage = nil
        do {
            try await apiClient.requestVoid(.deleteAccount, method: "DELETE")
            // Everything below tears down an account the server has already deleted,
            // which is why it now runs *after* the DELETE. It used to run before:
            // a refusal — open debts being the realistic one — left the user signed
            // in and carrying on, but with their APNs token already unregistered
            // from the backend and remote notifications already turned off, so no
            // debt request, payment confirmation or cash-handover alert reached them
            // again until the next cold launch, and nothing on screen said so.
            await pushManager.handleSessionWillEnd(unregisterFromBackend: false)
            // A session that changed underneath us has already been cleared by the
            // path that changed it; clearing it again would clobber a newer one. The
            // deletion itself succeeded, so this is not a failure to report — saying
            // `false` here with no message is what made a confirmed destructive
            // action end in complete silence.
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return true }
            pushManager.syncCurrentUserId(nil)
            await stopRealtime()
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return true }
            clearLocalSessionState()
            return true
        } catch {
#if DEBUG
            print("Failed to delete account: \(error)")
#endif
            // The user just confirmed a destructive action; failing silently
            // reads as success. Surface why it was refused (e.g. open debts).
            accountDeletionErrorMessage = ErrorMessageResolver.visibleMessage(for: error)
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
        // A route captured outside a session belongs to nobody: by the time it is
        // consumed the account may have changed. Refuse it at the source so no
        // caller has to remember to.
        guard sessionState.isLoggedIn else { return }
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

    /// Refreshes the token-backed user while keeping the current session kind.
    /// Onboarding uses this after OTP/MyID so `/me`, not a trimmed auth response,
    /// decides whether identity is already verified and whether a display name exists.
    @discardableResult
    func refreshCurrentUser() async -> User? {
        // `fetchMeNow` returns immediately when a `/me` is already in flight (it only
        // queues a re-fetch) and leaves `currentUser` untouched when the request
        // fails, so returning it unconditionally hands back the *previous* user as if
        // it were a fresh read. Onboarding routes on this value, so vouch for it only
        // when this call actually landed a new `/me`; `nil` sends the caller to its
        // own auth-response fallback instead of to a stale verification state.
        let refreshMarkBefore = lastMeRefreshAt
        await fetchMeNow(force: true)
        guard lastMeRefreshAt != refreshMarkBefore else { return nil }
        return currentUser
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

    /// Activity refreshes the server-backed inbox; this projects its receiver-side
    /// action count for the tab badge.
    private func refreshPendingCashPaymentRequestCountNow() async {
        guard sessionState.isLoggedIn, capabilities.cashPaymentRecoveryEnabled else {
            pendingCashPaymentRequestCount = 0
            return
        }
        pendingCashPaymentRequestCount = locallyKnownPendingCashPaymentRequests.count
    }

    /// Requests this session saw created and that still await *this* user's confirmation.
    /// Receiver-only: the payer's own outgoing requests are not an action item for them.
    private var locallyKnownPendingCashPaymentRequests: [CashPaymentRequest] {
        guard let userId = currentUser?.id else { return [] }
        return livePendingCashPaymentRequests.filter { $0.receiverId == userId }
    }

    /// Pruned on every read, not only on adopt and restore. A long-lived session that
    /// is never relaunched would otherwise keep asserting "awaiting confirmation" past
    /// the window — the exact latch the pruning exists to prevent.
    private var livePendingCashPaymentRequests: [CashPaymentRequest] {
        Self.prunedCashPaymentRequests(adoptedCashPaymentRequests, now: Date())
    }

    /// Handovers *this* user asked for and that nobody has confirmed yet. The count above
    /// deliberately excludes them (they are not the payer's action item), but the payer
    /// still has to be able to see that money is sitting in limbo, so the screens that
    /// show the obligation read this instead of re-offering a payment the server refuses.
    var pendingOutgoingCashPaymentRequests: [CashPaymentRequest] {
        guard let userId = currentUser?.id else { return [] }
        return livePendingCashPaymentRequests.filter { $0.payerId == userId }
    }

    /// The payer's unconfirmed handovers inside one scope. A `CashPaymentRequest` carries
    /// only `scope_type`/`scope_id` — there are no per-obligation ids on the row — so this
    /// is the finest grain a screen can honestly filter to.
    func pendingOutgoingCashPaymentRequests(in scope: ScopeContext) -> [CashPaymentRequest] {
        let (scopeType, scopeId): (PayScopeType, Int) = {
            switch scope {
            case .group(let id): return (.group, id)
            case .pair(let id): return (.pair, id)
            }
        }()
        return pendingOutgoingCashPaymentRequests.filter {
            $0.scopeType == scopeType && $0.scopeId == scopeId
        }
    }

    func adoptCashPaymentRequests(_ requests: [CashPaymentRequest]) {
        guard !requests.isEmpty else { return }
        var merged = adoptedCashPaymentRequests
        for request in requests {
            if let index = merged.firstIndex(where: { $0.id == request.id }) {
                merged[index] = request
            } else {
                merged.append(request)
            }
        }
        adoptedCashPaymentRequests = Self.prunedCashPaymentRequests(merged, now: Date())
        refreshPendingCashPaymentRequestCount()
    }

    /// Drops one row after the server has confirmed it reached a terminal state.
    ///
    /// Group scope needs this and pair scope does not: the pair card is fed by the
    /// history feed and simply refetches, whereas a group handover exists ONLY in
    /// this locally-adopted set (`POST /pay` is the sole source and there is no
    /// listing route), so nothing would ever remove a cancelled row from it.
    func dropCashPaymentRequest(id: Int) {
        guard adoptedCashPaymentRequests.contains(where: { $0.id == id }) else { return }
        adoptedCashPaymentRequests.removeAll { $0.id == id }
        refreshPendingCashPaymentRequestCount()
    }

    func replaceCashPaymentRequests(_ requests: [CashPaymentRequest]) {
        adoptedCashPaymentRequests = Self.prunedCashPaymentRequests(requests, now: Date())
        refreshPendingCashPaymentRequestCount()
    }

    /// Drops anything a persisted blob must never keep asserting: rows that already reached
    /// a terminal status, and pending rows past the handover window. This also keeps
    /// the last persisted snapshot honest while the device is offline.
    nonisolated static func prunedCashPaymentRequests(
        _ requests: [CashPaymentRequest],
        now: Date,
        window: TimeInterval = 24 * 60 * 60
    ) -> [CashPaymentRequest] {
        requests.filter { request in
            guard request.status == .pending else { return false }
            if let expiresAt = DateParser.parse(request.expiresAt) {
                return now < expiresAt
            }
            guard let requestedAt = DateParser.parse(request.requestedAt ?? request.createdAt) else {
                // Undated rows cannot be aged out, so they are kept for this session only
                // and never written to disk (see `persistAdoptedCashPaymentRequests`).
                return true
            }
            return now.timeIntervalSince(requestedAt) < window
        }
    }

    private func cashPaymentRequestsKey(for userId: Int) -> String {
        "\(Self.adoptedCashPaymentRequestsKeyPrefix)\(userId)"
    }

    private func persistAdoptedCashPaymentRequests() {
        guard let userId = currentUser?.id else { return }
        let key = cashPaymentRequestsKey(for: userId)
        // Only rows carrying a timestamp are written: a row that cannot be aged out must
        // not outlive the session that saw it.
        let storable = adoptedCashPaymentRequests.filter {
            DateParser.parse($0.expiresAt) != nil
                || DateParser.parse($0.requestedAt ?? $0.createdAt) != nil
        }
        guard !storable.isEmpty else {
            defaults.removeObject(forKey: key)
            return
        }
        guard let data = try? JSONEncoder().encode(storable) else { return }
        defaults.set(data, forKey: key)
    }

    private func restoreAdoptedCashPaymentRequests(for userId: Int) {
        guard let data = defaults.data(forKey: cashPaymentRequestsKey(for: userId)),
              let decoded = try? JSONDecoder().decode([CashPaymentRequest].self, from: data) else {
            return
        }
        adoptedCashPaymentRequests = Self.prunedCashPaymentRequests(decoded, now: Date())
        refreshPendingCashPaymentRequestCount()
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
        let previousUserId = currentUser?.id
        sessionState = newState
        isLoggedIn = newState.isLoggedIn
        isOnboardingComplete = newState.isOnboardingComplete
        currentUser = newState.currentUser
        if let userId = newState.currentUser?.id, userId != previousUserId {
            restoreAdoptedCashPaymentRequests(for: userId)
        }
    }

    private func clearLocalSessionState() {
        sessionRevision &+= 1
        // Before the user id goes away, so the blob is not orphaned under it.
        if let userId = currentUser?.id {
            defaults.removeObject(forKey: cashPaymentRequestsKey(for: userId))
        }
        // The persisted pay idempotency keys are not namespaced by user, so this
        // purge is what keeps a second account from ever replaying the first
        // account's execute. See `ExecuteIdempotencyStore`.
        ExecuteIdempotencyStore.shared.clearAll()
        tokenStore.clearToken()
        resetSessionScopedCaches()
        purgeExportedLedgerFiles()
        applySessionState(.signedOut)
        defaults.set(false, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        clearContactsSyncReminder()
        isFetchingMe = false
        shouldRefetchMeAfterCurrentRequest = false
        lastMeRefreshAt = nil
        activatedPushUserId = nil
        activatedPushToken = nil
        realtimeStartedUserId = nil
        realtimeStartedToken = nil
        pendingChatNavigation = nil
        activePushRoutingContext = nil
        identityVerificationRequest = nil
        actionAfterIdentityVerification = nil
        actionAwaitingIdentityResolution = nil
        hasTrustedMyIDCompletion = false
        isIdentityVerificationForcedByServer = false
        capabilities = .unavailable
        serverEnums = nil
        pendingCashPaymentRequestCount = 0
        // Another person's pending requests must never survive into a new session.
        adoptedCashPaymentRequests = []
        unsettledChatCount = 0
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
    }

    private func resetSessionScopedCaches() {
        GroupsViewModel.clearCache()
        PairsViewModel.clearCache()
        // Not a cache but session-scoped all the same: the mute/archive sets are
        // stored under unnamespaced device-wide keys.
        PairChatLocalStateStore.shared.clearForSessionEnd()
    }

    /// A CSV export is the whole ledger in plaintext under tmp/, and tmp/ outlives the
    /// session. Anything a share sheet left behind — or a crash stranded — goes with it.
    /// The prefix mirrors `ActivityCSVExportSupport.fileName(at:)`.
    private func purgeExportedLedgerFiles() {
        let fileManager = FileManager.default
        let contents = (try? fileManager.contentsOfDirectory(
            at: fileManager.temporaryDirectory,
            includingPropertiesForKeys: nil
        )) ?? []
        for url in contents
        where url.lastPathComponent.hasPrefix("activity-export-") && url.pathExtension == "csv" {
            try? fileManager.removeItem(at: url)
        }
    }

    private func clearOnboardingProgress() {
        defaults.removeObject(forKey: Self.onboardingStepKey)
    }

    /// `isOnboardingComplete` is passed in rather than read off `sessionState`
    /// because `login` and `beginOnboardingSession` both activate services BEFORE
    /// they apply the new state — reading it here would see the previous session.
    private func activateSessionServices(
        for user: User,
        token explicitToken: String? = nil,
        isOnboardingComplete: Bool? = nil
    ) {
        pushManager.syncCurrentUserId(user.id)
        startRealtime(for: user, token: explicitToken)

        let resolvedToken = (explicitToken ?? tokenStore.getToken())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token = resolvedToken, !token.isEmpty else {
            return
        }

        // The OS notification alert belongs to a finished signup. This used to fire
        // the instant a session existed — mid-flow, before the next step had even
        // slid in, with no rationale and nothing that ever asks again — so a
        // reflexive "Don't Allow" killed the app's only out-of-app signal for good.
        // The user id and realtime wiring above still run for an onboarding session;
        // only the permission prompt waits.
        guard isOnboardingComplete ?? sessionState.isOnboardingComplete else {
            return
        }

        guard activatedPushUserId != user.id || activatedPushToken != token else {
            return
        }

        activatedPushUserId = user.id
        activatedPushToken = token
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
            if force {
                shouldRefetchMeAfterCurrentRequest = true
            }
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
        defer {
            isFetchingMe = false
            if shouldRefetchMeAfterCurrentRequest, sessionState.isLoggedIn {
                shouldRefetchMeAfterCurrentRequest = false
                fetchMe(force: true)
            }
        }

        do {
            let user: User = try await apiClient.request(.me)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            if case .onboarding = sessionState, user.hasStrongMyIDProof {
                applySessionState(.authenticated(user: user))
                defaults.set(true, forKey: Self.onboardingCompleteKey)
                clearOnboardingProgress()
            } else {
                updateSessionUser(user)
            }
            if user.identityAccessState != .unknown {
                isIdentityVerificationForcedByServer = false
            }
            // Keep a successful completion trusted until `/me` confirms the same
            // verified status. A lagging unverified read must not make the user
            // repeat MyID; an actual protected-route 403 invalidates it instead.
            if user.identityAccessState == .verified {
                hasTrustedMyIDCompletion = false
            }
            lastMeRefreshAt = Date()
            if !shouldRefetchMeAfterCurrentRequest {
                resolveActionAwaitingIdentityState()
            }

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
            if !shouldRefetchMeAfterCurrentRequest {
                // A failed or slow re-check must not eat the tap that triggered
                // it. `currentUser` is untouched by this catch, so the previous
                // decision is still readable — resolve against it exactly as a
                // successful fetch would. Previously this nil'd the pending
                // action with no sheet, no error and no spinner, and the guard
                // in `awaitFreshIdentityResolution` then swallowed every further
                // tap until the request finally timed out.
                resolveActionAwaitingIdentityState()
            }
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
            serverEnums = nil
            return
        }

        do {
            let response: AppEnumsResponse = try await apiClient.request(.enums)
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            serverEnums = response
            capabilities = response.resolvedCapabilities
            // Contract rule 1: `/enums` is the source of truth for the currency list.
            // Every picker is an @AppStorage over this key, so persisting it here is the
            // whole wiring — without it they stayed on the two-code bootstrap seed and
            // 73 of the 75 supported currencies were unreachable. Guarded because an
            // empty list would leave the user with no currency at all.
            let serverCurrencyCodes = response.currencyCodes
            if !serverCurrencyCodes.isEmpty {
                defaults.set(
                    serverCurrencyCodes.joined(separator: ","),
                    forKey: AppPreferenceKey.supportedCurrencyCodes
                )
            }
        } catch {
            guard isCurrentSession(revision: requestRevision, identity: requestSession) else { return }
            capabilities = .unavailable
            serverEnums = nil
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

    nonisolated static func normalizedOnboardingResumeStep(_ step: Int) -> Int {
        switch step {
        case 4:
            // A MyID SDK session cannot survive process death; restart at its
            // details screen instead of presenting an unusable camera step.
            return 3
        case 3, 5, 6:
            return step
        default:
            return 3
        }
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
