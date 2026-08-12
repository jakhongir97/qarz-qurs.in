
import Foundation
import Swift
import Combine

protocol PushNotificationControlling: AnyObject {
    func handleSessionActivated()
    func handleSessionWillEnd(unregisterFromBackend: Bool) async
    func syncCurrentUserId(_ userId: Int?)
    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void)
    /// §10's scope-less channel (receipt pushes → the Activity tab). Defaulted
    /// to a no-op so the test fakes stay four members.
    @MainActor
    func setOpenedActivityHandler(_ handler: @escaping (ActivityPushDestination) -> Void)
}

extension PushNotificationControlling {
    @MainActor
    func setOpenedActivityHandler(_ handler: @escaping (ActivityPushDestination) -> Void) {}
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
    /// The account is suspended, blocked or deleted. Profile must not offer the
    /// Verify row here: MyID completes and changes nothing, because the gate is
    /// reading `status`, not identification (`IdentitySessionAccess.php:16-29`).
    case restricted
}

/// The one read/write split every surface derives from (`AppState.identityTier`).
/// `.readOnly` = a phone-only session: every read renders, every write raises
/// the MyID sheet at the tap. `.full` = MyID verified. Account restriction is
/// deliberately NOT a case here — see `identityTier`.
enum IdentityTier: Equatable {
    case full
    case readOnly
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
    /// §10: a receipt push's destination — the Activity tab. Its own channel,
    /// never `pendingChatNavigation`: MainTabView selects the Chat tab whenever
    /// that one is non-nil.
    @Published private(set) var pendingActivityNavigation: PendingActivityNavigation?
    @Published private(set) var activePushRoutingContext: ScopeContext?
    @Published var identityVerificationRequest: IdentityVerificationRequest?
    @Published private(set) var hasTrustedMyIDCompletion = false
    /// True while an identity-gated tap is parked waiting on a `/me` re-check.
    /// The gate at `awaitFreshIdentityResolution` drops every further tap until
    /// the parked one resolves, so the surfaces that raise those taps — the
    /// Profile Verify row and the chat action bars — need to be able to show
    /// that something is in flight rather than appearing simply dead.
    @Published private(set) var isResolvingIdentity = false
    /// Set by an `identity.verification_required` 403 from the backend's
    /// `identity.verified` middleware.
    @Published private(set) var isIdentityVerificationForcedByServer = false
    /// True when the `/me` that was meant to decide an identity-gated tap failed
    /// and left no cached answer behind. The tap is not fired blind in that state
    /// (see `resolveActionAwaitingIdentityState`), so the surfaces that raised it
    /// need to be able to offer a retry rather than appear dead. Cleared by the
    /// next `/me` that lands.
    @Published private(set) var identityCheckFailed = false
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
    /// The account the stored token belongs to, remembered across launches.
    ///
    /// Every per-user store on this device is scoped by a user id — the private
    /// notebook (§4) and the offline snapshots (§7) both refuse to load without
    /// one — and the only id in reach used to be `currentUser?.id`, which a cold
    /// launch does not have until `/me` answers. Offline it never answers, so the
    /// user's own notebook read as empty for the whole session: the one feature a
    /// phone-only account has, invisible exactly when the network is.
    ///
    /// Written beside every session state that names a user and removed with the
    /// session, so it can only ever name this token's account. Deliberately the
    /// same key `PushNotificationManager.syncCurrentUserId` writes — one id, one
    /// meaning, whichever half of the app happens to record it first.
    private static let sessionUserIdKey = "session_user_id"
    private static let adoptedCashPaymentRequestsKeyPrefix = "adopted_cash_payment_requests_v1_"
    private let contactsSyncSkippedKey = "contacts_sync_skipped"
    private let contactsSyncRemindAtKey = "contacts_sync_remind_at"
    private let meRefreshThrottleSeconds: TimeInterval = 6
    private var isFetchingMe = false
    private var shouldRefetchMeAfterCurrentRequest = false
    private var lastMeRefreshAt: Date?
    /// The last id `applySessionState` saw, seeded from disk at launch — see
    /// `sessionUserIdKey`. Not `@Published`: it only ever changes alongside
    /// `currentUser`, which is.
    private(set) var lastKnownUserId: Int?
    private var activatedPushUserId: Int?
    private var activatedPushToken: String?
    /// One `GET /me/blocks` per verified session, not one per `/me`. `/me` re-runs on
    /// a 6-second throttle and on every foreground; the blocked list changes only
    /// when this user blocks or unblocks, and `ModerationStore` refreshes itself on
    /// both of those.
    private var moderationBlocksRefreshedForUserId: Int?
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
        self.lastKnownUserId = initialSessionState.isLoggedIn
            ? defaults.object(forKey: Self.sessionUserIdKey) as? Int
            : nil
        refreshContactsSyncReminder()
        pushManager.setOpenedNotificationHandler { [weak self] route in
            self?.requestNavigation(to: route)
        }
        pushManager.setOpenedActivityHandler { [weak self] _ in
            self?.requestActivityNavigation()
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

    /// The id every per-user store on this device is scoped by. `/me` is the
    /// better answer once it has landed; the remembered one is what keeps the
    /// private notebook and the offline snapshots readable on a launch where it
    /// has not — which offline is every launch. See `sessionUserIdKey`.
    var sessionUserId: Int? {
        currentUser?.id ?? lastKnownUserId
    }

    var identityAccessState: IdentityAccessState {
        guard sessionState.isLoggedIn else { return .unknown }
        // Outranks both signals below, and deliberately so. A suspended account
        // earns a 403 from every gated route, which sets the forced flag; MyID is
        // then offered, succeeds, and sets the trusted-completion flag — which used
        // to report `.verified` and send the app straight back into the next 403.
        // Neither flag knows anything about `status`, and `status` is what the gate
        // actually reads, so it is answered first.
        if accountRestriction != nil {
            return .accountRestricted
        }
        if isIdentityVerificationForcedByServer {
            return .required
        }
        if hasTrustedMyIDCompletion {
            return .verified
        }
        return currentUser?.identityAccessState ?? .unknown
    }

    /// Non-nil while `/me` says this account is not ACTIVE. Terminal for the client:
    /// nothing in the app can lift it, so the surfaces that would otherwise open MyID
    /// state the suspension and point at support instead.
    var accountRestriction: UserStatus? {
        guard sessionState.isLoggedIn else { return nil }
        return currentUser?.accountRestriction
    }

    var isAccountRestricted: Bool {
        accountRestriction != nil
    }

    var isIdentityVerified: Bool {
        identityAccessState == .verified
    }

    /// The MyID gate mirrors the backend's `identity.verified` route boundary.
    var requiresIdentityVerification: Bool {
        identityAccessState == .required
    }

    /// The read/write split, derived in ONE place so surfaces cannot drift.
    ///
    /// Since the read-tier ungate (wepay `origin/dev` ≥ `f7f1a1e`, iOS spec
    /// §2.2) every read except `/users` search and `/contacts*` answers a
    /// phone-only token, so a `.readOnly` session renders everything — balances,
    /// chats, history, agreements, activity. What stays behind MyID is WRITING:
    /// create/accept/pay/forgive and the two anti-enumeration reads. Write
    /// surfaces keep funnelling through `performAfterIdentityVerification`
    /// (sheet at the tap) plus the reactive 403 handler (belt and braces).
    ///
    /// `.unknown` maps to `.readOnly` deliberately: a cold launch renders
    /// content immediately instead of a spinner wall, and the screens' own
    /// loading states carry the wait. Account restriction is NOT a tier — a
    /// suspended account keeps its full-surface wall, checked separately,
    /// because no amount of verifying lifts it.
    var identityTier: IdentityTier {
        identityAccessState == .verified ? .full : .readOnly
    }

    /// Profile is intentionally stricter than route access. A status-only user
    /// snapshot cannot earn the badge; either rich `/me` proof or this token's
    /// successful MyID-completion response is required.
    var identityProfileState: IdentityProfileState {
        // Same precedence as the access gate: a restricted account must not be
        // shown a Verify row, because completing MyID from it changes nothing.
        if accountRestriction != nil {
            return .restricted
        }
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
        case .accountRestricted:
            return .restricted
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
        identityCheckFailed = false
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
        activateSessionServices(for: user, token: token)
        // Only when the ACCOUNT changes. Deferred (in-app) MyID re-enters this
        // method with the SAME user to swap in the rotated token, and an
        // unconditional purge there wiped the signed-in user's own archived and
        // muted chats, notebook and snapshots. `applySessionState` has always
        // made this distinction (`userId != previousUserId`); this did not.
        // Must stay ABOVE `applySessionState`, which is what advances
        // `currentUser` — the comparison needs the OUTGOING id.
        if currentUser?.id != user.id {
            resetSessionScopedCaches()
        }
        applySessionState(.authenticated(user: user))
        lastMeRefreshAt = Date()
        defaults.set(true, forKey: Self.onboardingCompleteKey)
        clearOnboardingProgress()
        // A push tapped while signed out captured a route that then deep-linked
        // the NEXT account into the previous account's conversation, which errors.
        // `beginOnboardingSession` has always cleared these; `login` did not.
        pendingChatNavigation = nil
        pendingActivityNavigation = nil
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
        identityCheckFailed = false
        isAcceptingLegalDocuments = false
        legalAcceptanceError = nil
        activateSessionServices(for: user, token: token)
        resetSessionScopedCaches()
        applySessionState(.onboarding(resumeStep: normalizedStep, user: user))
        lastMeRefreshAt = Date()
        defaults.set(false, forKey: Self.onboardingCompleteKey)
        defaults.set(normalizedStep, forKey: Self.onboardingStepKey)
        pendingChatNavigation = nil
        pendingActivityNavigation = nil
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
        case .accountRestricted:
            // Running it would 403, and the 403 handler would answer with MyID —
            // which this account can pass without gaining anything. The surfaces
            // read `accountRestriction` and say so instead.
            break
        }
    }

    /// Dismisses the "could not check" alert. Separate from the internal resets so
    /// the only writer outside this type is the alert itself.
    func clearIdentityCheckFailure() {
        identityCheckFailed = false
    }

    func requestIdentityVerification() {
        // Nothing to verify: the refusal is the account status, and a fresh `/me`
        // cannot change it. Opening MyID from here is the loop itself.
        guard accountRestriction == nil else { return }
        // Profile's Verify row can be rendered from a cached `/me`. Recheck the
        // server even when that cache says required so an already-verified user
        // never starts MyID again.
        awaitFreshIdentityResolution {}
    }

    func handleServerIdentityVerificationRequired() {
        guard sessionState.isLoggedIn else { return }
        // A suspended account 403s on every gated route, and answering each one
        // with MyID is what makes the loop unbreakable — the SDK run succeeds, the
        // token is even re-minted (`CompleteMyIdVerificationAction.php:316-322`),
        // and the next call 403s identically. Re-read `/me` (the status is the only
        // thing that can end this) and say nothing about identity.
        if accountRestriction != nil {
            actionAwaitingIdentityResolution = nil
            actionAfterIdentityVerification = nil
            identityVerificationRequest = nil
            fetchMe(force: true)
            return
        }
        // A 403 from a current authenticated request outranks cached completion
        // trust and any stale verified `/me` snapshot.
        hasTrustedMyIDCompletion = false
        isIdentityVerificationForcedByServer = true
        let pendingAction = actionAwaitingIdentityResolution
        actionAwaitingIdentityResolution = nil

        if case .onboarding = sessionState {
            actionAfterIdentityVerification = nil
            identityVerificationRequest = nil
            markOnboardingStep(3)
            fetchMe(force: true)
            return
        }

        // Only a 403 that a user action is waiting on may raise the sheet.
        //
        // A background read's 403 is a GATE, not a request: nobody asked for
        // anything, so answering it with a full-screen passport form is the app
        // demanding identity documents unprompted — the exact shape of
        // guideline 5.1.1(v), and on the deployed backend (where `/me/balances`,
        // `/pairs` and `/groups` all still sit inside `identity.verified`) it
        // fired on the first Home load after sign-in and again on every refresh,
        // so declining it never stuck. `isIdentityVerificationForcedByServer` is
        // still set above, so the standing `IdentityReadOnlyBanner` explains the
        // tier — quietly, once, and without taking the screen.
        if let pendingAction {
            presentIdentityVerificationRequest(pendingAction)
        }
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
        // The moment `/me/blocks` stops answering 403. Waiting for the next `/me`
        // would leave the first verified frames rendering against nothing but the
        // persisted set — right when a returning user on a new device has none.
        refreshModerationBlocksIfVerified()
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

    private func resolveActionAwaitingIdentityState(afterFailedRefresh: Bool = false) {
        guard let action = actionAwaitingIdentityResolution else { return }
        actionAwaitingIdentityResolution = nil
        switch identityAccessState {
        case .verified:
            action()
        case .required:
            presentIdentityVerificationRequest(action)
        case .accountRestricted:
            // Terminal, and not about identity — see `performAfterIdentityVerification`.
            break
        case .unknown:
            // No cached decision to fall back on (no `currentUser` at all, e.g.
            // a cold launch whose `/me` failed). Dropping the tap here is what
            // made Verify, Pay and Create silently do nothing, so it runs —
            // unless the `/me` that was supposed to decide is the thing that
            // failed.
            //
            // In that case firing is the worse half of the trade: `EnsureIdentityVerified`
            // (`EnsureIdentityVerified.php:26-32`) answers a mutating call with a 403,
            // and `handleServerIdentityVerificationRequired` clears the parked intent
            // before the action runs — so completing MyID does not resume what the user
            // asked for, and the write is lost anyway. The `.unknown` surfaces already
            // carry a retry (`ChatsView.swift:78-93`), and this flag lets the rest say
            // the check failed rather than sit on a spinner. Tapping again re-runs
            // `awaitFreshIdentityResolution`, which is the retry.
            if afterFailedRefresh {
                identityCheckFailed = true
            } else {
                // The backend remains authoritative: if this optimistic action
                // crosses an identity boundary, its 403 opens the verification flow.
                action()
            }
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
            // The 2xx made the local `legal` block stale by definition, so the
            // gate clears on the server's word, not the refetch's. Without
            // this, a failed `/me` right here left `acceptance_required` true
            // and the full-window gate standing over an agreement the server
            // had already recorded — with no error, because the POST succeeded.
            // `fetchMeNow` remains authoritative when it lands.
            if let user = currentUser {
                updateSessionUser(user.withLegalAcceptanceSatisfied())
            }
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
        // Read BEFORE the round trip. `currentUser` is state another task can null
        // out — a concurrent 401 posts `.apiSessionExpired`, which clears the whole
        // session — and read after the await it was a silent no-op at every level
        // below (`purgeLocalNotebook` → `LocalLedgerNotebook.purge` both `guard let
        // userId else { return }`), leaving a file of counterparty names, phone
        // numbers and amounts on a device whose owner was told it was deleted.
        // `sessionUserId` also answers on a launch where `/me` never landed.
        let deletedUserId = sessionUserId
        do {
            try await apiClient.requestVoid(.deleteAccount, method: "DELETE")
            // The private notebook is the one store that deliberately outlives a
            // logout, because no server holds a copy of its rows. Deletion is
            // the moment the user has actually asked for them to be gone — and
            // it has to happen here, while the session can still name the file
            // to remove.
            await LedgerStore.shared.purgeLocalNotebook(userId: deletedUserId)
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

    /// The scope-less sibling: same signed-out refusal, same consume-by-id.
    func requestActivityNavigation() {
        guard sessionState.isLoggedIn else { return }
        pendingActivityNavigation = PendingActivityNavigation()
    }

    func consumePendingActivityNavigation(id: UUID) {
        guard pendingActivityNavigation?.id == id else { return }
        pendingActivityNavigation = nil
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

    /// Fetches the cash-confirmation inbox and projects its receiver-side action
    /// count for Home's "Needs action" section and the Activity tab badge.
    ///
    /// This used to count `adoptedCashPaymentRequests` alone — a set seeded by
    /// **this session's own `POST /pay` responses**, i.e. by requests the user
    /// *sent*. A receiver has never sent one, so on a fresh launch or a new
    /// install the count was 0 no matter how much cash was waiting on them, and
    /// it stayed 0 until they happened to open Activity, the one screen that
    /// actually called the route. Only the receiver confirming writes the ledger
    /// (§10.4), so the whole two-phase settlement stalled on a person who was
    /// never told. §5.1 lists `GET /me/cash-payment-requests` among Home's five
    /// calls for exactly this reason.
    ///
    /// One page is enough for a count: the route is newest-first and the badge
    /// is an "attention needed" signal, not a total. Activity still walks every
    /// page for the list itself.
    private func refreshPendingCashPaymentRequestCountNow() async {
        guard sessionState.isLoggedIn, capabilities.cashPaymentRecoveryEnabled else {
            pendingCashPaymentRequestCount = 0
            return
        }

        // The local projection first, so the badge is right on the frame the
        // screen appears rather than a network round trip later — and so a
        // failed fetch below leaves the last known truth standing instead of
        // blanking a real action item.
        pendingCashPaymentRequestCount = locallyKnownPendingCashPaymentRequests.count

        // `/me/cash-payment-requests` is a read, served to phone-only tokens
        // since the read-tier ungate (spec §2.2) — only a suspended account
        // skips the fetch. Against a pre-deploy server the 403 is handled like
        // any other failure: the locally-known count above stays standing.
        guard identityAccessState != .accountRestricted else { return }

        do {
            let payload: FlexibleListPayload<CashPaymentRequest> = try await apiClient.request(
                .meCashPaymentRequests(page: 1, perPage: 100)
            )
            // Merged rather than replacing: this is one capped page, and the
            // adopted set also holds the payer's own outgoing GROUP requests,
            // which `POST /pay` is the sole source of. Replacing would drop any
            // of those that fell past the page.
            //
            // The cost of merging is that a row resolved on another device stays
            // until its status turns terminal, since the inbox lists only PENDING
            // rows and a resolved one simply stops appearing. Activity walks
            // every page and re-reads statuses, so it corrects that; this is a
            // badge, and over-reporting one waiting confirmation is the safer
            // side of that trade.
            mergeCashPaymentRequests(payload.items)
            pendingCashPaymentRequestCount = locallyKnownPendingCashPaymentRequests.count
        } catch {
            // Deliberately silent. This is a badge refresh behind a screen that
            // already reports its own load failures; surfacing a second error
            // here would blame Home for a count nobody asked for.
        }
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
        mergeCashPaymentRequests(requests)
        refreshPendingCashPaymentRequestCount()
    }

    /// The merge alone, without the count refresh that follows it.
    ///
    /// Split out because the refresh now *fetches* the inbox and adopts what it
    /// finds: routing that back through `adoptCashPaymentRequests` would
    /// re-enter the refresh, which would fetch again, for ever.
    private func mergeCashPaymentRequests(_ requests: [CashPaymentRequest]) {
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

    /// Drops rows a persisted blob must never keep asserting: anything that has
    /// already reached a terminal status, and anything the server has actually
    /// dated as expired.
    ///
    /// There used to be a 24-hour client-side window here as well, and it was
    /// wrong in the one direction that costs money. `expires_at` is created
    /// nullable and **nothing ever writes it** — `ExecutePayCoreAction.php:297-309`
    /// omits it and no scheduler sweeps it — so the fallback branch always
    /// decided, and any pending request older than a day was dropped. A PENDING
    /// row is actionable indefinitely and keeps its obligation reserved
    /// (`PreviewPayCoreAction.php:322-328`), so dropping it took the receiver's
    /// only confirm path and the payer's only cancel button off the screen while
    /// the money stayed reserved server-side.
    ///
    /// The `expiresAt` check stays: if the column is ever populated, honouring it
    /// is correct. Guessing in its absence is not.
    nonisolated static func prunedCashPaymentRequests(
        _ requests: [CashPaymentRequest],
        now: Date
    ) -> [CashPaymentRequest] {
        requests.filter { request in
            guard request.status == .pending else { return false }
            guard let expiresAt = DateParser.parse(request.expiresAt) else { return true }
            return now < expiresAt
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
            // Remembered before anything else reads it: the next launch scopes the
            // notebook and the snapshots by this id whether or not `/me` answers.
            lastKnownUserId = userId
            defaults.set(userId, forKey: Self.sessionUserIdKey)
            restoreAdoptedCashPaymentRequests(for: userId)
            // Blocked ids come back from disk here rather than after the first
            // `GET /me/blocks`, so the very first frame this account renders is
            // already masked. Waiting on the network would show one frame of
            // exactly the content the user blocked.
            ModerationStore.shared.activate(userId: userId)
            // A different account has a different blocked list, so the once-per-
            // session latch below has to travel with the id, not with the launch.
            moderationBlocksRefreshedForUserId = nil
        }
    }

    private func clearLocalSessionState() {
        sessionRevision &+= 1
        // Before the user id goes away, so the blob is not orphaned under it.
        if let userId = currentUser?.id {
            defaults.removeObject(forKey: cashPaymentRequestsKey(for: userId))
        }
        // The remembered scope id names the account whose token is being cleared,
        // so it ends with the session — nothing in the next one may be scoped by it.
        defaults.removeObject(forKey: Self.sessionUserIdKey)
        lastKnownUserId = nil
        // The persisted pay idempotency keys are not namespaced by user, so this
        // purge is what keeps a second account from ever replaying the first
        // account's execute. See `ExecuteIdempotencyStore`.
        ExecuteIdempotencyStore.shared.clearAll()
        // Its documented twin, for the same reason: the cash-loan keys are keyed
        // by intent, not by user, and a key that survives into the next account
        // replays the previous account's command — or 409s their first one.
        //
        // The notebook migration is the one intent that already carries the user
        // id in its key (`LedgerStore.migrateLocalEntries`), and the server scopes
        // idempotency per (user_id, key), so keeping it cannot replay into
        // anyone else. Dropping it can lose a row twice over: there is no
        // server-side `client_ref` dedupe on `POST /me/ledger-entries`, so if a
        // 201 is lost and the user signs out before the retry, the next launch
        // mints a fresh key and writes the entry a second time.
        CashLoanIdempotencyStore.shared.clearAll(keepingPrefix: "ledger-migrate|")
        // The mirror of `applySessionState`'s `activate(userId:)`. Without it the
        // next account decodes its very first response against the previous
        // account's blocked set — `BlockedContentMasking.Registry` is a process-wide
        // singleton read off the main actor, so nothing else would clear it.
        // The persisted per-user set stays on disk on purpose; `reset()` only drops
        // the live one.
        ModerationStore.shared.reset()
        moderationBlocksRefreshedForUserId = nil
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
        pendingActivityNavigation = nil
        activePushRoutingContext = nil
        identityVerificationRequest = nil
        actionAfterIdentityVerification = nil
        actionAwaitingIdentityResolution = nil
        hasTrustedMyIDCompletion = false
        isIdentityVerificationForcedByServer = false
        identityCheckFailed = false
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
        // The notebook is one user's private data; it must not survive into
        // the next session (§4).
        LedgerStore.shared.reset()
        CashReceiptsStore.shared.reset()
        DebtRemindCenter.shared.reset()
        DebtVoidCenter.shared.reset()
        // Same rule, on disk: the offline snapshots (§7) go with the session
        // that earned them. Detached like the snapshot repositories' own
        // purges — the stores are actors and this path is synchronous.
        Task { await DiskSnapshotStore.shared.purgeAll() }
        // The balances repository is a process-wide actor holding the previous
        // user's id, cached pages and in-flight tasks. Left set across a switch,
        // the NEXT account's bytes were written into the previous user's
        // snapshot directory — and that user's file restored as the new
        // session's "last known state" — until the new Home called
        // `attachSession`.
        Task { await MeBalancesRepository.shared.detachSession() }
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

    /// Push registration no longer waits for a finished signup. `POST
    /// /me/devices/register` came off `identity.verified` (`routes/api.php:148-159`,
    /// handoff §2.6), so an onboarding session registers its device like any other —
    /// and `PushNotificationManager` can no longer raise the OS alert from here at
    /// all: its `.notDetermined` arm requires an explicit rationale answer, which is
    /// what `RootView`'s primer supplies. What used to gate this call was that alert,
    /// not the request.
    private func activateSessionServices(
        for user: User,
        token explicitToken: String? = nil
    ) {
        pushManager.syncCurrentUserId(user.id)
        startRealtime(for: user, token: explicitToken)

        let resolvedToken = (explicitToken ?? tokenStore.getToken())?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let token = resolvedToken, !token.isEmpty else {
            return
        }

        guard activatedPushUserId != user.id || activatedPushToken != token else {
            return
        }

        activatedPushUserId = user.id
        activatedPushToken = token
        pushManager.handleSessionActivated()
    }

    /// Pulls the blocked list once per session, for ANY live session.
    ///
    /// `GET /me/blocks` moved out of `identity.verified` onto plain
    /// `auth:sanctum` (wepay `94a45d0` — the 1.2 safety controls are
    /// deliberately the least gated routes in the API), so a phone-only session
    /// reads its own list now. Waiting for MyID here had a real cost: a
    /// phone-only user who blocked someone from a push surface and reinstalled
    /// would never get their server-held blocks restored, and text the server
    /// still hides for them would read as missing rather than blocked.
    private func refreshModerationBlocksIfVerified() {
        guard let userId = currentUser?.id else { return }
        guard moderationBlocksRefreshedForUserId != userId else { return }
        moderationBlocksRefreshedForUserId = userId
        Task { await ModerationStore.shared.refreshBlocks() }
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
            if case let .onboarding(resumeStep, _) = sessionState,
               resumeStep > 4,
               user.identityAccessState == .required,
               !hasTrustedMyIDCompletion {
                // ponytail: Build 46 could persist post-MyID steps for a phone-only
                // token. Remove this migration after those installs have aged out.
                markOnboardingStep(3)
                updateSessionUser(user)
            } else if case let .onboarding(resumeStep, _) = sessionState,
                      resumeStep < 5,
                      user.hasStrongMyIDProof {
                // Only a resume that has NOT passed MyID yet may be promoted. The
                // step bound here is what `verifyOTP` sets (3), where a returning
                // already-verified user must land in the app rather than be sent
                // back through a signup they finished long ago.
                //
                // Steps 5 (display name) and 6 (contacts sync) come AFTER MyID, and
                // `completeMyID` reaches this line with `resumeStep: 5` and a `/me`
                // carrying full MyID proof — so the unqualified check promoted every
                // real signup to `.authenticated` mid-flow. `shouldShowMainTabs` is
                // `isOnboardingComplete`, so MainTabView replaced the signup while
                // `completeMyID` was still running and both steps silently never
                // rendered: the MyID passport legal name shipped to every
                // counterparty as the display name without the user being offered a
                // choice, and `contacts_sync_skipped` was never written, so the
                // reminder banner could never appear either.
                applySessionState(.authenticated(user: user))
                defaults.set(true, forKey: Self.onboardingCompleteKey)
                clearOnboardingProgress()
            } else {
                updateSessionUser(user)
            }
            identityCheckFailed = false
            if user.identityAccessState != .unknown {
                isIdentityVerificationForcedByServer = false
            }
            // Keep a successful completion trusted until `/me` confirms the same
            // verified status. A lagging unverified read must not make the user
            // repeat MyID; an actual protected-route 403 invalidates it instead.
            //
            // A restricted account is the exception, and the reason this branch had
            // to grow one: its `/me` can never say verified, so the trust stood
            // forever and reported `.verified` for an account every gated route
            // refuses. The completion did happen — it simply bought nothing.
            if user.identityAccessState == .verified
                || user.identityAccessState == .accountRestricted {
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
            refreshModerationBlocksIfVerified()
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
                //
                // The one state with no previous decision to read is `.unknown`,
                // and the flag says the failure is why — see the `.unknown` branch.
                resolveActionAwaitingIdentityState(afterFailedRefresh: true)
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

/// §10's scope-less navigation request: "land on the Activity tab". No payload
/// beyond identity — arriving IS the destination (the receipts inbox sits at
/// the top of that tab).
struct PendingActivityNavigation: Equatable, Identifiable {
    let id = UUID()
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
