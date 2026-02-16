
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
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading {
                ProgressView()
            } else if viewModel.expenses.isEmpty {
                Text("no_expenses".localized)
                    .foregroundColor(AppColors.textSecondary)
            } else {
                List {
                    ForEach(viewModel.expenses) { expense in
                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                            ExpenseRow(expense: expense)
                        }
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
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
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.warning.opacity(0.2))
                    .frame(width: 42, height: 42)
                Image(systemName: "cart.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.warning)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(expense.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                
                if let note = expense.note, !note.isEmpty {
                    Text(note)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 2) {
                Text(MoneyCodec.currencyString(fromMinorUnits: expense.totalPaid))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppColors.warning)
                
                Text(expense.splitType.title.capitalized)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .liquidCardStyle(accent: AppColors.warning, cornerRadius: 18)
    }
}
