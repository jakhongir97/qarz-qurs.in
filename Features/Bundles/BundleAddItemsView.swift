import SwiftUI

/// Why a given group expense can or cannot be attached to this bundle.
/// The server only accepts finalized/partially-accepted, payment-free,
/// unbundled expenses — teach that rule up front on each row instead of
/// letting the whole batch bounce with a 409 after submit.
private enum ExpenseBundleEligibility: Equatable {
    case eligible
    case alreadyAdded
    case inAnotherBundle
    case draft
    case hasPayments
    case unavailableStatus

    var reasonText: String? {
        switch self {
        case .eligible, .alreadyAdded:
            return nil
        case .inAnotherBundle:
            return "bundle_item_reason_other_bundle".localized
        case .draft:
            return "bundle_item_reason_draft".localized
        case .hasPayments:
            return "bundle_item_reason_has_payments".localized
        case .unavailableStatus:
            return "bundle_item_reason_unavailable".localized
        }
    }
}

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

    private var hasEligibleExpenses: Bool {
        expensesViewModel.expenses.contains { eligibility(for: $0) == .eligible }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                if expensesViewModel.isLoading {
                    BundleAddItemsLoadingSkeleton()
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

                            // Error and empty are mutually exclusive: a failed
                            // fetch must never masquerade as "no expenses yet".
                            if let loadError = expensesViewModel.errorMessage,
                               !loadError.isEmpty,
                               expensesViewModel.expenses.isEmpty {
                                BundleStatusBanner(message: loadError) {
                                    Task { await expensesViewModel.fetchExpenses() }
                                }
                            } else if expensesViewModel.expenses.isEmpty {
                                MoneyChatEmptyState(
                                    title: "bundle_add_items_empty_title".localized,
                                    subtitle: "bundle_add_items_empty_subtitle".localized
                                )
                                .padding(.top, 12)
                            } else {
                                VStack(spacing: 12) {
                                    ForEach(expensesViewModel.expenses) { expense in
                                        expenseRow(for: expense)
                                    }
                                }

                                if !hasEligibleExpenses {
                                    Text("bundle_no_eligible_expenses".localized)
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(palette.textSecondary)
                                        .multilineTextAlignment(.center)
                                        .frame(maxWidth: .infinity, alignment: .center)
                                        .padding(.vertical, 8)
                                }

                                if let error = bundleViewModel.errorMessage, !error.isEmpty {
                                    BundleStatusBanner(
                                        message: error,
                                        onRetry: selectedExpenseIds.isEmpty
                                            ? nil
                                            : { Task { await submitSelected() } }
                                    )
                                }

                                // A CTA that can never enable is dead weight;
                                // only offer it while something is attachable.
                                if hasEligibleExpenses {
                                    Button {
                                        Task { await submitSelected() }
                                    } label: {
                                        HStack(spacing: 8) {
                                            if bundleViewModel.isLoading {
                                                ProgressView()
                                            } else {
                                                Image(systemName: "plus.circle.fill")
                                                    .font(.headline.weight(.bold))
                                                Text("add_selected".localized)
                                                    .font(.subheadline.weight(.bold))
                                            }
                                        }
                                    }
                                    .buttonStyle(.appPrimary(isLoading: bundleViewModel.isLoading))
                                    .disabled(selectedExpenseIds.isEmpty || bundleViewModel.isLoading)
                                }
                            }

                            Spacer()
                        }
                        .padding(24)
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Data-entry modal, so it exits with Cancel;
                    // Close stays reserved for read-only sheets.
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .task {
            guard shouldAutoLoadExpenses else { return }
            await expensesViewModel.fetchExpenses()
        }
    }

    @ViewBuilder
    private func expenseRow(for expense: Expense) -> some View {
        let eligibility = eligibility(for: expense)
        let isSelected = selectedExpenseIds.contains(expense.id)

        Button {
            if isSelected {
                selectedExpenseIds.remove(expense.id)
            } else {
                selectedExpenseIds.insert(expense.id)
            }
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(expense.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)

                    // Only the sublabel is dimmed: the title and the money
                    // fact stay readable even on rows the user cannot pick.
                    Text(eligibility.reasonText ?? expense.status.title)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer()

                Text(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.primary)

                if eligibility == .alreadyAdded {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.caption2.weight(.bold))
                        Text("added".localized)
                            .font(.caption)
                            .fontWeight(.bold)
                    }
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.surfaceAlt)
                    .clipShape(Capsule())
                } else if eligibility == .eligible {
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(isSelected ? AppColors.primary : palette.textSecondary)
                }
            }
            .padding(16)
            .chatCardStyle(cornerRadius: 18)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        isSelected ? AppColors.primary.opacity(0.45) : Color.clear,
                        lineWidth: 1.2
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(eligibility != .eligible)
    }

    private func eligibility(for expense: Expense) -> ExpenseBundleEligibility {
        if existingExpenseIds.contains(expense.id) { return .alreadyAdded }
        if let expenseBundleId = expense.bundleId {
            return expenseBundleId == bundle.id ? .alreadyAdded : .inAnotherBundle
        }
        switch expense.status {
        case .finalized, .partiallyAccepted:
            break
        case .draft:
            return .draft
        case .settled, .closed, .approvalPending, .rejected:
            return .unavailableStatus
        }
        if expense.totalPaid > 0 { return .hasPayments }
        return .eligible
    }

    private func submitSelected() async {
        let succeeded = await bundleViewModel.addBundleItems(
            bundleId: bundle.id,
            expenseIds: Array(selectedExpenseIds)
        )
        if succeeded {
            AppHaptics.success()
            dismiss()
        } else {
            // Selection is intentionally preserved so Add Selected (or the
            // banner's Retry) can re-send exactly what just failed.
            AppHaptics.error()
        }
    }
}

/// Loading placeholder shaped like the picker (header card plus row capsules)
/// instead of a lone spinner on an empty canvas.
private struct BundleAddItemsLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isDimmed = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 16) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(palette.surfaceAlt)
                .frame(height: 88)
                .padding(.top, 12)

            VStack(spacing: 12) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(palette.surfaceAlt)
                        .frame(height: 72)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(isDimmed ? 0.6 : 1)
        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isDimmed)
        .onAppear { isDimmed = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}
