import SwiftUI

struct HomeView: View {
    struct DebugSeed {
        var showQuickPaySheet = false
        var quickPaySheetContent: AnyView? = nil
    }

    @EnvironmentObject private var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    let onHomeVisibilityChanged: (Bool) -> Void

    @StateObject private var viewModel: HomeViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @State private var quickPayRequest: HomeQuickPayRequest?
    @State private var showDebugQuickPaySheet = false
    @State private var hasLoadedHomeContent = false
    @State private var lastScenePhase: ScenePhase = .active
    @State private var showContacts = false
    @State private var showNewDebtPicker = false
    // The picker and the form are two sheets: the second is armed on the first
    // one's dismissal, because presenting a sheet from a sheet that is still
    // animating out silently drops the presentation.
    @State private var pendingNewDebtTarget: HomeNewDebtTarget?
    @State private var newDebtTarget: HomeNewDebtTarget?
    @State private var opensContactsAfterNewDebtPicker = false
    /// §4 notebook: the shared store plus this screen's presentation state.
    @ObservedObject private var ledgerStore = LedgerStore.shared
    @State private var ledgerDetailEntry: PersonalLedgerEntry?
    /// The scope id the per-user stores were last attached with, so a `/me` that
    /// finally names the account re-attaches exactly once rather than on every
    /// refresh that happens to change the user object.
    @State private var attachedSessionUserId: Int?
    @State private var showLedgerCreate = false
    @State private var opensLedgerEntryAfterNewDebtPicker = false
    // Toggled on each "+" tap so the create glyph bounces (iOS 17+), giving the
    // primary creation gesture the same tactile-visual confirmation the keypad gets.
    @State private var newDebtTapCount = 0

    private let shouldAutoLoadData: Bool
    private let debugSeed: DebugSeed?
    private var totalBalanceText: String {
        // The polarity pill ("You owe" / "You are owed") carries the sign;
        // a signed amount beneath it reads as a double negative.
        let text = MoneyCodec.currencyString(
            fromMinorUnits: abs(viewModel.stats.totalBalanceDisplayMinorUnits),
            code: viewModel.stats.totalBalanceCurrencyCode
        )
        // Same "≈" convention the secondary line already follows: when the portfolio
        // holds more than one currency the headline is a CBU conversion, so it drifts
        // with the rate while the debts behind it never changed. Unqualified, that
        // reads as the app losing track of the money.
        return viewModel.stats.totalBalanceIsConverted ? "≈ \(text)" : text
    }

    private var totalBalanceSecondaryText: String? {
        viewModel.stats.overallByViewSummaryText
    }

    // Locale-grouped so VoiceOver speaks the total as a single number; the visible
    // `totalBalanceText` keeps the app's ASCII-space grouping.
    private var totalBalanceVoiceOverText: String {
        MoneyCodec.voiceOverAmountString(
            fromMinorUnits: abs(viewModel.stats.totalBalanceDisplayMinorUnits),
            code: viewModel.stats.totalBalanceCurrencyCode
        )
    }

    private var balancePolarity: HomeBalancePolarity {
        HomeBalancePolarity(netMinorUnits: viewModel.stats.totalBalanceDisplayMinorUnits)
    }

    private var activityMetrics: HomeActivityMetrics {
        // Backend totals (items_count of /me/balances), never the truncated 8-item
        // recent projection — the hero must not contradict the Receive/Pay lists.
        HomeActivityMetrics(
            oweMeCount: viewModel.receiveItemsTotalCount,
            iOweCount: viewModel.payItemsTotalCount
        )
    }

    private var isHeroLoadingPlaceholder: Bool {
        !viewModel.hasLoadedStats && viewModel.statsErrorMessage == nil
    }

    private var heroInlineErrorMessage: String? {
        viewModel.hasLoadedStats ? nil : viewModel.statsErrorMessage
    }

    // When the hero has nothing at all to show it already owns the failure. Repeating
    // the identical sentence one section down reads as two separate problems, so the
    // Recent Activity banner stands down for that case only — it still fires on the
    // partial failure the hero cannot describe (one direction loaded, one did not).
    private var activityErrorMessage: String? {
        heroInlineErrorMessage == nil ? viewModel.activityErrorMessage : nil
    }

    private var activityErrorPayload: APIErrorPayload? {
        heroInlineErrorMessage == nil ? viewModel.activityErrorPayload : nil
    }

    /// Handovers this user has marked as paid in cash and nobody has confirmed yet.
    private var pendingOutgoingCashHandovers: [CashPaymentRequest] {
        appState.pendingOutgoingCashPaymentRequests
    }

    private var frequentContactItems: [HomeContactSummary] {
        Array(pairsViewModel.pairs.prefix(10)).map { pair in
            HomeContactSummary(
                pairId: pair.id,
                displayName: pairDisplayName(pair)
            )
        }
    }

    /// The create flow may pick any partner, not just the ten shown on the strip.
    private var allContactItems: [HomeContactSummary] {
        pairsViewModel.pairs.map { pair in
            HomeContactSummary(
                pairId: pair.id,
                displayName: pairDisplayName(pair)
            )
        }
    }

    @ViewBuilder
    private var frequentContactsSection: some View {
        switch appState.identityAccessState {
        // Deliberately no Verify action: MyID succeeds for a suspended account
        // and changes nothing, because the gate is on `status`, not on
        // identification. Offering the button here is what made the loop.
        case .accountRestricted:
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                AppSectionHeader(title: "section_direct_messages".localized)
                AppEmptyState(
                    systemImage: "person.crop.circle.badge.exclamationmark",
                    title: "account_suspended_title".localized,
                    subtitle: "account_suspended_body".localized
                )
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }

        // Read tier (§2.2): `/pairs` answers a phone-only token since the
        // read-tier ungate, so `.required` and `.unknown` render the real
        // section — the wall this replaced hid readable data behind a verify
        // card, and the cold-launch spinner card duplicated the section's own
        // loading state. The verify nudge is the one-line banner at the top of
        // the tab; write actions inside the section stay wrapped in
        // `performAfterIdentityVerification`.
        case .verified, .required, .unknown:
            HomeFrequentContactsSection(
                contacts: frequentContactItems,
                isLoading: pairsViewModel.isLoading,
                errorMessage: pairsViewModel.errorMessage,
                errorPayload: pairsViewModel.errorPayload,
                onRetry: retryPairsLoad,
                // Contacts sync and `/users` search stay inside the MyID gate
                // (anti-enumeration carve-out), so starting a chat is write-tier:
                // a phone-only tap meets the MyID sheet, not a 403.
                onStartChat: {
                    appState.performAfterIdentityVerification { showContacts = true }
                },
                onNewDebt: startNewDebt
            )
        }
    }

    private var recentActivityEntries: [HomeRecentActivityEntry] {
        Array(viewModel.obligations.prefix(6)).map { obligation in
            HomeRecentActivityEntry(
                obligation: obligation,
                item: viewModel.balanceItem(for: obligation.id),
                payRequest: makePayRequest(for: obligation)
            )
        }
    }

    init(onHomeVisibilityChanged: @escaping (Bool) -> Void = { _ in }) {
        self.onHomeVisibilityChanged = onHomeVisibilityChanged
        _viewModel = StateObject(wrappedValue: HomeViewModel())
        _pairsViewModel = StateObject(wrappedValue: PairsViewModel())
        self.shouldAutoLoadData = true
        self.debugSeed = nil
    }

    @MainActor
    init(
        onHomeVisibilityChanged: @escaping (Bool) -> Void = { _ in },
        viewModel: HomeViewModel,
        pairsViewModel: PairsViewModel,
        shouldAutoLoadData: Bool,
        debugSeed: DebugSeed? = nil
    ) {
        self.onHomeVisibilityChanged = onHomeVisibilityChanged
        _viewModel = StateObject(wrappedValue: viewModel)
        _pairsViewModel = StateObject(wrappedValue: pairsViewModel)
        _showDebugQuickPaySheet = State(initialValue: debugSeed?.showQuickPaySheet == true)
        self.shouldAutoLoadData = shouldAutoLoadData
        self.debugSeed = debugSeed
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                LazyVStack(spacing: AppSpacing.xxLarge) {
                    // The read-tier nudge (§2.2): a phone-only session browses
                    // everything below; this one line is where "verify" lives now
                    // that the full-screen walls are gone. Renders nothing unless
                    // the state is exactly `.required`.
                    IdentityReadOnlyBanner(
                        state: appState.identityAccessState,
                        onVerify: appState.requestIdentityVerification
                    )

                    // Anything waiting on THIS user outranks the net total: confirming
                    // cash a friend says they sent is the most time-sensitive act in
                    // the app, and it used to sit below the hero (and, before that,
                    // only at the tail of Activity). When nothing is pending the
                    // section disappears entirely and Home opens on the hero as before.
                    if appState.pendingCashPaymentRequestCount > 0 {
                        VStack(alignment: .leading, spacing: AppSpacing.medium) {
                            AppSectionHeader(
                                title: "home_needs_action".localized,
                                count: appState.pendingCashPaymentRequestCount
                            )

                            HomePendingCashConfirmationsRow(
                                count: appState.pendingCashPaymentRequestCount
                            )
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }

                    HomeHeroBalanceSection(
                        totalBalanceText: totalBalanceText,
                        totalBalanceSecondaryText: totalBalanceSecondaryText,
                        activityMetrics: activityMetrics,
                        polarity: balancePolarity,
                        isLoadingPlaceholder: isHeroLoadingPlaceholder,
                        inlineErrorMessage: heroInlineErrorMessage,
                        onRetry: retryActivityLoad,
                        totalBalanceVoiceOverText: totalBalanceVoiceOverText
                    )

                    // Sits between the hero and the bento tiles because that is exactly
                    // where the question arises: the amounts above still include money
                    // this user has already handed over in cash, and until the other
                    // person confirms it the ledger cannot move. Below the totals it
                    // explains them; above them it would look like an action item.
                    if !pendingOutgoingCashHandovers.isEmpty {
                        HomeOutgoingCashHandoversSection(
                            count: pendingOutgoingCashHandovers.count,
                            amountLines: HomeOutgoingCashHandoverSupport.amountLines(
                                for: pendingOutgoingCashHandovers
                            )
                        )
                        .transition(.opacity)
                    }

                    HomeBalanceBentoSection(
                        receiveSummaryText: viewModel.stats.receiveSummaryText,
                        paySummaryText: viewModel.stats.paySummaryText
                    )

                    frequentContactsSection

                    // §7: what is on screen came off disk, and says so — the
                    // balances restore and the notebook restore share the line.
                    if let capturedAt = viewModel.balancesSnapshotCapturedAt
                        ?? ledgerStore.snapshotCapturedAt {
                        OfflineSnapshotBanner(capturedAt: capturedAt)
                    }

                    // §4: the private notebook, merged client-side and clearly
                    // marked. Never part of any server-derived total above.
                    LedgerEntriesSection(
                        store: ledgerStore,
                        onOpenEntry: { ledgerDetailEntry = $0 },
                        onCreateEntry: { showLedgerCreate = true },
                        maxRows: 4
                    )

                    HomeRecentActivitiesSection(
                        items: recentActivityEntries,
                        isLoading: viewModel.isLoadingActivity,
                        errorMessage: activityErrorMessage,
                        errorPayload: activityErrorPayload,
                        onPayNow: presentQuickPay,
                        onRetry: retryActivityLoad,
                        onCreateDebt: presentNewDebtPicker,
                        onWriteFirstLedgerEntry: { showLedgerCreate = true }
                    )
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xxLarge)
                // The inbox slides in from the top when something starts waiting on
                // the user, and away again once they have dealt with it, instead of
                // the page jumping under their thumb.
                .animation(
                    reduceMotion ? nil : AppMotion.standard,
                    value: appState.pendingCashPaymentRequestCount
                )
                .animation(
                    reduceMotion ? nil : AppMotion.standard,
                    value: pendingOutgoingCashHandovers.count
                )
            }
            .scrollIndicators(.hidden)
            .refreshable {
                await refreshHome()
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        // No Profile shortcut here: Profile is a root tab in the same tab bar, and
        // pushing its root left the user on the Profile screen with a back button
        // while Home stayed selected — two live copies with independent state.
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                    .foregroundStyle(AppColors.primary)
                    .allowsHitTesting(false)
                    .background(
                        GeometryReader { proxy in
                            Color.clear
                                .preference(
                                    key: ToolbarLogoFrameKey.self,
                                    value: proxy.frame(in: .global)
                                )
                        }
                    )
                    .opacity(appState.isLaunchHeroActive ? 0 : 1)
                    // The decorative logo is the only element in an otherwise nameless
                    // inline bar; give the root an accessible identity for VoiceOver.
                    .accessibilityLabel("tab_home".localized)
            }

            // Recording a debt is the app's core job; before this it existed only
            // inside a chat's "Add" menu, four taps from the screen the user lands on.
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    newDebtTapCount += 1
                    presentNewDebtPicker()
                } label: {
                    Image(systemName: "plus")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .appMinimumHitTarget(AppIconSize.medium)
                        .modifier(NewDebtBounceModifier(trigger: newDebtTapCount))
                }
                .accessibilityLabel("new_debt_title".localized)
            }
        }
        // "Start chat" from the empty Direct-chats section, same destination the
        // Chats tab uses for the identical call to action.
        .navigationDestination(isPresented: $showContacts) {
            ContactsView()
        }
        .onAppear(perform: handleAppear)
        .onDisappear {
            onHomeVisibilityChanged(false)
        }
        // Anything a counterparty does reaches this device as a push, and both push
        // handlers post `.realtimeScopeUpdated` whether or not Reverb is connected.
        // Without this the ledger behind a notification never moved.
        .onReceive(NotificationCenter.default.publisher(for: .realtimeScopeUpdated)) { _ in
            Task { await reconcileHomeInPlace(forceRefresh: true) }
        }
        .onChange(of: scenePhase, perform: handleScenePhaseChange)
        .onChange(of: appState.currentUser) { currentUser in
            viewModel.updateStats(currentUser: currentUser)
            // The first launch after an install has no remembered id, so `/me`
            // landing is the moment the scope becomes knowable. Re-attaching here
            // is what puts the on-device rows on screen without waiting for a tab
            // switch — and the re-load is what finally writes the offline snapshot,
            // which `save` refuses while the id is nil.
            guard let userId = currentUser?.id, userId != attachedSessionUserId else { return }
            attachedSessionUserId = userId
            viewModel.attachSession(userId: userId)
            Task {
                await ledgerStore.attachSession(userId: userId)
                await ledgerStore.loadInitial(force: true)
            }
        }
        .onChange(of: appState.identityAccessState) { state in
            // Re-ask on any transition that could have changed what the token
            // may read — completing MyID, or `/me` landing after a cold start.
            guard state != .accountRestricted else { return }
            retryPairsLoad()
        }
        .onChange(of: showContacts) { isActive in
            // A chat started from the empty state must appear on the way back.
            guard !isActive else { return }
            retryPairsLoad()
        }
        .sheet(item: $quickPayRequest, onDismiss: handleQuickPayDismiss) { request in
            PayFlowView(
                scope: request.scope,
                allowTargetSelection: false,
                defaultAmount: request.defaultAmount,
                defaultMode: .target,
                fixedTarget: request.target,
                defaultPayCurrencyCode: request.defaultPayCurrencyCode,
                defaultSourceCurrencyCode: request.defaultSourceCurrencyCode
            )
        }
        .sheet(isPresented: $showNewDebtPicker, onDismiss: handleNewDebtPickerDismiss) {
            HomeNewDebtCounterpartyPicker(
                contacts: allContactItems,
                isLoading: pairsViewModel.isLoading,
                errorMessage: pairsViewModel.errorMessage,
                errorPayload: pairsViewModel.errorPayload,
                onRetry: retryPairsLoad,
                onSelect: { contact in
                    // A two-sided debt is a write: the tap meets the MyID sheet
                    // on a read-only session (the picker no longer pre-gates).
                    appState.performAfterIdentityVerification {
                        pendingNewDebtTarget = HomeNewDebtTarget(
                            pairId: contact.pairId,
                            displayName: contact.displayName
                        )
                        showNewDebtPicker = false
                    }
                },
                onStartChat: {
                    opensContactsAfterNewDebtPicker = true
                    showNewDebtPicker = false
                },
                onCreateLedgerEntry: {
                    opensLedgerEntryAfterNewDebtPicker = true
                    showNewDebtPicker = false
                },
                showsLedgerRowFirst: appState.identityTier == .readOnly
            )
        }
        .sheet(item: $newDebtTarget, onDismiss: handleNewDebtDismiss) { target in
            HomeNewDebtSheet(
                pairId: target.pairId,
                counterpartyName: target.displayName
            )
        }
        .sheet(isPresented: $showDebugQuickPaySheet, content: debugQuickPaySheet)
        .sheet(item: $ledgerDetailEntry) { entry in
            LedgerEntryDetailView(entryId: entry.id, openedClientRef: entry.clientRef)
        }
        .sheet(isPresented: $showLedgerCreate) {
            LedgerEntryFormView()
        }
    }

    /// Records a debt straight against a known contact (the Home contact-strip
    /// long-press), skipping the counterparty picker since the person is resolved.
    private func startNewDebt(with contact: HomeContactSummary) {
        appState.performAfterIdentityVerification {
            newDebtTarget = HomeNewDebtTarget(
                pairId: contact.pairId,
                displayName: contact.displayName
            )
        }
    }

    private func presentNewDebtPicker() {
        // The picker itself opens for every session (§4): its notebook row is
        // the phone-only path and MUST be reachable without MyID. Selecting a
        // real counterparty re-gates below, so the write tier is intact.
        // A cold Home may not have the partner list yet; the picker must not
        // open on an empty roster the user actually has.
        if pairsViewModel.pairs.isEmpty, !pairsViewModel.isLoading {
            retryPairsLoad()
        }
        showNewDebtPicker = true
    }

    private func handleNewDebtPickerDismiss() {
        if let target = pendingNewDebtTarget {
            pendingNewDebtTarget = nil
            newDebtTarget = target
        } else if opensContactsAfterNewDebtPicker {
            opensContactsAfterNewDebtPicker = false
            showContacts = true
        } else if opensLedgerEntryAfterNewDebtPicker {
            opensLedgerEntryAfterNewDebtPicker = false
            showLedgerCreate = true
        }
    }

    private func handleNewDebtDismiss() {
        retryPairsLoad()
        Task {
            appState.fetchMe(force: true)
            await viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
        }
    }

    private func handleAppear() {
        onHomeVisibilityChanged(true)
        viewModel.updateStats(currentUser: appState.currentUser)

        guard shouldAutoLoadData else { return }
        appState.fetchMe(force: false)
        appState.refreshPendingCashPaymentRequestCount()

        guard !hasLoadedHomeContent else {
            // Home is the landing screen and its subject changes from every other
            // tab: a debt recorded in Chats, a cash payment confirmed in Activity, a
            // settlement on a debt screen. None of those tell Home, and the backend
            // never pushes a user their own action, so a one-shot load left the
            // flagship screen the least current one in the app. `MeBalancesRepository`
            // holds a 12-second TTL and de-duplicates in-flight calls, so a tab flip
            // costs nothing; within that window the re-entry simply re-reads the
            // cache, so this makes Home current, not live.
            Task { await reconcileHomeInPlace(forceRefresh: false) }
            return
        }
        hasLoadedHomeContent = true
        Task {
            await loadHomeContent(forceRefresh: false)
        }
    }

    private func handleScenePhaseChange(_ phase: ScenePhase) {
        let previousPhase = lastScenePhase
        lastScenePhase = phase
        // Only a genuine return to the foreground is worth a re-read. A phase that
        // was already `.active` cannot have "come back", so the transient flips
        // SwiftUI reports around sheets and Control Centre do not each cost a round
        // of fetches.
        guard phase == .active, previousPhase != .active else { return }
        Task { await reconcileHomeInPlace(forceRefresh: true) }
    }

    /// The one non-destructive re-read behind every "this may have gone stale"
    /// trigger. Nothing here can collapse the page: each section keeps its loaded
    /// rows while a refresh runs (only an empty section may show its skeleton), the
    /// hero keeps `hasLoadedStats`, and no section is unmounted, so the scroll
    /// position survives. Does nothing before the first load — the initial fetch in
    /// `handleAppear` owns that.
    @MainActor
    private func reconcileHomeInPlace(forceRefresh: Bool) async {
        guard shouldAutoLoadData, hasLoadedHomeContent else { return }
        appState.refreshPendingCashPaymentRequestCount()
        await loadHomeContent(forceRefresh: forceRefresh)
    }

    @MainActor
    private func refreshHome() async {
        guard shouldAutoLoadData else { return }

        appState.fetchMe(force: true)
        appState.refreshPendingCashPaymentRequestCount()
        viewModel.updateStats(currentUser: appState.currentUser)
        await loadHomeContent(forceRefresh: true)
    }

    private func retryPairsLoad() {
        // `/pairs` is a read: phone-only tokens are served since the read-tier
        // ungate, so only a suspended account skips the fetch.
        guard appState.identityAccessState != .accountRestricted else { return }
        Task {
            await pairsViewModel.fetchPairs(forceRefresh: true)
        }
    }

    private func retryActivityLoad() {
        Task {
            await viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
        }
    }

    @MainActor
    private func loadHomeContent(forceRefresh: Bool) async {
        // Scoping the disk snapshots to this user must happen before any
        // restore can (§7) — the notebook's and the balances'.
        // `sessionUserId`, not `currentUser?.id`: Home mounts in the same runloop
        // turn as `AppState.init`, long before `/me` can answer, and on an offline
        // launch it never answers at all. A nil id skips the on-device notebook
        // read and the snapshot restore outright, so both halves of §7 stayed
        // invisible for the whole session.
        attachedSessionUserId = appState.sessionUserId
        await ledgerStore.attachSession(userId: appState.sessionUserId)
        viewModel.attachSession(userId: appState.sessionUserId)
        async let ledgerTask: Void = ledgerStore.loadInitial(force: forceRefresh)
        async let obligationsTask: Void = viewModel.fetchRecentObligations(limit: 8, forceRefresh: forceRefresh)
        // Pairs are a read too: fetched for every non-suspended session since
        // the read-tier ungate, not just verified ones.
        guard appState.identityAccessState != .accountRestricted else {
            _ = await (obligationsTask, ledgerTask)
            return
        }
        async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: forceRefresh)
        _ = await (obligationsTask, pairsTask, ledgerTask)
    }

    private func handleQuickPayDismiss() {
        Task {
            appState.fetchMe(force: true)
            appState.refreshPendingCashPaymentRequestCount()
            await viewModel.fetchRecentObligations(limit: 8, forceRefresh: true)
        }
    }

    @ViewBuilder
    private func debugQuickPaySheet() -> some View {
        if let quickPaySheetContent = debugSeed?.quickPaySheetContent {
            quickPaySheetContent
        }
    }

    private func presentQuickPay(_ request: HomeQuickPayRequest) {
        appState.performAfterIdentityVerification {
            quickPayRequest = request
        }
    }

    private func pairDisplayName(_ pair: Pair) -> String {
        MoneyChatFormatSupport.pairDisplayName(
            pair,
            currentUserId: appState.currentUser?.id
        )
    }

    private func minorUnits(from obligation: Obligation) -> Int {
        if let minor = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return minor
        }

        // Past the domain ceiling the codec now returns nil rather than an Int that
        // silently wrapped, so an unrepresentable figure reads as zero instead of
        // rendering a fabricated (or negative) amount on the home card.
        let doubleValue = Double(obligation.amount) ?? 0
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue)) ?? 0
    }

    private func makePayRequest(for obligation: Obligation) -> HomeQuickPayRequest? {
        guard obligation.status == .open,
              let item = viewModel.balanceItem(for: obligation.id),
              isPayDirection(item: item, obligation: obligation),
              let scope = scopeContext(from: item) else {
            return nil
        }

        // Never synthesize a payment target for an unknown backend source type.
        guard let targetSourceType = item.quickPayResolvedSourceType,
              isPayableSourceType(targetSourceType) else { return nil }
        guard let targetSourceId = item.sourceId ?? (obligation.sourceId > 0 ? obligation.sourceId : nil) else {
            return nil
        }

        let target = PayTarget(sourceType: targetSourceType, sourceId: targetSourceId)
        let defaultAmount = max(
            item.remainingAmount
                ?? item.amount
                ?? item.totalAmount
                ?? abs(minorUnits(from: obligation)),
            0
        )
        let currencyCode = item.displayCurrencyCode ?? MoneyCodec.normalizedCurrencyCode(obligation.currencyCode)

        return HomeQuickPayRequest(
            scope: scope,
            target: target,
            defaultAmount: defaultAmount > 0 ? defaultAmount : nil,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    private func scopeContext(from item: MeBalanceItem) -> ScopeContext? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId else {
            return nil
        }

        switch scopeType {
        case .group:
            return .group(scopeId)
        case .pair:
            return .pair(scopeId)
        }
    }

    private func isPayDirection(item: MeBalanceItem, obligation: Obligation) -> Bool {
        if let balanceType = item.balanceType {
            return balanceType == .pay
        }
        return minorUnits(from: obligation) < 0
    }

    private func isPayableSourceType(_ sourceType: ObligationSourceType) -> Bool {
        switch sourceType {
        case .debt, .expense, .expenseBundle, .borrowRequest, .consolidation:
            return true
        }
    }
}

/// Bounces the "+" glyph on each tap (iOS 17+); a no-op on earlier releases so the
/// button behaves identically there.
private struct NewDebtBounceModifier: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.appSymbolBounce(trigger)
        } else {
            content
        }
    }
}
