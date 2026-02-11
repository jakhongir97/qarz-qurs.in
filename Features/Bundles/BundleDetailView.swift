import SwiftUI

struct BundleDetailView: View {
    let groupId: Int
    let bundleId: Int
    @StateObject private var viewModel: BundlesViewModel
    @EnvironmentObject private var appState: AppState
    @State private var showAddItems = false
    @State private var showPaySheet = false

    init(groupId: Int, bundleId: Int) {
        self.groupId = groupId
        self.bundleId = bundleId
        _viewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
    }

    var body: some View {
        ZStack {
            AppColors.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.selectedBundle == nil {
                ProgressView()
                    .tint(.primary)
            } else if let bundle = viewModel.selectedBundle {
                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 10) {
                            Text(bundle.title)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)

                            Text(bundle.status.title.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(AppColors.surfaceHighlight)
                                .clipShape(RoundedRectangle(cornerRadius: 10))

                            if let note = bundle.note, !note.isEmpty {
                                Text(note)
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal, 24)
                            }
                        }
                        .padding(.top, 16)

                        MoneyFlowTimeline(steps: bundleFlowSteps(for: bundle.status))
                            .padding(.horizontal, 24)

                        BundleDetailStatRow(
                            title: "Created",
                            value: formattedDate(bundle.createdAt)
                        )

                        BundleDetailStatRow(
                            title: "Expenses",
                            value: "\(bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0)"
                        )

                        if let summary = bundle.summary {
                            BundleDetailStatRow(title: "Planned", value: MoneyCodec.currencyString(fromMinorUnits: summary.totalPlannedAmount))
                            BundleDetailStatRow(title: "Paid", value: MoneyCodec.currencyString(fromMinorUnits: summary.totalPaid))
                        }

                        if let expenses = bundle.expenses, !expenses.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("EXPENSES")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 24)

                                VStack(spacing: 12) {
                                    ForEach(expenses) { expense in
                                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                                            HStack {
                                                VStack(alignment: .leading, spacing: 4) {
                                                    Text(expense.title)
                                                        .font(.system(size: 16, weight: .semibold))
                                                        .foregroundStyle(.primary)

                                                    Text(expense.status.title)
                                                        .font(.system(size: 12, weight: .medium))
                                                        .foregroundStyle(.secondary)
                                                }

                                                Spacer()

                                                Text(MoneyCodec.currencyString(fromMinorUnits: expense.totalPaid))
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(.primary)
                                            }
                                            .padding(16)
                                            .background(AppColors.surface)
                                            .clipShape(RoundedRectangle(cornerRadius: 18))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }

                        if !viewModel.bundleObligations.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("OBLIGATIONS")
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 24)

                                VStack(spacing: 12) {
                                    ForEach(viewModel.bundleObligations) { obligation in
                                        HStack {
                                            Text("From #\(obligation.fromUserId ?? 0) → #\(obligation.toUserId ?? 0)")
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(.primary)

                                            Spacer()

                                            Text(MoneyCodec.currencyString(fromMinorUnits: obligation.remainingAmount ?? obligation.amount))
                                                .font(.system(size: 14, weight: .bold))
                                                .foregroundStyle(.primary)
                                        }
                                        .padding(16)
                                        .background(AppColors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 18))
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }

                        if let nextStep = bundleNextStep(for: bundle) {
                            MoneyNextStepCard(
                                title: "Next Step",
                                subtitle: nextStep.subtitle,
                                buttonTitle: nextStep.buttonTitle,
                                isLoading: viewModel.isLoading,
                                action: nextStep.action
                            )
                            .padding(.horizontal, 24)
                        }

                        if bundle.status == .draft, bundle.creatorId != appState.currentUser?.id {
                            Text("Only the bundle creator can finalize this bundle.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        if bundle.status == .draft,
                           bundle.creatorId == appState.currentUser?.id,
                           let expenses = bundle.expenses,
                           !expenses.isEmpty,
                           expenses.contains(where: { $0.status != .finalized }) {
                            Text("Finalize every expense in this bundle before finalizing the bundle.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        if bundle.status == .finalized || bundle.status == .settled {
                            Text(bundle.status == .settled ? "Bundle is fully settled." : "Bundle is finalized. Keep tracking payments in chat.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        Spacer(minLength: 16)
                    }
                    .padding(.bottom, 40)
                }
            } else {
                Text("Bundle not found")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Bundle Details")
        .navigationBarTitleDisplayMode(.inline)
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
                BundleAddItemsView(
                    groupId: groupId,
                    bundle: bundle,
                    bundleViewModel: viewModel
                )
            }
        }
        .task {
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

    private func bundleFlowSteps(for status: BundleStatus) -> [MoneyFlowStep] {
        let stage: Int
        switch status {
        case .draft: stage = 0
        case .finalized: stage = 1
        case .settled: stage = 2
        }

        let labels = ["Drafted", "Finalized", "Settled"]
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
            let expenseCount = bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0
            if expenseCount == 0 {
                return (
                    "Add expense drafts before finalizing this bundle.",
                    "Add Expenses",
                    { showAddItems = true }
                )
            }
            if let expenses = bundle.expenses,
               !expenses.isEmpty,
               expenses.contains(where: { $0.status != .finalized }) {
                return nil
            }
            return (
                "Items are ready. Finalize to create obligations.",
                "Finalize Bundle",
                { Task { _ = await viewModel.finalizeBundle(bundleId: bundle.id) } }
            )
        case .finalized:
            guard suggestedBundlePayAmount != nil else { return nil }
            return (
                "Your bundle obligations are open. Pay using targeted bundle payment.",
                "Pay Bundle",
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

private struct BundleDetailStatRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 24)
    }
}
