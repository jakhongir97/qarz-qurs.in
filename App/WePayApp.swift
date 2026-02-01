import SwiftUI
import DebugSwift

@main
struct WePayApp: App {
    @StateObject private var appState = AppState()
    
    private let debugSwift = DebugSwift()
    
    init() {
        debugSwift.setup()
        debugSwift.show()
    }

    var body: some Scene {
        WindowGroup {
            if appState.isLoggedIn {
                MainTabView()
                    .environmentObject(appState)
            } else {
                RequestOTPView()
                    .environmentObject(appState)
            }
        }
    }
}


