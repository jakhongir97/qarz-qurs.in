import SwiftUI

struct BundleAddItemsView: View {
    let groupId: Int
    let bundle: ExpenseBundle
    @ObservedObject var bundleViewModel: BundlesViewModel

    @StateObject private var expensesViewModel: ExpensesViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var selectedExpenseIds: Set<Int> = []

    init(groupId: Int, bundle: ExpenseBundle, bundleViewModel: BundlesViewModel) {
        self.groupId = groupId
        self.bundle = bundle
        self.bundleViewModel = bundleViewModel
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .group(groupId)))
    }

    private var existingExpenseIds: Set<Int> {
        Set(bundle.expenses?.map { $0.id } ?? [])
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColors.background.ignoresSafeArea()

                if expensesViewModel.isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("add_expenses".localized)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.white)

                                Text("select_expenses_subtitle".localized)
                                    .font(.subheadline)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                            }
                            .padding(.top, 12)

                            if expensesViewModel.expenses.isEmpty {
                                Spacer()
                                Text("no_expenses_available".localized)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                    .frame(maxWidth: .infinity, alignment: .center)
                                    .padding(.vertical, 24)
                                Spacer()
                            } else {
                                VStack(spacing: 12) {
                                    ForEach(expensesViewModel.expenses) { expense in
                                        let isAdded = existingExpenseIds.contains(expense.id)
                                        Button {
                                            if selectedExpenseIds.contains(expense.id) {
                                                selectedExpenseIds.remove(expense.id)
                                            } else {
                                                selectedExpenseIds.insert(expense.id)
                                            }
                                        } label: {
                                            HStack(spacing: 12) {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(expense.title)
                                                        .font(.system(size: 15, weight: .semibold))
                                                        .foregroundStyle(.white)

                                                    Text(expense.status.title)
                                                        .font(.system(size: 12, weight: .medium))
                                                        .foregroundStyle(Color(hex: "8E8E93"))
                                                }

                                                Spacer()

                                                Text(MoneyCodec.currencyString(fromMinorUnits: expense.totalPaid))
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(.white)

                                                if isAdded {
                                                    Text("added".localized)
                                                        .font(.caption)
                                                        .fontWeight(.bold)
                                                        .foregroundStyle(.black)
                                                        .padding(.horizontal, 8)
                                                        .padding(.vertical, 4)
                                                        .background(Color.white)
                                                        .clipShape(Capsule())
                                                } else {
                                                    Image(systemName: selectedExpenseIds.contains(expense.id) ? "checkmark.circle.fill" : "circle")
                                                        .font(.system(size: 20, weight: .semibold))
                                                        .foregroundStyle(selectedExpenseIds.contains(expense.id) ? .white : Color(hex: "8E8E93"))
                                                }
                                            }
                                            .padding(16)
                                            .background(AppColors.surface)
                                            .clipShape(RoundedRectangle(cornerRadius: 18))
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(isAdded)
                                        .opacity(isAdded ? 0.5 : 1.0)
                                    }
                                }
                            }

                            if let error = bundleViewModel.errorMessage {
                                Text(error)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            Button {
                                Task {
                                    if await bundleViewModel.addBundleItems(bundleId: bundle.id, expenseIds: Array(selectedExpenseIds)) {
                                        dismiss()
                                    }
                                }
                            } label: {
                                HStack(spacing: 8) {
                                    if bundleViewModel.isLoading {
                                        ProgressView()
                                            .tint(.black)
                                    } else {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 18, weight: .bold))
                                        Text("add_selected".localized)
                                            .font(.system(size: 16, weight: .bold))
                                    }
                                }
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                            }
                            .disabled(selectedExpenseIds.isEmpty || bundleViewModel.isLoading)
                            .opacity(selectedExpenseIds.isEmpty ? 0.5 : 1.0)

                            Spacer()
                        }
                        .padding(24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(Color(hex: "8E8E93"))
                }
            }
        }
        .task { await expensesViewModel.fetchExpenses() }
    }
}
