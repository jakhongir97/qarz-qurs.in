
import SwiftUI

struct CreateExpenseView: View {
    let groupId: Int
    @ObservedObject var viewModel: ExpensesViewModel
    @Environment(\.dismiss) var dismiss
    
    @State private var title: String = ""
    @State private var amount: String = ""
    @State private var splitType: SplitType = .equal
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Expense Details")) {
                    TextField("Title", text: $title)
                    
                    TextField("Amount", text: $amount)
                        .keyboardType(.decimalPad)
                    
                    Picker("Split Type", selection: $splitType) {
                        ForEach(SplitType.allCases, id: \.self) { type in
                            Text(type.title.capitalized).tag(type)
                        }
                    }
                }
                
                Section {
                    Button(action: {
                        Task {
                            if await viewModel.createExpense(title: title, amount: amount, splitType: splitType) {
                                dismiss()
                            }
                        }
                    }) {
                        if viewModel.isLoading {
                            ProgressView()
                        } else {
                            Text("Create Expense")
                                .bold()
                        }
                    }
                    .disabled(title.isEmpty || amount.isEmpty || viewModel.isLoading)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .buttonStyle(.borderedProminent)
                    .tint(AppColors.error) // Red for expenses
                    .foregroundColor(AppColors.textPrimary)
                }
            }
            .navigationTitle("New Expense")
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .keyboardToolbar()
            .dismissKeyboardOnTap()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .foregroundColor(AppColors.textSecondary)
                }
            }
        }
    }
}
