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
    private let foregroundPresentationMarkerKey = "qq_foreground_presentation"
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
        if isForegroundPresentationNotification(userInfo) {
            return [.badge, .sound, .banner, .list]
        }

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

        if let presentation = PushNotificationPresentationResolver.makePresentation(
            fromUserInfo: userInfo,
            route: route
        ) {
            presentForegroundNotification(presentation, originalUserInfo: userInfo)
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

    private func isForegroundPresentationNotification(_ userInfo: [AnyHashable: Any]) -> Bool {
        switch userInfo[foregroundPresentationMarkerKey] {
        case let value as Bool:
            return value
        case let value as NSNumber:
            return value.boolValue
        case let value as String:
            return ["1", "true", "yes"].contains(value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())
        default:
            return false
        }
    }

    private func presentForegroundNotification(
        _ presentation: PushNotificationPresentation,
        originalUserInfo: [AnyHashable: Any]
    ) {
        let content = UNMutableNotificationContent()
        content.title = presentation.title
        content.body = presentation.body
        content.sound = .default

        var userInfo = originalUserInfo
        userInfo[foregroundPresentationMarkerKey] = true
        content.userInfo = userInfo

        let request = UNNotificationRequest(
            identifier: "foreground-\(UUID().uuidString)",
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request)
    }

    @MainActor
    private func pruneExpiredRouteFingerprints(now: Date) {
        let cutoff = now.addingTimeInterval(-routeDeduplicationWindow)
        recentOpenedRouteFingerprints = recentOpenedRouteFingerprints.filter { $0.value >= cutoff }
        recentRefreshRouteFingerprints = recentRefreshRouteFingerprints.filter { $0.value >= cutoff }
    }
}

private struct PushNotificationPresentation {
    let title: String
    let body: String
}

private enum PushNotificationPresentationResolver {
    static func makePresentation(
        fromUserInfo userInfo: [AnyHashable: Any],
        route: PushNotificationRoute
    ) -> PushNotificationPresentation? {
        let reader = PushNotificationPayloadReader(userInfo: userInfo)

        if let explicitBody = reader.firstString([
            "notification_body",
            "push_body",
            "body",
            "message",
            "detail"
        ]),
           !isGenericActivityText(explicitBody) {
            return PushNotificationPresentation(
                title: notificationTitle(reader: reader, route: route),
                body: explicitBody
            )
        }

        guard let body = synthesizedBody(reader: reader, route: route) else {
            return nil
        }

        return PushNotificationPresentation(
            title: synthesizedTitle(reader: reader, route: route),
            body: body
        )
    }

    private static func synthesizedTitle(
        reader: PushNotificationPayloadReader,
        route: PushNotificationRoute
    ) -> String {
        let action = actionKind(reader: reader, route: route)
        let noun = entityNoun(route: route, reader: reader)

        switch action {
        case .created:
            return "\(noun.capitalized) created"
        case .updated:
            return "\(noun.capitalized) updated"
        case .finalized:
            return "\(noun.capitalized) finalized"
        case .settled:
            return "\(noun.capitalized) settled"
        case .paid:
            return "Payment recorded"
        case .accepted:
            return "\(noun.capitalized) accepted"
        case .rejected:
            return "\(noun.capitalized) rejected"
        case .added:
            return "Member added"
        case .removed:
            return "Member removed"
        case .cancelled:
            return "\(noun.capitalized) cancelled"
        case .disputed:
            return "\(noun.capitalized) disputed"
        case .unknown:
            return "\(noun.capitalized) updated"
        }
    }

    private static func notificationTitle(
        reader: PushNotificationPayloadReader,
        route: PushNotificationRoute
    ) -> String {
        if let title = reader.firstString([
            "notification_title",
            "push_title",
            "alert_title"
        ]),
           !isGenericActivityText(title) {
            return title
        }

        return synthesizedTitle(reader: reader, route: route)
    }

    private static func synthesizedBody(
        reader: PushNotificationPayloadReader,
        route: PushNotificationRoute
    ) -> String? {
        let action = actionKind(reader: reader, route: route)
        let actor = actorName(reader: reader)
        let noun = entityNoun(route: route, reader: reader)
        let title = entityTitle(reader: reader)
        let amount = amountText(reader: reader)
        let target = title ?? scopeTitle(reader: reader)
        guard actor != nil || target != nil || amount != nil else {
            return nil
        }

        switch action {
        case .created:
            return actionBody(
                actor: actor,
                verb: "created",
                noun: noun,
                target: target,
                amount: amount.map { "for \($0)" }
            )
        case .updated:
            return actionBody(
                actor: actor,
                verb: "updated",
                noun: noun,
                target: target,
                amount: amount
            )
        case .finalized:
            return actionBody(
                actor: actor,
                verb: "finalized",
                noun: noun,
                target: target,
                amount: amount
            )
        case .settled:
            return actionBody(
                actor: actor,
                verb: "settled",
                noun: noun,
                target: target,
                amount: amount
            )
        case .paid:
            return paymentBody(actor: actor, target: target, amount: amount)
        case .accepted:
            return actionBody(
                actor: actor,
                verb: "accepted",
                noun: noun,
                target: target,
                amount: nil
            )
        case .rejected:
            return actionBody(
                actor: actor,
                verb: "rejected",
                noun: noun,
                target: target,
                amount: nil
            )
        case .added:
            return membershipBody(actor: actor, verb: "added", target: scopeTitle(reader: reader) ?? target)
        case .removed:
            return membershipBody(actor: actor, verb: "removed", target: scopeTitle(reader: reader) ?? target)
        case .cancelled:
            return actionBody(
                actor: actor,
                verb: "cancelled",
                noun: noun,
                target: target,
                amount: nil
            )
        case .disputed:
            return actionBody(
                actor: actor,
                verb: "disputed",
                noun: noun,
                target: target,
                amount: amount
            )
        case .unknown:
            guard target != nil || amount != nil else { return nil }
            return actionBody(
                actor: actor,
                verb: "updated",
                noun: noun,
                target: target,
                amount: amount
            )
        }
    }

    private static func actionBody(
        actor: String?,
        verb: String,
        noun: String,
        target: String?,
        amount: String?
    ) -> String {
        var parts: [String] = []
        if let actor {
            parts.append(actor)
        }
        parts.append(verb)
        parts.append(nounWithTarget(noun: noun, target: target))
        if let amount {
            parts.append(amount)
        }
        return parts.joined(separator: " ")
    }

    private static func paymentBody(
        actor: String?,
        target: String?,
        amount: String?
    ) -> String? {
        guard actor != nil || target != nil || amount != nil else { return nil }

        var parts: [String] = []
        if let actor {
            parts.append(actor)
        }
        parts.append("paid")
        if let amount {
            parts.append(amount)
        }
        if let target {
            parts.append("for \(target)")
        }
        return parts.joined(separator: " ")
    }

    private static func membershipBody(actor: String?, verb: String, target: String?) -> String? {
        guard actor != nil || target != nil else { return nil }

        var parts: [String] = []
        if let actor {
            parts.append(actor)
        }
        parts.append(verb)
        parts.append("a member")
        if let target {
            parts.append("in \(target)")
        }
        return parts.joined(separator: " ")
    }

    private static func nounWithTarget(noun: String, target: String?) -> String {
        guard let target else { return noun }
        return "\(noun) \(target)"
    }

    private static func actorName(reader: PushNotificationPayloadReader) -> String? {
        reader.firstString([
            "actor_name",
            "actor_full_name",
            "actor_username",
            "created_by_name",
            "creator_name",
            "user_name",
            "username"
        ]) ??
        reader.firstNestedString(containerKeys: ["actor", "user", "creator"], valueKeys: [
            "full_name",
            "name",
            "username",
            "display_name"
        ])
    }

    private static func entityTitle(reader: PushNotificationPayloadReader) -> String? {
        reader.firstString([
            "entity_title",
            "source_title",
            "expense_title",
            "debt_title",
            "bundle_title",
            "payment_title"
        ]) ??
        reader.firstNestedString(containerKeys: [
            "entity",
            "source",
            "expense",
            "debt",
            "bundle",
            "payment",
            "activity"
        ], valueKeys: [
            "title",
            "name",
            "label"
        ])
    }

    private static func scopeTitle(reader: PushNotificationPayloadReader) -> String? {
        reader.firstString([
            "scope_title",
            "context_title",
            "group_title",
            "pair_title"
        ]) ??
        reader.firstNestedString(containerKeys: ["scope", "context", "group", "pair"], valueKeys: [
            "title",
            "name",
            "full_name"
        ])
    }

    private static func amountText(reader: PushNotificationPayloadReader) -> String? {
        let amount = reader.firstAmount([
            "amount",
            "total_amount",
            "paid_amount",
            "remaining_amount",
            "payment_amount"
        ]) ?? reader.firstNestedAmount(containerKeys: ["amounts", "payment", "entity", "source"], valueKeys: [
            "amount",
            "total",
            "paid",
            "remaining"
        ])

        guard let amount else { return nil }
        let currencyCode = reader.firstString([
            "currency_code",
            "source_currency_code",
            "pay_currency_code"
        ]) ?? reader.firstNestedString(containerKeys: ["amounts", "payment", "entity", "source"], valueKeys: [
            "currency_code",
            "source_currency_code",
            "pay_currency_code"
        ]) ?? "UZS"

        return MoneyCodec.currencyString(fromMinorUnits: amount, code: currencyCode)
    }

    private static func entityNoun(
        route: PushNotificationRoute,
        reader: PushNotificationPayloadReader
    ) -> String {
        if let entity = route.entity {
            switch entity.kind {
            case .expense:
                return "expense"
            case .debt:
                return "debt"
            case .expenseBundle:
                return "bundle"
            case .payment:
                return "payment"
            case .groupMember:
                return "member"
            case .unknown(let rawValue):
                return normalizedNoun(rawValue) ?? "activity"
            }
        }

        if let raw = reader.firstString(["entity_type", "source_type", "activity_type"]),
           let noun = normalizedNoun(raw) {
            return noun
        }

        return "activity"
    }

    private static func normalizedNoun(_ rawValue: String) -> String? {
        let normalized = rawValue
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "-", with: "_")
            .lowercased()
        guard !normalized.isEmpty else { return nil }

        if normalized.contains("expense_bundle") || normalized == "bundle" {
            return "bundle"
        }
        if normalized.contains("expense") {
            return "expense"
        }
        if normalized.contains("debt") || normalized.contains("loan") {
            return "debt"
        }
        if normalized.contains("payment") || normalized.contains("pay") || normalized.contains("obligation") {
            return "payment"
        }
        if normalized.contains("member") || normalized.contains("user") {
            return "member"
        }
        return normalized.replacingOccurrences(of: "_", with: " ")
    }

    private static func actionKind(
        reader: PushNotificationPayloadReader,
        route: PushNotificationRoute
    ) -> PushNotificationActionKind {
        let actionText = [
            reader.firstString(["action", "verb", "event", "event_type", "type"]),
            route.eventType
        ]
            .compactMap { $0 }
            .joined(separator: " ")
            .replacingOccurrences(of: "-", with: "_")
            .lowercased()

        if actionText.contains("finaliz") {
            return .finalized
        }
        if actionText.contains("settle") || actionText.contains("closed") || actionText.contains("close") {
            return .settled
        }
        if actionText.contains("paid") || actionText.contains("payment") || actionText.contains("pay_") {
            return .paid
        }
        if actionText.contains("accept") || actionText.contains("approve") {
            return .accepted
        }
        if actionText.contains("reject") || actionText.contains("decline") {
            return .rejected
        }
        if actionText.contains("member_added") || actionText.contains("added_member") || actionText.contains("joined") {
            return .added
        }
        if actionText.contains("member_removed") || actionText.contains("removed_member") || actionText.contains("left") {
            return .removed
        }
        if actionText.contains("cancel") {
            return .cancelled
        }
        if actionText.contains("dispute") {
            return .disputed
        }
        if actionText.contains("creat") || actionText.contains("added") || actionText.contains("new") {
            return .created
        }
        if actionText.contains("updat") || actionText.contains("chang") {
            return .updated
        }
        return .unknown
    }

    private static func isGenericActivityText(_ value: String) -> Bool {
        let normalized = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        guard !normalized.isEmpty else { return true }

        return normalized.contains("some activity") ||
            normalized.contains("an activity") ||
            normalized.contains("created activity") ||
            normalized.contains("created a new activity") ||
            normalized.contains("created new activity")
    }
}

private enum PushNotificationActionKind {
    case created
    case updated
    case finalized
    case settled
    case paid
    case accepted
    case rejected
    case added
    case removed
    case cancelled
    case disputed
    case unknown
}

private struct PushNotificationPayloadReader {
    private let roots: [[String: Any]]

    init(userInfo: [AnyHashable: Any]) {
        let root = ScopeContextResolver.dictionaryValue(userInfo) ?? [:]
        var roots = [root]

        if let data = ScopeContextResolver.dictionaryValue(root["data"]) {
            roots.append(data)

            if let payload = ScopeContextResolver.dictionaryValue(data["payload"]) {
                roots.append(payload)
            }
        }

        if let payload = ScopeContextResolver.dictionaryValue(root["payload"]) {
            roots.append(payload)
        }

        self.roots = roots
    }

    func firstString(_ keys: [String]) -> String? {
        for root in roots {
            if let value = firstString(in: root, keys: keys) {
                return value
            }
        }
        return nil
    }

    func firstAmount(_ keys: [String]) -> Int? {
        for root in roots {
            for key in keys {
                if let amount = amountValue(root[key]) {
                    return amount
                }
            }
        }
        return nil
    }

    func firstNestedString(containerKeys: [String], valueKeys: [String]) -> String? {
        for root in roots {
            for containerKey in containerKeys {
                guard let container = ScopeContextResolver.dictionaryValue(root[containerKey]) else {
                    continue
                }
                if let value = firstString(in: container, keys: valueKeys) {
                    return value
                }
            }
        }
        return nil
    }

    func firstNestedAmount(containerKeys: [String], valueKeys: [String]) -> Int? {
        for root in roots {
            for containerKey in containerKeys {
                guard let container = ScopeContextResolver.dictionaryValue(root[containerKey]) else {
                    continue
                }
                for valueKey in valueKeys {
                    if let amount = amountValue(container[valueKey]) {
                        return amount
                    }
                }
            }
        }
        return nil
    }

    private func firstString(in dictionary: [String: Any], keys: [String]) -> String? {
        for key in keys {
            if let value = ScopeContextResolver.stringValue(dictionary[key]) {
                return value
            }
        }
        return nil
    }

    private func amountValue(_ value: Any?) -> Int? {
        switch value {
        case let value as Int:
            return value
        case let value as NSNumber:
            return value.intValue
        case let value as Double:
            return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(value))
        case let value as String:
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return nil }
            if trimmed.range(of: #"^-?\d+$"#, options: .regularExpression) != nil {
                return Int(trimmed)
            }
            return MoneyCodec.minorUnits(fromMajorString: trimmed)
        default:
            return nil
        }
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
