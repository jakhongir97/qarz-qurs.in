import SwiftUI

struct ExpensePaymentView: View {
    let expenseId: Int
    @ObservedObject var viewModel: ExpensesViewModel
    @Environment(\.dismiss) var dismiss

    @State private var amount: String = ""

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                VStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("amount_uzs".localized)
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(Color(hex: "8E8E93"))

                        TextField("", text: $amount, prompt: Text("0").foregroundColor(.white.opacity(0.3)))
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(18)
                            .background(AppColors.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .keyboardType(.decimalPad)
                    }

                    Spacer()

                    Button {
                        Task {
                            if await viewModel.payExpense(expenseId: expenseId, amount: amount) {
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        } else {
                            Text("confirm_payment".localized)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                    }
                    .background(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .disabled(amount.isEmpty || viewModel.isLoading)
                    .opacity(amount.isEmpty ? 0.5 : 1.0)
                }
                .padding(24)
            }
            .navigationTitle("pay_expense".localized)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(Color(hex: "8E8E93"))
                }
            }
        }
    }
}

struct ExpenseDetailView: View {
    let scope: ScopeContext
    let expense: Expense
    @StateObject private var viewModel: ExpensesViewModel
    @EnvironmentObject private var appState: AppState
    @State private var showPaymentSheet = false

    init(scope: ScopeContext, expense: Expense) {
        self.scope = scope
        self.expense = expense
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: scope))
    }

    private var currentExpense: Expense {
        viewModel.selectedExpense ?? expense
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    VStack(spacing: 12) {
                        Text(currentExpense.title)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)

                        Text(MoneyCodec.currencyString(fromMinorUnits: currentExpense.totalPaid))
                            .font(.system(size: 42, weight: .bold))
                            .foregroundStyle(.white)

                        Text(currentExpense.status.title.uppercased())
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(statusColor(currentExpense.status))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(statusColor(currentExpense.status).opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .padding(.top, 20)

                    MoneyFlowTimeline(steps: expenseFlowSteps(for: currentExpense.status))
                        .padding(.horizontal, 24)

                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("split_type".localized + ":")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: "8E8E93"))
                            Spacer()
                            Text(currentExpense.splitType.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        HStack {
                            Text("planned_amount_label".localized + ":")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: "8E8E93"))
                            Spacer()
                            Text(MoneyCodec.currencyString(fromMinorUnits: currentExpense.plannedAmount))
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        if let remaining = currentExpense.remainingAmount {
                            HStack {
                                Text("remaining".localized)
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                Spacer()
                                Text(MoneyCodec.currencyString(fromMinorUnits: remaining))
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .padding(20)
                    .background(AppColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .padding(.horizontal, 24)

                    if !viewModel.payments.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("payments".localized)
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(Color(hex: "8E8E93"))
                                .padding(.horizontal, 24)

                            VStack(spacing: 12) {
                                ForEach(viewModel.payments) { payment in
                                    ExpensePaymentRow(payment: payment)
                                }
                            }
                            .padding(.horizontal, 24)
                        }
                    }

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
        }
        .navigationTitle("expense_details".localized)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaymentSheet, onDismiss: {
            Task {
                await viewModel.fetchExpenseDetails(expenseId: expense.id)
                await viewModel.fetchExpensePayments(expenseId: expense.id)
            }
        }) {
            PayFlowView(
                scope: scope,
                allowTargetSelection: false,
                defaultAmount: suggestedPayAmount,
                defaultMode: .target,
                fixedTarget: PayTarget(sourceType: .expense, sourceId: currentExpense.id)
            )
        }
        .task {
            await viewModel.fetchExpenseDetails(expenseId: expense.id)
            await viewModel.fetchExpensePayments(expenseId: expense.id)
        }
    }

    private func statusColor(_ status: ExpenseStatus) -> Color {
        switch status {
        case .draft: return .orange
        case .finalized: return .blue
        case .settled: return .green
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

private struct ExpensePaymentRow: View {
    let payment: ExpensePayment

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("payment".localized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)

                if let paidAt = payment.paidAt {
                    Text(paidAt)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(hex: "8E8E93"))
                }
            }

            Spacer()

            Text(MoneyCodec.currencyString(fromMinorUnits: payment.amount))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
