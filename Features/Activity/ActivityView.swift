import SwiftUI

struct ActivityView: View {
    @StateObject private var viewModel: ActivityViewModel
    @State private var selectedFilter: ActivityFilter = .all
    @State private var quickPayRequest: ActivityQuickPayRequest?
    @State private var isExporting = false
    @State private var exportItem: ActivityExportShareItem?
    @State private var settledCashConfirmation: ActivitySettledCashConfirmation?
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let shouldAutoFetch: Bool
    private let debugCurrentUserId: Int?

    private var currentUserId: Int? {
        debugCurrentUserId ?? appState.currentUser?.id
    }

    /// The chips count what is loaded, and the ledger is paged. Until the last
    /// page lands the numbers are a floor; before the first one they are simply
    /// unknown. Saying so is the difference between a filter and a wrong total.
    private var summaryCounts: ActivitySummaryCounts {
        ActivitySummaryCounts.make(
            from: viewModel.obligations,
            isComplete: !viewModel.hasMorePages,
            isUnknown: viewModel.obligations.isEmpty
                && (viewModel.isLoading || viewModel.hasMorePages)
        )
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

            ScrollView {
                VStack(spacing: AppSpacing.xLarge) {
                    ActivityHeaderSection(
                        selectedFilter: $selectedFilter,
                        summaryCounts: summaryCounts,
                        errorMessage: viewModel.errorMessage,
                        hasBlockingLoadError: blockingLoadErrorMessage != nil,
                        onRetryLoad: { Task { await refreshActivities() } }
                    )

                    if let settledCashConfirmation {
                        ActivitySettledCashCard(confirmation: settledCashConfirmation)
                            .task(id: settledCashConfirmation.id) {
                                try? await Task.sleep(nanoseconds: 3_500_000_000)
                                guard !Task.isCancelled else { return }
                                withAnimation(reduceMotion ? nil : AppMotion.standard) {
                                    self.settledCashConfirmation = nil
                                }
                            }
                            .transition(.opacity)
                    }

                    ActivityPendingCashSection(
                        requests: viewModel.pendingCashPaymentRequests,
                        currentUserId: currentUserId,
                        counterpartyNames: viewModel.cashRequestCounterpartyNames,
                        actionRequestID: viewModel.cashPaymentRequestActionID,
                        isBusy: viewModel.isLoading,
                        errorMessage: viewModel.cashPaymentErrorMessage,
                        limitationNotice: ActivityCashRequestInboxAvailability.current.limitationNotice,
                        emptyStateNotice: ActivityCashRequestInboxAvailability.current.emptyStateNotice,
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
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("activity_title".localized)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            // No longer gated on `capabilities.activityCSVExportEnabled`: the
            // file is written from the pages already on screen, so it works
            // whatever the server says — and `/enums` says nothing at all, which
            // had kept this button permanently hidden. What does gate it is
            // having something to export; an Export that can only answer
            // "nothing to export" is a button that lies about being available.
            if !viewModel.obligations.isEmpty {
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
        // Bind the card to the app-wide adopted set before anything can be adopted
        // into it, so the tab badge and this list are one set seen twice rather
        // than two caches. Idempotent: re-appearing re-binds and re-flushes.
        .onAppear {
            viewModel.attachInboxStore(appState)
        }
        .task {
            await refreshPendingCashPaymentRequests()
        }
        .refreshable {
            await refreshActivities()
        }
        .sheet(item: $quickPayRequest, onDismiss: reconcileAfterQuickPay) { request in
            quickPaySheet(for: request)
        }
        .onReceive(NotificationCenter.default.publisher(for: .cashPaymentRequestsCreated)) { notification in
            adoptCreatedCashPaymentRequests(notification)
        }
        .sheet(item: $exportItem) { item in
            ActivityShareSheet(items: [item.fileURL])
        }
        // An export that fails while the reader is scrolled into the ledger has
        // to report where the tap happened, not as a banner two screens up.
        .alert("action_failed_title".localized, isPresented: exportFailureAlertPresented) {
            Button("retry".localized) {
                Task { await exportActivity() }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text(viewModel.exportErrorMessage ?? ErrorMessageResolver.fallbackMessage)
        }
    }

    private var exportFailureAlertPresented: Binding<Bool> {
        Binding(
            get: { viewModel.exportErrorMessage?.isEmpty == false },
            set: { presented in
                if !presented {
                    viewModel.exportErrorMessage = nil
                }
            }
        )
    }

    private func fetchIfNeeded() async {
        guard shouldAutoFetch else { return }
        // Was `guard viewModel.obligations.isEmpty` — which is also true of an
        // account that HAS loaded and simply has no activity, so every re-entry to
        // this tab re-fetched and replayed the skeleton. Ask whether we have
        // resolved the ledger, not whether it happens to be empty.
        guard !viewModel.hasCompletedInitialLoad else { return }
        await viewModel.fetchObligations(forceRefresh: false)
    }

    private func refreshActivities() async {
        await viewModel.fetchObligations(forceRefresh: true)
        await refreshPendingCashPaymentRequests()
    }

    /// No capability check any more: this makes no request. It re-resolves the
    /// counterparty names on the requests this device already holds, and the
    /// flag it used to consult (`payments.features.cash_payment_recovery_enabled`)
    /// is never sent by `/enums`, so it only ever read false.
    private func refreshPendingCashPaymentRequests() async {
        await viewModel.refreshPendingCashPaymentRequests(currentUserId: currentUserId)
    }

    /// The quick-pay sheet dismisses identically whether the payment went
    /// through or the user backed out, and PayFlowView reports neither back.
    /// So the follow-up reconciles in place — no loading card, no pagination
    /// reset, no scroll jump — and cancelling Pay Now costs the reader nothing.
    private func reconcileAfterQuickPay() {
        Task {
            await viewModel.reconcileAfterQuickPay()
            await refreshPendingCashPaymentRequests()
        }
    }

    /// `POST /pay` is the only source of these rows, from any pay sheet anywhere in
    /// the app — not just this tab's own quick-pay. Adopting them on the broadcast
    /// rather than on sheet dismissal is what makes the inbox fill at all.
    private func adoptCreatedCashPaymentRequests(_ notification: Notification) {
        guard let requests = notification.userInfo?[CashPaymentRequestsCreatedKey.requests] as? [CashPaymentRequest],
              !requests.isEmpty else { return }
        Task {
            await viewModel.adoptCashPaymentRequests(requests, currentUserId: currentUserId)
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
        // A transient money task should read as dismissible at a glance — a
        // visible grabber says "swipe to back out" without touching the flow's
        // own detents or step behaviour.
        .presentationDragIndicator(.visible)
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
            let counterpartyName = viewModel.cashRequestCounterpartyNames[request.id]
            let succeeded = await viewModel.performCashPaymentRequestAction(
                action,
                requestID: request.id,
                currentUserId: currentUserId
            )
            if succeeded {
                // Acknowledging received cash is the heaviest action here; it
                // must resolve into a visible "settled", not into the row
                // silently leaving the card.
                if action == .confirm {
                    withAnimation(reduceMotion ? nil : AppMotion.standard) {
                        settledCashConfirmation = ActivitySettledCashConfirmation(
                            id: request.id,
                            amountText: PayFlowComponentSupport.cashRequestAmountText(
                                request,
                                fallbackCurrencyCode: request.currencyCode ?? "UZS"
                            ),
                            counterpartyName: counterpartyName
                        )
                    }
                }
                await refreshActivities()
            }
        }
    }

    private func exportActivity() async {
        guard !isExporting else { return }
        isExporting = true
        defer { isExporting = false }

        if let exportedURL = await viewModel.exportActivity() {
            exportItem = ActivityExportShareItem(fileURL: exportedURL)
        }
    }
}
