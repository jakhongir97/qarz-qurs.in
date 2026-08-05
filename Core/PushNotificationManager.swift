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

    private let tokenStore: SessionTokenStore
    private let apiClient: APIClient
    private let defaults: UserDefaults
    private let appEnvironment: String
    private var openedNotificationHandler: ((PushNotificationRoute) -> Void)?
    private var pendingOpenedRoute: PushNotificationRoute?
    private let pushPreferenceKey = "pref_push_notifications"
    private let deviceTokenKey = "apns_device_token"
    private let syncedTokenKey = "apns_synced_device_token"
    private let syncedEnvironmentKey = "apns_synced_environment"
    private let currentUserIdKey = "session_user_id"
    /// Written by `AppState` (`App/AppState.swift:163`), read here — see `isOnboardingComplete`.
    private let onboardingCompleteKey = "onboarding_completed"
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
        super.init()
        if defaults.object(forKey: pushPreferenceKey) == nil {
            defaults.set(true, forKey: pushPreferenceKey)
        }
    }

    var isPushPreferenceEnabled: Bool {
        defaults.object(forKey: pushPreferenceKey) as? Bool ?? true
    }

    /// Everything push waits for a *finished* signup, not merely a token.
    /// `TokenManager.isLoggedIn` (`Core/TokenManager.swift:54-56`) is `getToken() != nil`,
    /// so it is true from OTP verify onward — mid-onboarding, before MyID. Two things
    /// break there: `/me/devices/register` sits behind `identity.verified`
    /// (`routes/api.php:154-157`) and 403s a session MyID has not minted, and the OS
    /// permission alert lands over whatever onboarding step was restored, with no
    /// rationale. iOS asks once per install, so a reflexive "Don't Allow" is permanent.
    /// Whether `/me` has answered successfully since this process started. Not
    /// persisted on purpose — it is a statement about this launch, and a stale
    /// `true` restored from disk would be exactly the wrong answer.
    private var hasValidatedSessionThisLaunch = false

    private var isOnboardingComplete: Bool {
        guard tokenStore.isLoggedIn else { return false }
        // An install upgraded from a build that never wrote the flag has no value until
        // the first `AppState.init` seeds it from the token (`App/AppState.swift:1147-1148`),
        // and `configure()` can run before that. Same seed rule here, so a signed-in
        // user coming from an older build is not silently cut off from push.
        guard defaults.object(forKey: onboardingCompleteKey) != nil else { return true }
        return defaults.bool(forKey: onboardingCompleteKey)
    }

    /// Called with a real id the moment `/me` comes back, and with nil whenever the
    /// session ends. That makes it the only signal in reach here that the stored
    /// token is not merely present but *accepted*, which is a different thing: a
    /// token from a previous install-life sits in the Keychain looking exactly like
    /// a live one until the server rejects it.
    ///
    /// Passing an id therefore also releases the device-token POST that `configure()`
    /// deliberately holds back at launch.
    func syncCurrentUserId(_ userId: Int?) {
        if let userId {
            defaults.set(userId, forKey: currentUserIdKey)
            let wasWaiting = !hasValidatedSessionThisLaunch
            hasValidatedSessionThisLaunch = true
            guard wasWaiting, isPushPreferenceEnabled, isOnboardingComplete else { return }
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
            return
        }

        if let openedNotificationHandler {
            openedNotificationHandler(route)
        } else {
            pendingOpenedRoute = route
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
        }

        return [.badge, .sound, .banner, .list]
    }

    @MainActor
    func handleBackgroundNotification(userInfo: [AnyHashable: Any]) -> UIBackgroundFetchResult {
        guard let route = resolveProcessableRoute(
            fromUserInfo: userInfo,
            channel: .refresh
        ) else {
            return .noData
        }

        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: route.scopeUpdatedEvent
        )

        return .newData
    }

    /// The delegate assignment is unconditional — it is what routes taps and foreground
    /// deliveries for every session state. Only the permission ask and the device-token
    /// POST wait for onboarding; `handleSessionActivated()` runs them the moment it finishes.
    func configure() {
        UNUserNotificationCenter.current().delegate = self

        Task {
            await refreshAuthorizationStatusFromSystem()
            guard isPushPreferenceEnabled, isOnboardingComplete else { return }
            // A stored token is not a live session. On a cold launch the Keychain
            // still holds whatever the last run left, and the first thing that
            // learns otherwise is `/me` — so firing the device-token POST here
            // raced it and lost, 401ing beside the 401 that was already tearing
            // the session down ("Failed to sync APNs token: staleSession").
            //
            // `syncCurrentUserId` runs it instead, the moment `/me` answers. That
            // is a wait of one request on a good session and nothing at all on a
            // dead one.
            guard hasValidatedSessionThisLaunch else { return }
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

    /// The one caller (`AppState.activateSessionServices`) has already established that
    /// this is a finished signup — it takes `isOnboardingComplete` as a parameter rather
    /// than reading `sessionState`, precisely because `login()` activates services before
    /// it applies the new state. It also writes the `onboarding_completed` default four
    /// statements *after* calling here, so re-reading that flag from this Task would race
    /// the write, and losing the race costs the only notification prompt iOS ever raises.
    func handleSessionActivated() {
        guard isPushPreferenceEnabled else { return }
        Task {
            await enablePushFlow(userInitiated: false, onboardingKnownComplete: true)
        }
    }

    /// A device-token POST that failed (offline at launch, 5xx) leaves the synced
    /// marker unset, and the only thing that re-attempts it is the next cold launch —
    /// so a user who opened the app without a connection stays unreachable for the
    /// whole session. Returning to the foreground is the cheapest place to retry.
    func handleAppDidBecomeActive() {
        guard isPushPreferenceEnabled, isOnboardingComplete else { return }
        // Same reason as `configure()`: a foreground retry on a token the server
        // has already stopped accepting only reproduces the 401.
        guard hasValidatedSessionThisLaunch else { return }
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

    /// `onboardingKnownComplete` is for a caller that already holds the answer and would
    /// otherwise be reading the `onboarding_completed` default before it is written; see
    /// `handleSessionActivated()`.
    private func enablePushFlow(userInitiated: Bool, onboardingKnownComplete: Bool = false) async {
        let settings = await notificationSettings()
        await updateAuthorizationStatus(settings.authorizationStatus)

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            await registerForRemoteNotifications()
        case .notDetermined:
            // `userInitiated` still passes mid-onboarding: that is
            // `Step4ContactsSyncView`'s rationale sheet, the one place the ask is
            // explained before iOS raises it.
            guard userInitiated || onboardingKnownComplete || isOnboardingComplete else { return }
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
        clearSyncedMarker()
        await MainActor.run {
            UIApplication.shared.unregisterForRemoteNotifications()
        }
    }

    private func syncTokenWithBackendIfNeeded(force: Bool) async {
        guard isPushPreferenceEnabled else { return }
        // A pre-MyID POST is a guaranteed 403 that repeats on every foreground; the token
        // stays in defaults and the sync runs on the first foreground after onboarding.
        guard isOnboardingComplete else { return }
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
        // Same gate as the register side: nothing was ever registered from a phone-only
        // session, so the DELETE-equivalent would only be another 403.
        guard isOnboardingComplete else { return }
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
