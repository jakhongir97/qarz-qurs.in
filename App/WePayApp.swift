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

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void) {
        PushNotificationManager.shared.didReceiveRemoteNotification(userInfo: userInfo)
        completionHandler(.newData)
    }
}

private struct RootView: View {
    @AppStorage("app_theme") private var appThemeRaw = AppTheme.dark.rawValue
    @StateObject private var appState = AppState()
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
        .preferredColorScheme((AppTheme(rawValue: appThemeRaw) ?? .dark).colorScheme)
        .onPreferenceChange(ToolbarLogoFrameKey.self) { frame in
            toolbarLogoFrame = frame
        }
        .onAppear {
            appState.isLaunchHeroActive = showLaunch
            appState.refreshContactsSyncReminder()
        }
    }
}
