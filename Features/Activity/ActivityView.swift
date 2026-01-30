
import SwiftUI

struct ActivityView: View {
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {                    
                    // Activity Feed
                    VStack(spacing: 16) {
                        ActivityInfoCard()
                    }
                    .padding(.horizontal, 24)
                    
                    Spacer()
                }
                .padding(.bottom, 100)
            }
        }
        .navigationTitle("Activity")
        .navigationBarTitleDisplayMode(.large)
    }
}

// MARK: - Activity Info Card

struct ActivityInfoCard: View {
    var body: some View {
        VStack(spacing: 20) {
            // Icon
            ZStack {
                Circle()
                    .fill(.white.opacity(0.1))
                    .frame(width: 80, height: 80)
                
                Image(systemName: "clock.fill")
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .padding(.top, 40)
            
            VStack(spacing: 8) {
                Text("Activity Feed")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                
                Text("Track all your group activities, expenses, debts, and transactions in one place. This feature will show:")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
            }
            
            // Activity Types
            VStack(alignment: .leading, spacing: 12) {
                ActivityTypeRow(icon: "person.3.fill", title: "Group Creation", description: "When you create or join groups")
                
                ActivityTypeRow(icon: "cart.fill", title: "Expenses", description: "New expenses and payments")
                
                ActivityTypeRow(icon: "banknote.fill", title: "Debts", description: "Debt creation and repayments")
                
                ActivityTypeRow(icon: "square.stack.3d.up.fill", title: "Bundles", description: "Bundle creation and updates")
            }
            .padding(20)
            .background(Color(hex: "1C1C1E"))
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .padding(.horizontal, 24)
            
            Text("Your activity history will appear here as you use the app")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color(hex: "8E8E93"))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Activity Type Row

struct ActivityTypeRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.white.opacity(0.1))
                    .frame(width: 44, height: 44)
                
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                
                Text(description)
                    .font(.system(size: 13))
                    .foregroundStyle(Color(hex: "8E8E93"))
            }
            
            Spacer()
        }
    }
}
