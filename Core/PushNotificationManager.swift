import Foundation
import UIKit
import UserNotifications

final class PushNotificationManager: NSObject, ObservableObject {
    static let shared = PushNotificationManager()

    private enum RouteProcessingChannel {
        case opened
        case refresh
    }

    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined
    /// False until the system has actually been asked. `authorizationStatus` starts at
    /// `.notDetermined` because it has to start somewhere, and a UI that treats that
    /// initial value as an answer flashes the permission rationale at people who
    /// granted the permission months ago.
    @Published private(set) var hasResolvedAuthorizationStatus = false
    /// Whether the app has already put the reason for notifications on screen and
    /// been given an answer. Persisted, because the thing it guards — the OS alert —
    /// is itself once per install; re-offering the rationale on every launch after a
    /// "Not now" would be the nag the rationale exists to avoid.
    @Published private(set) var hasAnsweredPushRationale: Bool

    private let tokenStore: SessionTokenStore
    private let apiClient: APIClient
    private let defaults: UserDefaults
    private let appEnvironment: String
    private var openedNotificationHandler: ((PushNotificationRoute) -> Void)?
    private var pendingOpenedRoute: PushNotificationRoute?
    private var openedActivityHandler: ((ActivityPushDestination) -> Void)?
    private var pendingOpenedActivityDestination: ActivityPushDestination?
    /// Per-channel dual-delivery dedupe for the scope-less destinations, the
    /// same 2-second window the scoped routes get.
    private var activityFingerprints: [RouteProcessingChannel: [String: Date]] = [:]
    private let pushPreferenceKey = "pref_push_notifications"
    private let deviceTokenKey = "apns_device_token"
    private let syncedTokenKey = "apns_synced_device_token"
    private let syncedEnvironmentKey = "apns_synced_environment"
    private let currentUserIdKey = "session_user_id"
    /// `static` so the stored flag above can be seeded before `super.init()`.
    private static let pushRationaleAnsweredKey = "push_rationale_answered"
    private let routeDeduplicationWindow: TimeInterval = 2
    private let tokenSyncLock = NSLock()
    private var inFlightTokenSyncKey: String?
    @MainActor private var recentOpenedRouteFingerprints: [String: Date] = [:]
    @MainActor private var recentRefreshRouteFingerprints: [String: Date] = [:]

    init(
        tokenStore: SessionTokenStore = TokenManager.shared,
        apiClient: APIClient = .shared,
        defaults: UserDefaults = .standard,
        appEnvironment: String? = nil,
        bundle: Bundle = .main
    ) {
        self.tokenStore = tokenStore
        self.apiClient = apiClient
        self.defaults = defaults
        self.appEnvironment = Self.resolveAppEnvironment(
            appEnvironment,
            bundle: bundle
        )
        self.hasAnsweredPushRationale = defaults.bool(forKey: Self.pushRationaleAnsweredKey)
        super.init()
        if defaults.object(forKey: pushPreferenceKey) == nil {
            defaults.set(true, forKey: pushPreferenceKey)
        }
    }

    var isPushPreferenceEnabled: Bool {
        defaults.object(forKey: pushPreferenceKey) as? Bool ?? true
    }

    /// Whether `/me` has answered successfully since this process started. Not
    /// persisted on purpose — it is a statement about this launch, and a stale
    /// `true` restored from disk would be exactly the wrong answer.
    private var hasValidatedSessionThisLaunch = false

    /// The one gate the device-token calls need: a token the server has just
    /// accepted, whoever is holding it.
    ///
    /// It used to be a *finished signup*, because `POST /me/devices/register` sat
    /// behind `identity.verified` and 403'd a session MyID had not minted. Both
    /// device routes are now plain `auth:sanctum` (`routes/api.php:148-159`,
    /// handoff §0.0 ask 6 and §2.6) — in the backend's words, "a device token is
    /// not a money fact, and nothing downstream of it reads identity" — so the
    /// token goes up the moment `verify-otp` returns one, and push no longer has
    /// to wait behind MyID to exist at all.
    ///
    /// `tokenStore.isLoggedIn` (`Core/TokenManager.swift:54-56`) is only
    /// `getToken() != nil`, and the Keychain still holds whatever the last run left
    /// — which is what 401'd beside the `/me` that was already tearing the session
    /// down — so it is paired with the launch latch above rather than trusted alone.
    private var hasLiveSession: Bool {
        tokenStore.isLoggedIn && hasValidatedSessionThisLaunch
    }

    /// True while iOS has no answer on file and the app has not yet explained what
    /// it would be asking for. The one condition the rationale is presented on.
    ///
    /// iOS raises its notification alert exactly once per install, so the alert must
    /// never be the first the user hears of it. Everything else about push is
    /// recoverable; this is not.
    var needsPushPermissionRationale: Bool {
        hasResolvedAuthorizationStatus
            && authorizationStatus == .notDetermined
            && !hasAnsweredPushRationale
            && isPushPreferenceEnabled
    }

    /// Called with a real id the moment `/me` comes back, and with nil whenever the
    /// session ends. That makes it the only signal in reach here that the stored
    /// token is not merely present but *accepted*, which is a different thing: a
    /// token from a previous install-life sits in the Keychain looking exactly like
    /// a live one until the server rejects it.
    ///
    /// Passing an id therefore also releases the device-token POST that `configure()`
    /// deliberately holds back at launch — for a phone-only session too, now that
    /// the device routes no longer sit behind `identity.verified`. Nothing here can
    /// raise the OS alert: `enablePushFlow` only registers a permission that has
    /// already been granted (see its `.notDetermined` arm).
    func syncCurrentUserId(_ userId: Int?) {
        if let userId {
            defaults.set(userId, forKey: currentUserIdKey)
            let wasWaiting = !hasValidatedSessionThisLaunch
            hasValidatedSessionThisLaunch = true
            guard wasWaiting, isPushPreferenceEnabled else { return }
            Task { await enablePushFlow(userInitiated: false) }
        } else {
            defaults.removeObject(forKey: currentUserIdKey)
            hasValidatedSessionThisLaunch = false
        }
    }

    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void) {
        openedNotificationHandler = handler

        if let pendingOpenedRoute {
            self.pendingOpenedRoute = nil
            handler(pendingOpenedRoute)
        }
    }

    @MainActor
    func handleOpenedNotification(userInfo: [AnyHashable: Any]) {
        guard let route = resolveProcessableRoute(
            fromUserInfo: userInfo,
            channel: .opened
        ) else {
            // No pair and no group: §5's receipt events are account-wide, and
            // §0.0.17's due-date reminders name a record but no scope. Both
            // land on the Activity tab, through their own channel — never
            // through pendingChatNavigation, whose observer yanks to Chats.
            if let destination = resolveProcessableActivityDestination(
                fromUserInfo: userInfo,
                channel: .opened
            ) {
                deliverOpenedActivityDestination(destination)
            }
            return
        }

        // A receipt push names a scope like every other server push
        // (`BuildScopePushMessageAction.php:58-63` writes one unconditionally),
        // so the scope-less arm above never sees one — but the confirm/dispute
        // pair the push asks for exists ONLY in
        // `ReceiptSections.ActivityReceiptsSection`, on the Activity tab. The
        // thread the scope names carries no such control, so a receipt tap is
        // routed by event type rather than by scope.
        if let eventType = route.eventType,
           ActivityPushDestination.receiptEventTypes.contains(eventType) {
            deliverOpenedActivityDestination(
                ActivityPushDestination(
                    kind: .receipt,
                    eventType: eventType,
                    occurredAt: route.occurredAt
                )
            )
            return
        }

        if let openedNotificationHandler {
            openedNotificationHandler(route)
        } else {
            pendingOpenedRoute = route
        }
    }

    @MainActor
    func setOpenedActivityHandler(_ handler: @escaping (ActivityPushDestination) -> Void) {
        openedActivityHandler = handler

        if let pendingOpenedActivityDestination {
            self.pendingOpenedActivityDestination = nil
            handler(pendingOpenedActivityDestination)
        }
    }

    @MainActor
    private func deliverOpenedActivityDestination(_ destination: ActivityPushDestination) {
        if let openedActivityHandler {
            openedActivityHandler(destination)
        } else {
            pendingOpenedActivityDestination = destination
        }
    }

    /// A push is a refresh trigger and nothing more; `aps.alert` is presented exactly as
    /// the server wrote it.
    ///
    /// This used to suppress the server banner and schedule a local copy built from
    /// `data.payload` — which is where `ConfirmCashPaymentRequestAction.php:127-132` puts
    /// the confirmed `amount` and `currency_code`. `BuildScopePushMessageAction.php:32-52`
    /// has no arm for `cash_payment.confirmed`, so the server body is the contentless
    /// `default` ("There is a new update in your account.", `:51`) — and the local copy
    /// rendered the very sum that default exists to withhold, then left it in Notification
    /// Center. Money never reaches a lock screen: localized push copy has to come from a
    /// Notification Service Extension keyed on `data.type` alone, never from `payload`
    /// values.
    ///
    /// `ApnsPushGateway.php:65-72` sets `content-available: 1` on alert pushes, so a
    /// foregrounded app is handed the same event here *and* in `didReceiveRemoteNotification`
    /// with byte-identical `data` (one `$at` per event, `BroadcastScopeUpdateAction.php:48`).
    /// Only the refresh post is deduplicated — the presentation options are returned either
    /// way. Delivery order is unspecified, and losing that race used to mean no banner, no
    /// sound and no Notification Center entry at all.
    @MainActor
    func handleForegroundNotification(userInfo: [AnyHashable: Any]) -> UNNotificationPresentationOptions {
        guard let route = ScopeContextResolver.resolvePushRoute(fromUserInfo: userInfo) else {
            if let destination = resolveProcessableActivityDestination(
                fromUserInfo: userInfo,
                channel: .refresh
            ) {
                postRefresh(for: destination)
            }
            // A payload whose scope we cannot resolve is still a server alert.
            return [.badge, .sound, .banner, .list]
        }

        // `BroadcastScopeUpdateAction.php:44-47` already drops the actor from the push
        // recipients, so this is a backstop: no banner for the tap the user just made.
        guard !isSelfAuthored(route) else {
            return []
        }

        if registerRouteIfNeeded(route, channel: .refresh) {
            NotificationCenter.default.post(
                name: .realtimeScopeUpdated,
                object: route.scopeUpdatedEvent
            )
            postReceiptsRefreshIfNeeded(for: route)
        }

        // A blocked person's push still carries their name and their own words:
        // `BuildScopePushMessageAction.php:48-52` builds the body from the
        // actor's name and substitutes `:title` from what they typed. The block
        // dialog promises the opposite ("Their notes and record titles will be
        // hidden from you"). The refresh above still runs — only the
        // presentation is withheld.
        if BlockedContentMasking.Registry.contains(route.actorId) {
            return []
        }

        return [.badge, .sound, .banner, .list]
    }

    @MainActor
    func handleBackgroundNotification(userInfo: [AnyHashable: Any]) -> UIBackgroundFetchResult {
        guard let route = resolveProcessableRoute(
            fromUserInfo: userInfo,
            channel: .refresh
        ) else {
            if let destination = resolveProcessableActivityDestination(
                fromUserInfo: userInfo,
                channel: .refresh
            ) {
                postRefresh(for: destination)
                return .newData
            }
            return .noData
        }

        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: route.scopeUpdatedEvent
        )
        postReceiptsRefreshIfNeeded(for: route)

        return .newData
    }

    /// The delegate assignment is unconditional — it is what routes taps and foreground
    /// deliveries for every session state. The device-token POST waits only for a live
    /// session; the permission alert waits for the rationale, wherever that is shown.
    func configure() {
        UNUserNotificationCenter.current().delegate = self

        Task {
            await refreshAuthorizationStatusFromSystem()
            guard isPushPreferenceEnabled else { return }
            // A stored token is not a live session. On a cold launch the Keychain
            // still holds whatever the last run left, and the first thing that
            // learns otherwise is `/me` — so firing the device-token POST here
            // raced it and lost, 401ing beside the 401 that was already tearing
            // the session down ("Failed to sync APNs token: staleSession").
            //
            // `syncCurrentUserId` runs it instead, the moment `/me` answers. That
            // is a wait of one request on a good session and nothing at all on a
            // dead one.
            guard hasLiveSession else { return }
            await enablePushFlow(userInitiated: false)
        }
    }

    func refreshAuthorizationStatus() {
        Task {
            let settings = await notificationSettings()
            await updateAuthorizationStatus(settings.authorizationStatus)

            // Granting the permission in iOS Settings does not register this app for
            // APNs, and the trip back is only a scene reactivation. Without this the
            // Profile row flips back to ON with no device token ever requested, so
            // nothing can be delivered until the next cold launch.
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                guard isPushPreferenceEnabled, tokenStore.isLoggedIn else { return }
                await registerForRemoteNotifications()
            default:
                break
            }
        }
    }

    func setPushPreference(_ enabled: Bool, userInitiated: Bool) {
        defaults.set(enabled, forKey: pushPreferenceKey)

        Task {
            if enabled {
                await enablePushFlow(userInitiated: userInitiated)
            } else {
                await disablePushFlow()
            }
        }
    }

    /// The answer to the rationale, from whichever surface showed it.
    ///
    /// "Not now" is a real answer, not a deferral: the stored preference goes off, so
    /// nothing later in the session raises a system alert, and Profile ▸ Notifications
    /// is where it can be turned on later. "Turn on" is the app's only sanctioned route
    /// to the OS alert — `userInitiated` is what `enablePushFlow`'s `.notDetermined`
    /// arm requires, and it requires it precisely so the alert can never arrive
    /// unexplained.
    @MainActor
    func recordPushRationaleAnswer(enabled: Bool) {
        hasAnsweredPushRationale = true
        defaults.set(true, forKey: Self.pushRationaleAnsweredKey)
        setPushPreference(enabled, userInitiated: enabled)
    }

    /// Registers this device with APNs and the backend for a session that has just
    /// come alive. Deliberately not a permission ask: it runs for a phone-only
    /// onboarding session too, and `enablePushFlow` will only act on a permission
    /// iOS has already granted.
    func handleSessionActivated() {
        guard isPushPreferenceEnabled else { return }
        Task {
            await enablePushFlow(userInitiated: false)
        }
    }

    /// A device-token POST that failed (offline at launch, 5xx) leaves the synced
    /// marker unset, and the only thing that re-attempts it is the next cold launch —
    /// so a user who opened the app without a connection stays unreachable for the
    /// whole session. Returning to the foreground is the cheapest place to retry.
    func handleAppDidBecomeActive() {
        // Same reason as `configure()`: a foreground retry on a token the server
        // has already stopped accepting only reproduces the 401.
        guard isPushPreferenceEnabled, hasLiveSession else { return }
        guard let token = defaults.string(forKey: deviceTokenKey), !token.isEmpty else { return }
        guard defaults.string(forKey: syncedTokenKey) != token ||
                defaults.string(forKey: syncedEnvironmentKey) != appEnvironment else { return }

        Task {
            await syncTokenWithBackendIfNeeded(force: true)
        }
    }

    func handleSessionWillEnd(unregisterFromBackend: Bool) async {
        if unregisterFromBackend {
            await unregisterTokenFromBackendIfPossible()
        }
        clearSyncedMarker()
        // The previous account's ledger alerts used to stay on the lock screen
        // after sign-out, and tapping one deep-linked the NEXT session into a
        // scope it has no access to — which then errors. A delivered
        // notification belongs to the session that received it.
        let center = UNUserNotificationCenter.current()
        center.removeAllDeliveredNotifications()
        center.removeAllPendingNotificationRequests()
        await MainActor.run {
            UIApplication.shared.unregisterForRemoteNotifications()
        }
    }

    func didRegisterForRemoteNotifications(deviceToken: Data) {
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        guard !token.isEmpty else { return }

        let previousToken = defaults.string(forKey: deviceTokenKey)
        let syncedToken = defaults.string(forKey: syncedTokenKey)
        let syncedEnvironment = defaults.string(forKey: syncedEnvironmentKey)
        defaults.set(token, forKey: deviceTokenKey)
        let needsForcedSync = previousToken != token ||
            syncedToken != token ||
            syncedEnvironment != appEnvironment

        Task {
            await syncTokenWithBackendIfNeeded(force: needsForcedSync)
        }
    }

    func didFailToRegisterForRemoteNotifications(error: Error) {
#if DEBUG
        print("APNs registration failed: \(error)")
#endif
    }

    private func refreshAuthorizationStatusFromSystem() async {
        let settings = await notificationSettings()
        await updateAuthorizationStatus(settings.authorizationStatus)
    }

    private func enablePushFlow(userInitiated: Bool) async {
        let settings = await notificationSettings()
        await updateAuthorizationStatus(settings.authorizationStatus)

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            await registerForRemoteNotifications()
        case .notDetermined:
            // The single narrowest rule in this file, and the one that replaced
            // "wait until onboarding finishes": iOS raises this alert once per
            // install, so it may only ever follow a screen that said what it is
            // for. `userInitiated` *is* that screen — the root primer, the Profile
            // switch — and nothing session-shaped may stand in for it. Deferring to
            // the end of onboarding was the old approximation, and it put the alert
            // over a restored MyID step with nothing said.
            guard userInitiated else { return }
            let granted = await requestAuthorization()
            let latestSettings = await notificationSettings()
            await updateAuthorizationStatus(latestSettings.authorizationStatus)

            guard granted else { return }
            await registerForRemoteNotifications()
        case .denied:
            guard userInitiated else { return }
            await openAppSettings()
        @unknown default:
            break
        }
    }

    private func disablePushFlow() async {
        await unregisterTokenFromBackendIfPossible()
        // The notebook's 09:00 reminders are scheduled on this device, so
        // nothing above reaches them: unregistering the APNs token stops the
        // server's pushes and leaves every local one pending. The switch would
        // keep putting a counterparty's name and a sum on the lock screen after
        // the user turned notifications off.
        await LedgerReminderScheduler.shared.cancelAll()
        clearSyncedMarker()
        await MainActor.run {
            UIApplication.shared.unregisterForRemoteNotifications()
        }
    }

    private func syncTokenWithBackendIfNeeded(force: Bool) async {
        guard isPushPreferenceEnabled else { return }
        // A live session is the whole requirement now — see `hasLiveSession`. This
        // used to also demand a finished signup, which is what deferred push setup
        // to the end of onboarding in the first place.
        guard hasLiveSession else { return }
        guard let token = defaults.string(forKey: deviceTokenKey), !token.isEmpty else { return }

        let environment = appEnvironment
        let syncedToken = defaults.string(forKey: syncedTokenKey)
        let syncedEnvironment = defaults.string(forKey: syncedEnvironmentKey)
        if !force, syncedToken == token, syncedEnvironment == environment {
            return
        }

        let syncKey = "\(environment)|\(token)"
        guard beginTokenSyncIfNeeded(syncKey) else {
            return
        }
        defer { finishTokenSync(syncKey) }

        let body: [String: Any] = [
            "device_token": token,
            "platform": "ios",
            "app_env": environment
        ]

        do {
            try await apiClient.requestVoid(.registerDevice, method: "POST", body: body)
            if defaults.string(forKey: deviceTokenKey) == token {
                defaults.set(token, forKey: syncedTokenKey)
                defaults.set(environment, forKey: syncedEnvironmentKey)
            }
        } catch {
#if DEBUG
            print("Failed to sync APNs token: \(error)")
#endif
        }
    }

    private func unregisterTokenFromBackendIfPossible() async {
        // Same gate as the register side, and it has to stay the same one: a
        // phone-only session can now have registered, so it must be able to
        // unregister. Both routes are `auth:sanctum` (`routes/api.php:156-159`).
        guard hasLiveSession else { return }
        guard let token = defaults.string(forKey: deviceTokenKey), !token.isEmpty else { return }

        let body: [String: Any] = [
            "device_token": token
        ]

        do {
            try await apiClient.requestVoid(.unregisterDevice, method: "POST", body: body)
        } catch {
#if DEBUG
            print("Failed to unregister APNs token: \(error)")
#endif
        }
    }

    private func clearSyncedMarker() {
        defaults.removeObject(forKey: syncedTokenKey)
        defaults.removeObject(forKey: syncedEnvironmentKey)
    }

    private func notificationSettings() async -> UNNotificationSettings {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                continuation.resume(returning: settings)
            }
        }
    }

    private func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
                if let error {
#if DEBUG
                    print("Push authorization request failed: \(error)")
#endif
                }
                continuation.resume(returning: granted)
            }
        }
    }

    private func registerForRemoteNotifications() async {
        await MainActor.run {
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    private func updateAuthorizationStatus(_ status: UNAuthorizationStatus) async {
        await MainActor.run {
            self.authorizationStatus = status
            // Every path into this method has just read the real setting, so this is
            // the one place that can honestly say the initial `.notDetermined` is no
            // longer a placeholder.
            self.hasResolvedAuthorizationStatus = true
        }
    }

    private func openAppSettings() async {
        await MainActor.run {
            guard let url = URL(string: UIApplication.openSettingsURLString),
                  UIApplication.shared.canOpenURL(url) else {
                return
            }
            UIApplication.shared.open(url)
        }
    }

    private static func resolveAppEnvironment(_ override: String?, bundle: Bundle) -> String {
        if let normalizedOverride = normalizeAppEnvironment(override) {
            return normalizedOverride
        }

        let infoDictionaryValue = bundle.object(forInfoDictionaryKey: "PUSH_APP_ENV") as? String
        if let normalizedInfoDictionaryValue = normalizeAppEnvironment(infoDictionaryValue) {
            return normalizedInfoDictionaryValue
        }

#if DEBUG
        return "sandbox"
#else
        return "production"
#endif
    }

    private static func normalizeAppEnvironment(_ value: String?) -> String? {
        guard let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() else {
            return nil
        }

        switch normalized {
        case "sandbox", "production":
            return normalized
        case "development":
            return "sandbox"
        default:
            return nil
        }
    }

    private func beginTokenSyncIfNeeded(_ syncKey: String) -> Bool {
        tokenSyncLock.lock()
        defer { tokenSyncLock.unlock() }

        guard inFlightTokenSyncKey != syncKey else {
            return false
        }

        inFlightTokenSyncKey = syncKey
        return true
    }

    private func finishTokenSync(_ syncKey: String) {
        tokenSyncLock.lock()
        defer { tokenSyncLock.unlock() }

        if inFlightTokenSyncKey == syncKey {
            inFlightTokenSyncKey = nil
        }
    }

    /// The refresh a scope-less push earns. §19 rule 11 and §14.4: every push is
    /// a trigger to refetch, never a source of content — nothing here reads
    /// `amount_minor`, `title` or `due_date` out of the payload.
    @MainActor
    private func postRefresh(for destination: ActivityPushDestination) {
        switch destination.kind {
        case .receipt:
            NotificationCenter.default.post(name: .receiptsUpdated, object: destination)
        case .reminder:
            // §0.0.17's reminders are about an obligation, not a receipt, so
            // they ride the general refresh instead of the receipts one — with
            // a nil scope, which is exactly what they have. Home and Activity
            // take `.realtimeScopeUpdated` as "refetch what you are showing"
            // regardless of scope (`Features/Home/HomeView.swift:364`,
            // `Features/Activity/ActivityView.swift:416`), while the pair and
            // group detail observers filter on a scope that matches theirs
            // (`Core/RealtimeScopeObserver.swift:43-45`) and correctly ignore
            // an event that names none.
            NotificationCenter.default.post(
                name: .realtimeScopeUpdated,
                object: ScopeUpdatedEvent(type: destination.eventType)
            )
        }
    }

    /// The same refresh `postRefresh(for:)` gives a scope-less receipt push,
    /// posted from the SCOPED path — which is the only path a receipt push ever
    /// takes, because the server writes a scope into every push. Without this
    /// `.receiptsUpdated` has no live poster at all and the confirm/dispute
    /// inbox stays as stale as the last cold launch left it.
    ///
    /// Deliberately not routed through `resolveProcessableActivityDestination`:
    /// that would consume the `activityFingerprints` entry the scope-less
    /// reminder fallback depends on.
    @MainActor
    private func postReceiptsRefreshIfNeeded(for route: PushNotificationRoute) {
        guard let eventType = route.eventType,
              ActivityPushDestination.receiptEventTypes.contains(eventType) else {
            return
        }

        NotificationCenter.default.post(
            name: .receiptsUpdated,
            object: ActivityPushDestination(
                kind: .receipt,
                eventType: eventType,
                occurredAt: route.occurredAt
            )
        )
    }

    @MainActor
    private func resolveProcessableActivityDestination(
        fromUserInfo userInfo: [AnyHashable: Any],
        channel: RouteProcessingChannel
    ) -> ActivityPushDestination? {
        guard let destination = ScopeContextResolver.resolveActivityDestination(
            fromUserInfo: userInfo
        ) else {
            return nil
        }

        let now = Date()
        var seen = activityFingerprints[channel, default: [:]]
        if let last = seen[destination.fingerprint], now.timeIntervalSince(last) < 2 {
            return nil
        }
        seen = seen.filter { now.timeIntervalSince($0.value) < 2 }
        seen[destination.fingerprint] = now
        activityFingerprints[channel] = seen
        return destination
    }

    @MainActor
    private func resolveProcessableRoute(
        fromUserInfo userInfo: [AnyHashable: Any],
        channel: RouteProcessingChannel
    ) -> PushNotificationRoute? {
        guard let route = ScopeContextResolver.resolvePushRoute(fromUserInfo: userInfo) else {
            return nil
        }

        guard !isSelfAuthored(route) else {
            return nil
        }

        guard registerRouteIfNeeded(route, channel: channel) else {
            return nil
        }

        return route
    }

    private func isSelfAuthored(_ route: PushNotificationRoute) -> Bool {
        guard let actorId = route.actorId else { return false }
        return actorId == storedCurrentUserId
    }

    private var storedCurrentUserId: Int? {
        switch defaults.object(forKey: currentUserIdKey) {
        case let value as Int:
            return value
        case let value as NSNumber:
            return value.intValue
        default:
            return nil
        }
    }

    @MainActor
    private func registerRouteIfNeeded(
        _ route: PushNotificationRoute,
        channel: RouteProcessingChannel,
        now: Date = Date()
    ) -> Bool {
        pruneExpiredRouteFingerprints(now: now)

        let fingerprint = route.notificationFingerprint
        switch channel {
        case .opened:
            if let lastHandledAt = recentOpenedRouteFingerprints[fingerprint],
               now.timeIntervalSince(lastHandledAt) < routeDeduplicationWindow {
                return false
            }
            recentOpenedRouteFingerprints[fingerprint] = now
        case .refresh:
            if let lastHandledAt = recentRefreshRouteFingerprints[fingerprint],
               now.timeIntervalSince(lastHandledAt) < routeDeduplicationWindow {
                return false
            }
            recentRefreshRouteFingerprints[fingerprint] = now
        }

        return true
    }

    @MainActor
    private func pruneExpiredRouteFingerprints(now: Date) {
        let cutoff = now.addingTimeInterval(-routeDeduplicationWindow)
        recentOpenedRouteFingerprints = recentOpenedRouteFingerprints.filter { $0.value >= cutoff }
        recentRefreshRouteFingerprints = recentRefreshRouteFingerprints.filter { $0.value >= cutoff }
    }
}

extension PushNotificationManager: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        Task { @MainActor [weak self] in
            let options = self?.handleForegroundNotification(userInfo: notification.request.content.userInfo) ?? []
            completionHandler(options)
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
#if DEBUG
        print("User tapped notification: \(response.notification.request.identifier)")
#endif
        Task { @MainActor [weak self] in
            self?.handleOpenedNotification(userInfo: response.notification.request.content.userInfo)
        }
        completionHandler()
    }
}
