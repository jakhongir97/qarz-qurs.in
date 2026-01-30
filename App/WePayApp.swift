
import SwiftUI

@main
struct WePayApp: App {
    @StateObject var appState = AppState()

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


