import SwiftUI
import DebugSwift

@main
struct WePayApp: App {
    @AppStorage("app_theme") private var appThemeRaw = AppTheme.dark.rawValue
    @StateObject private var appState = AppState()
    @State private var showLaunch = true

    private let debugSwift = DebugSwift()

    init() {
        debugSwift.setup()
        debugSwift.show()

        if UserDefaults.standard.string(forKey: "app_theme") == nil {
            UserDefaults.standard.set(AppTheme.dark.rawValue, forKey: "app_theme")
        }
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                Group {
                    if appState.isLoggedIn {
                        MainTabView()
                    } else {
                        RequestOTPView()
                    }
                }
                .environmentObject(appState)

                if showLaunch {
                    LaunchAnimationView {
                        // remove overlay after it fades out
                        showLaunch = false
                    }
                    .transition(.opacity)
                    .zIndex(10)
                }
            }
            .preferredColorScheme((AppTheme(rawValue: appThemeRaw) ?? .dark).colorScheme)
        }
    }
}
