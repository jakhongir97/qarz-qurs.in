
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
            .badge(appState.unsettledChatCount)
            .tag(MainTab.chat)

            NavigationStack {
                ActivityView()
            }
            .tabItem {
                Label("activity_title".localized, systemImage: "clock")
            }
            .badge(appState.pendingCashPaymentRequestCount)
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
        .onAppear {
            activateChatTabIfNeeded()
            appState.refreshPendingCashPaymentRequestCount()
        }
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            activateChatTabIfNeeded()
        }
        .onChange(of: appState.capabilities.cashPaymentRecoveryEnabled) { _ in
            appState.refreshPendingCashPaymentRequestCount()
        }
        .onChange(of: selectedTab) { tab in
            if tab != .chat {
                appState.setActivePushRoutingContext(nil)
            }
            // Keep the Activity badge honest whenever the user moves between tabs
            // (e.g. right after confirming a cash settlement inside Activity).
            appState.refreshPendingCashPaymentRequestCount()
        }
    }

    private func activateChatTabIfNeeded() {
        guard appState.pendingChatNavigation != nil else { return }
        selectedTab = .chat
    }
}
