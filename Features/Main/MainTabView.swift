
import SwiftUI

struct MainTabView: View {
    private enum MainTab: Hashable {
        case home
        case chat
        case activity
        case profile
    }

    @State private var selectedTab: MainTab = .home
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(onHomeVisibilityChanged: { _ in })
            }
            .tabItem {
                Label("tab_home".localized, systemImage: "house")
            }
            .tag(MainTab.home)

            NavigationStack {
                ChatsView()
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
        .onAppear(perform: activateChatTabIfNeeded)
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            activateChatTabIfNeeded()
        }
        .onChange(of: selectedTab) { tab in
            if tab != .chat {
                appState.setActivePushRoutingContext(nil)
            }
        }
    }

    private func activateChatTabIfNeeded() {
        guard appState.pendingChatNavigation != nil else { return }
        selectedTab = .chat
    }
}
