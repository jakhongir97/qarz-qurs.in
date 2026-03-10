import SwiftUI

struct BundleDetailView: View {
    struct DebugSeed {
        var showAddItemsSheet = false
        var addItemsSelectedExpenseIds: Set<Int> = []
        var addItemsExpensesViewModel: ExpensesViewModel? = nil
    }

    let groupId: Int
    let bundleId: Int
    @StateObject private var viewModel: BundlesViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var showAddItems = false
    @State private var showPaySheet = false
    private let shouldAutoLoadBundleData: Bool
    private let debugSeed: DebugSeed?

    init(groupId: Int, bundleId: Int) {
        self.groupId = groupId
        self.bundleId = bundleId
        _viewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
        self.shouldAutoLoadBundleData = true
        self.debugSeed = nil
    }

    @MainActor
    init(
        groupId: Int,
        bundleId: Int,
        viewModel: BundlesViewModel,
        shouldAutoLoadBundleData: Bool,
        debugSeed: DebugSeed? = nil
    ) {
        self.groupId = groupId
        self.bundleId = bundleId
        _viewModel = StateObject(wrappedValue: viewModel)
        _showAddItems = State(initialValue: debugSeed?.showAddItemsSheet == true)
        self.shouldAutoLoadBundleData = shouldAutoLoadBundleData
        self.debugSeed = debugSeed
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        ZStack {
            ChatBackground()

            if viewModel.isLoading && viewModel.selectedBundle == nil {
                ProgressView()
                    .tint(.primary)
            } else if let bundle = viewModel.selectedBundle {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 20) {
                        VStack(spacing: 16) {
                            VStack(spacing: 10) {
                                Text(bundle.title)
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.center)

                                Text(bundle.status.title.uppercased())
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.4)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(palette.chipFill)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .stroke(palette.chipStroke, lineWidth: 1)
                                    )
                                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                                if let note = bundle.note, !note.isEmpty {
                                    Text(note)
                                        .font(.system(size: 14, weight: .medium))
                                        .foregroundStyle(palette.textSecondary)
                                        .multilineTextAlignment(.center)
                                }
                            }

                            MoneyFlowTimeline(steps: bundleStatusSteps(status: bundle.status))

                            HStack(spacing: 16) {
                                BundleDetailStatRow(title: "label_created".localized, value: formattedDate(bundle.createdAt))
                                BundleDetailStatRow(
                                    title: "label_expenses".localized,
                                    value: "\(bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0)"
                                )
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            if let summary = bundle.summary {
                                Rectangle()
                                    .fill(palette.border)
                                    .frame(height: 1)

                                HStack(spacing: 16) {
                                    BundleDetailStatRow(
                                        title: "label_planned".localized,
                                        value: MoneyCodec.currencyString(fromMinorUnits: summary.totalPlannedAmount)
                                    )
                                    BundleDetailStatRow(
                                        title: "label_paid".localized,
                                        value: MoneyCodec.currencyString(fromMinorUnits: summary.totalPaid)
                                    )
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(20)
                        .chatCardStyle(cornerRadius: 24)

                        if let expenses = bundle.expenses, !expenses.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("section_expenses".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(.horizontal, 4)

                                VStack(spacing: 12) {
                                    ForEach(expenses) { expense in
                                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                                            ExpenseRow(expense: expense)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(14)
                                .chatCardStyle(cornerRadius: 20)
                            }
                        }

                        if !viewModel.bundleObligations.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("section_obligations".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(palette.textSecondary)
                                    .padding(.horizontal, 4)

                                VStack(spacing: 12) {
                                    ForEach(viewModel.bundleObligations) { obligation in
                                        HStack {
                                            VStack(alignment: .leading) {
                                                Text(String(format: "obligation_format".localized, String(obligation.fromUserId ?? 0), String(obligation.toUserId ?? 0)))
                                                    .font(.subheadline)
                                                    .foregroundStyle(.primary)
                                            }
                                            Spacer()

                                            Text(MoneyCodec.currencyString(fromMinorUnits: obligation.remainingAmount ?? obligation.amount))
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundStyle(.primary)
                                        }
                                        .padding(16)
                                        .chatCardStyle(cornerRadius: 18)
                                    }
                                }
                                .padding(14)
                                .chatCardStyle(cornerRadius: 20)
                            }
                        }

                        if let nextStep = bundleNextStep(for: bundle) {
                            MoneyNextStepCard(
                                title: "next_step".localized,
                                subtitle: nextStep.subtitle,
                                buttonTitle: nextStep.buttonTitle,
                                isLoading: viewModel.isLoading,
                                action: nextStep.action
                            )
                            .padding(.horizontal, 24)
                        } else if bundle.status == .draft && bundle.creatorId != appState.currentUser?.id {
                            Text("bundle_creator_only_finalize".localized)
                                .font(.caption)
                                .foregroundStyle(palette.textSecondary)
                                .frame(maxWidth: .infinity, alignment: .center)
                        } else if bundle.status == .draft && !(bundle.expenses?.allSatisfy { $0.status == .finalized } ?? false) {
                             Text("finalize_expenses_first".localized)
                                 .font(.caption)
                                 .foregroundStyle(palette.textSecondary)
                                 .frame(maxWidth: .infinity, alignment: .center)
                        } else if bundle.status == .settled {
                             Text("bundle_settled".localized)
                                 .font(.caption)
                                 .foregroundStyle(palette.textSecondary)
                                 .frame(maxWidth: .infinity, alignment: .center)
                        } else if bundle.status == .finalized {
                             Text("bundle_finalized".localized)
                                 .font(.caption)
                                 .foregroundStyle(palette.textSecondary)
                                 .frame(maxWidth: .infinity, alignment: .center)
                        }

                        Spacer(minLength: 16)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                }
            } else {
                VStack(spacing: 14) {
                    if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                        BundleDetailStatusCard(
                            icon: "exclamationmark.triangle.fill",
                            tint: AppColors.error,
                            message: errorMessage
                        )
                    }

                    Text("bundle_not_found".localized)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                .padding(.horizontal, 24)
            }
        }
        .navigationTitle("bundle_details_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("close".localized) { dismiss() }
                    .foregroundStyle(.primary)
            }
        }
        .sheet(isPresented: $showPaySheet, onDismiss: {
            Task {
                await viewModel.fetchBundleDetails(bundleId: bundleId)
                await viewModel.fetchBundleObligations(bundleId: bundleId)
            }
        }) {
            PayFlowView(
                scope: .group(groupId),
                allowTargetSelection: false,
                defaultAmount: suggestedBundlePayAmount,
                defaultMode: .target,
                fixedTarget: PayTarget(sourceType: .expenseBundle, sourceId: bundleId)
            )
        }
        .sheet(isPresented: $showAddItems, onDismiss: {
            Task {
                await viewModel.fetchBundleDetails(bundleId: bundleId)
                await viewModel.fetchBundleObligations(bundleId: bundleId)
            }
        }) {
            if let bundle = viewModel.selectedBundle {
                if let debugSeed, let expensesViewModel = debugSeed.addItemsExpensesViewModel {
                    BundleAddItemsView(
                        groupId: groupId,
                        bundle: bundle,
                        bundleViewModel: viewModel,
                        expensesViewModel: expensesViewModel,
                        shouldAutoLoadExpenses: false,
                        debugSeed: .init(selectedExpenseIds: debugSeed.addItemsSelectedExpenseIds)
                    )
                } else {
                    BundleAddItemsView(
                        groupId: groupId,
                        bundle: bundle,
                        bundleViewModel: viewModel
                    )
                }
            }
        }
        .task {
            guard shouldAutoLoadBundleData else { return }
            await viewModel.fetchBundleDetails(bundleId: bundleId)
            await viewModel.fetchBundleObligations(bundleId: bundleId)
        }
    }

    private func formattedDate(_ isoString: String?) -> String {
        guard let isoString else { return "—" }
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else { return "—" }
        let display = DateFormatter()
        display.dateFormat = "MMM d, yyyy"
        return display.string(from: date)
    }

    private func bundleStatusSteps(status: BundleStatus) -> [MoneyFlowStep] {
        let labels = ["status_drafted".localized, "status_finalized".localized, "status_settled".localized]
        var stage = 0
        switch status {
        case .draft: stage = 0
        case .finalized: stage = 1
        case .settled: stage = 2
        }
        
        return labels.enumerated().map { index, label in
            MoneyFlowStep(
                id: label,
                title: label,
                isDone: index < stage || status == .settled,
                isCurrent: status != .settled && index == stage
            )
        }
    }

    private func bundleNextStep(for bundle: ExpenseBundle) -> (subtitle: String, buttonTitle: String, action: () -> Void)? {
        switch bundle.status {
        case .draft:
            guard bundle.creatorId == appState.currentUser?.id else { return nil }
            if (bundle.expenses?.isEmpty ?? true) {
                return (
                    "bundle_step_add_expenses".localized,
                    "add_expenses".localized,
                    { showAddItems = true }
                )
            } else if (bundle.expenses?.allSatisfy { $0.status == .finalized } ?? false) {
                return (
                    "bundle_step_finalize".localized,
                    "finalize_bundle".localized,
                    { Task { _ = await viewModel.finalizeBundle(bundleId: bundle.id) } }
                )
            }
            return nil
            
        case .finalized:
            guard suggestedBundlePayAmount != nil else { return nil }
             return (
                 "bundle_step_pay".localized,
                 "pay_bundle".localized,
                 { showPaySheet = true }
             )
        case .settled:
            return nil
        }
    }

    private var suggestedBundlePayAmount: Int? {
        guard let currentUserId = appState.currentUser?.id else { return nil }
        let remaining = viewModel.bundleObligations.reduce(0) { partial, obligation in
            guard obligation.fromUserId == currentUserId || obligation.debtorId == currentUserId else {
                return partial
            }
            let outstanding = obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0)
            return partial + max(outstanding, 0)
        }
        return remaining > 0 ? remaining : nil
    }
}

private struct BundleDetailStatusCard: View {
    let icon: String
    let tint: Color
    let message: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceAlt)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct BundleDetailStatRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
