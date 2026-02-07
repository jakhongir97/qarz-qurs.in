import SwiftUI
import UIKit

struct GroupDetailChatView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showCreateDraft = false
    @State private var selectedDraftKind: GroupDraftKind = .expense
    @State private var showPaySheet = false
    @State private var draftMessage = ""

    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
    }

    private var groupTitle: String {
        viewModel.group?.title ?? "Group"
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.group == nil {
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
                Text(groupTitle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    NavigationLink(destination: AddMembersView(groupId: groupId, groupViewModel: viewModel)) {
                        Label("Add Members", systemImage: "person.badge.plus")
                    }

                    Button {
                        Task {
                            if await viewModel.archiveGroup() {
                                dismiss()
                            }
                        }
                    } label: {
                        Label("Archive Group", systemImage: "archivebox")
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
                    Image(systemName: "ellipsis")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                        .background(AppColors.surface)
                        .clipShape(Circle())
                }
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
                    },
                    MoneyChatComposerAction(title: "Bundle", systemImage: "square.stack.3d.up.fill") {
                        selectedDraftKind = .bundle
                        showCreateDraft = true
                    }
                ],
                primaryAction: MoneyChatComposerAction(id: "pay", title: "Pay", systemImage: "arrow.up.right.circle.fill") {
                    showPaySheet = true
                }
            )
        }
        .sheet(isPresented: $showCreateDraft, onDismiss: {
            Task { await viewModel.fetchGroupDetails() }
        }) {
            CreateGroupMoneyConversationView(
                groupId: groupId,
                members: viewModel.members,
                initialKind: selectedDraftKind
            )
            .presentationDetents([.height(430), .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(24)
        }
        .sheet(isPresented: $showPaySheet, onDismiss: {
            Task { await viewModel.fetchGroupDetails() }
        }) {
            PayFlowView(scope: .group(groupId))
        }
        .task { await viewModel.fetchGroupDetails() }
        .refreshable { await viewModel.fetchGroupDetails() }
    }

    @ViewBuilder
    private var chatContent: some View {
        if chatItems.isEmpty {
            MoneyChatEmptyState(title: "No activity yet", subtitle: "Add an expense, debt, or bundle to get started.")
        } else {
            LazyVStack(spacing: 14) {
                ForEach(chatItems) { item in
                    switch item {
                    case .expense(let expense):
                        let outgoing = expense.creatorId == currentUserId
                        let detail = expenseDetail(for: expense)
                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: expense.creatorId),
                                title: expense.title,
                                amount: formatCurrency(expenseDisplayAmount(expense)),
                                detail: detail,
                                meta: expenseMeta(for: expense),
                                status: expense.status.title.uppercased(),
                                badge: "EXPENSE",
                                timestamp: timeLabel(expense.createdAt),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    case .debt(let debt):
                        let outgoing = debt.creatorId == currentUserId
                        let detail = debtDetail(for: debt)
                        NavigationLink(destination: DebtDetailView(scope: .group(groupId), debtId: debt.id)) {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: debt.creatorId),
                                title: debt.title,
                                amount: formatCurrency(debtDisplayAmount(debt)),
                                detail: detail,
                                meta: debtMeta(for: debt),
                                status: debt.status.title.uppercased(),
                                badge: "DEBT",
                                timestamp: timeLabel(debt.createdAt),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    case .bundle(let bundle):
                        let outgoing = bundle.creatorId == currentUserId
                        NavigationLink(destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)) {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: bundle.creatorId),
                                title: bundle.title,
                                amount: bundleAmountText(bundle),
                                detail: nil,
                                meta: bundleMeta(for: bundle),
                                status: bundle.status.title.uppercased(),
                                badge: "BUNDLE",
                                timestamp: timeLabel(bundle.createdAt),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var chatItems: [GroupChatItem] {
        let items = viewModel.expenses.map(GroupChatItem.expense)
            + viewModel.debts.map(GroupChatItem.debt)
            + viewModel.bundles.map(GroupChatItem.bundle)
        return items.sorted { chatItemDate($0) < chatItemDate($1) }
    }

    private func chatItemDate(_ item: GroupChatItem) -> Date {
        parseDate(item.createdAt) ?? .distantPast
    }

    private func parseDate(_ isoString: String?) -> Date? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: isoString)
    }

    private enum GroupChatItem: Identifiable {
        case expense(Expense)
        case debt(Debt)
        case bundle(ExpenseBundle)

        var id: String {
            switch self {
            case .expense(let expense): return "expense-\(expense.id)"
            case .debt(let debt): return "debt-\(debt.id)"
            case .bundle(let bundle): return "bundle-\(bundle.id)"
            }
        }

        var creatorId: Int {
            switch self {
            case .expense(let expense): return expense.creatorId
            case .debt(let debt): return debt.creatorId
            case .bundle(let bundle): return bundle.creatorId
            }
        }

        var createdAt: String? {
            switch self {
            case .expense(let expense): return expense.createdAt
            case .debt(let debt): return debt.createdAt
            case .bundle(let bundle): return bundle.createdAt
            }
        }
    }

    private func senderLabel(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "YOU"
        }
        if let member = viewModel.members.first(where: { $0.userId == userId }) {
            if let name = member.fullName, !name.isEmpty {
                return name.uppercased()
            }
        }
        return "MEMBER \(userId)"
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
        let participantCount = expense.participants?.count ?? viewModel.members.count
        let count = max(participantCount, 2)
        return "\(expense.splitType.title) | \(count) people"
    }

    private func debtMeta(for debt: Debt) -> String? {
        return debt.mode.title
    }

    private func bundleAmountText(_ bundle: ExpenseBundle) -> String {
        let count = bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0
        return "\(count) items"
    }

    private func bundleMeta(for bundle: ExpenseBundle) -> String? {
        if let summary = bundle.summary {
            return "Planned \(formatCurrency(summary.totalPlannedAmount))"
        }
        return nil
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
        let fallbackCount = max(viewModel.members.count, 2)
        return total / fallbackCount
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
        guard let date = parseDate(isoString) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
    }
}
