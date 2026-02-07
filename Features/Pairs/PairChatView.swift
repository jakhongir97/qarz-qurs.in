import SwiftUI
import UIKit

struct PairChatView: View {
    let pairId: Int
    @StateObject private var viewModel: PairDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState

    @State private var showCreateDraft = false
    @State private var selectedDraftKind: PairDraftKind = .expense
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
                Text(titleText)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            MoneyChatComposer(
                text: $draftMessage,
                actions: [
                    MoneyChatComposerAction(title: "Expense", systemImage: "cart.fill") {
                        selectedDraftKind = .expense
                        showCreateDraft = true
                    },
                    MoneyChatComposerAction(title: "Debt", systemImage: "creditcard.fill") {
                        selectedDraftKind = .debt
                        showCreateDraft = true
                    }
                ],
                primaryAction: MoneyChatComposerAction(id: "pay", title: "Pay", systemImage: "arrow.up.right.circle.fill") {
                    showPaySheet = true
                }
            )
        }
        .sheet(isPresented: $showCreateDraft, onDismiss: {
            Task { await viewModel.fetchPairDetails() }
        }) {
            CreatePairMoneyConversationView(
                pairId: pairId,
                initialKind: selectedDraftKind
            )
            .presentationDetents([.height(390), .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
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
        if chatItems.isEmpty {
            MoneyChatEmptyState(title: "No activity yet", subtitle: "Add an expense or debt to get started.")
        } else {
            LazyVStack(spacing: 14) {
                ForEach(chatItems) { item in
                    switch item {
                    case .expense(let expense):
                        let outgoing = expense.creatorId == currentUserId
                        let detail = expenseDetail(for: expense)
                        NavigationLink(destination: ExpenseDetailView(scope: .pair(pairId), expense: expense)) {
                            MoneyChatBubble(
                                senderLabel: nil,
                                title: expense.title,
                                amount: formatCurrency(expenseDisplayAmount(expense)),
                                detail: detail,
                                meta: expenseMeta(for: expense),
                                status: expense.status.title.uppercased(),
                                badge: nil,
                                timestamp: timeLabel(expense.createdAt),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    case .debt(let debt):
                        let outgoing = debt.creatorId == currentUserId
                        let detail = debtDetail(for: debt)
                        NavigationLink(destination: DebtDetailView(scope: .pair(pairId), debtId: debt.id)) {
                            MoneyChatBubble(
                                senderLabel: nil,
                                title: debt.title,
                                amount: formatCurrency(debtDisplayAmount(debt)),
                                detail: detail,
                                meta: debtMeta(for: debt),
                                status: debt.status.title.uppercased(),
                                badge: nil,
                                timestamp: timeLabel(debt.createdAt),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var chatItems: [PairChatItem] {
        let items = viewModel.expenses.map(PairChatItem.expense)
            + viewModel.debts.map(PairChatItem.debt)
        return items.sorted { chatItemDate($0) < chatItemDate($1) }
    }

    private func chatItemDate(_ item: PairChatItem) -> Date {
        parseDate(item.createdAt) ?? .distantPast
    }

    private func parseDate(_ isoString: String?) -> Date? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: isoString)
    }

    private enum PairChatItem: Identifiable {
        case expense(Expense)
        case debt(Debt)

        var id: String {
            switch self {
            case .expense(let expense): return "expense-\(expense.id)"
            case .debt(let debt): return "debt-\(debt.id)"
            }
        }

        var createdAt: String? {
            switch self {
            case .expense(let expense): return expense.createdAt
            case .debt(let debt): return debt.createdAt
            }
        }
    }

    private func expenseDisplayAmount(_ expense: Expense) -> Int {
        if expense.totalPaid > 0 { return expense.totalPaid }
        if expense.plannedAmount > 0 { return expense.plannedAmount }
        return 0
    }

    private func debtDisplayAmount(_ debt: Debt) -> Int {
        if let value = parseAmount(debt.finalizedAmount) { return value }
        if let value = parseAmount(debt.targetAmount) { return value }
        if let perMember = parseAmount(debt.perMemberAmount), let count = debt.participants?.count, count > 0 {
            return perMember * count
        }
        if let perMember = parseAmount(debt.perMemberAmount) { return perMember }
        return 0
    }

    private func expenseDetail(for expense: Expense) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        if expense.status == .draft {
            return MoneyChatDetail(text: "Finalize to calculate", tone: .neutral)
        }
        guard let net = netAmount(for: expense, userId: currentUserId) else { return nil }
        return detailLine(for: net)
    }

    private func debtDetail(for debt: Debt) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        if debt.status == .draft {
            return MoneyChatDetail(text: "Finalize to calculate", tone: .neutral)
        }
        guard let net = netAmount(for: debt, userId: currentUserId) else { return nil }
        return detailLine(for: net)
    }

    private func expenseMeta(for expense: Expense) -> String? {
        let count = max(expense.participants?.count ?? 0, 2)
        return "\(expense.splitType.title) | \(count) people"
    }

    private func debtMeta(for debt: Debt) -> String? {
        return debt.mode.title
    }

    private func detailLine(for net: Int) -> MoneyChatDetail {
        if net > 0 {
            return MoneyChatDetail(text: "You are owed \(formatCurrency(net))", tone: .positive)
        }
        if net < 0 {
            return MoneyChatDetail(text: "You owe \(formatCurrency(-net))", tone: .negative)
        }
        return MoneyChatDetail(text: "Settled", tone: .neutral)
    }

    private func netAmount(for expense: Expense, userId: Int) -> Int? {
        if let obligations = expense.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        let total = expenseDisplayAmount(expense)
        guard total > 0 else { return nil }
        guard let share = expenseShareAmount(expense, userId: userId) else { return nil }
        return expense.creatorId == userId ? total - share : -share
    }

    private func netAmount(for debt: Debt, userId: Int) -> Int? {
        if let obligations = debt.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        let total = debtDisplayAmount(debt)
        guard total > 0 else { return nil }
        if debt.borrowerId == userId { return -total }
        if let participants = debt.participants,
           let match = participants.first(where: { $0.userId == userId }),
           let planned = parseAmount(match.plannedAmount) {
            return planned
        }
        return total
    }

    private func expenseShareAmount(_ expense: Expense, userId: Int) -> Int? {
        let total = expenseDisplayAmount(expense)
        guard total > 0 else { return nil }
        if let participants = expense.participants, !participants.isEmpty {
            if let match = participants.first(where: { $0.userId == userId }), let share = match.shareAmount {
                return share
            }
            return total / participants.count
        }
        return total / 2
    }

    private func netAmount(from obligations: [ObligationSnapshot], userId: Int) -> Int? {
        var net = 0
        var involved = false
        for obligation in obligations {
            let amount = obligation.remainingAmount ?? obligation.amount
            if obligation.creditorId == userId || obligation.toUserId == userId {
                net += amount
                involved = true
            }
            if obligation.debtorId == userId || obligation.fromUserId == userId {
                net -= amount
                involved = true
            }
        }
        return involved ? net : nil
    }

    private func parseAmount(_ amount: String?) -> Int? {
        guard let amount else { return nil }
        let sanitized = amount.replacingOccurrences(of: " ", with: "")
        return Int(sanitized)
    }

    private func formatCurrency(_ amount: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        let text = formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
        return "\(text) UZS"
    }

    private func timeLabel(_ isoString: String?) -> String? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }
}
