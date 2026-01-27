
import SwiftUI

struct CreateDebtView: View {
    let groupId: Int
    @ObservedObject var viewModel: DebtsViewModel
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    
    @State private var title: String = ""
    @State private var amount: String = ""
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Debt Details")) {
                    TextField("Title", text: $title)
                    
                    TextField("Target Amount", text: $amount)
                        .keyboardType(.decimalPad)
                }
                
                Section {
                    Button(action: {
                        Task {
                            if let userId = appState.currentUser?.id {
                                if await viewModel.createDebt(title: title, amount: amount, borrowerId: userId) {
                                    dismiss()
                                }
                            }
                        }
                    }) {
                        if viewModel.isLoading {
                            ProgressView()
                        } else {
                            Text("Create Debt")
                                .bold()
                        }
                    }
                    .disabled(title.isEmpty || amount.isEmpty || viewModel.isLoading)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                    .buttonStyle(.borderedProminent)
                    .tint(AppColors.success) // Green for debts/loans
                    .foregroundColor(Color.black) // Text on green button
                }
            }
            .navigationTitle("New Debt")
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
