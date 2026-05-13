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
        if arguments.contains("-show-debugswift"),
           !arguments.contains("-ui-state-debug") {
            debugSwift.setup()
            debugSwift.show()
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

    static func configureGlobalAppearance() {
        let primaryTint = UIColor(AppColors.primary)
        let secondaryTint = UIColor(AppColors.textSecondary)
        let navigationBackground = UIColor(AppColors.background)
        let navigationShadow = UIColor(AppColors.border)
        let navigationAppearance = UINavigationBarAppearance()
        navigationAppearance.configureWithOpaqueBackground()
        navigationAppearance.backgroundColor = navigationBackground
        navigationAppearance.shadowColor = navigationShadow
        navigationAppearance.titleTextAttributes = [.foregroundColor: UIColor.label]
        navigationAppearance.largeTitleTextAttributes = [.foregroundColor: UIColor.label]
        clearBarButtonBackgrounds(on: navigationAppearance)

        UINavigationBar.appearance().standardAppearance = navigationAppearance
        UINavigationBar.appearance().compactAppearance = navigationAppearance
        UINavigationBar.appearance().scrollEdgeAppearance = navigationAppearance
        UINavigationBar.appearance().tintColor = primaryTint
        clearGlobalBarButtonBackgrounds()

        let tabBarAppearance = UITabBarAppearance()
        tabBarAppearance.configureWithDefaultBackground()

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
        UIView.appearance().tintColor = primaryTint

        UITableView.appearance().backgroundColor = .clear
        UITableViewCell.appearance().backgroundColor = .clear
        UICollectionView.appearance().backgroundColor = .clear
    }

    private static func clearBarButtonBackgrounds(on appearance: UINavigationBarAppearance) {
        let buttonAppearance = UIBarButtonItemAppearance(style: .plain)
        let prominentAppearance = UIBarButtonItemAppearance(style: .plain)
        let doneAppearance = UIBarButtonItemAppearance(style: .done)
        let backAppearance = UIBarButtonItemAppearance(style: .plain)

        [
            buttonAppearance,
            prominentAppearance,
            doneAppearance,
            backAppearance
        ].forEach(clearBarButtonBackground)

        appearance.buttonAppearance = buttonAppearance
        appearance.prominentButtonAppearance = prominentAppearance
        appearance.doneButtonAppearance = doneAppearance
        appearance.backButtonAppearance = backAppearance
    }

    private static func clearBarButtonBackground(_ appearance: UIBarButtonItemAppearance) {
        let transparentImage = transparentBarButtonImage
        [
            appearance.normal,
            appearance.highlighted,
            appearance.disabled,
            appearance.focused
        ].forEach { state in
            state.backgroundImage = transparentImage
            state.backgroundImagePositionAdjustment = .zero
        }
    }

    private static func clearGlobalBarButtonBackgrounds() {
        let transparentImage = transparentBarButtonImage
        let appearance = UIBarButtonItem.appearance()
        [
            UIControl.State.normal,
            .highlighted,
            .disabled,
            .selected
        ].forEach { state in
            appearance.setBackgroundImage(transparentImage, for: state, barMetrics: .default)
            appearance.setBackgroundImage(transparentImage, for: state, style: .plain, barMetrics: .default)
            appearance.setBackgroundImage(transparentImage, for: state, style: .done, barMetrics: .default)
        }
    }

    private static var transparentBarButtonImage: UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1))
        return renderer.image { context in
            UIColor.clear.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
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
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    @AppStorage(AppPreferenceKey.appAppearance) private var appAppearanceRaw = AppPreferenceDefaults.appAppearance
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
        AppTheme(rawValue: appThemeRaw) ?? .classic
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
                .environment(\.authLaunchAnimationActive, showLaunch)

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
                .zIndex(10)
            }

            if appState.requiresLegalAcceptance && !showLaunch {
                LegalReacceptanceView()
                    .environmentObject(appState)
                    .transition(.opacity)
                    .zIndex(20)
            }
        }
        .preferredColorScheme(appAppearance.colorScheme)
        .tint(AppColors.primary)
        .onPreferenceChange(ToolbarLogoFrameKey.self) { frame in
            toolbarLogoFrame = frame
        }
        .onAppear {
            applyWindowInterfaceStyle()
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
        .onChange(of: appThemeRaw) { _ in
            QarzQursApp.configureGlobalAppearance()
            applyWindowInterfaceStyle()
        }
        .onChange(of: appAppearanceRaw) { _ in
            QarzQursApp.configureGlobalAppearance()
            applyWindowInterfaceStyle()
        }
    }

    private func triggerUnlockIfNeeded() {
        guard !showLaunch else { return }
        guard scenePhase == .active else { return }
        guard appState.requiresAuthenticatedSession else { return }
        guard isFaceIDEnabled else { return }
        guard appLockManager.isLocked else { return }

        Task {
            await appLockManager.authenticateIfNeeded()
        }
    }

    @MainActor
    private func applyWindowInterfaceStyle() {
        let interfaceStyle: UIUserInterfaceStyle
        switch appAppearance {
        case .system:
            interfaceStyle = .unspecified
        case .light:
            interfaceStyle = .light
        case .dark:
            interfaceStyle = .dark
        }

        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                window.overrideUserInterfaceStyle = interfaceStyle
            }
        }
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
                    VStack(alignment: .leading, spacing: 18) {
                        VStack(alignment: .leading, spacing: 8) {
                            Image(systemName: "doc.text.magnifyingglass")
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(AppColors.primary)

                            Text("Updated terms")
                                .font(.system(size: 28, weight: .bold, design: .rounded))
                                .foregroundStyle(.primary)

                            Text("Review and accept the latest Qarz-Qurs terms before continuing.")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        VStack(spacing: 12) {
                            ForEach(appState.requiredLegalDocuments) { document in
                                LegalDocumentReviewCard(document: document)
                            }
                        }

                        Toggle(isOn: $hasAccepted) {
                            Text(appState.requiredLegalDocuments.first?.acceptanceText ?? "I have read and accept the required terms.")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .toggleStyle(.switch)

                        if let error = appState.legalAcceptanceError {
                            Text(error)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(AppColors.error)
                        }
                    }
                    .padding(24)
                    .padding(.top, 28)
                    .padding(.bottom, 110)
                }

                Button {
                    Task { await appState.acceptRequiredLegalDocuments() }
                } label: {
                    ZStack {
                        if appState.isAcceptingLegalDocuments {
                            ProgressView()
                                .tint(AppColors.background)
                        } else {
                            Text("Accept and continue")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(AppColors.primary)
                    .foregroundStyle(AppColors.background)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .opacity(hasAccepted ? 1 : 0.5)
                }
                .disabled(!hasAccepted || appState.isAcceptingLegalDocuments)
                .padding(20)
                .background(.ultraThinMaterial)
            }
        }
    }
}

private struct LegalDocumentReviewCard: View {
    let document: LegalDocument

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(document.title)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let summary = document.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(summary, id: \.self) { item in
                        Text("- \(item)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            if let body = document.body?.trimmingCharacters(in: .whitespacesAndNewlines),
               !body.isEmpty {
                DisclosureGroup("Full text") {
                    Text(body)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .padding(.top, 8)
                }
                .font(.system(size: 13, weight: .semibold))
            }
        }
        .padding(16)
        .background(.regularMaterial)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.10), lineWidth: 1)
        )
    }
}
