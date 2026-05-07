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

    func syncCurrentUserId(_ userId: Int?) {
        if let userId {
            defaults.set(userId, forKey: currentUserIdKey)
        } else {
            defaults.removeObject(forKey: currentUserIdKey)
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

    @MainActor
    func handleForegroundNotification(userInfo: [AnyHashable: Any]) -> UNNotificationPresentationOptions {
        guard let route = resolveProcessableRoute(
            fromUserInfo: userInfo,
            channel: .refresh
        ) else {
            return []
        }

        NotificationCenter.default.post(
            name: .realtimeScopeUpdated,
            object: route.scopeUpdatedEvent
        )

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

    func configure() {
        UNUserNotificationCenter.current().delegate = self

        Task {
            await refreshAuthorizationStatusFromSystem()
            guard isPushPreferenceEnabled, tokenStore.isLoggedIn else { return }
            await enablePushFlow(userInitiated: false)
        }
    }

    func refreshAuthorizationStatus() {
        Task {
            await refreshAuthorizationStatusFromSystem()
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

    func handleSessionActivated() {
        guard isPushPreferenceEnabled else { return }
        Task {
            await enablePushFlow(userInitiated: false)
        }
    }

    func handleSessionWillEnd() async {
        await unregisterTokenFromBackendIfPossible()
        clearSyncedMarker()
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
            guard userInitiated || tokenStore.isLoggedIn else { return }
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
        guard tokenStore.isLoggedIn else { return }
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
        guard tokenStore.isLoggedIn else { return }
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
