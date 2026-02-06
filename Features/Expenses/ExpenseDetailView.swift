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
                        Text("AMOUNT (UZS)")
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
                            Text("Confirm Payment")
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
            .navigationTitle("Pay Expense")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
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
    @State private var showPaymentSheet = false

    init(scope: ScopeContext, expense: Expense) {
        self.scope = scope
        self.expense = expense
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: scope))
    }

    private var currentExpense: Expense {
        viewModel.selectedExpense ?? expense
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

                        Text("\(currentExpense.totalPaid) UZS")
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

                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Split Type:")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: "8E8E93"))
                            Spacer()
                            Text(currentExpense.splitType.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        HStack {
                            Text("Planned Amount:")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: "8E8E93"))
                            Spacer()
                            Text("\(currentExpense.plannedAmount) UZS")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        if let remaining = currentExpense.remainingAmount {
                            HStack {
                                Text("Remaining:")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                Spacer()
                                Text("\(remaining) UZS")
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
                            Text("PAYMENTS")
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

                    VStack(spacing: 12) {
                        if currentExpense.status == ExpenseStatus.draft {
                            Button {
                                Task {
                                    await viewModel.finalizeExpense(expenseId: currentExpense.id)
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                    Text("Finalize Expense")
                                        .font(.system(size: 17, weight: .bold))
                                }
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }

                            Text("Finalizing will create obligations for participants")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Color(hex: "8E8E93"))
                                .multilineTextAlignment(.center)
                        } else if currentExpense.status == ExpenseStatus.finalized {
                            Button {
                                showPaymentSheet = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "creditcard.fill")
                                        .font(.system(size: 20))
                                    Text("Make Payment")
                                        .font(.system(size: 17, weight: .bold))
                                }
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        } else if currentExpense.status == ExpenseStatus.settled {
                            Button {
                                Task { _ = await viewModel.closeExpense(expenseId: currentExpense.id) }
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "lock.fill")
                                        .font(.system(size: 20))
                                    Text("Close Expense")
                                        .font(.system(size: 17, weight: .bold))
                                }
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                }
            }
        }
        .navigationTitle("Expense Details")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showPaymentSheet) {
            ExpensePaymentView(expenseId: currentExpense.id, viewModel: viewModel)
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
}

private struct ExpensePaymentRow: View {
    let payment: ExpensePayment

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Payment")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)

                if let paidAt = payment.paidAt {
                    Text(paidAt)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color(hex: "8E8E93"))
                }
            }

            Spacer()

            Text("\(payment.amount) UZS")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
