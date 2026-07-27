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
    @State private var showAddItems = false
    @State private var showPaySheet = false
    @State private var showFinalizeConfirmation = false
    @State private var actionFailureMessage: String?
    @State private var memberNames: [Int: String] = [:]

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
            currentUserId: appState.currentUser?.id,
            // A failed obligations fetch is not an empty obligation set: the
            // snapshot must not conclude "nothing left to pay" from rows it never
            // managed to read.
            obligationsUnavailable: viewModel.obligationsError != nil
        )
    }

    /// The currency the pay sheet may be told about — nil for a mixed or empty
    /// bundle. Flattened through `flatMap` rather than optional-chained so the
    /// "no snapshot" and "snapshot names no single code" cases collapse to the one
    /// thing the pay flow understands: send nothing.
    private var payCurrencyCode: String? {
        snapshot.flatMap { $0.payCurrencyCode }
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
                BundleDetailLoadingSkeleton()
            } else if let bundle = viewModel.selectedBundle,
                      let snapshot {
                ScrollView {
                    BundleDetailContent(
                        groupId: groupId,
                        bundle: bundle,
                        snapshot: snapshot,
                        obligations: viewModel.bundleObligations,
                        isLoading: viewModel.isLoading,
                        obligationsErrorMessage: viewModel.obligationsError,
                        onRetryObligations: {
                            Task { await viewModel.fetchBundleObligations(bundleId: bundleId) }
                        },
                        memberNames: memberNames,
                        currentUserId: appState.currentUser?.id,
                        onNextStep: handleNextStep
                    )
                }
                .appBoundedScroll()
                // Pull-to-refresh for parity with the debt/expense detail scrolls.
                .refreshable { await reloadBundleData() }
            } else {
                BundleDetailUnavailableState(
                    errorMessage: viewModel.errorMessage,
                    onRetry: { Task { await reloadBundleData() } }
                )
            }
        }
        .navigationTitle("bundle_details_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        // Every production entry point PUSHES this screen (home chat routing,
        // the group-chat bundle bubble, the post-create navigationDestination),
        // so it must keep the system back chevron and its edge-swipe. A
        // modal-style "Close" in .cancellationAction replaces both.
        .sheet(isPresented: $showPaySheet, onDismiss: reloadBundleDataAfterSheet) {
            PayFlowView(
                scope: .group(groupId),
                allowTargetSelection: false,
                defaultAmount: snapshot?.suggestedPayAmount,
                defaultMode: .target,
                fixedTarget: PayTarget(sourceType: .expenseBundle, sourceId: bundleId),
                // The bundle response has no `summary.currency_code`
                // (ShowExpenseBundleAction.php:99-104), so reading it there always
                // sent nil and let the server resolve the payment to UZS and
                // FX-convert it — a $400 bundle booked as $0.01. The snapshot
                // resolves the real code from the expense/obligation rows instead.
                // Mirrors DebtDetailView.swift:87-88.
                //
                // `payCurrencyCode`, NOT `currencyCode`: the latter carries a
                // `?? "UZS"` display fallback, and a bundle that spans two
                // currencies — a shape FinalizeExpenseBundleAction.php:167-192
                // supports outright, netting per `currency_code` — has no single
                // code to name. Sending nil there lets the server derive the
                // currency from the obligation being paid; sending a guessed "UZS"
                // would make it FX-convert against a code nobody chose, which is
                // the exact bug this parameter was added to close.
                defaultPayCurrencyCode: payCurrencyCode,
                defaultSourceCurrencyCode: payCurrencyCode
            )
        }
        .sheet(isPresented: $showAddItems, onDismiss: reloadBundleDataAfterSheet) {
            // In dark mode the sheet fill and the dimmed backdrop are the same
            // near-black; the grabber restores the layer boundary the shadow
            // cannot draw there.
            // Opens large for the full expense list but can be dragged down to
            // medium; the grabber restores the dark-mode layer boundary the
            // shadow cannot draw.
            addItemsSheet()
                .presentationDetents([.large, .medium])
                .presentationDragIndicator(.visible)
        }
        .task {
            await loadBundleDataIfNeeded()
        }
        .confirmationDialog(
            "finalize_bundle_confirm_title".localized,
            isPresented: $showFinalizeConfirmation,
            titleVisibility: .visible
        ) {
            Button("finalize_bundle_confirm_action".localized) {
                Task { await finalizeBundle() }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("finalize_bundle_confirm_message".localized)
        }
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { actionFailureMessage != nil },
                set: { if !$0 { actionFailureMessage = nil } }
            )
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(actionFailureMessage ?? "")
        }
    }

    private func finalizeBundle() async {
        let succeeded = await viewModel.finalizeBundle(bundleId: bundleId)
        if succeeded {
            AppHaptics.success()
        } else {
            AppHaptics.error()
            actionFailureMessage = viewModel.errorMessage
                ?? ErrorMessageResolver.fallbackMessage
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

    private func loadMemberNamesIfNeeded() async {
        guard memberNames.isEmpty else { return }
        if case .success(let group) = await GroupSnapshotRepository.shared.fetchGroup(id: groupId) {
            memberNames = Dictionary(
                uniqueKeysWithValues: (group.members ?? []).compactMap { member in
                    member.resolvedFullName.map { (member.userId, $0) }
                }
            )
        }
    }

    private func reloadBundleData() async {
        // The bundle request goes first. Awaiting the member-name lookup ahead
        // of it left `isLoading` false for the whole cold-cache group fetch, so
        // the screen showed "Bundle not found" instead of its skeleton.
        await viewModel.fetchBundleDetails(bundleId: bundleId)
        // If the details fetch failed there is nothing to hang obligations on,
        // and a follow-up call would only overwrite the diagnosis the
        // unavailable state (and its Retry) is about to show.
        guard viewModel.selectedBundle != nil else { return }
        // Names must land before the obligations they label.
        await loadMemberNamesIfNeeded()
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
            showFinalizeConfirmation = true
        case .pay:
            showPaySheet = true
        }
    }
}
