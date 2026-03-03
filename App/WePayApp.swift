import SwiftUI
import UIKit
#if DEBUG
import DebugSwift
#endif

@main
struct WePayApp: App {
    @UIApplicationDelegateAdaptor(WePayAppDelegate.self) private var appDelegate
#if DEBUG
    private let debugSwift = DebugSwift()
#endif

    init() {
#if DEBUG
        debugSwift.setup()
        debugSwift.show()
#endif
        AppPreferences.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

final class WePayAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        PushNotificationManager.shared.configure()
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

}

private struct RootView: View {
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var isFaceIDEnabled = true
    @StateObject private var appState = AppState()
    @StateObject private var appLockManager = AppLockManager.shared
    @Environment(\.scenePhase) private var scenePhase
    @State private var showLaunch = true
    @State private var toolbarLogoFrame: CGRect? = nil

    var body: some View {
        ZStack {
            Group {
                if appState.isLoggedIn && appState.isOnboardingComplete {
                    MainTabView()
                } else {
                    RequestOTPView()
                }
            }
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
        .preferredColorScheme((AppTheme(rawValue: appThemeRaw) ?? .system).colorScheme)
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
