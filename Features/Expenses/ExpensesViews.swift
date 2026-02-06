
import SwiftUI

struct ExpensesListView: View {
    let groupId: Int
    @StateObject private var viewModel: ExpensesViewModel
    @State private var showCreateSheet: Bool = false
    
    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .group(groupId)))
    }
    
    var body: some View {
        ZStack {
            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.expenses.isEmpty {
                Text("No Expenses")
                    .foregroundColor(AppColors.textSecondary)
            } else {
                List {
                    ForEach(viewModel.expenses) { expense in
                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                            ExpenseRow(expense: expense)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button(action: { showCreateSheet = true }) {
                    Image(systemName: "plus")
                        .foregroundColor(AppColors.accent)
                }
            }
        }
        .sheet(isPresented: $showCreateSheet) {
            CreateExpenseView(groupId: groupId, viewModel: viewModel)
        }
        .onAppear {
            Task {
                await viewModel.fetchExpenses()
            }
        }
    }
}

struct ExpenseRow: View {
    let expense: Expense
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.title)
                    .font(.body)
                    .foregroundColor(.primary)
                
                if let note = expense.note, !note.isEmpty {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(expense.totalPaid) UZS")
                    .font(.headline)
                    .bold()
                    .foregroundColor(AppColors.error) // Expenses are money going out usually
                
                Text(expense.splitType.title.capitalized)
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
    }
}
