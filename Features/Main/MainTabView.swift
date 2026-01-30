
import SwiftUI

struct MainTabView: View {
    @State private var selectedTab: Tab = .home
    @EnvironmentObject var appState: AppState
    
    enum Tab {
        case home, groups, stats, settings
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
            
            NavigationStack {
                ActivityView()
            }
            .tabItem {
                Label("Activity", systemImage: "clock")
            }
            .tag(Tab.stats)
            
            NavigationStack {
                ProfileView()
            }
            .tabItem {
                Label("Profile", systemImage: "person.circle")
            }
            .tag(Tab.settings)
        }
        .accentColor(.white) // Ensure selected tab is white in dark mode
    }
}
