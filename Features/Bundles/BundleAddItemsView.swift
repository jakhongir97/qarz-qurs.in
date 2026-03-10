import SwiftUI

struct BundleAddItemsView: View {
    struct DebugSeed {
        let selectedExpenseIds: Set<Int>

        init(selectedExpenseIds: Set<Int> = []) {
            self.selectedExpenseIds = selectedExpenseIds
        }
    }

    let groupId: Int
    let bundle: ExpenseBundle
    @ObservedObject var bundleViewModel: BundlesViewModel

    @StateObject private var expensesViewModel: ExpensesViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var selectedExpenseIds: Set<Int> = []
    private let shouldAutoLoadExpenses: Bool

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    @MainActor
    init(
        groupId: Int,
        bundle: ExpenseBundle,
        bundleViewModel: BundlesViewModel,
        shouldAutoLoadExpenses: Bool = true,
        debugSeed: DebugSeed? = nil
    ) {
        self.init(
            groupId: groupId,
            bundle: bundle,
            bundleViewModel: bundleViewModel,
            expensesViewModel: ExpensesViewModel(scope: .group(groupId)),
            shouldAutoLoadExpenses: shouldAutoLoadExpenses,
            debugSeed: debugSeed
        )
    }

    @MainActor
    init(
        groupId: Int,
        bundle: ExpenseBundle,
        bundleViewModel: BundlesViewModel,
        expensesViewModel: ExpensesViewModel,
        shouldAutoLoadExpenses: Bool = true,
        debugSeed: DebugSeed? = nil
    ) {
        self.groupId = groupId
        self.bundle = bundle
        self.bundleViewModel = bundleViewModel
        _expensesViewModel = StateObject(wrappedValue: expensesViewModel)
        _selectedExpenseIds = State(initialValue: debugSeed?.selectedExpenseIds ?? [])
        self.shouldAutoLoadExpenses = shouldAutoLoadExpenses
    }

    private var existingExpenseIds: Set<Int> {
        Set(bundle.expenses?.map { $0.id } ?? [])
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if expensesViewModel.isLoading {
                    ProgressView()
                        .tint(.primary)
                } else {
                    ScrollView {
                        VStack(spacing: 16) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("add_expenses".localized)
                                    .font(.title2)
                                    .fontWeight(.bold)
                                    .foregroundStyle(.primary)

                                Text("select_expenses_subtitle".localized)
                                    .font(.subheadline)
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .chatCardStyle(cornerRadius: 20)
                            .padding(.top, 12)

                            if expensesViewModel.expenses.isEmpty {
                                Spacer()
                                Text("no_expenses_available".localized)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(AppColors.muted)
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
                                                        .foregroundStyle(.primary)

                                                    Text(expense.status.title)
                                                        .font(.system(size: 12, weight: .medium))
                                                        .foregroundStyle(palette.textSecondary)
                                                }

                                                Spacer()

                                                Text(MoneyCodec.currencyString(fromMinorUnits: expense.totalPaid))
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(.primary)

                                                if isAdded {
                                                    Text("added".localized)
                                                        .font(.caption)
                                                        .fontWeight(.bold)
                                                        .foregroundStyle(.primary)
                                                        .padding(.horizontal, 8)
                                                        .padding(.vertical, 4)
                                                        .background(palette.surfaceAlt)
                                                        .clipShape(Capsule())
                                                } else {
                                                    Image(systemName: selectedExpenseIds.contains(expense.id) ? "checkmark.circle.fill" : "circle")
                                                        .font(.system(size: 20, weight: .semibold))
                                                        .foregroundStyle(selectedExpenseIds.contains(expense.id) ? AppColors.primary : palette.textSecondary)
                                                }
                                            }
                                            .padding(16)
                                            .chatCardStyle(cornerRadius: 18)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                                    .stroke(
                                                        selectedExpenseIds.contains(expense.id)
                                                            ? AppColors.primary.opacity(0.45)
                                                            : Color.clear,
                                                        lineWidth: 1.2
                                                    )
                                            )
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(isAdded)
                                        .opacity(isAdded ? 0.5 : 1.0)
                                    }
                                }
                            }

                            if let error = bundleViewModel.errorMessage, !error.isEmpty {
                                BundleAddItemsStatusCard(
                                    icon: "exclamationmark.triangle.fill",
                                    text: error,
                                    tint: AppColors.error
                                )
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
                                            .tint(AppColors.background)
                                    } else {
                                        Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 18, weight: .bold))
                                        Text("add_selected".localized)
                                            .font(.system(size: 16, weight: .bold))
                                    }
                                }
                                .foregroundStyle(AppColors.background)
                                .frame(maxWidth: .infinity)
                                .frame(height: 52)
                                .background(AppColors.primary)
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
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .task {
            guard shouldAutoLoadExpenses else { return }
            await expensesViewModel.fetchExpenses()
        }
    }
}

private struct BundleAddItemsStatusCard: View {
    let icon: String
    let text: String
    let tint: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)

            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}
