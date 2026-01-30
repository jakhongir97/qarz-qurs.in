
import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel = HomeViewModel()
    @EnvironmentObject var appState: AppState
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 40) {
                    // Balance Header
                    VStack(spacing: 8) {
                        Text("TOTAL BALANCE")
                            .font(.system(size: 11, weight: .bold))
                            .tracking(2.0)
                            .foregroundStyle(Color(hex: "8E8E93"))
                        
                        HStack(alignment: .firstTextBaseline, spacing: 0) {
                            Text(String(format: "%.0f", viewModel.stats.totalBalance))
                                .font(.system(size: 54, weight: .heavy))
                                .foregroundStyle(.white)
                            
                            Text(" UZS")
                                .font(.system(size: 20, weight: .heavy))
                                .foregroundStyle(.white.opacity(0.3))
                        }
                    }
                    .padding(.top, 24)
                    
                    // Bento Grid
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                        BentoCard(
                            icon: "arrow.left.arrow.right",
                            title: "Recent Transactions",
                            value: "\(viewModel.stats.recentTransactionsCount)"
                        )
                        
                        BentoCard(
                            icon: "arrow.down.circle",
                            title: "Owe Me",
                            value: "\(viewModel.stats.peopleOweMeCount)"
                        )
                        
                        BentoCard(
                            icon: "clock",
                            title: "Pending Requests",
                            value: "\(viewModel.stats.pendingRequestsCount)"
                        )
                        
                        BentoCard(
                            icon: "arrow.up.circle",
                            title: "I Owe",
                            value: "\(viewModel.stats.iOweCount)"
                        )
                    }
                    .frame(height: 340)
                    .padding(.horizontal, 24)
                    
                    // Recent Activities
                    if !viewModel.obligations.isEmpty {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                Text("RECENT ACTIVITIES")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                
                                Spacer()
                                
                                Text("SEE ALL")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(2.0)
                                    .foregroundStyle(.white.opacity(0.5))
                            }
                            .padding(.horizontal, 28)
                            
                            VStack(spacing: 12) {
                                ForEach(Array(viewModel.obligations.prefix(3))) { obligation in
                                    ActivityRow(obligation: obligation)
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }
                    
                    Spacer(minLength: 120)
                }
            }
        }
        .navigationTitle("Home")
        .task {
            await viewModel.loadData()
        }
        .refreshable {
            await viewModel.loadData()
        }
    }
}

// MARK: - Bento Card

struct BentoCard: View {
    let icon: String
    let title: String
    let value: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(.white.opacity(0.1))
                    .frame(width: 40, height: 40)
                
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.white)
            }
            
            Spacer()
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Color(hex: "8E8E93"))
                
                Text(value)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color(hex: "1C1C1E"))
        .clipShape(RoundedRectangle(cornerRadius: 32))
    }
}

// MARK: - Activity Row

struct ActivityRow: View {
    let obligation: Obligation
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(.white.opacity(0.05))
                    .frame(width: 48, height: 48)
                
                Image(systemName: activityIcon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white)
            }
            
            // Info
            VStack(alignment: .leading, spacing: 2) {
                Text(obligation.sourceType.title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                
                Text(obligation.status.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
            }
            
            Spacer()
            
            // Amount & Time
            VStack(alignment: .trailing, spacing: 2) {
                Text(obligation.amount)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                
                Text(timeAgo)
                    .font(.system(size: 9, weight: .black))
                    .tracking(1.5)
                    .foregroundStyle(Color(hex: "8E8E93"))
                    .textCase(.uppercase)
            }
        }
        .padding(20)
        .background(Color(hex: "1C1C1E"))
        .clipShape(RoundedRectangle(cornerRadius: 32))
    }
    
    private var activityIcon: String {
        switch obligation.sourceType {
        case .expense: return "cart.fill"
        case .debt: return "creditcard.fill"
        case .expenseBundle: return "arrow.down.circle.fill"
        }
    }
    
    private var timeAgo: String {
        "JUST NOW" // In real app, calculate from createdAt
    }
}
