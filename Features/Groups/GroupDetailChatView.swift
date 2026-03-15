import SwiftUI
import UIKit

struct GroupDetailChatView: View {
    private enum DetailNavigationTarget: Identifiable, Hashable {
        case expense(Int)
        case debt(Int)
        case bundle(Int)

        var id: String {
            switch self {
            case .expense(let expenseId):
                return "expense-\(expenseId)"
            case .debt(let debtId):
                return "debt-\(debtId)"
            case .bundle(let bundleId):
                return "bundle-\(bundleId)"
            }
        }
    }

    let groupId: Int
    let initialPushRoute: PushNotificationRoute?
    @StateObject private var viewModel: GroupDetailViewModel
    @StateObject private var debtsViewModel: DebtsViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var bundlesViewModel: BundlesViewModel
    @StateObject private var payViewModel: PayViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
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
    @State private var showCreateBundleSheet = false
    @State private var pendingCreatedBundleId: Int?
    @State private var createdBundleDetailId: Int?
    @State private var showCreatedBundleDetail = false
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.25)
    @State private var detailNavigationTarget: DetailNavigationTarget?
    @State private var didConsumeInitialPushRoute = false

    private let chatBottomAnchorId = "group-chat-bottom-anchor"

    init(groupId: Int, initialPushRoute: PushNotificationRoute? = nil) {
        self.groupId = groupId
        self.initialPushRoute = initialPushRoute
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .group(groupId)))
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .group(groupId)))
        _bundlesViewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
        _payViewModel = StateObject(wrappedValue: PayViewModel(scope: .group(groupId)))
    }

    private var groupTitle: String {
        viewModel.group?.title ?? "label_group".localized
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var suggestionNames: [String] {
        let names = viewModel.members
            .filter { $0.userId != currentUserId }
            .compactMap(\.resolvedFullName)
        return Array(names.prefix(2))
    }

    private var chatSuggestion: String {
        let name = suggestionNames.first ?? "chat_intent_contact_fallback".localized
        return String(format: "chat_placeholder_try".localized, name)
    }

    private var toolbarMenu: some View {
        Menu {
            NavigationLink(destination: GroupDetailView(groupId: groupId)) {
                Label("label_group_info".localized, systemImage: "person.3")
            }

            NavigationLink(destination: AddMembersView(groupId: groupId, groupViewModel: viewModel)) {
                Label("menu_add_members".localized, systemImage: "person.badge.plus")
            }

            Button {
                Task {
                    if await viewModel.archiveGroup() {
                        dismiss()
                    }
                }
            } label: {
                Label("menu_archive_group".localized, systemImage: "archivebox")
            }

            Button(role: .destructive) {
                Task {
                    if await viewModel.leaveGroup() {
                        dismiss()
                    }
                }
            } label: {
                Label("menu_leave_group".localized, systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
                .appToolbarGlassIconStyle()
        }
        .buttonStyle(.plain)
    }

    private var contextHeaderCard: some View {
        MoneyChatContextCard(
            icon: groupContextSnapshot.icon,
            title: groupContextSnapshot.title,
            subtitle: groupContextSnapshot.subtitle,
            value: groupContextSnapshot.value,
            tone: groupContextSnapshot.tone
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
                MoneyChatComposerAction(id: "bundle", title: "menu_new_bundle".localized, systemImage: "square.stack.3d.up.fill") {
                    showCreateBundleSheet = true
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
            title: groupTitle,
            isInitialLoading: viewModel.isLoading && viewModel.group == nil,
            itemCount: chatItems.count,
            bottomAnchorId: chatBottomAnchorId,
            isKeyboardVisible: $isKeyboardVisible,
            keyboardScrollAnimation: $keyboardScrollAnimation,
            onBack: { dismiss() }
        ) {
            toolbarMenu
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
        .navigationDestination(isPresented: $showCreatedBundleDetail) {
            if let bundleId = createdBundleDetailId {
                BundleDetailView(groupId: groupId, bundleId: bundleId)
            }
        }
        .sheet(item: $targetedPayRequest, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
        }) { request in
            PayFlowView(
                scope: .group(groupId),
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
                    members: viewModel.members,
                    currentUserId: currentUserId,
                    isSubmitting: isSubmittingIntent,
                    onConfirm: submitIntent,
                    onCancel: { showIntentSheet = false }
                )
            }
        }
        .sheet(isPresented: $showPaySheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
        }) {
            PayFlowView(scope: .group(groupId))
        }
        .sheet(isPresented: $showCreateExpenseSheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
        }) {
            CreateExpenseView(
                groupId: groupId,
                viewModel: expensesViewModel,
                members: viewModel.members
            )
        }
        .sheet(isPresented: $showCreateDebtSheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
        }) {
            CreateDebtView(
                groupId: groupId,
                viewModel: debtsViewModel,
                members: viewModel.members
            )
        }
        .sheet(isPresented: $showCreateBundleSheet, onDismiss: {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
            if let bundleId = pendingCreatedBundleId {
                pendingCreatedBundleId = nil
                createdBundleDetailId = bundleId
                showCreatedBundleDetail = true
            }
        }) {
            CreateBundleView(
                viewModel: bundlesViewModel,
                onCreated: { createdBundle in
                    pendingCreatedBundleId = createdBundle.id
                }
            )
        }
        .refreshable { await refreshGroupDetailsNow() }
        .onAppear {
            appState.setActivePushRoutingContext(.group(groupId))
            applyInitialPushRouteIfNeeded()
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                MoneyChatPresentationSupport.scheduleRefresh {
                    await refreshGroupDetailsNow()
                }
            }
        }
        .onChange(of: showCreatedBundleDetail) { isPresented in
            if !isPresented {
                createdBundleDetailId = nil
            }
        }
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            handlePendingPushNavigation()
        }
        .alert("alert_understand_error".localized, isPresented: Binding(
            get: { intentError != nil },
            set: { if !$0 { intentError = nil } }
        )) {
            Button("button_ok".localized, role: .cancel) {}
        } message: {
            Text(intentError ?? "")
        }
    }

    @ViewBuilder
    private var chatContent: some View {
        if chatItems.isEmpty {
            MoneyChatEmptyState(title: "label_no_activity".localized, subtitle: "subtitle_no_activity".localized)
        } else {
            LazyVStack(spacing: 14) {
                ForEach(Array(chatItems.enumerated()), id: \.offset) { _, item in
                    switch item {
                    case .expense(let expense):
                        MoneyChatInteractiveBubble(
                            presentation: expensePresentation(for: expense),
                            finalizeId: expense.id,
                            performFinalize: expensesViewModel.finalizeExpense(expenseId:),
                            refreshOnSuccess: refreshGroupDetailsNow,
                            targetedPayRequest: makeTargetedPayRequest(for: expense),
                            pendingRequest: $pendingTargetedPayRequest,
                            selectedSummary: $selectedSummary
                        )
                    case .debt(let debt):
                        MoneyChatInteractiveBubble(
                            presentation: debtPresentation(for: debt),
                            finalizeId: debt.id,
                            performFinalize: debtsViewModel.finalizeDebt(debtId:),
                            refreshOnSuccess: refreshGroupDetailsNow,
                            targetedPayRequest: makeTargetedPayRequest(for: debt),
                            pendingRequest: $pendingTargetedPayRequest,
                            selectedSummary: $selectedSummary
                        )
                    case .bundle(let bundle):
                        MoneyChatNavigationBubble(
                            presentation: bundlePresentation(for: bundle),
                            destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)
                        )
                    }
                }
            }
        }
    }

    private var chatItems: [MoneyChatTimelineItem] {
        MoneyChatFormatSupport.timelineItems(
            expenses: viewModel.expenses,
            debts: viewModel.debts,
            bundles: viewModel.bundles
        )
    }

    @ViewBuilder
    private var pendingDetailDestination: some View {
        switch detailNavigationTarget {
        case .expense(let expenseId):
            ExpenseDetailView(scope: .group(groupId), expenseId: expenseId)
        case .debt(let debtId):
            DebtDetailView(scope: .group(groupId), debtId: debtId)
        case .bundle(let bundleId):
            BundleDetailView(groupId: groupId, bundleId: bundleId)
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
        guard pendingChatNavigation.context == .group(groupId) else { return }

        applyPushRoute(pendingChatNavigation.route)
        appState.consumePendingChatNavigation(id: pendingChatNavigation.id)
    }

    private func applyPushRoute(_ route: PushNotificationRoute) {
        guard case .group(let routeGroupId) = route.context, routeGroupId == groupId else {
            return
        }

        guard let entity = route.entity, let entityId = entity.id else {
            MoneyChatPresentationSupport.scheduleRefresh {
                await refreshGroupDetailsNow()
            }
            return
        }

        switch entity.kind {
        case .expense:
            detailNavigationTarget = .expense(entityId)
        case .debt:
            detailNavigationTarget = .debt(entityId)
        case .expenseBundle:
            detailNavigationTarget = .bundle(entityId)
        case .payment, .groupMember, .unknown:
            break
        }

        MoneyChatPresentationSupport.scheduleRefresh {
            await refreshGroupDetailsNow()
        }
    }

    private func expensePresentation(for expense: Expense) -> MoneyChatItemPresentation {
        MoneyChatPresentationSupport.expensePresentation(
            expense: expense,
            currentUserId: currentUserId,
            displayAmount: expenseDisplayAmount(expense),
            currencyCode: MoneyChatPaymentSupport.expenseCurrencyCode(expense),
            detail: expenseDetail(for: expense),
            meta: expenseMeta(for: expense),
            sender: displayName(for: expense.creatorId),
            senderLabel: senderLabel(for: expense.creatorId),
            avatarText: avatarText(for: expense.creatorId),
            participantTags: participantTags(for: expense),
            hasPayableAmount: payableAmount(for: expense) != nil,
            typeTitle: "type_expense".localized,
            badgeTitle: "badge_expense".localized,
            finalizeTitle: "title_finalize_expense".localized,
            payTitle: "title_pay_expense".localized,
            todayLocalizationKey: "time_today",
            yesterdayLocalizationKey: "time_yesterday"
        )
    }

    private func debtPresentation(for debt: Debt) -> MoneyChatItemPresentation {
        MoneyChatPresentationSupport.debtPresentation(
            debt: debt,
            currentUserId: currentUserId,
            displayAmount: debtDisplayAmount(debt),
            currencyCode: MoneyChatPaymentSupport.debtCurrencyCode(debt),
            detail: debtDetail(for: debt),
            meta: debtMeta(for: debt),
            sender: displayName(for: debt.creatorId),
            senderLabel: senderLabel(for: debt.creatorId),
            avatarText: avatarText(for: debt.creatorId),
            participantTags: participantTags(for: debt),
            hasPayableAmount: payableAmount(for: debt) != nil,
            typeTitle: "type_debt".localized,
            badgeTitle: "badge_debt".localized,
            finalizeTitle: "title_finalize_debt".localized,
            payTitle: "title_pay_debt".localized,
            todayLocalizationKey: "time_today",
            yesterdayLocalizationKey: "time_yesterday"
        )
    }

    private func bundlePresentation(for bundle: ExpenseBundle) -> MoneyChatItemPresentation {
        MoneyChatPresentationSupport.bundlePresentation(
            bundle: bundle,
            currentUserId: currentUserId,
            amount: MoneyChatBundleSupport.amountText(bundle),
            meta: MoneyChatBundleSupport.meta(bundle, currentUserId: currentUserId),
            sender: displayName(for: bundle.creatorId),
            senderLabel: senderLabel(for: bundle.creatorId),
            avatarText: avatarText(for: bundle.creatorId),
            participantTags: participantTags(for: bundle),
            typeTitle: "type_bundle".localized,
            badgeTitle: "badge_bundle".localized,
            todayLocalizationKey: "time_today",
            yesterdayLocalizationKey: "time_yesterday"
        )
    }

    private func senderLabel(for userId: Int) -> String {
        MoneyChatParticipantSupport.memberDisplayName(
            for: userId,
            currentUserId: currentUserId,
            members: viewModel.members,
            currentUserLabel: "label_you_caps".localized,
            fallbackFormat: "label_member_caps".localized,
            transformPreferredName: { $0.uppercased() }
        )
    }

    private func displayName(for userId: Int) -> String {
        MoneyChatParticipantSupport.memberDisplayName(
            for: userId,
            currentUserId: currentUserId,
            members: viewModel.members,
            currentUserLabel: "label_you_lowercase".localized,
            fallbackFormat: "label_member_id".localized
        )
    }

    private func avatarText(for userId: Int) -> String {
        MoneyChatParticipantSupport.avatarText(
            isCurrentUser: currentUserId == userId,
            preferredName: MoneyChatParticipantSupport.preferredName(for: userId, members: viewModel.members),
            currentUserName: appState.currentUser?.fullName,
            currentUserFallback: "label_you_lowercase".localized
        )
    }

    private func participantTags(for expense: Expense) -> [MoneyChatParticipantTag] {
        MoneyChatParticipantSupport.expenseParticipantTags(
            expense: expense,
            currentUserId: currentUserId,
            fallbackName: displayName(for:),
            excludeCreatorIfPossible: true
        )
    }

    private func expenseParticipantUserIds(for expense: Expense) -> [Int] {
        MoneyChatParticipantSupport.expenseParticipantUserIds(
            expense: expense,
            overrideUserIds: expensesViewModel.participantOverridesByExpenseId[expense.id] ?? []
        )
    }

    private func participantTags(for debt: Debt) -> [MoneyChatParticipantTag] {
        MoneyChatParticipantSupport.debtParticipantTags(
            debt: debt,
            currentUserId: currentUserId,
            fallbackName: displayName(for:),
            excludeCreatorIfPossible: true
        )
    }

    private func participantTags(for bundle: ExpenseBundle) -> [MoneyChatParticipantTag] {
        MoneyChatParticipantSupport.bundleParticipantTags(
            bundle: bundle,
            currentUserId: currentUserId,
            fallbackName: displayName(for:)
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
            copyStyle: .group
        )
    }

    private func debtDetail(for debt: Debt) -> MoneyChatDetail? {
        MoneyChatPaymentSupport.debtDetail(
            debt: debt,
            currentUserId: currentUserId,
            totalAmount: debtDisplayAmount(debt),
            allowNonParticipantFallback: false,
            copyStyle: .group
        )
    }

    private func expenseMeta(for expense: Expense) -> String? {
        MoneyChatPaymentSupport.expenseMeta(
            splitType: expense.splitType,
            participantCount: expenseParticipantUserIds(for: expense).count,
            copyStyle: .group
        )
    }

    private func debtMeta(for debt: Debt) -> String? {
        MoneyChatPaymentSupport.debtMeta(debt)
    }

    private func expenseShareAmount(_ expense: Expense, userId: Int) -> Int? {
        MoneyChatPaymentSupport.groupExpenseShareAmount(
            expense: expense,
            userId: userId,
            displayAmount: expenseDisplayAmount(expense),
            participantUserIds: expenseParticipantUserIds(for: expense)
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
            allowNonParticipantFallback: false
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
            defaultCounterpartyName: nil,
            members: viewModel.members,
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
            await ChatIntentSubmitCoordinator.submitGroup(
                intent: intent,
                members: viewModel.members,
                currentUserId: currentUserId,
                missingLenderMessage: "error_select_lender".localized,
                missingParticipantsMessage: "error_select_participants".localized,
                defaultFailureMessage: "error_something_wrong".localized,
                createDebt: { intent, debtSubmission in
                    let success = await debtsViewModel.createDebt(
                        title: intent.title,
                        amount: String(intent.amount),
                        borrowerId: debtSubmission.borrowerId,
                        lenderIds: debtSubmission.lenderIds,
                        mode: intent.debtMode,
                        splitType: intent.debtSplitType,
                        customAmountsByLenderId: debtSubmission.customAmountsByLenderId,
                        note: intent.rawText,
                        currencyCode: intent.currency
                    )
                    return ChatIntentSubmitExecutionResult(
                        success: success,
                        errorMessage: debtsViewModel.errorMessage ?? expensesViewModel.errorMessage
                    )
                },
                createExpense: { intent, expenseSubmission in
                    let success = await expensesViewModel.createExpense(
                        title: intent.title,
                        amount: String(intent.amount),
                        splitType: intent.debtSplitType,
                        participants: expenseSubmission.participants,
                        customSharesByUserId: expenseSubmission.customSharesByUserId,
                        currencyCode: intent.currency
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
                        await refreshGroupDetailsNow()
                    }
                }
            )
        }
    }

    private func refreshGroupDetailsNow() async {
        await MoneyChatPresentationSupport.refreshContentAndPayTargets(
            fetchContent: { await viewModel.fetchGroupDetails() },
            fetchTargetOptions: { await payViewModel.fetchTargetOptions(forceRefresh: true) }
        )
    }

    private func presentPendingTargetedPayIfNeeded() {
        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingTargetedPayRequest,
            activeRequest: &targetedPayRequest,
            blockers: [showPaySheet, showIntentSheet, showCreateExpenseSheet, showCreateDebtSheet, showCreateBundleSheet]
        )
    }

    private var groupNetAmount: Int {
        let takes = viewModel.group?.currentUserTakesSum ?? viewModel.group?.currentUserObligations?.takes ?? 0
        let owes = viewModel.group?.currentUserOwesSum ?? viewModel.group?.currentUserObligations?.owes ?? 0
        return MoneyChatContextMetricsSupport.netAmount(takes: takes, owes: owes)
    }

    private var groupNetByCurrency: [String: Int] {
        let takesByCurrency = viewModel.group?.currentUserTakesByCurrency
            ?? viewModel.group?.currentUserObligations?.takesByCurrency
            ?? [:]
        let owesByCurrency = viewModel.group?.currentUserOwesByCurrency
            ?? viewModel.group?.currentUserObligations?.owesByCurrency
            ?? [:]
        return MoneyChatContextMetricsSupport.netByCurrency(
            takesByCurrency: takesByCurrency,
            owesByCurrency: owesByCurrency
        )
    }

    private var groupContextSnapshot: MoneyChatContextSnapshot {
        MoneyChatContextSupport.snapshot(
            copyStyle: .group,
            netAmount: groupNetAmount,
            netByCurrency: groupNetByCurrency,
            summaryCurrencyCode: groupSummaryCurrencyCode,
            openItemCount: groupOpenItemCount
        )
    }

    private var groupSummaryCurrencyCode: String? {
        return MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: viewModel.group?.currentUserTakesByCurrency
                ?? viewModel.group?.currentUserObligations?.takesByCurrency
                ?? [:],
            owesByCurrency: viewModel.group?.currentUserOwesByCurrency
                ?? viewModel.group?.currentUserObligations?.owesByCurrency
                ?? [:],
            fallbackCurrencyCode: viewModel.group?.currentUserObligations?.currencyCode
        )
    }

    private var groupOpenItemCount: Int {
        return MoneyChatContextMetricsSupport.openItemCount(
            openExpenses: MoneyChatContextMetricsSupport.openExpenseCount(viewModel.expenses),
            openDebts: MoneyChatContextMetricsSupport.openDebtCount(viewModel.debts),
            openBundles: MoneyChatContextMetricsSupport.openBundleCount(viewModel.bundles)
        )
    }
}
