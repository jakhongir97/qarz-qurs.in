import SwiftUI

struct PairChatView: View {
    let pairId: Int
    @StateObject private var viewModel: PairDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState

    @State private var selectedTab: PairChatTab = .activity
    @State private var showCreateExpense = false
    @State private var showCreateDebt = false
    @State private var showPaySheet = false
    @State private var draftMessage = ""

    init(pairId: Int) {
        self.pairId = pairId
        _viewModel = StateObject(wrappedValue: PairDetailViewModel(pairId: pairId))
    }

    private var titleText: String {
        if let other = viewModel.pair?.other?.fullName, !other.isEmpty {
            return other
        }
        if let users = viewModel.pair?.users, let other = users.first(where: { $0.id != viewModel.dueSummary?.actorId }) {
            return other.fullName ?? "Chat"
        }
        return "Chat"
    }

    private var totalSpend: Int {
        viewModel.expenses.reduce(0) { $0 + $1.totalPaid }
    }

    private var totalDue: Int {
        viewModel.dueSummary?.totalDue ?? 0
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.pair == nil {
                ProgressView()
                    .tint(.primary)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 18) {
                        PairSummaryCard(
                            totalSpend: totalSpend,
                            totalDue: totalDue,
                            onPay: { showPaySheet = true }
                        )
                            .padding(.top, 12)

                        PairChatTabPicker(selectedTab: $selectedTab)
                            .padding(.horizontal, 20)

                        chatContent
                            .padding(.horizontal, 20)
                            .padding(.bottom, 20)
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                        .background(AppColors.surface)
                        .clipShape(Circle())
                }
            }

            ToolbarItem(placement: .principal) {
                VStack(spacing: 2) {
                    Text(titleText)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text("DIRECT")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PairChatComposer(
                text: $draftMessage,
                onCreateExpense: { showCreateExpense = true },
                onCreateDebt: { showCreateDebt = true },
                onPay: { showPaySheet = true }
            )
        }
        .sheet(isPresented: $showCreateExpense, onDismiss: {
            Task { await viewModel.fetchPairDetails() }
        }) {
            CreatePairExpenseView(viewModel: ExpensesViewModel(scope: .pair(pairId)))
        }
        .sheet(isPresented: $showCreateDebt, onDismiss: {
            Task { await viewModel.fetchPairDetails() }
        }) {
            CreatePairDebtView(viewModel: DebtsViewModel(scope: .pair(pairId)))
        }
        .sheet(isPresented: $showPaySheet, onDismiss: {
            Task { await viewModel.fetchPairDetails() }
        }) {
            PayFlowView(scope: .pair(pairId), allowTargetSelection: true, defaultAmount: max(totalDue, 0), defaultMode: .all)
        }
        .task { await viewModel.fetchPairDetails() }
        .refreshable { await viewModel.fetchPairDetails() }
    }

    @ViewBuilder
    private var chatContent: some View {
        switch selectedTab {
        case .activity:
            if viewModel.expenses.isEmpty {
                PairEmptyState(title: "No activity yet", subtitle: "Start by adding an expense.")
            } else {
                LazyVStack(spacing: 16) {
                    PairSectionLabel("Recent")
                    ForEach(viewModel.expenses) { expense in
                        let outgoing = expense.creatorId == currentUserId
                        NavigationLink(destination: ExpenseDetailView(scope: .pair(pairId), expense: expense)) {
                            PairChatBubble(
                                title: expense.title,
                                amount: "\(expense.totalPaid) UZS",
                                subtitle: expense.splitType.title,
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        case .debts:
            if viewModel.debts.isEmpty {
                PairEmptyState(title: "No debts yet", subtitle: "Create a debt to track borrowing.")
            } else {
                LazyVStack(spacing: 16) {
                    PairSectionLabel("Debts")
                    ForEach(viewModel.debts) { debt in
                        let outgoing = debt.creatorId == currentUserId
                        NavigationLink(destination: DebtDetailView(scope: .pair(pairId), debtId: debt.id)) {
                            PairChatBubble(
                                title: debt.title,
                                amount: formatDebtAmount(debt),
                                subtitle: debt.status.title,
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func formatDebtAmount(_ debt: Debt) -> String {
        if let value = debt.finalizedAmount ?? debt.targetAmount {
            return "\(value) UZS"
        }
        if let perMember = debt.perMemberAmount {
            return "\(perMember) UZS"
        }
        return "0 UZS"
    }
}

private enum PairChatTab: String, CaseIterable {
    case activity = "Activity"
    case debts = "Debts"
}

private struct PairChatTabPicker: View {
    @Binding var selectedTab: PairChatTab

    var body: some View {
        HStack(spacing: 10) {
            ForEach(PairChatTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.easeInOut) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.rawValue.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(selectedTab == tab ? .black : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(selectedTab == tab ? Color.white : AppColors.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
        }
        .padding(6)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct PairSummaryCard: View {
    let totalSpend: Int
    let totalDue: Int
    let onPay: () -> Void

    private var dueLabel: String {
        totalDue >= 0 ? "You Owe" : "You Are Owed"
    }

    private var dueValue: Int {
        abs(totalDue)
    }

    private var canPay: Bool {
        totalDue > 0
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                PairStat(title: "Total Spent", value: "\(totalSpend) UZS")
                PairStat(title: dueLabel, value: "\(dueValue) UZS")
            }

            Button(action: onPay) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.right.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text(canPay ? "Settle Up" : "All Settled")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .disabled(!canPay)
            .opacity(canPay ? 1.0 : 0.4)
        }
        .padding(20)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

private struct PairStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PairChatBubble: View {
    let title: String
    let amount: String
    let subtitle: String
    let isOutgoing: Bool

    var body: some View {
        VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(amount)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .background(isOutgoing ? AppColors.surfaceHighlight : AppColors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
    }
}

private struct PairSectionLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(1.6)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PairEmptyState: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct PairChatComposer: View {
    @Binding var text: String
    let onCreateExpense: () -> Void
    let onCreateDebt: () -> Void
    let onPay: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Menu {
                Button("Add Expense") { onCreateExpense() }
                Button("Add Debt") { onCreateDebt() }
                Button("Pay") { onPay() }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 34, height: 34)
                    .background(AppColors.surfaceHighlight)
                    .clipShape(Circle())
            }

            TextField("Message or add expense...", text: $text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.primary)
        }
        .padding(12)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(AppColors.background)
    }
}
