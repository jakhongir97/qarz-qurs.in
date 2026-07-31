import SwiftUI

struct PairChatView: View {
    enum DetailNavigationTarget: Identifiable, Hashable {
        case expense(Int)
        case debt(Int)
        case consolidation(Int)

        var id: String {
            switch self {
            case .expense(let expenseId):
                return "expense-\(expenseId)"
            case .debt(let debtId):
                return "debt-\(debtId)"
            case .consolidation(let proposalId):
                return "consolidation-\(proposalId)"
            }
        }
    }

    let pairId: Int
    let initialPushRoute: PushNotificationRoute?
    @StateObject private var viewModel: PairDetailViewModel
    @StateObject private var debtsViewModel: DebtsViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var payViewModel: PayViewModel
    @ObservedObject private var localState = PairChatLocalStateStore.shared
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    @State private var showPaySheet = false
    @State private var selectedSummary: ChatSummaryItem?
    @State private var pendingTargetedPayRequest: MoneyChatTargetedPayRequest?
    @State private var targetedPayRequest: MoneyChatTargetedPayRequest?
    @State private var showCreateExpenseSheet = false
    @State private var showCreateDebtSheet = false
    @State private var showBorrowRequestSheet = false
    @State private var showConsolidationSheet = false
    @State private var detailNavigationTarget: DetailNavigationTarget?
    @State private var didConsumeInitialPushRoute = false
    @State private var didCompleteInitialLoad = false
    @State private var isTimelineNearBottom = true
    @State private var bottomScrollSignal = 0
    @State private var actionErrorMessage: String?
    @State private var showArchiveConfirmation = false
    /// When this device marked a borrow request's cash as handed over, keyed by
    /// request id. `latest_disbursement.handed_over_at` is now decoded and takes
    /// precedence (`PairBorrowRequestCard.resolvedHandoverMoment`), so this is a
    /// same-session bridge only: it dates the deadline on the lender's own screen
    /// between the handover call and the refresh that brings the timestamp back.
    /// Session-only on purpose: a convenience over the payload, never a substitute.
    @State private var localHandoverTimes: [Int: Date] = [:]

    private let chatBottomAnchorId = "pair-chat-bottom-anchor"

    init(pairId: Int, initialPushRoute: PushNotificationRoute? = nil) {
        self.pairId = pairId
        self.initialPushRoute = initialPushRoute
        _viewModel = StateObject(wrappedValue: PairDetailViewModel(pairId: pairId))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .pair(pairId)))
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .pair(pairId)))
        _payViewModel = StateObject(wrappedValue: PayViewModel(scope: .pair(pairId)))
    }

    private var titleText: String {
        guard let pair = viewModel.pair else {
            return "chat_default_name".localized
        }

        return MoneyChatFormatSupport.pairDisplayName(
            pair,
            currentUserId: currentUserId ?? viewModel.dueSummary?.actorId
        )
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    /// The partner's real name, or nil while the pair is still loading — the
    /// create-debt sheet names whoever must accept the debt.
    private var counterpartyName: String? {
        guard viewModel.pair != nil else { return nil }
        let name = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? nil : name
    }

    private var scopeContext: ScopeContext {
        .pair(pairId)
    }

    private var reviewableConsolidationProposal: ConsolidationProposal? {
        viewModel.reviewableConsolidationProposal(for: currentUserId)
    }

    var body: some View {
        MoneyChatScreenScaffold(
            title: titleText,
            isInitialLoading: timelineItemCount == 0 && !didCompleteInitialLoad,
            // The scaffold force-scrolls to the bottom anchor whenever this
            // value changes. Feeding it the raw item count hijacked the reading
            // position on every pagination merge and refresh, so we pass a
            // signal that only advances for a genuinely new latest item while
            // the reader is already near the bottom.
            itemCount: bottomScrollSignal,
            bottomAnchorId: chatBottomAnchorId,
            onBack: { dismiss() }
        ) {
            HStack(spacing: AppSpacing.small) {
                PairChatToolbarProfileButton(
                    pair: viewModel.pair,
                    currentUserId: currentUserId,
                    displayCurrencyCode: pairSummaryCurrencyCode,
                    colorScheme: colorScheme
                )

                PairChatToolbarMenu(
                    isMuted: localState.isMuted(pairId),
                    isArchived: localState.isArchived(pairId),
                    onToggleMute: toggleMute,
                    onToggleArchive: toggleArchive
                )
            }
        } contextCard: {
            PairChatContextHeaderCard(snapshot: pairContextSnapshot)
        } content: {
            PairChatTimelineContent(
                historyItems: viewModel.historyItems,
                isLoadingMoreHistory: viewModel.isLoadingMoreHistory,
                chatItems: chatItems,
                borrowRequests: viewModel.borrowRequests,
                latestConsolidationProposal: reviewableConsolidationProposal,
                currentUserId: currentUserId,
                counterpartyName: counterpartyName,
                expensesViewModel: expensesViewModel,
                debtsViewModel: debtsViewModel,
                pendingTargetedPayRequest: $pendingTargetedPayRequest,
                selectedSummary: $selectedSummary,
                expensePresentation: expensePresentation(for:),
                debtPresentation: debtPresentation(for:),
                targetedPayRequestForExpense: makeTargetedPayRequest(for:),
                targetedPayRequestForDebt: makeTargetedPayRequest(for:),
                targetedPayRequestForHistoryItem: makeTargetedPayRequest(forHistoryItem:),
                payTitleForHistoryItem: payTitle(forHistoryItem:),
                currentUserName: appState.currentUser?.fullName,
                performBorrowAction: performBorrowAction(_:for:),
                localHandoverTimes: localHandoverTimes,
                performConsolidationDecision: performConsolidationDecision(_:for:),
                isUpdatingCashRequest: payViewModel.isLoading,
                performCashRequestAction: performCashRequestAction(_:for:disputeReason:),
                onOpenHistoryItem: openHistoryItem(_:),
                loadMoreHistoryIfNeeded: viewModel.loadMoreHistoryIfNeeded(currentItemID:),
                refreshOnSuccess: refreshPairDetailsNow,
                loadErrorMessage: viewModel.errorMessage,
                onRetry: { Task { await refreshPairDetailsNow() } },
                onBottomVisibilityChange: { isTimelineNearBottom = $0 }
            )
        } bottomBar: {
            PairChatActionBar(
                onCreateExpense: {
                    appState.performAfterIdentityVerification {
                        showCreateExpenseSheet = true
                    }
                },
                onCreateDebt: {
                    appState.performAfterIdentityVerification {
                        showCreateDebtSheet = true
                    }
                },
                onBorrowRequest: {
                    appState.performAfterIdentityVerification {
                        showBorrowRequestSheet = true
                    }
                },
                canConsolidate: canCurrentUserConsolidate,
                onConsolidate: {
                    appState.performAfterIdentityVerification {
                        showConsolidationSheet = true
                    }
                },
                onPay: {
                    appState.performAfterIdentityVerification {
                        showPaySheet = true
                    }
                }
            )
        }
        .pairChatPresentations(
            pairId: pairId,
            scopeContext: scopeContext,
            counterpartyName: counterpartyName,
            defaultPayAmount: max(-pairNetAmount, 0),
            // `pairNetAmount` is built from `current_user_takes_sum` /
            // `current_user_owes_sum`, which `ShowPairAction.php:90-117` converts
            // into `balances_currency_code` before summing. The prefill and its
            // currency have to travel together.
            defaultPayCurrencyCode: viewModel.pair?.balancesCurrencyCode,
            debtsViewModel: debtsViewModel,
            expensesViewModel: expensesViewModel,
            selectedSummary: $selectedSummary,
            targetedPayRequest: $targetedPayRequest,
            showPaySheet: $showPaySheet,
            showCreateExpenseSheet: $showCreateExpenseSheet,
            showCreateDebtSheet: $showCreateDebtSheet,
            showBorrowRequestSheet: $showBorrowRequestSheet,
            showConsolidationSheet: $showConsolidationSheet,
            pairDetailViewModel: viewModel,
            detailNavigationTarget: $detailNavigationTarget,
            presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
            scheduleRefresh: scheduleRefresh
        )
        .moneyChatLifecycle(
            scenePhase: scenePhase,
            pendingNavigationID: appState.pendingChatNavigation?.id,
            activatePushRoutingContext: { appState.setActivePushRoutingContext(scopeContext) },
            applyInitialPushRouteIfNeeded: applyInitialPushRouteIfNeeded,
            scheduleRefresh: scheduleRefresh,
            handlePendingPushNavigation: handlePendingPushNavigation,
            refreshNow: refreshPairDetailsNow
        )
        .onChange(of: newestTimelineKey) { _ in
            if isTimelineNearBottom {
                bottomScrollSignal += 1
            }
        }
        // In-chat action failures (borrow decisions, cash confirm/dispute,
        // consolidation decisions) must never fail silently.
        .alert(
            "error".localized,
            isPresented: Binding(
                get: { actionErrorMessage != nil },
                set: { isPresented in
                    if !isPresented { actionErrorMessage = nil }
                }
            )
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(actionErrorMessage ?? "")
        }
        .confirmationDialog(
            "pair_archive_confirm_title".localized,
            isPresented: $showArchiveConfirmation,
            titleVisibility: .visible
        ) {
            Button("pair_menu_archive".localized) { confirmArchive() }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("pair_archive_confirm_message".localized)
        }
    }

    /// Identity of the newest timeline entry; changes only when a genuinely
    /// new latest item lands, never on pagination merges of older pages.
    private var newestTimelineKey: String {
        if let newest = viewModel.historyItems.first {
            return newest.stableId
        }
        return "legacy-\(chatItems.count)-\(viewModel.borrowRequests.count)"
    }

    private var chatItems: [MoneyChatTimelineItem] {
        MoneyChatFormatSupport.timelineItems(
            expenses: viewModel.expenses,
            debts: viewModel.debts
        )
    }

    private var timelineItemCount: Int {
        let contentCount = viewModel.historyItems.isEmpty
            ? chatItems.count + viewModel.borrowRequests.count
            : viewModel.historyItems.count
        return contentCount + (reviewableConsolidationProposal == nil ? 0 : 1)
    }

    private func applyInitialPushRouteIfNeeded() {
        MoneyChatWorkflowSupport.applyInitialPushRouteIfNeeded(
            didConsumeInitialPushRoute: &didConsumeInitialPushRoute,
            initialPushRoute: initialPushRoute,
            applyPushRoute: applyPushRoute
        )
    }

    private func handlePendingPushNavigation() {
        MoneyChatWorkflowSupport.handlePendingPushNavigation(
            pendingChatNavigation: appState.pendingChatNavigation,
            expectedContext: scopeContext,
            consumePendingNavigation: appState.consumePendingChatNavigation(id:),
            applyPushRoute: applyPushRoute
        )
    }

    private func applyPushRoute(_ route: PushNotificationRoute) {
        MoneyChatWorkflowSupport.applyPushRoute(
            route,
            expectedContext: scopeContext,
            resolveNavigationTarget: resolveDetailNavigationTarget(for:entityId:),
            navigate: { detailNavigationTarget = $0 },
            refresh: scheduleRefresh
        )
    }

    private func expensePresentation(for expense: Expense) -> MoneyChatItemPresentation {
        let outgoing = expense.creatorId == currentUserId
        return MoneyChatPresentationSupport.expensePresentation(
            expense: expense,
            currentUserId: currentUserId,
            displayAmount: expenseDisplayAmount(expense),
            currencyCode: MoneyChatPaymentSupport.expenseCurrencyCode(expense),
            detail: expenseDetail(for: expense),
            meta: expenseMeta(for: expense),
            sender: outgoing ? "you".localized : titleText,
            senderLabel: nil,
            avatarText: avatarText(isOutgoing: outgoing),
            hasPayableAmount: payableAmount(for: expense) != nil,
            typeTitle: "type_expense".localized,
            badgeTitle: "badge_expense".localized,
            finalizeTitle: "finalize_expense".localized,
            payTitle: "pay_this_expense".localized,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
    }

    private func debtPresentation(for debt: Debt) -> MoneyChatItemPresentation {
        let outgoing = debt.creatorId == currentUserId
        return MoneyChatPresentationSupport.debtPresentation(
            debt: debt,
            currentUserId: currentUserId,
            displayAmount: debtDisplayAmount(debt),
            currencyCode: MoneyChatPaymentSupport.debtCurrencyCode(debt),
            detail: debtDetail(for: debt),
            meta: debtMeta(for: debt),
            sender: outgoing ? "you".localized : titleText,
            senderLabel: nil,
            avatarText: avatarText(isOutgoing: outgoing),
            hasPayableAmount: payableAmount(for: debt) != nil,
            typeTitle: "type_debt".localized,
            badgeTitle: "badge_debt".localized,
            finalizeTitle: "finalize_debt".localized,
            payTitle: "pay_this_debt".localized,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
    }

    private func expenseDisplayAmount(_ expense: Expense) -> Int {
        MoneyChatPaymentSupport.expenseDisplayAmount(expense)
    }

    /// Nil when neither `finalized_amount` nor a participant planned total is on
    /// the payload; the bubble then shows an em-dash instead of a fabricated 0.
    private func debtDisplayAmount(_ debt: Debt) -> Int? {
        MoneyChatPaymentSupport.debtDisplayAmount(
            debt,
            fallbackAmount: debtsViewModel.fallbackAmount(for: debt.id)
        )
    }

    private func expenseDetail(for expense: Expense) -> MoneyChatDetail? {
        MoneyChatPaymentSupport.expenseDetail(
            expense: expense,
            currentUserId: currentUserId,
            displayAmount: expenseDisplayAmount(expense),
            shareAmount: currentUserId.flatMap { expenseShareAmount(expense, userId: $0) },
            copyStyle: .pair
        )
    }

    private func debtDetail(for debt: Debt) -> MoneyChatDetail? {
        MoneyChatPaymentSupport.debtDetail(
            debt: debt,
            currentUserId: currentUserId,
            totalAmount: debtDisplayAmount(debt),
            allowNonParticipantFallback: true,
            copyStyle: .pair
        )
    }

    private func expenseMeta(for expense: Expense) -> String? {
        let fallbackUserIds: [Int] = [expense.creatorId] + (currentUserId.map { [$0] } ?? [])
        return MoneyChatPaymentSupport.expenseMeta(
            splitType: expense.splitType,
            participantCount: MoneyChatParticipantSupport.expenseParticipantTags(
                expense: expense,
                currentUserId: currentUserId,
                fallbackName: participantDisplayName(for:),
                fallbackUserIds: fallbackUserIds,
                excludeCreatorIfPossible: false
            ).count,
            copyStyle: .pair
        )
    }

    private func participantDisplayName(for userId: Int) -> String {
        MoneyChatParticipantSupport.pairDisplayName(
            for: userId,
            currentUserId: currentUserId,
            pair: viewModel.pair,
            fallbackCounterpartyName: titleText,
            currentUserLabel: "label_you_lowercase".localized,
            fallbackName: "user_default_name".localized
        )
    }

    private func debtMeta(for debt: Debt) -> String? {
        MoneyChatPaymentSupport.debtMeta(debt)
    }

    private func expenseShareAmount(_ expense: Expense, userId: Int) -> Int? {
        MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense,
            userId: userId,
            displayAmount: expenseDisplayAmount(expense)
        )
    }

    private func payableAmount(for expense: Expense) -> Int? {
        MoneyChatPaymentSupport.payableAmountForExpense(
            expense: expense,
            currentUserId: currentUserId,
            targetOptions: payViewModel.targetOptions,
            displayAmount: expenseDisplayAmount(expense),
            shareAmount: currentUserId.flatMap { expenseShareAmount(expense, userId: $0) }
        )
    }

    private func payableAmount(for debt: Debt) -> Int? {
        MoneyChatPaymentSupport.payableAmountForDebt(
            debt: debt,
            currentUserId: currentUserId,
            targetOptions: payViewModel.targetOptions,
            totalAmount: debtDisplayAmount(debt),
            allowNonParticipantFallback: true
        )
    }

    private func makeTargetedPayRequest(for expense: Expense) -> MoneyChatTargetedPayRequest {
        MoneyChatPaymentSupport.targetedPayRequest(for: expense, defaultAmount: payableAmount(for: expense))
    }

    private func makeTargetedPayRequest(for debt: Debt) -> MoneyChatTargetedPayRequest {
        MoneyChatPaymentSupport.targetedPayRequest(for: debt, defaultAmount: payableAmount(for: debt))
    }

    /// Paying one obligation straight from its timeline row.
    ///
    /// `/pairs/{id}/history` is a projection — `refreshPairHistorySnapshot`
    /// clears `expenses`/`debts` when it succeeds — so a row cannot be mapped
    /// back to an entity to ask whether it is payable. `/me/balances` can answer
    /// directly: `payViewModel.targetOptions` holds exactly the obligations the
    /// server still expects money on from this user, keyed by the same
    /// (source type, source id) pair the row carries. A settled, rejected,
    /// cancelled or draft row, and any row where the reader is the creditor,
    /// simply is not in that list and gets no Pay verb — which is the gate that
    /// keeps the shortcut from offering a tap that could only earn a 422.
    ///
    /// The amount and its currency both come from the same balance row, so the
    /// prefill can never pair one obligation's sum with another's code.
    private func makeTargetedPayRequest(forHistoryItem item: PairHistoryItem) -> MoneyChatTargetedPayRequest? {
        guard let sourceType = paySourceType(forHistoryItem: item) else { return nil }
        guard let option = payViewModel.targetOptions.first(where: {
            $0.sourceType == sourceType && $0.sourceId == item.id
        }), option.remainingAmount > 0 else {
            return nil
        }

        return MoneyChatPaymentSupport.targetedPayRequest(
            sourceType: sourceType,
            sourceId: item.id,
            defaultAmount: option.remainingAmount,
            currencyCode: option.currencyCode
        )
    }

    private func payTitle(forHistoryItem item: PairHistoryItem) -> String? {
        guard let sourceType = paySourceType(forHistoryItem: item) else { return nil }
        switch sourceType {
        case .debt:
            return "pay_this_debt".localized
        case .expense:
            return "pay_this_expense".localized
        case .expenseBundle, .borrowRequest, .consolidation:
            return nil
        }
    }

    /// Only the two row types PayFlow can target from a pair thread. A borrow
    /// request settles through its own disbursement flow and a consolidation row
    /// is the record of a merge, not an obligation to pay.
    private func paySourceType(forHistoryItem item: PairHistoryItem) -> ObligationSourceType? {
        switch item.normalizedType {
        case "debt":
            return .debt
        case "expense":
            return .expense
        default:
            return nil
        }
    }

    private func performBorrowAction(_ action: PairBorrowRequestAction, for request: BorrowRequest) {
        Task {
            let success: Bool
            switch action {
            case .accept:
                success = await viewModel.decideBorrowRequest(id: request.id, decision: .accept)
            case .reject:
                success = await viewModel.decideBorrowRequest(id: request.id, decision: .reject)
            case .startCash:
                success = await viewModel.startBorrowRequestCashDisbursement(id: request.id)
            case .markCashHandedOver:
                success = await viewModel.markBorrowRequestCashHandedOver(id: request.id)
            case .confirmReceipt:
                success = await viewModel.confirmBorrowRequestCashReceipt(id: request.id)
            case .disputeReceipt:
                success = await viewModel.disputeBorrowRequestCashReceipt(id: request.id)
            case .cancelDisbursement:
                success = await viewModel.cancelBorrowRequestDisbursement(id: request.id)
            }

            if success {
                if action == .markCashHandedOver {
                    // The server starts the confirmation timeout at this
                    // moment; remember it so the row can show a real deadline
                    // instead of the duration-only warning.
                    localHandoverTimes[request.id] = Date()
                }

                switch action {
                case .accept, .startCash, .markCashHandedOver, .confirmReceipt:
                    AppHaptics.success()
                case .reject, .disputeReceipt, .cancelDisbursement:
                    AppHaptics.warning()
                }
                await refreshPairDetailsNow()
            } else {
                AppHaptics.error()
                actionErrorMessage = viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    private func performCashRequestAction(
        _ action: CashPaymentRequestUserAction,
        for request: CashPaymentRequest,
        disputeReason: String
    ) {
        Task {
            let success: Bool
            switch action {
            case .confirm:
                success = await payViewModel.confirmCashPaymentRequest(id: request.id)
            case .dispute:
                success = await payViewModel.disputeCashPaymentRequest(
                    id: request.id,
                    reason: disputeReason
                )
            case .cancel:
                success = await payViewModel.cancelCashPaymentRequest(id: request.id)
            }

            if success {
                // Two-sided cash settlement is the app's signature moment; it
                // deserves physical acknowledgment, not a silent card refresh.
                action == .confirm ? AppHaptics.success() : AppHaptics.warning()
                await refreshPairDetailsNow()
            } else {
                AppHaptics.error()
                viewModel.errorMessage = payViewModel.errorMessage
                actionErrorMessage = payViewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    private func openHistoryItem(_ item: PairHistoryItem) {
        switch item.normalizedType {
        case "expense":
            detailNavigationTarget = .expense(item.id)
        case "debt":
            detailNavigationTarget = .debt(item.id)
        case "obligation_consolidation":
            detailNavigationTarget = .consolidation(item.id)
        default:
            break
        }
    }

    private func performConsolidationDecision(
        _ decision: ConsolidationDecisionValue,
        for proposal: ConsolidationProposal
    ) {
        Task {
            let request: ConsolidationDecisionRequest
            switch decision {
            case .accept:
                guard let documentHash = proposal.acceptanceDocument?.contentHash else {
                    // The missing agreement hash is a developer fact; the user
                    // gets a localized instruction they can act on.
                    let message = "consolidation_accept_unavailable".localized
                    viewModel.errorMessage = message
                    actionErrorMessage = message
                    AppHaptics.error()
                    return
                }
                request = .accept(documentHash: documentHash)
            case .reject:
                request = .reject(reason: nil)
            }

            if await viewModel.decideConsolidation(id: proposal.id, request: request) {
                decision == .accept ? AppHaptics.success() : AppHaptics.warning()
                await refreshPairDetailsNow()
            } else {
                AppHaptics.error()
                actionErrorMessage = viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    private func avatarText(isOutgoing: Bool) -> String {
        MoneyChatParticipantSupport.avatarText(
            isCurrentUser: isOutgoing,
            preferredName: titleText,
            currentUserName: appState.currentUser?.fullName,
            currentUserFallback: "you".localized
        )
    }

    private func refreshPairDetailsNow() async {
        await MoneyChatPresentationSupport.refreshContentAndPayTargets(
            fetchContent: { await viewModel.fetchPairDetails() },
            fetchTargetOptions: { await payViewModel.fetchTargetOptions(forceRefresh: true) }
        )
        didCompleteInitialLoad = true
    }

    private func presentPendingTargetedPayIfNeeded() {
        MoneyChatWorkflowSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingTargetedPayRequest,
            activeRequest: &targetedPayRequest,
            blockers: [
                showPaySheet,
                showCreateExpenseSheet,
                showCreateDebtSheet,
                showBorrowRequestSheet,
                showConsolidationSheet
            ]
        )
    }

    private func toggleMute() {
        localState.toggleMuted(for: pairId)
        AppHaptics.selection()
    }

    /// Archiving retires the chat from the active list but keeps the ledger, so
    /// we drop back to that list to make the change visible; un-archiving from
    /// here just clears the flag and stays put.
    ///
    /// Archiving asks first, because it is the one action here that hides its own
    /// undo: the Unarchive item lives in this thread's overflow menu, and the row
    /// that reaches this thread is what archiving removes from Chats. The prompt
    /// therefore names the way back (Contacts, which lists the pair whether or
    /// not it is archived) instead of leaving the user to discover it.
    private func toggleArchive() {
        guard !localState.isArchived(pairId) else {
            localState.setArchived(false, for: pairId)
            AppHaptics.selection()
            return
        }
        showArchiveConfirmation = true
    }

    private func confirmArchive() {
        localState.setArchived(true, for: pairId)
        AppHaptics.success()
        dismiss()
    }

    private func scheduleRefresh() {
        MoneyChatWorkflowSupport.scheduleRefresh {
            await refreshPairDetailsNow()
        }
    }

    private func resolveDetailNavigationTarget(
        for entityKind: PushNotificationEntityKind,
        entityId: Int
    ) -> DetailNavigationTarget? {
        switch entityKind {
        case .expense:
            return .expense(entityId)
        case .debt:
            return .debt(entityId)
        case .expenseBundle, .payment, .groupMember, .unknown:
            return nil
        }
    }

    private var pairNetAmount: Int {
        let takes = viewModel.pair?.currentUserTakesSum ?? 0
        let owes = viewModel.pair?.currentUserOwesSum ?? 0
        return MoneyChatContextMetricsSupport.netAmount(takes: takes, owes: owes)
    }

    private var pairNetByCurrency: [String: Int] {
        MoneyChatContextMetricsSupport.netByCurrency(
            takesByCurrency: viewModel.pair?.currentUserTakesByCurrency ?? [:],
            owesByCurrency: viewModel.pair?.currentUserOwesByCurrency ?? [:]
        )
    }

    private var pairContextSnapshot: MoneyChatContextSnapshot {
        MoneyChatContextSupport.snapshot(
            copyStyle: .pair,
            netAmount: pairNetAmount,
            netByCurrency: pairNetByCurrency,
            summaryCurrencyCode: pairSummaryCurrencyCode,
            openItemCount: openItemCount
        )
    }

    private var pairSummaryCurrencyCode: String? {
        MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: viewModel.pair?.currentUserTakesByCurrency ?? [:],
            owesByCurrency: viewModel.pair?.currentUserOwesByCurrency ?? [:],
            fallbackCurrencyCode: nil,
            // `displayCurrencyCode`, so a consolidation row — which prices
            // itself in `target_currency_code` and sends no `currency_code` —
            // still votes for the thread's summary currency.
            fallbackSourceCodes: viewModel.historyItems.compactMap(\.displayCurrencyCode)
                + viewModel.expenses.map { MoneyChatPaymentSupport.expenseCurrencyCode($0) }
                + viewModel.debts.map { MoneyChatPaymentSupport.debtCurrencyCode($0) }
        )
    }

    private var canCurrentUserConsolidate: Bool {
        appState.capabilities.obligationConsolidationEnabled
            && pairNetAmount < 0
            && (openItemCount > 0 || !viewModel.historyItems.isEmpty)
    }

    private var openItemCount: Int {
        if !viewModel.historyItems.isEmpty {
            return viewModel.historyItems.filter(Self.isOpenHistoryItem).count
        }

        return MoneyChatContextMetricsSupport.openItemCount(
            openExpenses: MoneyChatContextMetricsSupport.openExpenseCount(viewModel.expenses),
            openDebts: MoneyChatContextMetricsSupport.openDebtCount(viewModel.debts)
        )
    }

    /// Whether a timeline row is still an OPEN obligation.
    ///
    /// `/pairs/{id}/history` concatenates every expense, debt, borrow request,
    /// consolidation and cash request in the pair with no open/closed filter
    /// anywhere (GetPairHistoryAction.php:94-103), so counting the rows counted
    /// rejected asks, cancelled debts, settled expenses and confirmed handovers
    /// as open items — and grew the hero's figure by a page on every scroll back
    /// (50 → 100 → 150) while the balance beside it read "settled".
    ///
    /// The expense and debt vocabulary is deliberately IDENTICAL to the legacy
    /// branch above: `MoneyChatContextMetricsSupport.openExpenseCount` counts
    /// draft|finalized and `openDebtCount` counts draft|active, so
    /// PARTIALLY_ACCEPTED (5) and APPROVAL_PENDING (6) are not counted here
    /// either. They are arguably open obligations, but the two branches have to
    /// agree — otherwise the same pair reports a different number the moment the
    /// history endpoint fails and the client falls back to the entity lists.
    /// Widening that definition means widening it in
    /// Features/Chats/MoneyChatContextSupport.swift and here in one change.
    private static func isOpenHistoryItem(_ item: PairHistoryItem) -> Bool {
        switch item.normalizedType {
        case "expense":
            guard let status = item.status.flatMap(ExpenseStatus.init(rawValue:)) else { return false }
            return status == .draft || status == .finalized
        case "debt":
            guard let status = item.status.flatMap(DebtStatus.init(rawValue:)) else { return false }
            return status == .draft || status == .active
        case "borrow_request":
            // The same split `PairBorrowRequestCard.availableActions` uses:
            // 2/6/7/8/9 are terminal and 1/3/4/5 are the states that still offer
            // the lender or borrower something to do. Listed positively rather
            // than as "not terminal" so a status this build has never seen is not
            // silently counted as an unpaid obligation.
            guard let status = item.borrowRequest?.status ?? item.status else { return false }
            return [1, 3, 4, 5].contains(status)
        case "cash_payment_request":
            // Pending is the only state where money is still expected to move;
            // confirmed/cancelled/disputed/expired are all done with.
            return item.cashPaymentRequest?.status == .pending
        default:
            // A consolidation row is the record of a merge that already
            // happened — the obligation it produced is counted as its own debt
            // row — and a type this build does not know is not evidence of
            // anything the user owes.
            return false
        }
    }
}
