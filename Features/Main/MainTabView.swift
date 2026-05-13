
import SwiftUI
import UIKit

struct MainTabView: View {
    private enum MainTab: Hashable {
        case home
        case chat
        case activity
        case profile
    }

    @State private var selectedTab: MainTab = .home
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView(onHomeVisibilityChanged: { _ in })
            }
            .tabItem {
                tabLabel(title: "tab_home".localized, systemImage: "house")
            }
            .tag(MainTab.home)

            NavigationStack {
                ChatsView()
            }
            .tabItem {
                tabLabel(title: "chats_title".localized, systemImage: "bubble.left.and.bubble.right")
            }
            .tag(MainTab.chat)

            NavigationStack {
                ActivityView()
            }
            .tabItem {
                tabLabel(title: "activity_title".localized, systemImage: "clock")
            }
            .tag(MainTab.activity)

            NavigationStack {
                ProfileView()
            }
            .tabItem {
                tabLabel(title: "profile_title".localized, systemImage: "person")
            }
            .tag(MainTab.profile)
        }
        .tint(AppColors.primary)
        .onAppear {
            activateChatTabIfNeeded()
            applyRuntimeTabBarTint(for: colorScheme)
            DispatchQueue.main.async {
                applyRuntimeTabBarTint(for: colorScheme)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                applyRuntimeTabBarTint(for: colorScheme)
            }
        }
        .onChange(of: colorScheme) { scheme in
            applyRuntimeTabBarTint(for: scheme)
            DispatchQueue.main.async {
                applyRuntimeTabBarTint(for: scheme)
            }
        }
        .onChange(of: appThemeRaw) { _ in
            applyRuntimeTabBarTint(for: colorScheme)
            DispatchQueue.main.async {
                applyRuntimeTabBarTint(for: colorScheme)
            }
        }
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            activateChatTabIfNeeded()
        }
        .onChange(of: selectedTab) { tab in
            if tab != .chat {
                appState.setActivePushRoutingContext(nil)
            }
        }
    }

    @MainActor
    private func applyRuntimeTabBarTint(for scheme: ColorScheme) {
        let selectedTint = UIColor(AppColors.primary)
        let unselectedTint = UIColor(AppColors.textSecondary)
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()

        let itemAppearance = UITabBarItemAppearance()
        itemAppearance.normal.iconColor = unselectedTint
        itemAppearance.normal.titleTextAttributes = [.foregroundColor: unselectedTint]
        itemAppearance.selected.iconColor = selectedTint
        itemAppearance.selected.titleTextAttributes = [.foregroundColor: selectedTint]
        appearance.stackedLayoutAppearance = itemAppearance
        appearance.inlineLayoutAppearance = itemAppearance
        appearance.compactInlineLayoutAppearance = itemAppearance

        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows {
                window.tintColor = selectedTint
                if let tabBar = findTabBar(in: window) {
                    tabBar.standardAppearance = appearance
                    tabBar.scrollEdgeAppearance = appearance
                    tabBar.tintColor = selectedTint
                    tabBar.unselectedItemTintColor = unselectedTint
                }
            }
        }
    }

    private func findTabBar(in view: UIView) -> UITabBar? {
        if let tabBar = view as? UITabBar {
            return tabBar
        }

        for subview in view.subviews {
            if let tabBar = findTabBar(in: subview) {
                return tabBar
            }
        }

        return nil
    }

    private func activateChatTabIfNeeded() {
        guard appState.pendingChatNavigation != nil else { return }
        selectedTab = .chat
    }

    @ViewBuilder
    private func tabLabel(title: String, systemImage: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage)
                .symbolVariant(.none)
        }
    }
}
