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

        if UserDefaults.standard.string(forKey: "app_theme") == nil {
            UserDefaults.standard.set(AppTheme.dark.rawValue, forKey: "app_theme")
        }
        if UserDefaults.standard.string(forKey: "preferred_pay_currency_code") == nil {
            UserDefaults.standard.set("USD", forKey: "preferred_pay_currency_code")
        }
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
    @AppStorage("app_theme") private var appThemeRaw = AppTheme.dark.rawValue
    @AppStorage("pref_face_id") private var isFaceIDEnabled = true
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

            if shouldShowLockOverlay {
                AppLockOverlay(
                    isAuthenticating: appLockManager.isAuthenticating,
                    errorMessage: appLockManager.errorMessage,
                    onUnlock: {
                        Task { await appLockManager.authenticateIfNeeded() }
                    }
                )
                .zIndex(20)
            }
        }
        .preferredColorScheme((AppTheme(rawValue: appThemeRaw) ?? .dark).colorScheme)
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

    private var shouldShowLockOverlay: Bool {
        !showLaunch &&
        appState.isLoggedIn &&
        appState.isOnboardingComplete &&
        isFaceIDEnabled &&
        appLockManager.isLocked
    }

    private func triggerUnlockIfNeeded() {
        guard !showLaunch else { return }
        guard scenePhase == .active else { return }
        guard shouldShowLockOverlay else { return }

        Task {
            await appLockManager.authenticateIfNeeded()
        }
    }
}

private struct AppLockOverlay: View {
    let isAuthenticating: Bool
    let errorMessage: String?
    let onUnlock: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.82)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(.white)

                Text("unlock_title".localized)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)

                Text(errorMessage ?? "unlock_subtitle".localized)
                    .font(.system(size: 14, weight: .medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.82))
                    .padding(.horizontal, 20)

                Button(action: onUnlock) {
                    HStack(spacing: 8) {
                        if isAuthenticating {
                            ProgressView()
                                .tint(.white)
                        }
                        Text(isAuthenticating ? "unlocking".localized : "unlock_now".localized)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 18)
                    .background(Color.white.opacity(0.16))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .disabled(isAuthenticating)
            }
            .padding(24)
            .frame(maxWidth: 360)
            .background(Color.white.opacity(0.08))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.horizontal, 20)
        }
    }
}
