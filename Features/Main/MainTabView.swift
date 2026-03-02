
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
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
        .tint(AppColors.primary)
        .toolbarBackground(.visible, for: .tabBar)
        .toolbarBackground(palette.backgroundAlt, for: .tabBar)
        .toolbarColorScheme(colorScheme, for: .tabBar)
    }
}
