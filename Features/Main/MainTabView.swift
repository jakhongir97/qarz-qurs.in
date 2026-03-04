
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
        .toolbarBackground(.hidden, for: .tabBar)
        .onAppear {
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
    }

    @MainActor
    private func applyRuntimeTabBarTint(for scheme: ColorScheme) {
        let selectedTint = UIColor.label
        let unselectedTint = scheme == .dark
            ? UIColor.white.withAlphaComponent(0.62)
            : UIColor.black.withAlphaComponent(0.62)

        let appearance = UITabBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundColor = .clear
        appearance.shadowColor = .clear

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
                    tabBar.isTranslucent = true
                    tabBar.backgroundColor = .clear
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
}
