import SwiftUI
import UIKit
#if DEBUG
import DebugSwift
#endif

@main
struct QarzQursApp: App {
    @UIApplicationDelegateAdaptor(QarzQursAppDelegate.self) private var appDelegate
#if DEBUG
    private let debugSwift = DebugSwift()
#endif

    init() {
#if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if !arguments.contains("-ui-state-debug") {
            debugSwift.setup()
#if targetEnvironment(simulator)
            debugSwift.show()
#else
            if arguments.contains("-show-debugswift") {
                debugSwift.show()
            }
#endif
        }
#endif
        AppPreferences.bootstrap()
        Self.configureGlobalAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }

    private static func configureGlobalAppearance() {
        let primaryTint = UIColor.label
        let secondaryTint = UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.62)
                : UIColor.black.withAlphaComponent(0.62)
        }
        let navigationBackground = UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? .black
                : .white
        }
        let navigationShadow = UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.10)
                : UIColor.black.withAlphaComponent(0.10)
        }
        let tabBarBackground = UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? .black
                : .white
        }
        let tabBarShadow = UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.10)
                : UIColor.black.withAlphaComponent(0.12)
        }

        let navigationAppearance = UINavigationBarAppearance()
        navigationAppearance.configureWithOpaqueBackground()
        navigationAppearance.backgroundColor = navigationBackground
        navigationAppearance.shadowColor = navigationShadow
        navigationAppearance.titleTextAttributes = [.foregroundColor: UIColor.label]
        navigationAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.label]

        UINavigationBar.appearance().standardAppearance = navigationAppearance
        UINavigationBar.appearance().compactAppearance = navigationAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navigationAppearance
        UINavigationBar.appearance().tintColor = primaryTint

        let tabBarAppearance = UITabBarAppearance()
        if #available(iOS 26.0, *) {
            tabBarAppearance.configureWithTransparentBackground()
            tabBarAppearance.backgroundColor = .clear
            tabBarAppearance.shadowColor = .clear
        } else {
            tabBarAppearance.configureWithOpaqueBackground()
            tabBarAppearance.backgroundColor = tabBarBackground
            tabBarAppearance.shadowColor = tabBarShadow
        }

        let itemAppearance = UITabBarItemAppearance()
        itemAppearance.normal.iconColor = secondaryTint
        itemAppearance.normal.titleTextAttributes = [.foregroundColor: secondaryTint]
        itemAppearance.selected.iconColor = primaryTint
        itemAppearance.selected.titleTextAttributes = [.foregroundColor: primaryTint]
        tabBarAppearance.stackedLayoutAppearance = itemAppearance
        tabBarAppearance.inlineLayoutAppearance = itemAppearance
        tabBarAppearance.compactInlineLayoutAppearance = itemAppearance

        UITabBar.appearance().standardAppearance = tabBarAppearance
        UITabBar.appearance().scrollEdgeAppearance = tabBarAppearance
        UITabBar.appearance().tintColor = primaryTint
        UITabBar.appearance().unselectedItemTintColor = secondaryTint
        UITabBar.appearance().barTintColor = tabBarBackground
        UITabBar.appearance().isTranslucent = false
        UIView.appearance().tintColor = primaryTint

        UITableView.appearance().backgroundColor = .clear
        UITableViewCell.appearance().backgroundColor = .clear
        UICollectionView.appearance().backgroundColor = .clear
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
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var isFaceIDEnabled = true
    @StateObject private var appState = AppState()
    @StateObject private var appLockManager = AppLockManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var showLaunch = true
    @State private var toolbarLogoFrame: CGRect? = nil

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let shouldSkipLaunch =
            arguments.contains("-skip-launch-animation") ||
            arguments.contains("-ui-state-debug")
        _showLaunch = State(initialValue: !shouldSkipLaunch)
    }

    private var appTheme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .system
    }

    private var shouldForceMainTabsInDebug: Bool {
#if DEBUG
        ProcessInfo.processInfo.arguments.contains("-force-main-tabs-debug")
#else
        false
#endif
    }

    private var shouldShowMainTabs: Bool {
        shouldForceMainTabsInDebug || (appState.isLoggedIn && appState.isOnboardingComplete)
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
        } else {
            RequestOTPView()
        }
#else
        if shouldShowMainTabs {
            MainTabView()
        } else {
            RequestOTPView()
        }
#endif
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            rootContent
            .environmentObject(appState)

            if showLaunch {
                LaunchAnimationView(
                    heroTargetFrame: $toolbarLogoFrame,
                    heroEnabled: appState.isLoggedIn && appState.isOnboardingComplete,
                    onFinished: {
                        // remove overlay after it fades out
                        appState.isLaunchHeroActive = false
                        showLaunch = false
                    }
                )
                .transition(.opacity)
                .zIndex(10)
            }
        }
        .preferredColorScheme(appTheme.colorScheme)
        .tint(AppColors.primary)
        .onPreferenceChange(ToolbarLogoFrameKey.self) { frame in
            toolbarLogoFrame = frame
        }
        .onAppear {
            appState.isLaunchHeroActive = showLaunch
            appState.refreshContactsSyncReminder()
            appLockManager.prepareAtLaunch(
                isLoggedIn: appState.isLoggedIn,
                isFaceIDEnabled: isFaceIDEnabled
            )
            triggerUnlockIfNeeded()
        }
        .onChange(of: scenePhase) { phase in
            appLockManager.handleScenePhaseChange(
                phase,
                isLoggedIn: appState.isLoggedIn,
                isFaceIDEnabled: isFaceIDEnabled
            )
            if phase == .active {
                triggerUnlockIfNeeded()
            }
        }
        .onChange(of: appState.isLoggedIn) { isLoggedIn in
            appLockManager.handleSessionChange(
                isLoggedIn: isLoggedIn,
                isFaceIDEnabled: isFaceIDEnabled
            )
            triggerUnlockIfNeeded()
        }
        .onChange(of: isFaceIDEnabled) { enabled in
            appLockManager.handleFaceIDPreferenceChange(
                isFaceIDEnabled: enabled,
                isLoggedIn: appState.isLoggedIn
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
        guard appState.isLoggedIn else { return }
        guard appState.isOnboardingComplete else { return }
        guard isFaceIDEnabled else { return }
        guard appLockManager.isLocked else { return }

        Task {
            await appLockManager.authenticateIfNeeded()
        }
    }
}
