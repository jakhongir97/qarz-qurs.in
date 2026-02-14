import SwiftUI

struct BundleDetailView: View {
    let groupId: Int
    let bundleId: Int
    @StateObject private var viewModel: BundlesViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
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

                        MoneyFlowTimeline(steps: bundleStatusSteps(status: bundle.status))
                            .padding(.horizontal, 24)

                        HStack(spacing: 20) {
                            BundleDetailStatRow(title: "label_created".localized, value: formattedDate(bundle.createdAt))
                            BundleDetailStatRow(
                                title: "label_expenses".localized,
                                value: "\(bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0)"
                            )
                        }
                        .padding(.horizontal, 24)
                        
                        Divider().background(Color(hex: "2C2C2E"))
                        
                        // Financial Stats
                        if let summary = bundle.summary {
                            HStack(spacing: 20) {
                                BundleDetailStatRow(title: "label_planned".localized, value: MoneyCodec.currencyString(fromMinorUnits: summary.totalPlannedAmount))
                                BundleDetailStatRow(title: "label_paid".localized, value: MoneyCodec.currencyString(fromMinorUnits: summary.totalPaid))
                            }
                            .padding(.horizontal, 24)
                        }

                        // Expenses List
                        if let expenses = bundle.expenses, !expenses.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("section_expenses".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                    .padding(.horizontal, 24)
                                
                                VStack(spacing: 12) {
                                    ForEach(expenses) { expense in
                                        NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                                            ExpenseRow(expense: expense)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 20)
                            }
                        }
                        
                        // Obligations List (if finalized)
                        if !viewModel.bundleObligations.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("section_obligations".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(Color(hex: "8E8E93"))
                                    .padding(.horizontal, 24)
                                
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
                                        .background(AppColors.surface)
                                        .clipShape(RoundedRectangle(cornerRadius: 18))
                                    }
                                }
                                .padding(.horizontal, 20)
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
                                .foregroundStyle(Color(hex: "8E8E93"))
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.horizontal, 24)
                        } else if bundle.status == .draft && !(bundle.expenses?.allSatisfy { $0.status == .finalized } ?? false) {
                             Text("finalize_expenses_first".localized)
                                 .font(.caption)
                                 .foregroundStyle(Color(hex: "8E8E93"))
                                 .frame(maxWidth: .infinity, alignment: .center)
                                 .padding(.horizontal, 24)
                        } else if bundle.status == .settled {
                             Text("bundle_settled".localized)
                                 .font(.caption)
                                 .foregroundStyle(Color(hex: "8E8E93"))
                                 .frame(maxWidth: .infinity, alignment: .center)
                                 .padding(.horizontal, 24)
                        } else if bundle.status == .finalized {
                             Text("bundle_finalized".localized)
                                 .font(.caption)
                                 .foregroundStyle(Color(hex: "8E8E93"))
                                 .frame(maxWidth: .infinity, alignment: .center)
                                 .padding(.horizontal, 24)
                        }

                        Spacer(minLength: 16)
                    }
                    .padding(.bottom, 40)
                }
            } else {
                Text("bundle_not_found".localized)
                    .foregroundStyle(Color(hex: "8E8E93"))
            }
        }
        .navigationTitle("bundle_details_title".localized)
        .navigationBarTitleDisplayMode(.inline)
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
