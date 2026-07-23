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
            itemCount: timelineItemCount,
            bottomAnchorId: chatBottomAnchorId,
            onBack: { dismiss() }
        ) {
            PairChatToolbarProfileButton(
                pair: viewModel.pair,
                currentUserId: currentUserId,
                displayCurrencyCode: pairSummaryCurrencyCode,
                colorScheme: colorScheme
            )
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
                expensesViewModel: expensesViewModel,
                debtsViewModel: debtsViewModel,
                pendingTargetedPayRequest: $pendingTargetedPayRequest,
                selectedSummary: $selectedSummary,
                expensePresentation: expensePresentation(for:),
                debtPresentation: debtPresentation(for:),
                targetedPayRequestForExpense: makeTargetedPayRequest(for:),
                targetedPayRequestForDebt: makeTargetedPayRequest(for:),
                performBorrowAction: performBorrowAction(_:for:),
                performConsolidationDecision: performConsolidationDecision(_:for:),
                isUpdatingCashRequest: payViewModel.isLoading,
                performCashRequestAction: performCashRequestAction(_:for:),
                onOpenHistoryItem: openHistoryItem(_:),
                loadMoreHistoryIfNeeded: viewModel.loadMoreHistoryIfNeeded(currentItemID:),
                refreshOnSuccess: refreshPairDetailsNow,
                loadErrorMessage: viewModel.errorMessage,
                onRetry: { Task { await refreshPairDetailsNow() } }
            )
        } bottomBar: {
            PairChatActionBar(
                onCreateExpense: { showCreateExpenseSheet = true },
                onCreateDebt: { showCreateDebtSheet = true },
                onBorrowRequest: { showBorrowRequestSheet = true },
                canConsolidate: canCurrentUserConsolidate,
                onConsolidate: { showConsolidationSheet = true },
                onPay: { showPaySheet = true }
            )
        }
        .pairChatPresentations(
            pairId: pairId,
            scopeContext: scopeContext,
            defaultPayAmount: max(-pairNetAmount, 0),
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

    private func debtDisplayAmount(_ debt: Debt) -> Int {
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
                await refreshPairDetailsNow()
            }
        }
    }

    private func performCashRequestAction(
        _ action: CashPaymentRequestUserAction,
        for request: CashPaymentRequest
    ) {
        Task {
            let success: Bool
            switch action {
            case .confirm:
                success = await payViewModel.confirmCashPaymentRequest(id: request.id)
            case .dispute:
                success = await payViewModel.disputeCashPaymentRequest(id: request.id)
            case .cancel:
                success = await payViewModel.cancelCashPaymentRequest(id: request.id)
            }

            if success {
                await refreshPairDetailsNow()
            } else {
                viewModel.errorMessage = payViewModel.errorMessage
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
                    viewModel.errorMessage = "Missing consolidation document hash."
                    return
                }
                request = .accept(documentHash: documentHash)
            case .reject:
                request = .reject(reason: nil)
            }

            if await viewModel.decideConsolidation(id: proposal.id, request: request) {
                await refreshPairDetailsNow()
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
            fallbackSourceCodes: viewModel.historyItems.compactMap(\.currencyCode)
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
            return viewModel.historyItems.count
        }

        return MoneyChatContextMetricsSupport.openItemCount(
            openExpenses: MoneyChatContextMetricsSupport.openExpenseCount(viewModel.expenses),
            openDebts: MoneyChatContextMetricsSupport.openDebtCount(viewModel.debts)
        )
    }
}
