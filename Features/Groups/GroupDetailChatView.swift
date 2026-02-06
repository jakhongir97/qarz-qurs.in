import SwiftUI

struct GroupDetailChatView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTab: GroupChatTab = .activity
    @State private var showCreateExpense = false
    @State private var showCreateDebt = false
    @State private var showCreateBundle = false
    @State private var showPaySheet = false
    @State private var draftMessage = ""

    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
    }

    private var groupTitle: String {
        viewModel.group?.title ?? "Group"
    }

    private var membersCount: Int {
        viewModel.members.count
    }

    private var totalSpend: Int {
        viewModel.expenses.reduce(0) { $0 + $1.totalPaid }
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var userBalance: Double {
        guard let userId = currentUserId else { return 0 }
        var balance: Double = 0
        for debt in viewModel.debts {
            let amount = parseAmount(debt.finalizedAmount ?? debt.targetAmount ?? debt.perMemberAmount)
            if debt.creatorId == userId {
                balance += amount
            } else if debt.borrowerId == userId {
                balance -= amount
            }
        }
        return balance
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
                        GroupChatSummary(
                            totalSpend: formatAmount(totalSpend),
                            balance: formatSignedAmount(userBalance),
                            onPay: { showPaySheet = true }
                        )
                            .padding(.top, 12)

                        GroupChatTabPicker(selectedTab: $selectedTab)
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
                    Text(groupTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text("\(membersCount) MEMBERS")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(.secondary)
                }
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GroupChatComposer(
                text: $draftMessage,
                onCreateExpense: { showCreateExpense = true },
                onCreateDebt: { showCreateDebt = true },
                onCreateBundle: { showCreateBundle = true },
                onPay: { showPaySheet = true }
            )
        }
        .sheet(isPresented: $showCreateExpense, onDismiss: {
            Task { await viewModel.fetchGroupDetails() }
        }) {
            CreateExpenseView(
                groupId: groupId,
                viewModel: ExpensesViewModel(scope: .group(groupId)),
                members: viewModel.members
            )
        }
        .sheet(isPresented: $showCreateDebt, onDismiss: {
            Task { await viewModel.fetchGroupDetails() }
        }) {
            CreateDebtView(
                groupId: groupId,
                viewModel: DebtsViewModel(scope: .group(groupId)),
                members: viewModel.members
            )
        }
        .sheet(isPresented: $showCreateBundle, onDismiss: {
            Task { await viewModel.fetchGroupDetails() }
        }) {
            CreateBundleView(viewModel: BundlesViewModel(groupId: groupId))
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
        switch selectedTab {
        case .activity:
            if viewModel.expenses.isEmpty {
                ChatEmptyState(title: "No activity yet", subtitle: "Add an expense to get started.")
            } else {
                LazyVStack(spacing: 16) {
                    ChatSectionLabel("Recent")
                    ForEach(viewModel.expenses) { expense in
                        let outgoing = expense.creatorId == currentUserId
                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                            GroupChatBubble(
                                senderLabel: senderLabel(for: expense.creatorId),
                                title: expense.title,
                                amount: formatAmount(expense.totalPaid),
                                subtitle: expense.splitType.title,
                                badge: nil,
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        case .debts:
            if viewModel.debts.isEmpty {
                ChatEmptyState(title: "No debts yet", subtitle: "Add a debt to track borrowing.")
            } else {
                LazyVStack(spacing: 16) {
                    ChatSectionLabel("Debts")
                    ForEach(viewModel.debts) { debt in
                        let outgoing = debt.creatorId == currentUserId
                        let amount = formatSignedAmount(parseAmount(debt.finalizedAmount ?? debt.targetAmount ?? debt.perMemberAmount))
                        NavigationLink(destination: DebtDetailView(scope: .group(groupId), debtId: debt.id)) {
                            GroupChatBubble(
                                senderLabel: senderLabel(for: debt.creatorId),
                                title: debt.title,
                                amount: amount,
                                subtitle: debt.status.title,
                                badge: debt.mode.title.uppercased(),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        case .bundles:
            if viewModel.bundles.isEmpty {
                ChatEmptyState(title: "No bundles yet", subtitle: "Create a bundle to group expenses.")
            } else {
                LazyVStack(spacing: 16) {
                    ChatSectionLabel("Bundles")
                    ForEach(viewModel.bundles) { bundle in
                        let outgoing = bundle.creatorId == currentUserId
                        NavigationLink(destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)) {
                            GroupChatBubble(
                                senderLabel: senderLabel(for: bundle.creatorId),
                                title: bundle.title,
                                amount: "\(bundle.expenses?.count ?? 0) items",
                                subtitle: bundle.status.title,
                                badge: "BUNDLE",
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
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
}

private enum GroupChatTab: String, CaseIterable {
    case activity = "Activity"
    case debts = "Debts"
    case bundles = "Bundles"

    var title: String { rawValue }
}

private struct GroupChatTabPicker: View {
    @Binding var selectedTab: GroupChatTab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(GroupChatTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.title)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(selectedTab == tab ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(selectedTab == tab ? AppColors.surfaceHighlight : Color.clear)
                        )
                }
            }
        }
        .padding(6)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct GroupChatSummary: View {
    let totalSpend: String
    let balance: String
    let onPay: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 16) {
                GroupChatStat(title: "TOTAL GROUP SPEND", value: totalSpend)

                Divider()
                    .frame(height: 44)

                GroupChatStat(title: "YOUR BALANCE", value: balance)
            }

            Button(action: onPay) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                    Text("Send Payment")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(AppColors.surfaceHighlight, lineWidth: 1)
        )
        .padding(.horizontal, 20)
    }
}

private struct GroupChatStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ChatSectionLabel: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(1.6)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.vertical, 4)
    }
}

private struct GroupChatBubble: View {
    let senderLabel: String
    let title: String
    let amount: String
    let subtitle: String?
    let badge: String?
    let isOutgoing: Bool

    var body: some View {
        VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 6) {
            Text(senderLabel)
                .font(.system(size: 9, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 6) {
                if let badge {
                    Text(badge)
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.2)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AppColors.surfaceHighlight)
                        .clipShape(Capsule())
                }

                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(amount)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.primary)

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .background(isOutgoing ? AppColors.surfaceHighlight : AppColors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
    }
}

private struct ChatEmptyState: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

private struct GroupChatComposer: View {
    @Binding var text: String
    let onCreateExpense: () -> Void
    let onCreateDebt: () -> Void
    let onCreateBundle: () -> Void
    let onPay: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Menu {
                Button("Add Expense") { onCreateExpense() }
                Button("Add Debt") { onCreateDebt() }
                Button("Add Bundle") { onCreateBundle() }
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

private func parseAmount(_ amount: String?) -> Double {
    guard let amount else { return 0 }
    return Double(amount) ?? 0
}

private func formatSignedAmount(_ amount: Double) -> String {
    let sign = amount < 0 ? "-" : ""
    let value = abs(Int(amount.rounded()))
    return "\(sign)\(formatAmount(value))"
}

private func formatAmount(_ amount: Int) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.groupingSeparator = " "
    let text = formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
    return "\(text) UZS"
}
