import SwiftUI
import DebugSwift

@main
struct WePayApp: App {
    @StateObject private var appState = AppState()
    @State private var showLaunch = true

    private let debugSwift = DebugSwift()

    init() {
        debugSwift.setup()
        debugSwift.show()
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
        }
    }
}

