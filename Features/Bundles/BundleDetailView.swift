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
    @State private var showAddItems = false
    @State private var showPaySheet = false

    private let shouldAutoLoadBundleData: Bool
    private let debugSeed: DebugSeed?

    private var isInitialLoading: Bool {
        viewModel.isLoading && viewModel.selectedBundle == nil
    }

    private var snapshot: BundleDetailSnapshot? {
        guard let bundle = viewModel.selectedBundle else { return nil }
        return BundleDetailSnapshot.make(
            bundle: bundle,
            obligations: viewModel.bundleObligations,
            currentUserId: appState.currentUser?.id
        )
    }

    init(groupId: Int, bundleId: Int) {
        self.groupId = groupId
        self.bundleId = bundleId
        _viewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
        shouldAutoLoadBundleData = true
        debugSeed = nil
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
        ZStack {
            ChatBackground()

            if isInitialLoading {
                ProgressView()
                    .tint(.primary)
            } else if let bundle = viewModel.selectedBundle,
                      let snapshot {
                ScrollView(showsIndicators: false) {
                    BundleDetailContent(
                        groupId: groupId,
                        bundle: bundle,
                        snapshot: snapshot,
                        obligations: viewModel.bundleObligations,
                        isLoading: viewModel.isLoading,
                        onNextStep: handleNextStep
                    )
                }
            } else {
                BundleDetailUnavailableState(errorMessage: viewModel.errorMessage)
            }
        }
        .navigationTitle("bundle_details_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("close".localized, action: dismiss.callAsFunction)
                    .foregroundStyle(.primary)
            }
        }
        .sheet(isPresented: $showPaySheet, onDismiss: reloadBundleDataAfterSheet) {
            PayFlowView(
                scope: .group(groupId),
                allowTargetSelection: false,
                defaultAmount: snapshot?.suggestedPayAmount,
                defaultMode: .target,
                fixedTarget: PayTarget(sourceType: .expenseBundle, sourceId: bundleId),
                defaultPayCurrencyCode: viewModel.selectedBundle?.summary?.currencyCode,
                defaultSourceCurrencyCode: viewModel.selectedBundle?.summary?.currencyCode
            )
        }
        .sheet(isPresented: $showAddItems, onDismiss: reloadBundleDataAfterSheet) {
            addItemsSheet()
        }
        .task {
            await loadBundleDataIfNeeded()
        }
    }

    @ViewBuilder
    private func addItemsSheet() -> some View {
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
        } else {
            EmptyView()
        }
    }

    private func loadBundleDataIfNeeded() async {
        guard shouldAutoLoadBundleData else { return }
        await reloadBundleData()
    }

    private func reloadBundleData() async {
        await viewModel.fetchBundleDetails(bundleId: bundleId)
        await viewModel.fetchBundleObligations(bundleId: bundleId)
    }

    private func reloadBundleDataAfterSheet() {
        Task {
            await reloadBundleData()
        }
    }

    private func handleNextStep(_ action: BundleDetailAction) {
        switch action {
        case .addExpenses:
            showAddItems = true
        case .finalize:
            Task {
                _ = await viewModel.finalizeBundle(bundleId: bundleId)
            }
        case .pay:
            showPaySheet = true
        }
    }
}
