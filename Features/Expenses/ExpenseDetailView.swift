import SwiftUI

struct ExpenseDetailView: View {
    let scope: ScopeContext
    let expenseId: Int
    private let seedExpense: Expense?
    @StateObject private var viewModel: ExpensesViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var showPaymentSheet = false

    init(scope: ScopeContext, expense: Expense) {
        self.init(scope: scope, expenseId: expense.id, seedExpense: expense)
    }

    init(scope: ScopeContext, expenseId: Int, seedExpense: Expense? = nil) {
        self.scope = scope
        self.expenseId = expenseId
        self.seedExpense = seedExpense
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: scope))
    }

    private var currentExpense: Expense? {
        viewModel.selectedExpense ?? seedExpense
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            if viewModel.isLoading && currentExpense == nil {
                ProgressView()
                    .tint(.primary)
            } else if let currentExpense {
                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 12) {
                            Text(currentExpense.title)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)

                            Text(MoneyCodec.currencyString(fromMinorUnits: currentExpense.totalPaid))
                                .font(.system(size: 42, weight: .bold))
                                .foregroundStyle(.primary)

                            Text(currentExpense.status.title.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(statusColor(currentExpense.status))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(palette.surfaceAlt)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(palette.border, lineWidth: 1)
                                )
                        }
                        .padding(.top, 20)

                        MoneyFlowTimeline(steps: expenseFlowSteps(for: currentExpense.status))
                            .padding(.horizontal, 24)

                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                Text("split_type".localized + ":")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(AppColors.muted)
                                Spacer()
                                Text(currentExpense.splitType.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }

                            HStack {
                                Text("planned_amount_label".localized + ":")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(AppColors.muted)
                                Spacer()
                                Text(MoneyCodec.currencyString(fromMinorUnits: currentExpense.plannedAmount))
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.primary)
                            }

                            if let remaining = currentExpense.remainingAmount {
                                HStack {
                                    Text("remaining".localized)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(AppColors.muted)
                                    Spacer()
                                    Text(MoneyCodec.currencyString(fromMinorUnits: remaining))
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                }
                            }
                        }
                        .padding(20)
                        .chatCardStyle(cornerRadius: 24)
                        .padding(.horizontal, 24)

                        if let nextStep = expenseNextStep(for: currentExpense.status) {
                            MoneyNextStepCard(
                                title: "next_step".localized,
                                subtitle: nextStep.subtitle,
                                buttonTitle: nextStep.buttonTitle,
                                isLoading: viewModel.isLoading,
                                action: nextStep.action
                            )
                            .padding(.horizontal, 24)
                        }

                        if currentExpense.status == .finalized && suggestedPayAmount == nil {
                            Text("no_open_obligations".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        if currentExpense.status == .closed {
                            Text("expense_closed".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        Spacer(minLength: 16)
                    }
                }
            } else {
                Text("expense_details".localized)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("expense_details".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .sheet(isPresented: $showPaymentSheet, onDismiss: {
            Task {
                await viewModel.fetchExpenseDetails(expenseId: expenseId)
            }
        }) {
            if let currentExpense {
                PayFlowView(
                    scope: scope,
                    allowTargetSelection: false,
                    defaultAmount: suggestedPayAmount,
                    defaultMode: .target,
                    fixedTarget: PayTarget(sourceType: .expense, sourceId: currentExpense.id)
                )
            }
        }
        .task {
            await viewModel.fetchExpenseDetails(expenseId: expenseId)
        }
    }

    private func statusColor(_ status: ExpenseStatus) -> Color {
        switch status {
        case .draft: return AppColors.warning
        case .finalized: return AppColors.primary
        case .settled: return AppColors.success
        case .closed: return .gray
        }
    }

    private func expenseFlowSteps(for status: ExpenseStatus) -> [MoneyFlowStep] {
        let stage: Int
        switch status {
        case .draft: stage = 0
        case .finalized: stage = 1
        case .settled: stage = 2
        case .closed: stage = 3
        }

        let labels = ["status_drafted".localized, "status_finalized".localized, "status_settled".localized, "status_closed".localized]
        return labels.enumerated().map { index, label in
            MoneyFlowStep(
                id: label,
                title: label,
                isDone: index < stage || status == .closed,
                isCurrent: status != .closed && index == stage
            )
        }
    }

    private func expenseNextStep(for status: ExpenseStatus) -> (subtitle: String, buttonTitle: String, action: () -> Void)? {
        guard let currentExpense else { return nil }

        switch status {
        case .draft:
            guard currentExpense.creatorId == currentUserId else { return nil }
            return (
                "finalize_desc".localized,
                "finalize_expense".localized,
                { Task { _ = await viewModel.finalizeExpense(expenseId: currentExpense.id) } }
            )
        case .finalized:
            guard suggestedPayAmount != nil else { return nil }
            return (
                "make_payment_desc".localized,
                "make_payment".localized,
                { showPaymentSheet = true }
            )
        case .settled:
            guard currentExpense.creatorId == currentUserId else { return nil }
            return (
                "close_desc".localized,
                "close_expense".localized,
                { Task { _ = await viewModel.closeExpense(expenseId: currentExpense.id) } }
            )
        case .closed:
            return nil
        }
    }

    private var suggestedPayAmount: Int? {
        guard let currentExpense else { return nil }
        guard let currentUserId else { return nil }
        guard let obligations = currentExpense.obligations, !obligations.isEmpty else { return nil }
        let remaining = obligations.reduce(0) { partial, obligation in
            guard obligation.debtorId == currentUserId || obligation.fromUserId == currentUserId else {
                return partial
            }
            let outstanding = obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0)
            return partial + max(outstanding, 0)
        }
        return remaining > 0 ? remaining : nil
    }
}
