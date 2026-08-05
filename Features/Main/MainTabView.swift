
import SwiftUI

/// The four roots of the shell's tab bar.
///
/// This is deliberately not private: a tab root that wants to send the user to a
/// sibling tab must be able to name it, otherwise it can only push a second copy
/// of that tab's root onto its own stack — which leaves two live instances with
/// independent scroll position, refresh state and badges, and a back button that
/// contradicts the highlighted tab.
enum MainTab: Hashable {
    case home
    case chat
    case activity
    case profile
}

/// Owns the shell's selected tab so any screen inside the shell can hand the user
/// over to a sibling tab instead of re-presenting that tab's content locally.
@MainActor
final class MainTabRouter: ObservableObject {
    @Published var selection: MainTab = .home

    func select(_ tab: MainTab) {
        selection = tab
    }
}

private struct MainTabRouterKey: EnvironmentKey {
    static let defaultValue: MainTabRouter? = nil
}

extension EnvironmentValues {
    /// The shell's tab router, or `nil` when the view is rendered outside the tab
    /// shell (previews, isolated hosting). Reading it is always safe — unlike an
    /// `@EnvironmentObject`, a missing router degrades to a no-op instead of a crash.
    var mainTabRouter: MainTabRouter? {
        get { self[MainTabRouterKey.self] }
        set { self[MainTabRouterKey.self] = newValue }
    }
}

struct MainTabView: View {
    @StateObject private var router = MainTabRouter()
    @EnvironmentObject private var appState: AppState

    var body: some View {
        TabView(selection: $router.selection) {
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
        .environment(\.mainTabRouter, router)
        .onAppear {
            activateChatTabIfNeeded()
            appState.refreshPendingCashPaymentRequestCount()
        }
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            activateChatTabIfNeeded()
        }
        // Was keyed off `capabilities.cashPaymentRecoveryEnabled`, which `/enums`
        // never sends (verified in GetEnumsAction.php) — a constant cannot change,
        // so that observer never fired once. What genuinely arrives late is the
        // identity the count is computed against: `/me` lands after login, and
        // "requests awaiting *my* confirmation" is unanswerable until it does.
        .onChange(of: appState.currentUser?.id) { _ in
            appState.refreshPendingCashPaymentRequestCount()
        }
        .onChange(of: router.selection) { tab in
            if tab != .chat {
                appState.setActivePushRoutingContext(nil)
            }
            // Keep the Activity badge honest whenever the user moves between tabs
            // (e.g. right after confirming a cash settlement inside Activity).
            appState.refreshPendingCashPaymentRequestCount()
        }
        // The one surface for "we could not find out whether you may do that".
        //
        // A protected tap on a cold launch whose `/me` failed is deliberately not
        // fired: `EnsureIdentityVerified` would answer the mutating call with a
        // 403, and the 403 handler clears the parked intent before it runs, so
        // the user's action is lost either way. Not firing it is right — but not
        // firing it *silently* is a dead button, which is what the four call
        // sites (`UsersViewModel`, `ContactsView`, `GroupDetailView`,
        // `ActivityView`) would otherwise show. This says what happened and
        // offers the only thing that helps, once, for all of them.
        .alert(
            "identity_check_failed_title".localized,
            isPresented: Binding(
                get: { appState.identityCheckFailed },
                set: { if !$0 { appState.clearIdentityCheckFailure() } }
            )
        ) {
            Button("retry".localized) {
                appState.clearIdentityCheckFailure()
                appState.fetchMe(force: true)
            }
            Button("cancel".localized, role: .cancel) {
                appState.clearIdentityCheckFailure()
            }
        } message: {
            Text("identity_check_failed_body".localized)
        }
    }

    private func activateChatTabIfNeeded() {
        guard appState.pendingChatNavigation != nil else { return }
        router.select(.chat)
    }
}
