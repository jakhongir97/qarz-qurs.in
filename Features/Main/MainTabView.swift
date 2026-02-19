
import SwiftUI

struct MainTabView: View {
    private enum MainTab: Hashable {
        case home
        case chat
        case activity
        case profile
    }

    @State private var selectedTab: MainTab = .home
    @State private var homeHideBottomButtons = false
    @State private var chatHideBottomButtons = false

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(
                    hideBottomButtons: $homeHideBottomButtons,
                    onHomeVisibilityChanged: { _ in }
                )
            }
            .tabItem {
                Label("tab_home".localized, systemImage: "house")
            }
            .tag(MainTab.home)

            NavigationStack {
                ChatsView(hideBottomButtons: $chatHideBottomButtons)
            }
            .tabItem {
                Label("chats_title".localized, systemImage: "bubble.left.and.bubble.right")
            }
            .tag(MainTab.chat)

            NavigationStack {
                ActivityView()
            }
            .tabItem {
                Label("activity_title".localized, systemImage: "clock")
            }
            .tag(MainTab.activity)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("profile_title".localized, systemImage: "person")
            }
            .tag(MainTab.profile)
        }
    }
}
