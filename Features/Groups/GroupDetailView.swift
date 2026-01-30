
import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @Environment(\.dismiss) var dismiss
    @State private var selectedTab = "Expenses"
    
    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
    }
    
    // Calculate stats from real data
    private var totalSpend: String {
        let total = viewModel.expenses.reduce(0) { sum, expense in
            sum + expense.totalPaid
        }
        return String(format: "$%.2f", Double(total))
    }
    
    private var yourDebt: String {
        // This would need current user ID to calculate properly
        // For now, sum all open obligations
        let total = viewModel.debts.filter { $0.status == .active }.reduce(0.0) { sum, debt in
            sum + (Double(debt.targetAmount ?? "0") ?? 0.0)
        }
        return String(format: "$%.2f", total)
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            if viewModel.isLoading {
                ProgressView()
                    .tint(.white)
            } else {
                ScrollView {
                    VStack(spacing: 24) {
                        // Header Stats & Tabs
                        VStack(spacing: 0) {
                            // Member count
                            HStack {
                                Text("\(viewModel.members.count) members • \(viewModel.group?.status.title ?? "Active")")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                Spacer()
                            }
                            .padding(.horizontal, 24)
                            .padding(.top, 16)
                            .padding(.bottom, 24)
                            
                            // Stats Grid
                            HStack(spacing: 16) {
                                StatsCard(title: "TOTAL SPEND", amount: totalSpend, textColor: .white)
                                StatsCard(title: "YOUR DEBT", amount: yourDebt, textColor: .gray)
                            }
                            .padding(.horizontal, 24)
                            .padding(.bottom, 32)
                            
                            // Tabs
                            HStack(spacing: 4) {
                                TabButton(title: "Expenses", isSelected: selectedTab == "Expenses") { selectedTab = "Expenses" }
                                TabButton(title: "Bundles", isSelected: selectedTab == "Bundles") { selectedTab = "Bundles" }
                                TabButton(title: "Debts", isSelected: selectedTab == "Debts") { selectedTab = "Debts" }
                            }
                            .padding(6)
                            .background(Color(hex: "1C1C1E"))
                            .cornerRadius(20)
                            .padding(.horizontal, 24)
                            .padding(.bottom, 32)
                        }
                        
                        // Main Content - Tab-based
                        VStack(spacing: 24) {
                            if selectedTab == "Expenses" {
                                ExpensesTabContent(groupId: groupId, expenses: viewModel.expenses)
                            } else if selectedTab == "Debts" {
                                DebtsTabContent(groupId: groupId, debts: viewModel.debts)
                            } else {
                                BundlesTabContent(bundles: viewModel.bundles)
                            }
                        }
                        .padding(.bottom, 100)
                    }
                }
                
                // Floating Button - Adaptive to selected tab
                VStack {
                    Spacer()
                    
                    if selectedTab == "Expenses" {
                        NavigationLink(destination: CreateExpenseView(groupId: groupId, viewModel: ExpensesViewModel(groupId: groupId), members: viewModel.members)) {
                            HStack(spacing: 8) {
                                Image(systemName: "plus")
                                    .font(.system(size: 24, weight: .bold))
                                Text("ADD EXPENSE")
                                    .font(.system(size: 16, weight: .black))
                                    .tracking(0.5)
                            }
                            .foregroundStyle(.black)
                            .frame(width: 200, height: 60)
                            .background(Color.white)
                            .cornerRadius(30)
                            .shadow(color: .white.opacity(0.1), radius: 10, x: 0, y: 5)
                        }
                        .padding(.bottom, 20)
                    } else if selectedTab == "Debts" {
                        NavigationLink(destination: CreateDebtView(groupId: groupId, viewModel: DebtsViewModel(groupId: groupId), members: viewModel.members)) {
                            HStack(spacing: 8) {
                                Image(systemName: "plus")
                                    .font(.system(size: 24, weight: .bold))
                                Text("ADD DEBT")
                                    .font(.system(size: 16, weight: .black))
                                    .tracking(0.5)
                            }
                            .foregroundStyle(.black)
                            .frame(width: 200, height: 60)
                            .background(Color.white)
                            .cornerRadius(30)
                            .shadow(color: .white.opacity(0.1), radius: 10, x: 0, y: 5)
                        }
                        .padding(.bottom, 20)
                    } else if selectedTab == "Bundles" {
                        NavigationLink(destination: CreateBundleView(viewModel: BundlesViewModel(groupId: groupId))) {
                            HStack(spacing: 8) {
                                Image(systemName: "plus")
                                    .font(.system(size: 24, weight: .bold))
                                Text("ADD BUNDLE")
                                    .font(.system(size: 16, weight: .black))
                                    .tracking(0.5)
                            }
                            .foregroundStyle(.black)
                            .frame(width: 200, height: 60)
                            .background(Color.white)
                            .cornerRadius(30)
                            .shadow(color: .white.opacity(0.1), radius: 10, x: 0, y: 5)
                        }
                        .padding(.bottom, 20)
                    }
                }
            }
        }
        .navigationTitle(viewModel.group?.title ?? "Group")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
             ToolbarItem(placement: .primaryAction) {
                Menu {
                    NavigationLink(destination: AddMembersView(groupId: groupId, groupViewModel: viewModel)) {
                        Label("Add Members", systemImage: "person.badge.plus")
                    }
                    
                    Button(role: .destructive) {
                        Task {
                            if await viewModel.leaveGroup() {
                                dismiss()
                            }
                        }
                    } label: {
                        Label("Leave Group", systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(.white)
                }
            }
        }
        .task {
            await viewModel.fetchGroupDetails()
        }
        .refreshable {
            await viewModel.fetchGroupDetails()
        }
    }
}

// MARK: - Expenses Tab Content

struct ExpensesTabContent: View {
    let groupId: Int
    let expenses: [Expense]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Expenses")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(hex: "8E8E93"))
                Spacer()
            }
            .padding(.horizontal, 24)
            
            if expenses.isEmpty {
                ContentUnavailableView {
                    Label("No Expenses", systemImage: "cart")
                } description: {
                    Text("Create an expense to get started")
                }
                .foregroundStyle(.white)
                .padding(.vertical, 60)
            } else {
                VStack(spacing: 12) {
                    ForEach(expenses) { expense in
                        NavigationLink(destination: ExpenseDetailView(groupId: groupId, expense: expense)) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(expense.title)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white)
                                    
                                    Text(expense.status.title)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Color(hex: "8E8E93"))
                                }
                                
                                Spacer()
                                
                                Text("\(expense.totalPaid) UZS")
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .padding(16)
                            .background(Color(hex: "1C1C1E"))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
        }
    }
}

// MARK: - Debts Tab Content

struct DebtsTabContent: View {
    let groupId: Int
    let debts: [Debt]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Debts")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(hex: "8E8E93"))
                Spacer()
            }
            .padding(.horizontal, 24)
            
            if debts.isEmpty {
                ContentUnavailableView {
                    Label("No Debts", systemImage: "banknote")
                } description: {
                    Text("Create a debt to track group lending")
                }
                .foregroundStyle(.white)
                .padding(.vertical, 60)
            } else {
                VStack(spacing: 12) {
                    ForEach(debts) { debt in
                        NavigationLink(destination: DebtDetailView(debtId: debt.id, viewModel: DebtsViewModel(groupId: groupId))) {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(debt.title)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(.white)
                                    
                                    Text(debt.status.title)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Color(hex: "8E8E93"))
                                }
                                
                                Spacer()
                                
                                if let amount = debt.targetAmount {
                                    Text("\(amount) UZS")
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }
                            .padding(16)
                            .background(Color(hex: "1C1C1E"))
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                        }
                    }
                }
                .padding(.horizontal, 24)
            }
        }
    }
}

// MARK: - Bundles Tab Content

struct BundlesTabContent: View {
    let bundles: [ExpenseBundle]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("Bundles")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color(hex: "8E8E93"))
                Spacer()
            }
            .padding(.horizontal, 24)
            
            if bundles.isEmpty {
                ContentUnavailableView {
                    Label("No Bundles", systemImage: "square.stack.3d.up")
                } description: {
                    Text("Expense bundles will appear here")
                }
                .foregroundStyle(.white)
                .padding(.vertical, 60)
            } else {
                VStack(spacing: 12) {
                    ForEach(bundles) { bundle in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(bundle.title)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.white)
                                
                                if let note = bundle.note, !note.isEmpty {
                                    Text(note)
                                        .font(.system(size: 13))
                                        .foregroundStyle(Color(hex: "8E8E93"))
                                        .lineLimit(1)
                                }
                                
                                Text(bundle.status.title)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(bundle.status == .open ? .orange : .green)
                            }
                            
                            Spacer()
                            
                            if let expenses = bundle.expenses {
                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("\(expenses.count)")
                                        .font(.system(size: 20, weight: .bold))
                                        .foregroundStyle(.white)
                                    Text("expenses")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Color(hex: "8E8E93"))
                                }
                            }
                        }
                        .padding(16)
                        .background(Color(hex: "1C1C1E"))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(.horizontal, 24)
            }
        }
    }
}

// MARK: - Supporting Components

struct StatsCard: View {
    let title: String
    let amount: String
    let textColor: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(Color(hex: "8E8E93"))
            
            Text(amount)
                .font(.system(size: 24, weight: .bold))
                .foregroundStyle(textColor)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(Color(hex: "1C1C1E"))
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}

struct TabButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(isSelected ? .black : .white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(isSelected ? Color.white : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        }
    }
}
