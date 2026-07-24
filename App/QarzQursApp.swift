import LocalAuthentication
import SwiftUI

@main
struct QarzQursApp: App {
    @UIApplicationDelegateAdaptor(QarzQursAppDelegate.self) private var appDelegate

    init() {
        AppPreferences.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }

}

final class QarzQursAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PushNotificationManager.shared.configure()

        if application.applicationState != .background,
           let userInfo = launchOptions?[.remoteNotification] as? [AnyHashable: Any] {
            Task { @MainActor in
                PushNotificationManager.shared.handleOpenedNotification(userInfo: userInfo)
            }
        }

        return true
    }

    func application(_ application: UIApplication,
                     didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushNotificationManager.shared.didRegisterForRemoteNotifications(deviceToken: deviceToken)
    }

    func application(_ application: UIApplication,
                     didFailToRegisterForRemoteNotificationsWithError error: Error) {
        PushNotificationManager.shared.didFailToRegisterForRemoteNotifications(error: error)
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        Task { @MainActor in
            let result = PushNotificationManager.shared.handleBackgroundNotification(userInfo: userInfo)
            completionHandler(result)
        }
    }

}

private struct RootView: View {
    @AppStorage(AppPreferenceKey.appAppearance) private var appAppearanceRaw = AppPreferenceDefaults.appAppearance
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var isFaceIDEnabled = true
    @StateObject private var localizationManager = LocalizationManager.shared
    @StateObject private var appState = AppState()
    @StateObject private var appLockManager = AppLockManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showLaunch = true
    @State private var toolbarLogoFrame: CGRect? = nil

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let shouldSkipLaunch =
            arguments.contains("-skip-launch-animation") ||
            arguments.contains("-ui-state-debug")
        _showLaunch = State(initialValue: !shouldSkipLaunch)
    }

    private var appAppearance: AppAppearance {
        AppAppearance(rawValue: appAppearanceRaw) ?? .system
    }

    private var shouldForceMainTabsInDebug: Bool {
#if DEBUG
        ProcessInfo.processInfo.arguments.contains("-force-main-tabs-debug")
#else
        false
#endif
    }

    private var shouldShowMainTabs: Bool {
        shouldForceMainTabsInDebug || appState.shouldShowMainTabs
    }

    private var shouldProtectAuthenticatedContent: Bool {
        appLockManager.shouldProtectAuthenticatedContent(
            isLoggedIn: appState.requiresAuthenticatedSession,
            isFaceIDEnabled: isFaceIDEnabled
        )
    }

#if DEBUG
    private var debugUIStateRoute: DebugUIStateRoute? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-ui-state-debug") else {
            return nil
        }
        let nextIndex = arguments.index(after: index)
        guard nextIndex < arguments.endIndex else {
            return .catalog
        }
        return DebugUIStateRoute(rawValue: arguments[nextIndex]) ?? .catalog
    }
#endif

    @ViewBuilder
    private var rootContent: some View {
#if DEBUG
        if let debugUIStateRoute {
            DebugUIStateCatalogRootView(route: debugUIStateRoute)
        } else if shouldShowMainTabs {
            MainTabView()
                .transition(.opacity)
        } else {
            RequestOTPView()
                .transition(.opacity)
        }
#else
        if shouldShowMainTabs {
            MainTabView()
                .transition(.opacity)
        } else {
            RequestOTPView()
                .transition(.opacity)
        }
#endif
    }

    @ViewBuilder
    private var gatedRootContent: some View {
        if !shouldProtectAuthenticatedContent {
            rootContent
                .environmentObject(appState)
                .environment(\.authLaunchAnimationActive, showLaunch)
        }
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            gatedRootContent
                .opacity(shouldProtectAuthenticatedContent ? 0 : 1)
                .allowsHitTesting(!shouldProtectAuthenticatedContent)
                .accessibilityHidden(shouldProtectAuthenticatedContent)

            if shouldProtectAuthenticatedContent {
                AppLockView(
                    manager: appLockManager,
                    onUnlock: retryUnlock,
                    onDisableLock: disableAppLock,
                    onLogout: { await appState.logout() }
                )
                .transition(.opacity)
                .zIndex(30)
            }

            if showLaunch {
                LaunchAnimationView(
                    heroTargetFrame: $toolbarLogoFrame,
                    heroEnabled: appState.requiresAuthenticatedSession,
                    onFinished: {
                        // remove overlay after it fades out
                        appState.isLaunchHeroActive = false
                        showLaunch = false
                    }
                )
                .transition(.opacity)
                .zIndex(40)
            }

            if appState.requiresLegalAcceptance && !showLaunch && !shouldProtectAuthenticatedContent {
                LegalReacceptanceView()
                    .environmentObject(appState)
                    .transition(.opacity)
                    .zIndex(20)
            }

            if scenePhase != .active {
                AppPrivacyShield()
                    .transition(.opacity)
                    .zIndex(100)
            }
        }
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.22),
            value: shouldShowMainTabs
        )
        .preferredColorScheme(appAppearance.colorScheme)
        .environment(\.locale, Locale(identifier: localizationManager.language.rawValue))
        .tint(AppColors.primary)
        .toggleStyle(.appSwitch)
        .onPreferenceChange(ToolbarLogoFrameKey.self) { frame in
            toolbarLogoFrame = frame
        }
        .onAppear {
            appState.isLaunchHeroActive = showLaunch
            appState.refreshContactsSyncReminder()
            appLockManager.prepareAtLaunch(
                isLoggedIn: appState.requiresAuthenticatedSession,
                isFaceIDEnabled: isFaceIDEnabled
            )
            triggerUnlockIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            appLockManager.handleScenePhaseChange(
                phase,
                isLoggedIn: appState.requiresAuthenticatedSession,
                isFaceIDEnabled: isFaceIDEnabled
            )
            if phase == .active {
                triggerUnlockIfNeeded()
            }
        }
        .onChange(of: appState.requiresAuthenticatedSession) { isLoggedIn in
            appLockManager.handleSessionChange(
                isLoggedIn: isLoggedIn,
                isFaceIDEnabled: isFaceIDEnabled
            )
            triggerUnlockIfNeeded()
        }
        .onChange(of: isFaceIDEnabled) { enabled in
            appLockManager.handleFaceIDPreferenceChange(
                isFaceIDEnabled: enabled,
                isLoggedIn: appState.requiresAuthenticatedSession
            )
            triggerUnlockIfNeeded()
        }
        .onChange(of: showLaunch) { _ in
            triggerUnlockIfNeeded()
        }
    }

    private func triggerUnlockIfNeeded() {
        guard !showLaunch else { return }
        guard scenePhase == .active else { return }
        guard appState.requiresAuthenticatedSession else { return }
        guard isFaceIDEnabled else { return }
        guard appLockManager.isLocked else { return }
        guard !appLockManager.requiresManualRetry else { return }

        Task {
            await appLockManager.authenticateIfNeeded()
        }
    }

    /// The escape hatch for a device that can evaluate no authentication policy:
    /// clearing the preference runs the normal preference-change path, which
    /// clears the lock state and drops the overlay. Signing out is no longer the
    /// only way past the lock screen.
    private func disableAppLock() {
        isFaceIDEnabled = false
    }

    private func retryUnlock() {
        guard scenePhase == .active else { return }
        guard appState.requiresAuthenticatedSession else { return }
        guard isFaceIDEnabled else { return }
        guard appLockManager.isLocked else { return }

        Task {
            await appLockManager.authenticateIfNeeded()
        }
    }

}

private struct AppPrivacyShield: View {
    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            Image(systemName: "lock.shield.fill")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(AppColors.primary)
                .accessibilityLabel("unlock_title".localized)
        }
    }
}

private struct AppLockView: View {
    @ObservedObject var manager: AppLockManager
    let onUnlock: () -> Void
    let onDisableLock: () -> Void
    let onLogout: () async -> Void
    /// Overridable in previews/debug; defaults to a live LAContext check.
    var checkLockAvailability: () -> Bool = {
        var error: NSError?
        return LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var isLoggingOut = false
    @State private var isLockAvailable = true

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: AppSpacing.xxLarge) {
                Spacer(minLength: AppSpacing.xxLarge)

                VStack(spacing: AppSpacing.large) {
                    Image(systemName: "lock.shield.fill")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .frame(width: 72, height: 72)
                        .background(AppColors.primarySoft, in: Circle())
                        .accessibilityHidden(true)

                    VStack(spacing: AppSpacing.small) {
                        Text("unlock_title".localized)
                            .font(.title2.bold())

                        Text("unlock_subtitle".localized)
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let errorMessage = manager.errorMessage {
                        AppErrorBanner(message: errorMessage)
                            .accessibilityIdentifier("app_lock_error")
                    }
                }

                Spacer(minLength: AppSpacing.large)

                VStack(spacing: AppSpacing.medium) {
                    if isLockAvailable {
                        Button(action: onUnlock) {
                            HStack(spacing: AppSpacing.small) {
                                if manager.isAuthenticating {
                                    ProgressView()
                                        .tint(AppColors.onPrimary)
                                }
                                Text(manager.isAuthenticating ? "unlocking".localized : "unlock_now".localized)
                            }
                            .font(.headline)
                            .foregroundStyle(AppColors.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppColors.primary)
                        .disabled(manager.isAuthenticating || isLoggingOut)
                        .accessibilityIdentifier("app_lock_unlock")
                    } else {
                        // This device can evaluate no policy, so "Unlock" could only
                        // fail forever. Offer the way out instead of leaving Logout as
                        // the single escape from a lock the user cannot satisfy.
                        Button("app_lock_turn_off".localized, action: onDisableLock)
                            .font(.headline)
                            .buttonStyle(.appPrimary())
                            .disabled(isLoggingOut)
                            .accessibilityIdentifier("app_lock_turn_off")

                        Text("app_lock_turn_off_hint".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button("logout".localized, role: .destructive) {
                        guard !isLoggingOut else { return }
                        isLoggingOut = true
                        Task {
                            await onLogout()
                            isLoggingOut = false
                        }
                    }
                    .font(.body.weight(.semibold))
                    .disabled(manager.isAuthenticating || isLoggingOut)
                    .accessibilityIdentifier("app_lock_logout")
                }
            }
            .frame(maxWidth: 420)
            .padding(AppSpacing.xxLarge)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("app_lock_screen")
        .onAppear(perform: refreshLockAvailability)
        // The user may set a device passcode in Settings while we are locked, so
        // re-check every time the app comes back to the foreground.
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            refreshLockAvailability()
        }
    }

    private func refreshLockAvailability() {
        isLockAvailable = checkLockAvailability()
    }
}

private struct LegalReacceptanceView: View {
    @EnvironmentObject private var appState: AppState
    @State private var hasAccepted = false

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
                        VStack(alignment: .leading, spacing: AppSpacing.small) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.title)
                                .foregroundStyle(AppColors.primary)
                                .accessibilityHidden(true)

                            Text("legal_updated_title".localized)
                                .font(.largeTitle.bold())
                                .foregroundStyle(.primary)

                            Text("legal_updated_subtitle".localized)
                                .font(.body)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        VStack(spacing: AppSpacing.medium) {
                            ForEach(appState.requiredLegalDocuments) { document in
                                LegalDocumentReviewCard(document: document)
                            }
                        }

                        Toggle(isOn: $hasAccepted) {
                            Text(appState.requiredLegalDocuments.first?.acceptanceText ?? "legal_accept_fallback".localized)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let error = appState.legalAcceptanceError {
                            Text(error)
                                .font(.footnote)
                                .foregroundStyle(AppColors.error)
                        }
                    }
                    .padding(AppSpacing.xxLarge)
                    .padding(.top, AppSpacing.xxLarge)
                    .padding(.bottom, 110)
                }

                Button {
                    Task { await appState.acceptRequiredLegalDocuments() }
                } label: {
                    ZStack {
                        if appState.isAcceptingLegalDocuments {
                            ProgressView()
                        } else {
                            Text("legal_accept_continue".localized)
                                .font(.headline)
                        }
                    }
                    .foregroundStyle(AppColors.onPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColors.primary)
                .disabled(!hasAccepted || appState.isAcceptingLegalDocuments)
                .accessibilityLabel("legal_accept_continue".localized)
                .padding(AppSpacing.xLarge)
                .background(.bar)
            }
        }
    }
}

private struct LegalDocumentReviewCard: View {
    let document: LegalDocument

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(document.title)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = document.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(summary, id: \.self) { item in
                        Text("• \(item)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let body = document.body?.trimmingCharacters(in: .whitespacesAndNewlines),
               !body.isEmpty {
                DisclosureGroup("legal_full_text".localized) {
                    Text(body)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 8)
                }
                .font(.subheadline)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(shadow: .none)
    }
}
