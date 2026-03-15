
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
        .modifier(TabBarToolbarBackgroundModifier())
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
        let selectedTint = UIColor.label
        let unselectedTint = scheme == .dark
            ? UIColor.white.withAlphaComponent(0.62)
            : UIColor.black.withAlphaComponent(0.62)
        let tabBarBackground = scheme == .dark ? UIColor.black : UIColor.white
        let tabBarShadow = scheme == .dark
            ? UIColor.white.withAlphaComponent(0.10)
            : UIColor.black.withAlphaComponent(0.12)

        let appearance = UITabBarAppearance()
        if #available(iOS 26.0, *) {
            appearance.configureWithTransparentBackground()
            appearance.backgroundColor = .clear
            appearance.shadowColor = .clear
        } else {
            appearance.configureWithOpaqueBackground()
            appearance.backgroundColor = tabBarBackground
            appearance.shadowColor = tabBarShadow
        }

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
                    if #available(iOS 26.0, *) {
                        tabBar.isTranslucent = true
                        tabBar.backgroundColor = .clear
                        tabBar.barTintColor = .clear
                    } else {
                        tabBar.isTranslucent = false
                        tabBar.backgroundColor = tabBarBackground
                        tabBar.barTintColor = tabBarBackground
                    }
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
}

private struct TabBarToolbarBackgroundModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.toolbarBackground(.hidden, for: .tabBar)
        } else {
            content.toolbarBackground(.visible, for: .tabBar)
        }
    }
}
