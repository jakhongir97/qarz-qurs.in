
import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Tab = .home
    @EnvironmentObject var appState: AppState
    
    enum Tab {
        case home, groups
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack {
                HomeView()
            }
            .tabItem {
                Label("Home", systemImage: "house")
            }
            .tag(Tab.home)
            
            NavigationStack {
                GroupsListView()
            }
            .tabItem {
                Label("Groups", systemImage: "bubble.left.and.bubble.right")
            }
            .tag(Tab.groups)
        }
        .tint(.primary)
    }
}
