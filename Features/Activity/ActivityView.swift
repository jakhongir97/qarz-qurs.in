import SwiftUI

struct ActivityView: View {
    @StateObject private var viewModel: ActivityViewModel
    @State private var selectedFilter: ActivityFilter = .all
    @State private var quickPayRequest: ActivityQuickPayRequest?
    @State private var isExporting = false
    @State private var exportItem: ActivityExportShareItem?
    @EnvironmentObject private var appState: AppState
    private let shouldAutoFetch: Bool
    private let debugCurrentUserId: Int?

    private var currentUserId: Int? {
        debugCurrentUserId ?? appState.currentUser?.id
    }

    private var summaryCounts: ActivitySummaryCounts {
        ActivitySummaryCounts.make(from: viewModel.obligations)
    }

    private var filteredSections: [ActivityViewModel.ActivitySection] {
        if selectedFilter == .all {
            return viewModel.sections
        }

        return viewModel.sections.compactMap { section in
            let items = section.items.filter { selectedFilter.includes($0) }
            guard !items.isEmpty else { return nil }
            return ActivityViewModel.ActivitySection(
                id: section.id,
                title: section.title,
                date: section.date,
                items: items
            )
        }
    }

    private var lastVisibleItemID: Int? {
        filteredSections.last?.items.last?.id
    }

    /// A failure that left nothing on screen. It owns the whole surface: the
    /// summary chips have no counts to state and the header banner would only
    /// repeat what the content card already says. A partial-direction failure
    /// keeps data on screen and stays with the header banner instead.
    private var blockingLoadErrorMessage: String? {
        guard viewModel.obligations.isEmpty,
              let message = viewModel.errorMessage,
              !message.isEmpty else {
            return nil
        }
        return message
    }

    @MainActor
    init(
        viewModel: ActivityViewModel? = nil,
        shouldAutoFetch: Bool = true,
        debugSeed: ActivityViewDebugSeed? = nil
    ) {
        _viewModel = StateObject(wrappedValue: viewModel ?? ActivityViewModel())
        _quickPayRequest = State(initialValue: debugSeed?.quickPay.map(ActivityQuickPayRequest.init(seed:)))
        _isExporting = State(initialValue: debugSeed?.isExporting ?? false)
        _exportItem = State(initialValue: debugSeed?.exportFileURL.map(ActivityExportShareItem.init(fileURL:)))
        self.shouldAutoFetch = shouldAutoFetch
        self.debugCurrentUserId = debugSeed?.currentUserId
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: AppSpacing.xLarge) {
                    ActivityHeaderSection(
                        selectedFilter: $selectedFilter,
                        summaryCounts: summaryCounts,
                        errorMessage: viewModel.errorMessage,
                        exportErrorMessage: viewModel.exportErrorMessage,
                        hasBlockingLoadError: blockingLoadErrorMessage != nil,
                        onRetryLoad: { Task { await refreshActivities() } },
                        onRetryExport: { Task { await exportActivity() } }
                    )

                    ActivityPendingCashSection(
                        requests: viewModel.pendingCashPaymentRequests,
                        currentUserId: currentUserId,
                        counterpartyNames: viewModel.cashRequestCounterpartyNames,
                        actionRequestID: viewModel.cashPaymentRequestActionID,
                        isBusy: viewModel.isLoading,
                        errorMessage: viewModel.cashPaymentErrorMessage,
                        onAction: performCashPaymentRequestAction
                    )

                    ActivityContentSection(
                        isLoading: viewModel.isLoading,
                        filteredSections: filteredSections,
                        isLoadingMore: viewModel.isLoadingMore,
                        showsEmptyState: viewModel.pendingCashPaymentRequests.isEmpty,
                        loadErrorMessage: blockingLoadErrorMessage,
                        activeFilter: selectedFilter,
                        hasMorePages: viewModel.hasMorePages,
                        loadedItemCount: viewModel.obligations.count,
                        onRetry: { Task { await refreshActivities() } },
                        onLoadMore: { Task { await viewModel.loadNextPage() } },
                        itemForObligation: { obligation in
                            viewModel.item(for: obligation.id)
                        },
                        makePayRequest: { obligation in
                            makePayRequest(for: obligation)
                        },
                        onSelectPayRequest: { request in
                            presentPayRequest(request)
                        },
                        onItemVisible: { itemID in
                            handleVisibleItem(itemID)
                        }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, AppSpacing.medium)
                .padding(.bottom, AppSpacing.xxLarge)
            }
        }
        .navigationTitle("activity_title".localized)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            if appState.capabilities.activityCSVExportEnabled {
                ToolbarItem(placement: .navigationBarTrailing) {
                    ActivityExportToolbarButton(
                        isExporting: isExporting,
                        onExport: {
                            Task { await exportActivity() }
                        }
                    )
                }
            }
        }
        .task {
            await fetchIfNeeded()
        }
        .task(id: appState.capabilities.cashPaymentRecoveryEnabled) {
            await refreshPendingCashPaymentRequestsIfAvailable()
        }
        .refreshable {
            await refreshActivities()
        }
        .sheet(item: $quickPayRequest, onDismiss: reconcileAfterQuickPay) { request in
            quickPaySheet(for: request)
        }
        .sheet(item: $exportItem) { item in
            ActivityShareSheet(items: [item.fileURL])
        }
    }

    private func fetchIfNeeded() async {
        guard shouldAutoFetch else { return }
        guard viewModel.obligations.isEmpty else { return }
        await viewModel.fetchObligations(forceRefresh: false)
    }

    private func refreshActivities() async {
        await viewModel.fetchObligations(forceRefresh: true)
        await refreshPendingCashPaymentRequestsIfAvailable()
    }

    private func refreshPendingCashPaymentRequestsIfAvailable() async {
        guard appState.capabilities.cashPaymentRecoveryEnabled else { return }
        await viewModel.refreshPendingCashPaymentRequests(currentUserId: currentUserId)
    }

    /// The quick-pay sheet dismisses identically whether the payment went
    /// through or the user backed out, and PayFlowView reports neither back.
    /// So the follow-up reconciles in place — no loading card, no pagination
    /// reset, no scroll jump — and cancelling Pay Now costs the reader nothing.
    private func reconcileAfterQuickPay() {
        Task {
            await viewModel.reconcileAfterQuickPay()
            await refreshPendingCashPaymentRequestsIfAvailable()
        }
    }

    @ViewBuilder
    private func quickPaySheet(for request: ActivityQuickPayRequest) -> some View {
        PayFlowView(
            scope: request.scope,
            allowTargetSelection: false,
            defaultAmount: request.defaultAmount,
            defaultMode: .target,
            fixedTarget: request.target,
            defaultPayCurrencyCode: request.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: request.defaultSourceCurrencyCode,
            debugSeed: request.payFlowDebugSeed
        )
    }

    private func makePayRequest(for obligation: Obligation) -> ActivityQuickPayRequest? {
        ActivityQuickPaySupport.makeRequest(
            obligation: obligation,
            item: viewModel.item(for: obligation.id)
        )
    }

    private func presentPayRequest(_ request: ActivityQuickPayRequest) {
        quickPayRequest = request
    }

    private func handleVisibleItem(_ itemID: Int) {
        guard itemID == lastVisibleItemID else { return }
        Task {
            await viewModel.loadMoreIfNeeded(
                currentItemID: itemID,
                lastVisibleItemID: itemID
            )
        }
    }

    private func performCashPaymentRequestAction(
        _ action: CashPaymentRequestUserAction,
        request: CashPaymentRequest
    ) {
        Task {
            let succeeded = await viewModel.performCashPaymentRequestAction(
                action,
                requestID: request.id,
                currentUserId: currentUserId
            )
            if succeeded {
                await refreshActivities()
            }
        }
    }

    private func exportActivity() async {
        guard !isExporting else { return }
        guard appState.capabilities.activityCSVExportEnabled else { return }
        isExporting = true
        defer { isExporting = false }

        if let exportedURL = await viewModel.exportActivity() {
            exportItem = ActivityExportShareItem(fileURL: exportedURL)
        }
    }
}
