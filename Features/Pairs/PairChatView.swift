import SwiftUI
import UIKit

struct PairChatView: View {
    private enum DetailNavigationTarget: Identifiable, Hashable {
        case expense(Int)
        case debt(Int)

        var id: String {
            switch self {
            case .expense(let expenseId):
                return "expense-\(expenseId)"
            case .debt(let debtId):
                return "debt-\(debtId)"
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
    @State private var draftMessage = ""
    @State private var pendingIntent: ChatIntent?
    @State private var showIntentSheet = false
    @State private var intentError: String?
    @State private var isSubmittingIntent = false
    @State private var selectedSummary: ChatSummaryItem?
    @State private var pendingTargetedPayRequest: MoneyChatTargetedPayRequest?
    @State private var targetedPayRequest: MoneyChatTargetedPayRequest?
    @State private var showCreateExpenseSheet = false
    @State private var showCreateDebtSheet = false
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.25)
    @State private var detailNavigationTarget: DetailNavigationTarget?
    @State private var didConsumeInitialPushRoute = false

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

    private var chatSuggestion: String {
        let name = titleText
        return String(format: "chat_placeholder_try".localized, name)
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var toolbarProfileButton: some View {
        NavigationLink(
            destination: PairUserInfoView(
                pair: viewModel.pair,
                currentUserId: currentUserId,
                displayCurrencyCode: pairSummaryCurrencyCode
            )
        ) {
            Image(systemName: "person.crop.circle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
                .appToolbarGlassIconStyle()
        }
        .buttonStyle(.plain)
    }

    private var contextHeaderCard: some View {
        MoneyChatContextCard(
            icon: pairContextSnapshot.icon,
            title: pairContextSnapshot.title,
            subtitle: pairContextSnapshot.subtitle,
            value: pairContextSnapshot.value,
            tone: pairContextSnapshot.tone
        )
    }

    private var composerBar: some View {
        MoneyChatComposer(
            text: $draftMessage,
            menuActions: [
                MoneyChatComposerAction(id: "expense", title: "menu_new_expense".localized, systemImage: "cart.fill") {
                    showCreateExpenseSheet = true
                },
                MoneyChatComposerAction(id: "debt", title: "menu_new_debt".localized, systemImage: "banknote.fill") {
                    showCreateDebtSheet = true
                },
                MoneyChatComposerAction(id: "pay", title: "menu_pay".localized, systemImage: "arrow.up.right.circle.fill") {
                    showPaySheet = true
                }
            ],
            suggestion: chatSuggestion,
            onSend: handleSend
        )
    }

    var body: some View {
        MoneyChatScreenScaffold(
            title: titleText,
            isInitialLoading: viewModel.isLoading && viewModel.pair == nil,
            itemCount: chatItems.count,
            bottomAnchorId: chatBottomAnchorId,
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: { dismiss() }
        ) {
            toolbarProfileButton
        } contextCard: {
            contextHeaderCard
        } content: {
            chatContent
        } composer: {
            composerBar
        }
        .sheet(item: $selectedSummary, onDismiss: {
            presentPendingTargetedPayIfNeeded()
        }) { summary in
            ChatItemSummarySheet(summary: summary)
        }
        .sheet(item: $targetedPayRequest, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshPairDetailsNow()
            }
        }) { request in
            PayFlowView(
                scope: .pair(pairId),
                allowTargetSelection: false,
                defaultAmount: request.defaultAmount,
                defaultMode: .target,
                fixedTarget: request.target,
                defaultPayCurrencyCode: request.defaultPayCurrencyCode,
                defaultSourceCurrencyCode: request.defaultSourceCurrencyCode
            )
        }
        .sheet(isPresented: $showIntentSheet) {
            if pendingIntent != nil {
                ChatIntentSheet(
                    intent: Binding(
                        get: { pendingIntent ?? ChatIntent.empty },
                        set: { pendingIntent = $0 }
                    ),
                    members: [],
                    currentUserId: currentUserId,
                    isSubmitting: isSubmittingIntent,
                    onConfirm: submitIntent,
                    onCancel: { showIntentSheet = false }
                )
            }
        }
        .sheet(isPresented: $showPaySheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshPairDetailsNow()
            }
        }) {
            PayFlowView(scope: .pair(pairId), allowTargetSelection: true, defaultAmount: max(-pairNetAmount, 0), defaultMode: .all)
        }
        .sheet(isPresented: $showCreateExpenseSheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshPairDetailsNow()
            }
        }) {
            CreatePairExpenseView(viewModel: expensesViewModel)
        }
        .sheet(isPresented: $showCreateDebtSheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshPairDetailsNow()
            }
        }) {
            CreatePairDebtView(viewModel: debtsViewModel)
        }
        .navigationDestination(
            isPresented: Binding(
                get: { detailNavigationTarget != nil },
                set: { isPresented in
                    if !isPresented {
                        detailNavigationTarget = nil
                    }
                }
            )
        ) {
            pendingDetailDestination
        }
        .refreshable { await refreshPairDetailsNow() }
        .onAppear {
            appState.setActivePushRoutingContext(.pair(pairId))
            applyInitialPushRouteIfNeeded()
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshPairDetailsNow()
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                MoneyChatPresentationSupport.scheduleRefresh {
                    await refreshPairDetailsNow()
                }
            }
        }
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            handlePendingPushNavigation()
        }
        .alert("chat_error_understand".localized, isPresented: Binding(
            get: { intentError != nil },
            set: { if !$0 { intentError = nil } }
        )) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(intentError ?? "")
        }
    }

    @ViewBuilder
    private var chatContent: some View {
        if chatItems.isEmpty {
            MoneyChatEmptyState(title: "chat_no_activity".localized, subtitle: "chat_no_activity_desc".localized)
        } else {
            LazyVStack(spacing: 14) {
                ForEach(Array(chatItems.enumerated()), id: \.offset) { _, item in
                    switch item {
                    case .expense(let expense):
                        MoneyChatInteractiveBubble(
                            presentation: expensePresentation(for: expense),
                            finalizeId: expense.id,
                            performFinalize: expensesViewModel.finalizeExpense(expenseId:),
                            refreshOnSuccess: refreshPairDetailsNow,
                            targetedPayRequest: makeTargetedPayRequest(for: expense),
                            pendingRequest: $pendingTargetedPayRequest,
                            selectedSummary: $selectedSummary
                        )
                    case .debt(let debt):
                        MoneyChatInteractiveBubble(
                            presentation: debtPresentation(for: debt),
                            finalizeId: debt.id,
                            performFinalize: debtsViewModel.finalizeDebt(debtId:),
                            refreshOnSuccess: refreshPairDetailsNow,
                            targetedPayRequest: makeTargetedPayRequest(for: debt),
                            pendingRequest: $pendingTargetedPayRequest,
                            selectedSummary: $selectedSummary
                        )
                    case .bundle:
                        EmptyView()
                    }
                }
            }
        }
    }

    private var chatItems: [MoneyChatTimelineItem] {
        MoneyChatFormatSupport.timelineItems(
            expenses: viewModel.expenses,
            debts: viewModel.debts
        )
    }

    @ViewBuilder
    private var pendingDetailDestination: some View {
        switch detailNavigationTarget {
        case .expense(let expenseId):
            ExpenseDetailView(scope: .pair(pairId), expenseId: expenseId)
        case .debt(let debtId):
            DebtDetailView(scope: .pair(pairId), debtId: debtId)
        case .none:
            EmptyView()
        }
    }

    private func applyInitialPushRouteIfNeeded() {
        guard !didConsumeInitialPushRoute else { return }
        didConsumeInitialPushRoute = true

        guard let initialPushRoute else { return }
        applyPushRoute(initialPushRoute)
    }

    private func handlePendingPushNavigation() {
        guard let pendingChatNavigation = appState.pendingChatNavigation else { return }
        guard pendingChatNavigation.context == .pair(pairId) else { return }

        applyPushRoute(pendingChatNavigation.route)
        appState.consumePendingChatNavigation(id: pendingChatNavigation.id)
    }

    private func applyPushRoute(_ route: PushNotificationRoute) {
        guard case .pair(let routePairId) = route.context, routePairId == pairId else {
            return
        }

        guard let entity = route.entity, let entityId = entity.id else {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshPairDetailsNow()
            }
            return
        }

        switch entity.kind {
        case .expense:
            detailNavigationTarget = .expense(entityId)
        case .debt:
            detailNavigationTarget = .debt(entityId)
        case .expenseBundle, .payment, .groupMember, .unknown:
            break
        }

        MoneyChatPresentationSupport.scheduleRefresh {
            await refreshPairDetailsNow()
        }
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
            fallbackFormat: "user_id_format".localized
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

    private func handleSend() {
        MoneyChatIntentSupport.parseAndPresentDraftIntent(
            draftMessage: draftMessage,
            defaultCounterpartyName: titleText,
            members: nil,
            currentUserName: appState.currentUser?.fullName,
            dismissKeyboard: dismissKeyboard,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
    }

    private func submitIntent() {
        _ = MoneyChatIntentSupport.submitIntent(
            pendingIntent: pendingIntent,
            isSubmittingIntent: &isSubmittingIntent
        ) { intent in
            await ChatIntentSubmitCoordinator.submitPair(
                intent: intent,
                defaultFailureMessage: "error_something_wrong".localized,
                createDebt: { submission in
                    let success = await debtsViewModel.createPairDebt(
                        title: submission.title,
                        amount: submission.amount,
                        mode: submission.mode,
                        note: submission.note,
                        currencyCode: submission.currencyCode
                    )
                    return ChatIntentSubmitExecutionResult(
                        success: success,
                        errorMessage: debtsViewModel.errorMessage ?? expensesViewModel.errorMessage
                    )
                },
                createExpense: { submission in
                    let success = await expensesViewModel.createExpense(
                        title: submission.title,
                        amount: submission.amount,
                        splitType: submission.splitType,
                        participants: submission.participants,
                        currencyCode: submission.currencyCode
                    )
                    return ChatIntentSubmitExecutionResult(
                        success: success,
                        errorMessage: expensesViewModel.errorMessage ?? debtsViewModel.errorMessage
                    )
                }
            )
        } applyOutcome: { submissionOutcome in
            MoneyChatIntentSupport.completeSubmission(
                submissionOutcome,
                draftMessage: &draftMessage,
                pendingIntent: &pendingIntent,
                showIntentSheet: &showIntentSheet,
                intentError: &intentError,
                isSubmittingIntent: &isSubmittingIntent,
                refreshOnSuccess: {
                    MoneyChatPresentationSupport.scheduleRefresh {
                        await refreshPairDetailsNow()
                    }
                }
            )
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
    }

    private func presentPendingTargetedPayIfNeeded() {
        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingTargetedPayRequest,
            activeRequest: &targetedPayRequest,
            blockers: [showPaySheet, showIntentSheet, showCreateExpenseSheet, showCreateDebtSheet]
        )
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
            fallbackSourceCodes: viewModel.expenses.map { MoneyChatPaymentSupport.expenseCurrencyCode($0) }
                + viewModel.debts.map { MoneyChatPaymentSupport.debtCurrencyCode($0) }
        )
    }

    private var openItemCount: Int {
        return MoneyChatContextMetricsSupport.openItemCount(
            openExpenses: MoneyChatContextMetricsSupport.openExpenseCount(viewModel.expenses),
            openDebts: MoneyChatContextMetricsSupport.openDebtCount(viewModel.debts)
        )
    }
}
