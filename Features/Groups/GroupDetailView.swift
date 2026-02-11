import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedTab: GroupDetailTab = .expenses

    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
    }

    private var groupTitle: String {
        viewModel.group?.title ?? "Group"
    }

    private var groupDescription: String? {
        guard let description = viewModel.group?.description, !description.isEmpty else { return nil }
        return description
    }

    private var groupInitials: String {
        let words = groupTitle.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private var totalSpend: Int {
        viewModel.expenses.reduce(0) { $0 + $1.totalPaid }
    }

    private var openDebtsCount: Int {
        viewModel.debts.filter { $0.status == .draft || $0.status == .active }.count
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.group == nil {
                ProgressView()
                    .tint(.white)
            } else {
                ScrollView {
                    LazyVStack(spacing: 24) {
                        headerCard

                        statsGrid

                        GroupTabPicker(selectedTab: $selectedTab)
                            .padding(.horizontal, 20)

                        tabContent
                            .padding(.bottom, 20)
                    }
                    .padding(.top, 16)
                }
            }
        }
        .navigationTitle(groupTitle)
        .navigationBarTitleDisplayMode(.inline)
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GroupActionBar(
                selectedTab: selectedTab,
                groupId: groupId,
                members: viewModel.members
            )
        }
        .task {
            await viewModel.fetchGroupDetails()
        }
        .refreshable {
            await viewModel.fetchGroupDetails()
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 56, height: 56)

                    Text(groupInitials)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.black)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(groupTitle)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)

                    if let description = groupDescription {
                        Text(description)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color(hex: "B0B0B0"))
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 0)

                StatusPill(status: viewModel.group?.status)
            }

            HStack(spacing: 8) {
                InfoPill(icon: "person.3.fill", title: "\(viewModel.members.count) members")
                InfoPill(icon: "cart.fill", title: "\(viewModel.expenses.count) expenses")
                InfoPill(icon: "banknote.fill", title: "\(openDebtsCount) debts")
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [Color(hex: "151515"), Color(hex: "0A0A0A")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
        .padding(.horizontal, 20)
    }

    private var statsGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            GroupStatCard(title: "Total Spent", value: formatAmount(totalSpend))
            GroupStatCard(title: "Expenses", value: "\(viewModel.expenses.count)")
            GroupStatCard(title: "Open Debts", value: "\(openDebtsCount)")
            GroupStatCard(title: "Members", value: "\(viewModel.members.count)")
        }
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .expenses:
            ExpensesTabContent(groupId: groupId, expenses: viewModel.expenses)
        case .debts:
            DebtsTabContent(groupId: groupId, debts: viewModel.debts)
        case .bundles:
            BundlesTabContent(groupId: groupId, bundles: viewModel.bundles)
        }
    }
}

private enum GroupDetailTab: String, CaseIterable {
    case expenses = "Expenses"
    case debts = "Debts"
    case bundles = "Bundles"

    var title: String { rawValue }
}

private struct GroupTabPicker: View {
    @Binding var selectedTab: GroupDetailTab

    var body: some View {
        HStack(spacing: 6) {
            ForEach(GroupDetailTab.allCases, id: \.self) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selectedTab = tab
                    }
                } label: {
                    Text(tab.title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(selectedTab == tab ? .black : .white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(selectedTab == tab ? Color.white : Color.clear)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
        }
        .padding(6)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct GroupActionBar: View {
    let selectedTab: GroupDetailTab
    let groupId: Int
    let members: [GroupMember]

    var body: some View {
        VStack(spacing: 10) {
            switch selectedTab {
            case .expenses:
                NavigationLink(destination: CreateExpenseView(groupId: groupId, viewModel: ExpensesViewModel(scope: .group(groupId)), members: members)) {
                    ActionCTA(title: "Add Expense", icon: "plus")
                }
            case .debts:
                NavigationLink(destination: CreateDebtView(groupId: groupId, viewModel: DebtsViewModel(scope: .group(groupId)), members: members)) {
                    ActionCTA(title: "Add Debt", icon: "plus")
                }
            case .bundles:
                NavigationLink(destination: CreateBundleView(viewModel: BundlesViewModel(groupId: groupId))) {
                    ActionCTA(title: "Add Bundle", icon: "plus")
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 12)
        .background(
            AppColors.background.opacity(0.92)
                .overlay(
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 1),
                    alignment: .top
                )
        )
    }
}

private struct ActionCTA: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .bold))
            Text(title)
                .font(.system(size: 16, weight: .black))
                .tracking(0.6)
        }
        .foregroundStyle(.black)
        .frame(maxWidth: .infinity)
        .frame(height: 56)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct StatusPill: View {
    let status: GroupStatus?

    private var text: String {
        status?.title ?? "Active"
    }

    private var color: Color {
        switch status {
        case .archived:
            return .gray
        default:
            return .green
        }
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(1.2)
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color.opacity(0.18))
            .clipShape(Capsule())
    }
}

private struct InfoPill: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))
            Text(title)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(Color.white.opacity(0.8))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.white.opacity(0.08))
        .clipShape(Capsule())
    }
}

private struct GroupStatCard: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Color(hex: "8E8E93"))

            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

// MARK: - Expenses Tab Content

struct ExpensesTabContent: View {
    let groupId: Int
    let expenses: [Expense]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Expenses", subtitle: "Recent activity in this group")
                .padding(.horizontal, 20)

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
                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                            GroupItemCard(
                                icon: "cart.fill",
                                title: expense.title,
                                subtitle: expense.status.title,
                                amount: formatAmount(expense.totalPaid),
                                badge: "Paid"
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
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
            SectionHeader(title: "Debts", subtitle: "Borrowing and repayments")
                .padding(.horizontal, 20)

            if debts.isEmpty {
                ContentUnavailableView {
                    Label("No Debts", systemImage: "banknote")
                } description: {
                    Text("Create a debt to track lending")
                }
                .foregroundStyle(.white)
                .padding(.vertical, 60)
            } else {
                VStack(spacing: 12) {
                    ForEach(debts) { debt in
                        NavigationLink(destination: DebtDetailView(scope: .group(groupId), debtId: debt.id)) {
                            GroupItemCard(
                                icon: "banknote.fill",
                                title: debt.title,
                                subtitle: debt.status.title,
                                amount: formatAmountString(debt.finalizedAmount ?? debt.targetAmount ?? debt.perMemberAmount),
                                badge: debt.mode.title
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
}

// MARK: - Bundles Tab Content

struct BundlesTabContent: View {
    let groupId: Int
    let bundles: [ExpenseBundle]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Bundles", subtitle: "Grouped expenses")
                .padding(.horizontal, 20)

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
                        NavigationLink(destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)) {
                            GroupItemCard(
                                icon: "square.stack.3d.up.fill",
                                title: bundle.title,
                                subtitle: (bundle.note?.isEmpty == false ? bundle.note : nil) ?? bundle.status.title,
                                amount: bundle.expenses != nil ? "\(bundle.expenses?.count ?? 0)" : nil,
                                badge: bundle.status.title
                            )
                            .padding(.horizontal, 20)
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Supporting Components

private struct SectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.6)
                .foregroundStyle(Color(hex: "8E8E93"))

            Text(subtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white.opacity(0.7))
        }
    }
}

private struct GroupItemCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let amount: String?
    let badge: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 44, height: 44)

                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)

                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 6) {
                if let amount = amount {
                    Text(amount)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                }

                Text(badge.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.6))
            }
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private func formatAmount(_ amount: Int) -> String {
    MoneyCodec.currencyString(fromMinorUnits: amount)
}

private func formatAmountString(_ amount: String?) -> String {
    guard let amount, let value = MoneyCodec.minorUnits(fromMajorString: amount) else {
        return "—"
    }
    return formatAmount(value)
}
