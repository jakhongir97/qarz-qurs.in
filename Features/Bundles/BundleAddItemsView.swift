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

    /// A sheet has to read as a layer. Light mode gets that from the dimmed
    /// backdrop, but the dark background is the same near-black as the scrim,
    /// so the sheet steps one elevation up instead of dissolving into it.
    private var sheetBackground: Color {
        colorScheme == .dark ? AppColors.secondaryBackground : AppColors.background
    }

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

    private var isSubmitting: Bool { bundleViewModel.isLoading }

    /// The CTA carries its own instruction while it is dead, and the live count
    /// once it is not, so the user never has to guess why it will not fire.
    private var submitTitle: String {
        selectedExpenseIds.isEmpty
            ? "add_selected_hint".localized
            : String(format: "add_selected_count".localized, selectedExpenseIds.count)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                sheetBackground.ignoresSafeArea()

                if expensesViewModel.isLoading {
                    // The scaffold survives loading: the sheet keeps its title
                    // and its section line, and only the rows are skeletonised.
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        AppSectionHeader(
                            title: "select_expenses_subtitle".localized,
                            style: .eyebrow
                        )

                        BundleAddItemsLoadingSkeleton()
                    }
                    .appScreenGutter(top: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                } else if let loadError = expensesViewModel.errorMessage,
                          !loadError.isEmpty,
                          expensesViewModel.expenses.isEmpty {
                    // Error and empty are mutually exclusive: a failed
                    // fetch must never masquerade as "no expenses yet".
                    AppErrorBanner(message: loadError) {
                        Task { await expensesViewModel.fetchExpenses() }
                    }
                    .appScreenGutter()
                } else if expensesViewModel.expenses.isEmpty {
                    // With nothing to pick, the invitation to pick disappears
                    // too — only the explanation and a way out remain.
                    AppEmptyState(
                        systemImage: "cart",
                        title: "bundle_add_items_empty_title".localized,
                        subtitle: "bundle_add_items_empty_subtitle".localized,
                        actionTitle: "close".localized,
                        action: { dismiss() }
                    )
                    .appScreenGutter()
                } else {
                    expenseList
                }
            }
            .navigationTitle("add_expenses".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Data-entry modal, so it exits with Cancel;
                    // Close stays reserved for read-only sheets.
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                        .disabled(isSubmitting)
                        .opacity(isSubmitting ? 0.5 : 1)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                submitBar
            }
        }
        .task {
            guard shouldAutoLoadExpenses else { return }
            await expensesViewModel.fetchExpenses()
        }
    }

    private var expenseList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                AppSectionHeader(
                    title: "select_expenses_subtitle".localized,
                    count: selectedExpenseIds.isEmpty ? nil : selectedExpenseIds.count,
                    style: .eyebrow
                )

                // One grouped card with hairline separators, like every other
                // list in the app — not a stack of floating per-row cards.
                VStack(spacing: 0) {
                    ForEach(Array(expensesViewModel.expenses.enumerated()), id: \.element.id) { index, expense in
                        expenseRow(for: expense)

                        if index < expensesViewModel.expenses.count - 1 {
                            AppRowSeparator(leadingInset: AppSpacing.medium)
                        }
                    }
                }
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)

                if !hasEligibleExpenses {
                    Text("bundle_no_eligible_expenses".localized)
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .appScreenGutter(top: true)
            .padding(.bottom, AppSpacing.xLarge)
        }
        // Hidden indicators and bounce only when the list actually overflows.
        .appBoundedScroll()
        // While the batch is in flight the whole sheet reads busy; the spinner
        // living only inside the button left the rows claiming readiness.
        .opacity(isSubmitting ? 0.5 : 1)
        .disabled(isSubmitting)
        // A tick of selection haptic each time a row is picked or unpicked.
        .bundleSelectionFeedback(selectedExpenseIds)
    }

    /// The commit control is pinned to the bottom safe area in every state, so
    /// it cannot migrate up and down the screen as rows and errors come and go.
    @ViewBuilder
    private var submitBar: some View {
        if hasEligibleExpenses {
            VStack(spacing: AppSpacing.small) {
                // The failure docks with the control that produced it instead
                // of drifting into the middle of the list.
                if let error = bundleViewModel.errorMessage, !error.isEmpty {
                    AppErrorBanner(
                        message: error,
                        onRetry: selectedExpenseIds.isEmpty
                            ? nil
                            : { Task { await submitSelected() } }
                    )
                }

                Button {
                    Task { await submitSelected() }
                } label: {
                    HStack(spacing: AppSpacing.small) {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Image(systemName: "plus.circle.fill")
                                .font(.headline.weight(.bold))
                        }

                        Text(submitTitle)
                            .font(.subheadline.weight(.bold))
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                }
                .buttonStyle(.appPrimary(isLoading: isSubmitting))
                .disabled(selectedExpenseIds.isEmpty || isSubmitting)
            }
            .appScreenGutter()
            .padding(.vertical, AppSpacing.small)
            .background(sheetBackground)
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
            HStack(spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(expense.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        // Wrap to at most two lines instead of collapsing into a
                        // one-letter-per-line stack when the amount claims width.
                        .lineLimit(2)

                    // Only the sublabel is dimmed: the title and the money
                    // fact stay readable even on rows the user cannot pick.
                    // An unknown status (handoff §19.1) leaves the sublabel
                    // blank rather than claiming a state.
                    Text(eligibility.reasonText ?? expense.status?.title ?? "")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: AppSpacing.small)

                Text(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.primary)
                    // Money stays on one line and shrinks; give it priority so a
                    // long title truncates rather than squeezing the figure.
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .layoutPriority(1)

                if eligibility == .alreadyAdded {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark")
                            .font(.caption2.weight(.bold))
                        Text("added".localized)
                            .font(.caption)
                            .fontWeight(.bold)
                            .lineLimit(1)
                    }
                    .fixedSize()
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.surfaceAlt)
                    .clipShape(Capsule())
                } else if eligibility == .eligible {
                    // The one selection mark: an empty circle that morphs into a
                    // filled checkmark. Decoration — the row-level trait below is
                    // what VoiceOver reads.
                    AppSelectionGlyph(isSelected: isSelected)
                        .accessibilityHidden(true)
                }
            }
            .padding(AppSpacing.medium)
            .frame(minHeight: 56)
            .background(isSelected ? AppColors.primary.opacity(0.06) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(eligibility != .eligible)
        // A glyph swap reads identically to VoiceOver; the selected trait is
        // the only way to audit a selection before committing it.
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
        .accessibilityHint(eligibility == .alreadyAdded ? "bundle_item_already_added_hint".localized : "")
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
        case nil:
            // A status this build does not know (handoff §19.1) must not be
            // bundle-eligible: bundling replaces obligations, a money action
            // that may be wrong for the state the server actually holds.
            return .unavailableStatus
        }
        // Correct under the CURRENT meaning of `total_paid`: it reports money that
        // actually moved (the allocation ledger), not the planned total a finalize
        // used to stamp on the expense. So this is the client-side mirror of the
        // server's 409 `expense_bundle.expense_obligations_already_paid` — bundling
        // replaces an expense's own obligations with net bundle obligations, which
        // would discard any payment allocated against them. Under the OLD meaning
        // every finalized expense reported a non-zero total and this branch quietly
        // disqualified the whole list.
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

private extension View {
    /// Selection haptic that speaks the modern `sensoryFeedback` vocabulary on
    /// iOS 17+ (fires only when the tracked value actually changes) and falls
    /// back to the manual generator via `onChange` on iOS 16.
    @ViewBuilder
    func bundleSelectionFeedback<V: Equatable>(_ value: V) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self.onChange(of: value) { _ in AppHaptics.selection() }
        }
    }
}

/// Loading placeholder shaped like the grouped list it precedes, so the arrival
/// of real rows fills the card in rather than replacing the whole sheet.
private struct BundleAddItemsLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { index in
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(palette.surfaceAlt)
                    .frame(height: 40)
                    .padding(AppSpacing.medium)

                if index < 2 {
                    AppRowSeparator(leadingInset: AppSpacing.medium)
                }
            }
        }
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .opacity(isDimmed ? 0.6 : 1)
        // WCAG 2.3.3 — see BundleDetailSections and DebtDetailSections.swift:113-120.
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}
