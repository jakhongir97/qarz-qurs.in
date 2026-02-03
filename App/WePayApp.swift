import SwiftUI
import DebugSwift

@main
struct WePayApp: App {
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
            RootView()
        }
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
                if appState.isLoggedIn {
                    MainTabView()
                } else {
                    RequestOTPView()
                }
            }
            .environmentObject(appState)

            if showLaunch {
                LaunchAnimationView(
                    heroTargetFrame: $toolbarLogoFrame,
                    heroEnabled: appState.isLoggedIn,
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
        }
    }
}
