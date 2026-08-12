import SwiftUI

struct ActivityView: View {
    @StateObject private var viewModel: ActivityViewModel
    @State private var selectedFilter: ActivityFilter = .all
    @State private var quickPayRequest: ActivityQuickPayRequest?
    /// §4 notebook: shared store + this tab's presentation state.
    @ObservedObject private var ledgerStore = LedgerStore.shared
    /// §5 receipts: shared store + the dispute prompt's state.
    @ObservedObject private var receiptsStore = CashReceiptsStore.shared
    /// §11.2: the settled archive ("Yopilganlar") and which half is showing.
    @StateObject private var settledArchive = SettledArchiveModel()
    @State private var showsSettledArchive = false
    @State private var disputeTarget: CashReceipt?
    @State private var disputeNote = ""
    @State private var ledgerDetailEntry: PersonalLedgerEntry?
    @State private var showLedgerCreate = false
    @State private var isExporting = false
    @State private var exportItem: ActivityExportShareItem?
    // The sheet's onDismiss is handed no item, so the URL to delete has to be held
    // where it outlives the presentation.
    @State private var exportedFileURLPendingCleanup: URL?
    @State private var settledCashConfirmation: ActivitySettledCashConfirmation?
    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    /// The deployment target is iOS 16, whose `onChange(of:perform:)` hands over
    /// only the new value, so the previous phase is tracked here to keep the
    /// "came back from somewhere else" guard explicit rather than implied.
    @State private var lastScenePhase: ScenePhase = .active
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
            // A truncated ledger is an incomplete one even though no page remains
            // to fetch: the server stopped at its own ceiling, so the count is a
            // floor and has to keep the "+" form.
            isComplete: !viewModel.hasMorePages && !viewModel.isTruncated,
            isUnknown: viewModel.obligations.isEmpty
                && (viewModel.isLoading || viewModel.hasMorePages)
        )
    }

    /// One line under the ledger when the server cut it off, in the same caption
    /// treatment as the pending-cash notice. Not an error and not a retry —
    /// nothing the reader can do fetches the rest — so it must not wear banner
    /// chrome.
    private var truncationNotice: String? {
        guard viewModel.isTruncated else { return nil }
        return String(
            format: "activity_truncated_notice".localized,
            ActivityViewModel.serverRowCapPerDirection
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

    /// The notebook offer this tab makes when the obligation ledger has nothing
    /// to show — the same sheet the notebook section's own button opens.
    ///
    /// Activity used to end in a cul-de-sac for a phone-only session: its empty
    /// state offered the Chats tab, and both doors there are write-tier, so two
    /// of the four tabs resolved to a passport demand and the one feature that
    /// needs no MyID was invisible on both. It is offered on the FAILED-load
    /// branch too, because the read that fails for such a session is exactly the
    /// gated one — the moment the on-device notebook is all that works.
    ///
    /// Nil once the notebook has rows: `LedgerEntriesSection` then renders above
    /// this with its own "write a new entry" button, and a second card calling it
    /// the *first* entry would be both duplicated and untrue.
    private var writeFirstLedgerEntryAction: (() -> Void)? {
        guard ledgerStore.openEntries.isEmpty else { return nil }
        return { showLedgerCreate = true }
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
                    // The read-tier nudge (§2.2), same one line as Home and
                    // Chats. Activity never had a wall — its gate leaked in as a
                    // red error banner instead (the gate-as-error defect); this
                    // is the honest replacement, and the view model now drops
                    // the identity 403 from its error strings.
                    IdentityReadOnlyBanner(
                        state: appState.identityAccessState,
                        onVerify: appState.requestIdentityVerification
                    )

                    // The same statement Home and Chats already make, and the one
                    // this tab was missing. `IdentityReadOnlyBanner` draws nothing
                    // outside `.required`, so a suspended account met no explanation
                    // anywhere on Activity — while `/me/receipts` (a read, mounted
                    // above the `identity.verified` group) still filled the inbox
                    // with Confirm and Dispute buttons whose taps land on
                    // `performAfterIdentityVerification`'s `.accountRestricted`
                    // break: no sheet, no message, not even a haptic.
                    if appState.identityAccessState == .accountRestricted {
                        AppEmptyState(
                            systemImage: "person.crop.circle.badge.exclamationmark",
                            title: "account_suspended_title".localized,
                            subtitle: "account_suspended_body".localized
                        )
                        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    }

                    // §11.2: open ledger or the settled archive — one screen,
                    // two honest halves.
                    Picker("settled_archive_segment_label".localized, selection: $showsSettledArchive) {
                        Text("settled_archive_segment_open".localized).tag(false)
                        Text("settled_archive_segment_settled".localized).tag(true)
                    }
                    .pickerStyle(.segmented)

                    if showsSettledArchive {
                        // §7's honesty line covers this half too: restored
                        // notebook entries render inside the archive, and
                        // disk-old content must say it is disk-old here as
                        // much as on the open half.
                        if let capturedAt = viewModel.snapshotCapturedAt
                            ?? ledgerStore.snapshotCapturedAt {
                            OfflineSnapshotBanner(capturedAt: capturedAt)
                        }

                        SettledArchiveSection(
                            model: settledArchive,
                            ledgerStore: ledgerStore,
                            onOpenLedgerEntry: { ledgerDetailEntry = $0 }
                        )
                    } else {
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

                    // §7: what is on screen came off disk, and says so — the
                    // balances restore and the notebook restore share the line.
                    if let capturedAt = viewModel.snapshotCapturedAt
                        ?? ledgerStore.snapshotCapturedAt {
                        OfflineSnapshotBanner(capturedAt: capturedAt)
                    }

                    // §5: the receipts surface — the payer's confirm/dispute
                    // inbox first. Confirm and dispute are writes and meet the
                    // MyID sheet on a read-only session.
                    ActivityReceiptsSection(
                        store: receiptsStore,
                        currentUserId: currentUserId,
                        onConfirm: { receipt in
                            appState.performAfterIdentityVerification {
                                Task {
                                    if await receiptsStore.confirm(receiptId: receipt.id) {
                                        AppHaptics.success()
                                        await viewModel.fetchObligations(forceRefresh: true)
                                    } else {
                                        AppHaptics.error()
                                    }
                                }
                            }
                        },
                        onDispute: { receipt in
                            appState.performAfterIdentityVerification {
                                disputeNote = ""
                                disputeTarget = receipt
                            }
                        }
                    )

                    // §4: notebook entries ride the same tab, chip-marked and
                    // outside every server-derived figure.
                    LedgerEntriesSection(
                        store: ledgerStore,
                        onOpenEntry: { ledgerDetailEntry = $0 },
                        onCreateEntry: { showLedgerCreate = true }
                    )

                    // `LedgerStore.loadMore()` had no caller anywhere in the app, so
                    // the notebook stopped at the first page of 50 — and that page
                    // is every status, settled rows included, so a user who migrated
                    // 80 phone-only rows could not open, settle or remind on the
                    // oldest of them from any surface. This is the uncapped mount
                    // (Home passes `maxRows: 4`), so it is where the rest belongs.
                    // Same shape as the settled archive's own footer, and its own
                    // wording: the obligations list further down already carries a
                    // plain "Load more", and two identical buttons on one screen
                    // would page whichever list the user did not mean.
                    if ledgerStore.hasMore, !ledgerStore.openEntries.isEmpty {
                        Button {
                            Task { await ledgerStore.loadMore() }
                        } label: {
                            Text("ledger_load_more_entries".localized)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppColors.primary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(ledgerStore.isLoading)
                    }

                    ActivityContentSection(
                        isLoading: viewModel.isLoading,
                        filteredSections: filteredSections,
                        isLoadingMore: viewModel.isLoadingMore,
                        showsEmptyState: viewModel.pendingCashPaymentRequests.isEmpty,
                        loadErrorMessage: blockingLoadErrorMessage,
                        activeFilter: selectedFilter,
                        hasMorePages: viewModel.hasMorePages,
                        loadedItemCount: viewModel.obligations.count,
                        truncationNotice: truncationNotice,
                        onRetry: { Task { await refreshActivities() } },
                        onLoadMore: { Task { await viewModel.loadNextPage() } },
                        onWriteFirstLedgerEntry: writeFirstLedgerEntryAction,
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
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("activity_title".localized)
        // Was `.large`, which is where the header collision came from: at an
        // accessibility size the large title is several times its normal height,
        // and it grows *into* the content instead of pushing it down — the title
        // landed on the filter segments and the Export item overlapped them from
        // the trailing edge. Inline is what Home uses for the same reason, and it
        // keeps the title and Export on one row at every text size.
        .navigationBarTitleDisplayMode(.inline)
        // No `toolbarBackground` pin here, and none anywhere else in the tab bar:
        // Home, Chats and Profile all leave the bar on the system appearance, so
        // it is transparent at the scroll edge and picks up the standard blurred
        // material the moment content passes under it. Pinning `AppColors.background`
        // opted this one tab out of that transition — the bar was a flat slab of
        // colour at every offset, visibly unlike the other three. The floor the pin
        // was there to provide is what the scrolled material already is, and it
        // arrives only when something is actually underneath.
        //
        // Without an opaque colour of our own to keep in step, the `toolbarColorScheme`
        // pin goes with it: the system material derives its own light/dark, so the
        // bar no longer flips palette when the inverse cash card scrolls beneath it.
        .toolbar {
            // No longer gated on `capabilities.activityCSVExportEnabled`: the
            // file is written from the pages already on screen, so it works
            // whatever the server says — and no server says anything. `/enums`
            // now carries a top-level `features` node
            // (`GetEnumsAction.php:108-115`), but it names only
            // `payments.direct_enabled` and `obligation_consolidation.enabled`;
            // `activity_export.csv_enabled` appears in neither the node nor the
            // deprecated alias, so it resolves to false forever and had kept this
            // button permanently hidden. What does gate it is having something to
            // export; an Export that can only answer "nothing to export" is a
            // button that lies about being available.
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
        .sheet(item: $ledgerDetailEntry) { entry in
            LedgerEntryDetailView(entryId: entry.id, openedClientRef: entry.clientRef)
        }
        .sheet(isPresented: $showLedgerCreate) {
            LedgerEntryFormView()
        }
        .task {
            // `sessionUserId` rather than `currentUser?.id`: the notebook and the
            // offline snapshot are both refused without an id, and `/me` has not
            // necessarily answered — offline it never does. See `AppState.sessionUserId`.
            await ledgerStore.attachSession(userId: appState.sessionUserId)
            await ledgerStore.loadInitial()
        }
        .task {
            await receiptsStore.loadInitial()
        }
        // §10: a receipt push landed us here (or arrived while here). Consume
        // the request and pull the fresh truth — the push carries no amounts,
        // deliberately, so the refetch is the content.
        .onChange(of: appState.pendingActivityNavigation?.id) { _ in
            guard let pending = appState.pendingActivityNavigation else { return }
            // The consume waits a runloop, exactly as the chat twin defers its
            // push (`ChatsView.handlePendingNavigation`). Two observers fire on
            // this one change — `MainTabView` selects the Activity tab, this one
            // refetches — and `activateActivityTabIfNeeded` guards on the value
            // still being non-nil. Consuming inside the tap's own transaction
            // made "does the tab switch at all" depend on undocumented sibling
            // ordering: serviced first, the request was gone before the shell
            // could read it and the user stayed where they were while this list
            // silently refreshed behind them.
            let pendingID = pending.id
            Task { @MainActor in
                appState.consumePendingActivityNavigation(id: pendingID)
            }
            Task {
                await receiptsStore.loadInitial(force: true)
                await viewModel.fetchObligations(forceRefresh: true)
            }
        }
        .onAppear {
            if let pending = appState.pendingActivityNavigation {
                appState.consumePendingActivityNavigation(id: pending.id)
                Task { await receiptsStore.loadInitial(force: true) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .receiptsUpdated)) { _ in
            Task {
                await receiptsStore.loadInitial(force: true)
                await viewModel.fetchObligations(forceRefresh: true)
            }
        }
        // The dispute asks one optional note (§5); iOS 16 alerts host a field.
        .alert(
            "receipt_dispute_title".localized,
            isPresented: Binding(
                get: { disputeTarget != nil },
                set: { if !$0 { disputeTarget = nil } }
            )
        ) {
            TextField("receipt_dispute_note_prompt".localized, text: $disputeNote)
            Button("receipt_dispute_button".localized, role: .destructive) {
                guard let receipt = disputeTarget else { return }
                let note = disputeNote
                Task {
                    if await receiptsStore.dispute(receiptId: receipt.id, note: note) {
                        AppHaptics.warning()
                        await viewModel.fetchObligations(forceRefresh: true)
                    } else {
                        AppHaptics.error()
                    }
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("receipt_dispute_message".localized)
        }
        .onReceive(NotificationCenter.default.publisher(for: .cashPaymentRequestsCreated)) { notification in
            adoptCreatedCashPaymentRequests(notification)
        }
        // Anything a counterparty does reaches this device as a push, and both
        // push handlers post `.realtimeScopeUpdated` whether or not Reverb is
        // connected. Without this the ledger behind a notification never moved.
        .onReceive(NotificationCenter.default.publisher(for: .realtimeScopeUpdated)) { _ in
            Task { await reconcileLedgerInPlace() }
        }
        .onChange(of: scenePhase, perform: handleScenePhaseChange)
        // The CSV is the entire ledger sitting in tmp/, and iOS only sweeps tmp under
        // storage pressure. By the time the sheet is gone whatever accepted the file
        // holds its own copy, so this one has no reason to stay on disk.
        .sheet(item: $exportItem, onDismiss: {
            if let url = exportedFileURLPendingCleanup {
                try? FileManager.default.removeItem(at: url)
                exportedFileURLPendingCleanup = nil
            }
        }) { item in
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
        guard viewModel.hasCompletedInitialLoad else {
            await viewModel.fetchObligations(forceRefresh: false)
            return
        }
        // An already-resolved ledger is not a fresh one. The user can pay one of
        // these very debts from Chats or from a debt screen, and nothing tells
        // this tab: the pay path broadcasts only `.cashPaymentRequestsCreated`
        // (and only when the response carried cash requests), and the backend
        // never pushes a user their own action, so no notification arrives for
        // the payer. Re-entering the tab therefore has to re-read what is loaded
        // — in place, so nothing collapses to a skeleton and nothing jumps.
        await reconcileLedgerInPlace()
    }

    /// The one non-destructive refresh used by every "this may have gone stale"
    /// trigger. Deliberately does nothing before the first successful load: a
    /// reconcile has no pages to re-read then, and the initial fetch owns that.
    private func reconcileLedgerInPlace() async {
        guard shouldAutoFetch, viewModel.hasCompletedInitialLoad else { return }
        // Forced: `loadInitial` latches `hasLoaded` and early-returns otherwise,
        // so a receipts load that failed on first appearance would never be
        // retried by a tab return or a foreground return — the inbox card would
        // stay empty for the rest of the session with nothing to tap.
        await receiptsStore.loadInitial(force: true)
        await viewModel.reconcileAfterQuickPay()
        await refreshPendingCashPaymentRequests()
    }

    private func handleScenePhaseChange(_ phase: ScenePhase) {
        let previousPhase = lastScenePhase
        lastScenePhase = phase
        // Only a genuine return to the foreground is worth a re-read. A phase
        // that was already `.active` cannot have "come back", so the transient
        // flips SwiftUI reports around alerts and Control Centre do not each
        // cost the reader a round of page fetches.
        guard phase == .active, previousPhase != .active else { return }
        Task { await reconcileLedgerInPlace() }
    }

    private func refreshActivities() async {
        // Pull-to-refresh is the reader's own retry; it has to reach the
        // receipts inbox too, and only `force` gets past the `hasLoaded` latch.
        await receiptsStore.loadInitial(force: true)
        await viewModel.fetchObligations(forceRefresh: true)
        await refreshPendingCashPaymentRequests()
    }

    /// Recovers the account-wide inbox — but only where a listing endpoint backs
    /// it. Under `.localOnly` the route does not exist on the backend, so the
    /// four triggers that reach here (first appearance, pull-to-refresh, tab
    /// return, post-quick-pay reconcile) would each buy a 404 on the reader's
    /// metered data and learn nothing the card does not already say.
    private func refreshPendingCashPaymentRequests() async {
        guard ActivityCashRequestInboxAvailability.current == .serverListed else { return }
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

    /// Adopt `POST /pay` rows immediately rather than waiting for the next server
    /// refresh; pay sheets anywhere in the app publish this notification.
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
        appState.performAfterIdentityVerification {
            quickPayRequest = request
        }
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
        request: CashPaymentRequest,
        reason: String
    ) {
        appState.performAfterIdentityVerification {
            Task {
                let counterpartyName = viewModel.cashRequestCounterpartyNames[request.id]
                let updated = await viewModel.performCashPaymentRequestAction(
                    action,
                    requestID: request.id,
                    currentUserId: currentUserId,
                    reason: reason
                )
                if let updated {
                    // Acknowledging received cash is the heaviest action here; it
                    // must resolve into a visible "settled", not into the row
                    // silently leaving the card.
                    //
                    // Built from the server's returned row, never from the row
                    // that was on screen: the confirm may have applied less than
                    // was asked, or nothing at all, and only the response says so.
                    if action == .confirm {
                        withAnimation(reduceMotion ? nil : AppMotion.standard) {
                            settledCashConfirmation = ActivitySettledCashConfirmation(
                                id: updated.id,
                                amountText: PayFlowComponentSupport.cashRequestAmountText(
                                    updated,
                                    fallbackCurrencyCode: updated.currencyCode ?? "UZS"
                                ),
                                spokenAmountText: ActivityCashAmountSpeech.spokenAmountText(for: updated),
                                counterpartyName: counterpartyName,
                                shortfallText: PayFlowComponentSupport.cashRequestShortfallText(
                                    updated,
                                    fallbackCurrencyCode: updated.currencyCode ?? "UZS"
                                ),
                                appliedNothing: updated.confirmedPaymentId == nil
                            )
                        }
                    }
                    await refreshActivities()
                }
            }
        }
    }

    private func exportActivity() async {
        guard !isExporting else { return }
        isExporting = true
        defer { isExporting = false }

        if let exportedURL = await viewModel.exportActivity() {
            exportedFileURLPendingCleanup = exportedURL
            exportItem = ActivityExportShareItem(fileURL: exportedURL)
        }
    }
}
