
import SwiftUI

enum Tab: String, CaseIterable {
    case home = "home"
    case groups = "group"
    case stats = "analytics"
    case settings = "settings"
    
    var title: String {
        switch self {
        case .home: return "tab_home".localized
        case .groups: return "tab_groups".localized
        case .stats: return "tab_stats".localized
        case .settings: return "tab_settings".localized
        }
    }
}

struct CustomTabBar: View {
    @Binding var selectedTab: Tab
    
    var body: some View {
        HStack {
            ForEach(Tab.allCases, id: \.self) { tab in
                Spacer()
                Button {
                    withAnimation(.easeInOut) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: getIconName(for: tab))
                            .font(.system(size: 24, weight: .bold)) // HTML font-bold
                            .symbolVariant(selectedTab == tab ? .fill : .none)
                        
                        Text(tab.title)
                            .font(.system(size: 10, weight: .bold)) // text-[10px] font-bold
                            .tracking(0.5) // tracking-tight
                    }
                    .foregroundStyle(selectedTab == tab ? .white : AppColors.mutedDark)
                }
                Spacer()
            }
        }
        .frame(height: 92)
        .padding(.top, 16)
        .background {
            // iOS-like blur effect
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(AppColors.background.opacity(0.85)) // Matches rgba(0,0,0,0.85) in CSS
                .ignoresSafeArea()
        }
        .overlay(
            // Top border
            Rectangle()
                .frame(height: 1)
                .foregroundStyle(Color.white.opacity(0.05)),
            alignment: .top
        )
    }
    
    func getIconName(for tab: Tab) -> String {
        switch tab {
        case .home: return "house"
        case .groups: return "person.3" // material: group
        case .stats: return "chart.bar" // material: analytics
        case .settings: return "gearshape" // material: settings
        }
    }
}
