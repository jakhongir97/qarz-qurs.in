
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
            Form {
                Section("Payment Details") {
                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                }
                
                Section("Pay For") {
                    Toggle("Myself", isOn: Binding(
                        get: { selectedPayeeId == nil },
                        set: { if $0 { selectedPayeeId = nil } }
                    ))
                    
                    // In a real app we would list participants here
                    Text("Or select someone to cover")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                Section {
                    Button {
                        Task {
                            if await viewModel.addPayment(groupId: groupId, expenseId: expense.id, amount: amount, payeeId: selectedPayeeId) {
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isLoading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text("Confirm Payment")
                                .frame(maxWidth: .infinity)
                                .bold()
                        }
                    }
                    .disabled(amount.isEmpty || viewModel.isLoading)
                }
            }
            .navigationTitle("Pay Expense")
            .navigationBarTitleDisplayMode(.inline)
            .keyboardToolbar()
            .dismissKeyboardOnTap()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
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
        List {
            Section {
                VStack(spacing: 8) {
                    Text(expense.title)
                        .font(.title)
                        .bold()
                    
                    Text(expense.totalPaid)
                        .font(.largeTitle)
                        .foregroundStyle(.tint)
                    
                    Text("Status: \(expense.status.title)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding()
            }
            
            if expense.status == ExpenseStatus.draft {
                Section {
                    Button {
                        Task {
                            await viewModel.finalizeExpense(groupId: groupId, expenseId: expense.id)
                        }
                    } label: {
                        Label("Finalize Expense", systemImage: "checkmark.circle.fill")
                    }
                } footer: {
                    Text("Finalizing will create obligations for participants.")
                }
            } else if expense.status == ExpenseStatus.finalized {
                Section {
                    Button {
                        showPaymentSheet = true
                    } label: {
                        Label("Make Payment", systemImage: "creditcard.fill")
                    }
                }
            }
        }
        .navigationTitle("Expense Details")
        .sheet(isPresented: $showPaymentSheet) {
            ExpensePaymentView(groupId: groupId, expense: expense, viewModel: viewModel)
        }
    }
}
