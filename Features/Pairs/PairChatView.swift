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
    /// The viewer's blocked set. This screen is the one that carries the Block
    /// verb, so it is also the one that has to answer for Apple's "instantly" —
    /// see `handleModerationChange`.
    @ObservedObject private var moderation = ModerationStore.shared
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
    /// §3 Duplicate from a history row.
    @State private var duplicateDebtRequest: PairDuplicateDebtRequest?
    /// §5: the creditor-side receive-cash sheet.
    @State private var showReceiveCashSheet = false
    @ObservedObject private var receiptsStore = CashReceiptsStore.shared
    /// §9: this thread's text half.
    @StateObject private var messagesModel: PairMessagesModel
    @State private var messageDraft = ""
    @State private var messageReportTarget: ReportContentTarget?
    @State private var showBorrowRequestSheet = false
    /// The lender-records-cash-already-given flow. Reached from the borrow
    /// sheet, which is the only surface that names cash loans at all.
    @State private var showCashLoanRecordSheet = false
    @State private var showConsolidationSheet = false
    @State private var detailNavigationTarget: DetailNavigationTarget?
    @State private var didConsumeInitialPushRoute = false
    @State private var didCompleteInitialLoad = false
    @State private var isTimelineNearBottom = true
    @State private var bottomScrollSignal = 0
    @State private var actionErrorMessage: String?
    @State private var showArchiveConfirmation = false
    /// The cash-loan action awaiting whatever it still needs from the user. Each
    /// is its own state so the wrong sheet can never be presented for an action.
    @State private var pendingAcceptance: CashLoanAcceptanceContext?
    @State private var pendingDisputeContext: CashLoanCommandContext?
    @State private var pendingWithdrawContext: CashLoanCommandContext?
    @State private var pendingPlainAction: CashLoanCommandContext?

    private let chatBottomAnchorId = "pair-chat-bottom-anchor"

    init(pairId: Int, initialPushRoute: PushNotificationRoute? = nil) {
        self.pairId = pairId
        self.initialPushRoute = initialPushRoute
        _viewModel = StateObject(wrappedValue: PairDetailViewModel(pairId: pairId))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .pair(pairId)))
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .pair(pairId)))
        _payViewModel = StateObject(wrappedValue: PayViewModel(scope: .pair(pairId)))
        _messagesModel = StateObject(wrappedValue: PairMessagesModel(pairId: pairId))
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
        withCashLoanPresentations(chatBody)
    }

    /// The cash-loan sheets live in their own layer.
    ///
    /// Not organisational: folding four more `item:`-driven presentations into
    /// `chatBody` pushes that single expression past the Swift type-checker's
    /// budget and the whole file stops compiling.
    private func withCashLoanPresentations(_ content: some View) -> some View {
        content
        .sheet(item: $pendingAcceptance) { context in
            CashLoanAcceptanceSheet(
                document: context.document,
                confirmTitle: context.code.title,
                onConfirm: { hash in submitAcceptance(context, hash: hash) },
                onCancel: { pendingAcceptance = nil }
            )
        }
        .sheet(item: $pendingDisputeContext) { context in
            CashLoanReasonSheet<CashHandoverDisputeReason>(
                title: "loan_action_dispute_cash_receipt".localized,
                explanation: "loan_dispute_explanation".localized,
                confirmTitle: "loan_action_dispute_cash_receipt".localized,
                isDestructive: true,
                onConfirm: { reason, detail in
                    pendingDisputeContext = nil
                    guard let handoverId = context.request.cashHandoverId else {
                        actionErrorMessage = ErrorMessageResolver.fallbackMessage
                        return
                    }
                    runCashLoanCommand(isForward: false) {
                        await viewModel.disputeCashHandover(
                            cashHandoverId: handoverId,
                            reason: reason,
                            detail: detail,
                            action: context.action
                        )
                    }
                },
                onCancel: { pendingDisputeContext = nil }
            )
        }
        .sheet(item: $pendingWithdrawContext) { context in
            CashLoanReasonSheet<CashHandoverWithdrawReason>(
                title: "loan_action_withdraw_cash_handover".localized,
                explanation: "loan_withdraw_explanation".localized,
                confirmTitle: "loan_action_withdraw_cash_handover".localized,
                isDestructive: true,
                onConfirm: { reason, detail in
                    pendingWithdrawContext = nil
                    guard let handoverId = context.request.cashHandoverId else {
                        actionErrorMessage = ErrorMessageResolver.fallbackMessage
                        return
                    }
                    runCashLoanCommand(isForward: false) {
                        await viewModel.withdrawCashHandover(
                            cashHandoverId: handoverId,
                            reason: reason,
                            detail: detail,
                            action: context.action
                        )
                    }
                },
                onCancel: { pendingWithdrawContext = nil }
            )
        }
        // Decline and cancel take neither a document nor a reason code, so they
        // get the lightweight confirmation the other two would drown out.
        .confirmationDialog(
            pendingPlainAction?.action.known?.title ?? "",
            isPresented: Binding(
                get: { pendingPlainAction != nil },
                set: { if !$0 { pendingPlainAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let context = pendingPlainAction, let code = context.action.known {
                Button(code.title, role: .destructive) {
                    pendingPlainAction = nil
                    runCashLoanCommand(isForward: false) {
                        switch code {
                        case .decline:
                            return await viewModel.declineLoanRequest(
                                borrowRequestId: context.request.id,
                                action: context.action
                            )
                        case .cancelRequest:
                            return await viewModel.cancelLoanRequest(
                                borrowRequestId: context.request.id,
                                action: context.action
                            )
                        default:
                            return false
                        }
                    }
                }
            }
            Button("cancel".localized, role: .cancel) { pendingPlainAction = nil }
        } message: {
            Text(pendingPlainAction?.action.known == .decline
                 ? "loan_decline_confirm_message".localized
                 : "loan_cancel_confirm_message".localized)
        }
    }

    private var chatBody: some View {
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
                performConsolidationDecision: performConsolidationDecision(_:for:),
                isUpdatingCashRequest: payViewModel.isLoading,
                performCashRequestAction: performCashRequestAction(_:for:disputeReason:),
                onOpenHistoryItem: openHistoryItem(_:),
                loadMoreHistoryIfNeeded: viewModel.loadMoreHistoryIfNeeded(currentItemID:),
                refreshOnSuccess: refreshPairDetailsNow,
                loadErrorMessage: viewModel.errorMessage,
                onRetry: { Task { await refreshPairDetailsNow() } },
                onBottomVisibilityChange: { isTimelineNearBottom = $0 },
                // Creating the copy is a write: the tap meets the MyID sheet on
                // a read-only session, exactly like the action bar's Create.
                onDuplicateHistoryItem: { item in
                    appState.performAfterIdentityVerification {
                        duplicateDebtRequest = PairDuplicateDebtRequest(draft: .duplicating(item))
                    }
                },
                messages: messagesModel.messages,
                outgoingMessages: messagesModel.outgoing,
                hasOlderMessages: messagesModel.hasOlder,
                isLoadingOlderMessages: messagesModel.isLoadingOlder,
                onLoadOlderMessages: {
                    Task { await messagesModel.loadOlder() }
                },
                onReportMessage: { message in
                    messageReportTarget = ReportContentTarget(
                        reportableType: .message,
                        reportableId: message.id,
                        context: .pair,
                        // The masked body, matching the masked headline
                        // `PairHistoryItemCard` reports (`PairChatSections.swift:908-911`).
                        // Report survives a block — the two verbs are independent
                        // — so the raw string would reprint the hidden sentence
                        // back at the reader. The report is addressed by
                        // `reportable_id`; the moderator loses nothing.
                        subject: PairTimelineBlockedText.messageBody(of: message)
                    )
                },
                onRetryOutgoingMessage: { id in
                    Task { await messagesModel.retry(outgoingId: id) }
                },
                onDiscardOutgoingMessage: { id in
                    // The words come back to the composer rather than being
                    // destroyed. When something is already typed there they go
                    // above it — clobbering a draft to rescue another one would
                    // just move the loss.
                    guard let restored = messagesModel.discard(outgoingId: id),
                          !restored.isEmpty else { return }
                    messageDraft = messageDraft.isEmpty
                        ? restored
                        : restored + "\n" + messageDraft
                }
            )
        } bottomBar: {
            VStack(spacing: AppSpacing.small) {
            // §9: words above money verbs. Hidden until the list load has
            // answered that the routes are there — never on the optimistic
            // pre-probe frame; disabled with the standing blocked copy when
            // moderation says so.
            if messagesModel.composerIsAvailable {
                PairMessageComposer(
                    draft: $messageDraft,
                    // Two sources, and the second one is the one that arrives in
                    // time. `isBlockedByModeration` is only set by a refusal, so
                    // on its own it paints a working composer to someone who
                    // blocked this person themselves, and answers them with a
                    // `.failed` bubble after they have typed and sent. The
                    // viewer's own blocked set is loaded before any of that
                    // (§13.8.1 requires the client to hold one, because
                    // server-side masking has known holes) and `moderation` is
                    // observed here, so the field is disabled from the first
                    // frame that knows.
                    isBlocked: messagesModel.isBlockedByModeration
                        || moderation.isBlocked(counterpartyUserId),
                    onSend: {
                        let body = messageDraft
                        // The draft clears only when the write actually
                        // proceeds. Clearing before the gate resolves meant a
                        // cancelled MyID sheet silently destroyed the typed
                        // message — nothing sent, nothing kept.
                        appState.performAfterIdentityVerification {
                            messageDraft = ""
                            Task { await messagesModel.send(body: body) }
                        }
                    }
                )
            }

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
                // Same gate as the others: `POST .../cash-loan-records/review`
                // 403s `identity.verification_required` for an unverified lender
                // (`CreatePairCashLoanReviewAction.php:94-100`).
                onRecordCashLoan: {
                    appState.performAfterIdentityVerification {
                        showCashLoanRecordSheet = true
                    }
                },
                canConsolidate: canCurrentUserConsolidate,
                onConsolidate: {
                    appState.performAfterIdentityVerification {
                        showConsolidationSheet = true
                    }
                },
                canReceiveCash: canCurrentUserReceiveCash,
                onReceiveCash: {
                    appState.performAfterIdentityVerification {
                        showReceiveCashSheet = true
                    }
                },
                onPay: {
                    appState.performAfterIdentityVerification {
                        showPaySheet = true
                    }
                }
            )
            }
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
            duplicateDebtRequest: $duplicateDebtRequest,
            showReceiveCashSheet: $showReceiveCashSheet,
            counterpartyUserId: counterpartyUserId,
            showBorrowRequestSheet: $showBorrowRequestSheet,
            showCashLoanRecordSheet: $showCashLoanRecordSheet,
            showConsolidationSheet: $showConsolidationSheet,
            pairDetailViewModel: viewModel,
            detailNavigationTarget: $detailNavigationTarget,
            presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
            scheduleRefresh: scheduleRefresh
        )
        // §5: availability decides whether the bar offers "Pul oldim" at all;
        // a no-op after the first launch-wide load.
        .task {
            await receiptsStore.loadInitial()
        }
        // §9: the thread's words load beside its money. The session user id
        // arms the optimistic-twin dedupe (it must never fire without one).
        .task {
            messagesModel.currentUserId = currentUserId
            await messagesModel.loadInitial()
        }
        .sheet(item: $messageReportTarget) { target in
            ReportContentSheet(target: target)
        }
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
        .onChange(of: moderation.blockedUserIds) { _ in
            handleModerationChange()
        }
        // An operator flipping consolidation back on reaches the client through
        // `/enums`, never through the list endpoint — that route stays 404 until
        // it is probed again, and the veto is what stops it being probed. So the
        // flag turning true is the one thing allowed to lift a latched refusal.
        .onChange(of: appState.capabilities.obligationConsolidationEnabled) { enabled in
            viewModel.applyConsolidationCapability(enabled)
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
        // The composer is the first TextField this screen ever had, and the
        // screen is pushed inside the tab shell with the tab bar hidden. Popped
        // with the keyboard up, the Chats list came back underneath a keyboard
        // belonging to a thread that no longer exists, with the tab bar
        // animating in behind it. The house pattern for a pushed screen
        // carrying a field (`AddMembersView`).
        .onDisappear {
            dismissKeyboard()
        }
    }

    /// Identity of the newest timeline entry; changes only when a genuinely
    /// new latest item lands, never on pagination merges of older pages.
    /// Words count: a sent or received text sits at the newest end and must
    /// pull the thread down exactly like a money event does — otherwise the
    /// new bubble lands behind the keyboard and the sender re-sends.
    private var newestTimelineKey: String {
        var key = viewModel.historyItems.first?.stableId
            ?? "legacy-\(chatItems.count)-\(viewModel.borrowRequests.count)"
        if let newestMessage = messagesModel.messages.last {
            key += "|m\(newestMessage.id)"
        }
        if let newestOutgoing = messagesModel.outgoing.last {
            key += "|o\(newestOutgoing.id)"
        }
        return key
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

    /// Routes a server-advertised action to whatever it needs before it can be
    /// sent: a signed document, a reason code, or nothing at all.
    ///
    /// The action object itself is carried through so the command is issued
    /// against the server's own href — including the `cash_handover` id, which
    /// this view never has to know how to find.
    private func performBorrowAction(_ action: CashLoanAvailableAction, for request: BorrowRequest) {
        guard let code = action.known else { return }

        switch code {
        case .acceptAndHandoverCash, .confirmCashReceipt:
            // Both require the hash of a document the user has actually read, so
            // neither can fire from the card.
            guard let document = request.actionDocument else {
                actionErrorMessage = "loan_document_unavailable".localized
                return
            }
            pendingAcceptance = CashLoanAcceptanceContext(
                request: request,
                action: action,
                code: code,
                document: document
            )
        case .disputeCashReceipt:
            pendingDisputeContext = CashLoanCommandContext(request: request, action: action)
        case .withdrawCashHandover:
            pendingWithdrawContext = CashLoanCommandContext(request: request, action: action)
        case .decline, .cancelRequest:
            pendingPlainAction = CashLoanCommandContext(request: request, action: action)
        }
    }

    private func runCashLoanCommand(
        isForward: Bool,
        _ work: @escaping () async -> Bool
    ) {
        Task {
            let success = await work()
            if success {
                isForward ? AppHaptics.success() : AppHaptics.warning()
                await refreshPairDetailsNow()
            } else {
                AppHaptics.error()
                actionErrorMessage = viewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    private func submitAcceptance(_ context: CashLoanAcceptanceContext, hash: String) {
        pendingAcceptance = nil
        // Pin the locale the document was rendered under. If the user switched
        // the app language between opening this sheet and tapping accept, the
        // standing header would no longer describe the text they signed and the
        // server would answer 409 on a hash that is otherwise perfectly valid.
        let locale = context.document.displayLocale
        switch context.code {
        case .acceptAndHandoverCash:
            runCashLoanCommand(isForward: true) {
                await viewModel.handOverCash(
                    borrowRequestId: context.request.id,
                    acceptedDocumentHash: hash,
                    action: context.action,
                    documentLocale: locale
                )
            }
        case .confirmCashReceipt:
            guard let handoverId = context.request.cashHandoverId else {
                actionErrorMessage = ErrorMessageResolver.fallbackMessage
                return
            }
            runCashLoanCommand(isForward: true) {
                await viewModel.confirmCashReceipt(
                    cashHandoverId: handoverId,
                    acceptedDocumentHash: hash,
                    action: context.action,
                    documentLocale: locale
                )
            }
        default:
            break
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

    /// Re-fetch the thread whenever the viewer's blocked set moves.
    ///
    /// The rows are masked at DECODE (`Models/Pair.swift:482-494`), so a block
    /// taken from a row's own long-press menu changed nothing that was already on
    /// screen: the slur stayed, above a menu still offering Block for the same
    /// person. `PairTimelineBlockedText` closes that at render for the fields the
    /// cards draw; this closes it for everything a fresh decode owns and render
    /// cannot — the counterparty's name in the title bar, the consolidation
    /// card's terms, the legacy interactive bubbles — and it is the ONLY thing
    /// that handles the other direction, since no render-time rule can restore
    /// text a decoder has already replaced with a placeholder. So an unblock,
    /// from the profile sheet over this very thread, brings the words back here.
    ///
    /// Fired on any change rather than only on additions, for that reason. The
    /// two mechanisms are deliberately redundant: this one is best-effort (the
    /// request can fail, and `refreshedHistoryItems(page:preserving:)` keeps
    /// already-loaded older pages verbatim), the render-time one is not.
    ///
    /// Two guards, both narrow:
    ///
    ///  • a live session, because `reset()` empties the set on sign-out —
    ///    without it, signing out fires a pair fetch with no token and paints an
    ///    error on a thread that is being torn down.
    ///  • the initial load having finished, because `refreshPairDetailsNow` sets
    ///    `didCompleteInitialLoad` and `PairDetailViewModel`'s gate
    ///    (`RealtimeRefreshGate.run`) returns immediately while a fetch is
    ///    already in flight. The launch-time `GET /me/blocks` landing mid-load
    ///    would therefore mark the load complete over an empty timeline and flash
    ///    the "no activity" state. Nothing is lost by skipping: rows still being
    ///    decoded are decoded against the set that just changed.
    private func handleModerationChange() {
        guard appState.currentUser != nil, didCompleteInitialLoad else { return }
        Task { await refreshPairDetailsNow() }
    }

    private func refreshPairDetailsNow() async {
        await MoneyChatPresentationSupport.refreshContentAndPayTargets(
            fetchContent: { await viewModel.fetchPairDetails() },
            fetchTargetOptions: { await payViewModel.fetchTargetOptions(forceRefresh: true) }
        )
        // §9: pull-to-refresh, re-entry and returning to the foreground reload
        // the words with the money. This is NOT the push path — it never was,
        // whatever the comment here used to claim: the realtime refresh runs
        // through `PairDetailViewModel`, which owns no messages. A message push
        // (§0.0.22's `entity_type: "message"`) is handled by the thread's own
        // observer inside `PairMessagesModel`.
        await messagesModel.loadInitial(force: true)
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
                showCashLoanRecordSheet,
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

    /// §5's creditor gate, the consolidate gate's mirror: positive net means
    /// the counterparty owes this user. Hidden entirely until the receipts
    /// routes exist on the server — and until the list load has SAID so:
    /// `isUnavailable` starts false, so reading it alone offered "Pul oldim"
    /// on entry and withdrew it a round-trip later, which against a pre-deploy
    /// server was the only time it ever showed.
    ///
    /// "Has said so" means the load has STOPPED WAITING, not that it succeeded:
    /// `hasLoaded` latches only on an answer, so one transport failure or 5xx
    /// hid this control for the rest of the screen visit. `didAttemptInitialLoad`
    /// covers that case; the 404 keeps hiding it through `isAvailable`.
    private var canCurrentUserReceiveCash: Bool {
        (receiptsStore.hasLoaded || receiptsStore.didAttemptInitialLoad)
            && receiptsStore.isAvailable
            && pairNetAmount > 0
            && counterpartyUserId != nil
    }

    /// The other person in this pair, for the receipt's counterparty_user_id.
    private var counterpartyUserId: Int? {
        viewModel.pair?.users?.first { $0.id != appState.currentUser?.id }?.id
    }

    private var canCurrentUserConsolidate: Bool {
        isConsolidationOffered
            && pairNetAmount < 0
            && (openItemCount > 0 || !viewModel.historyItems.isEmpty)
    }

    /// `/enums` states the capability; the list endpoint's 404 only vetoes it.
    ///
    /// That order is the handoff's ("Stop inferring it from the 404", §15.1) and
    /// it is the inverse of what shipped before: the 404 probe used to be read
    /// first and the flag consulted only when the probe had not answered yet,
    /// which meant a 200 kept the entry point lit after an admin turned the
    /// feature off, and a 404 latched it dark for the rest of the session.
    ///
    /// The probe is still read, for the one thing it is better at: it is live,
    /// whereas `capabilities` is re-read only at login and on `/me`.
    private var isConsolidationOffered: Bool {
        guard appState.capabilities != .unavailable else {
            // No usable `/enums` answer this launch — every flag on `.unavailable`
            // is a floor rather than a fact, and consolidation's floor is off. A
            // screen that has already seen a 200 must not be re-hidden by one
            // transient `/enums` failure, so the probe answers instead.
            return viewModel.isConsolidationAvailable == true
        }
        return appState.capabilities.obligationConsolidationEnabled
            && viewModel.isConsolidationAvailable != false
    }

    private var openItemCount: Int {
        if !viewModel.historyItems.isEmpty {
            return viewModel.historyItems.filter(Self.isOpenHistoryItem).count
        }

        // Borrow requests are counted here too, and that is the point of the
        // parameter: the timeline branch above counts them, so a pair whose
        // history call has not answered used to report a smaller number for the
        // same money — a funded cash loan simply vanished from the hero the
        // moment the client fell back to the entity lists.
        return MoneyChatContextMetricsSupport.openItemCount(
            openExpenses: MoneyChatContextMetricsSupport.openExpenseCount(viewModel.expenses),
            openDebts: MoneyChatContextMetricsSupport.openDebtCount(viewModel.debts),
            openBorrowRequests: MoneyChatContextMetricsSupport.openBorrowRequestCount(viewModel.borrowRequests)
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
            // Listed positively so a status this build has never seen is not
            // silently counted as an unpaid obligation — but from the values the
            // enum actually defines (handoff §15.2):
            //
            //   1 PENDING · 4 AWAITING_BORROWER_RECEIPT · 6 FUNDED
            //   9 DISPUTED · 10 EXPIRED_UNCONFIRMED
            //
            // This set used to read `[1, 3, 4, 5]`, which is wrong twice over:
            // `borrow_requests.status` defines no 3 and no 5, and it omitted the
            // three states where money is most visibly outstanding. **6 FUNDED
            // is a live loan** — the borrower has the cash and owes it — so the
            // hero counted a funded loan as settled. 9 and 10 are explicitly
            // still unresolved (§11.7): the borrower can confirm and the lender
            // can withdraw, and filing either away leaves handed-over cash off
            // the ledger with no visible way back.
            //
            // It agrees with `PairBorrowRequestStatusRules.terminalStatuses`
            // (2/7/8/11), which is the same rule stated from the other side and
            // is what the cards already obey.
            guard let status = item.borrowRequest?.status ?? item.status else { return false }
            return PairBorrowRequestStatusRules.isOpen(status)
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
