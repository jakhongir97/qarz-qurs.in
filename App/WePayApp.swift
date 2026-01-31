import SwiftUI
import DebugSwift

@main
struct WePayApp: App {
    @StateObject private var appState = AppState()
    
    #if DEBUG
    private let debugSwift = DebugSwift()
    #endif
    
    init() {
        #if DEBUG
        debugSwift.setup()
        debugSwift.show()
        #endif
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


