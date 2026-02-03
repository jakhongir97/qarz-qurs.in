
import SwiftUI

struct ExpensePaymentView: View {
    let groupId: Int
    let expense: Expense
    @ObservedObject var viewModel: ExpensesViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var amount: String = ""
    @State private var selectedPayeeId: Int?
    
    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()
                
                VStack(spacing: 24) {
                    // Amount Input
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
                    
                    // Pay For Myself toggle
                    HStack {
                        Text("Pay for myself")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(.white)
                        
                        Spacer()
                        
                        Toggle("", isOn: Binding(
                            get: { selectedPayeeId == nil },
                            set: { if $0 { selectedPayeeId = nil } }
                        ))
                        .tint(.white)
                    }
                    .padding(18)
                    .background(AppColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    
                    Spacer()
                    
                    // Submit Button
                    Button {
                        Task {
                            if await viewModel.addPayment(groupId: groupId, expenseId: expense.id, amount: amount, payeeId: selectedPayeeId) {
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
    let groupId: Int
    let expense: Expense
    @StateObject private var viewModel: ExpensesViewModel
    @State private var showPaymentSheet = false
    
    init(groupId: Int, expense: Expense) {
        self.groupId = groupId
        self.expense = expense
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(groupId: groupId))
    }
    
    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()
            
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    VStack(spacing: 12) {
                        Text(expense.title)
                            .font(.system(size: 28, weight: .bold))
                            .foregroundStyle(.white)
                        
                        Text("\(expense.totalPaid) UZS")
                            .font(.system(size: 42, weight: .bold))
                            .foregroundStyle(.white)
                        
                        // Status Badge
                        Text(expense.status.title.uppercased())
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.5)
                            .foregroundStyle(expense.status == .draft ? .orange : .green)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background((expense.status == .draft ? Color.orange : Color.green).opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .padding(.top, 20)
                    
                    // Info Card
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Text("Split Type:")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: "8E8E93"))
                            Spacer()
                            Text(expense.splitType.title)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        
                        HStack {
                            Text("Planned Amount:")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(Color(hex: "8E8E93"))
                            Spacer()
                            Text("\(expense.plannedAmount) UZS")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(20)
                    .background(AppColors.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 24))
                    .padding(.horizontal, 24)
                    
                    // Actions
                    VStack(spacing: 12) {
                        if expense.status == ExpenseStatus.draft {
                            Button {
                                Task {
                                    await viewModel.finalizeExpense(groupId: groupId, expenseId: expense.id)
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
                        } else if expense.status == ExpenseStatus.finalized {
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
            ExpensePaymentView(groupId: groupId, expense: expense, viewModel: viewModel)
        }
    }
}
