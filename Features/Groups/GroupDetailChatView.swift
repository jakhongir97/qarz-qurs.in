import SwiftUI

struct GroupDetailChatView: View {
    enum DetailNavigationTarget: Identifiable, Hashable {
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
    /// The account-wide pending-cash inbox, reused whole rather than
    /// re-implemented: it already owns the pagination, the single-404 latch, the
    /// counterparty-name resolution and the write-through to `AppState`, so the
    /// group thread and the Activity tab stay two views of one set instead of two
    /// caches that agree only by luck. See `refreshCashHandoverInbox`.
    @StateObject private var cashInboxViewModel: ActivityViewModel
    @EnvironmentObject private var appState: AppState
    /// Observed for the sweep half of the block contract
    /// (`ModerationStore.block`'s doc): the bubbles re-mask their own titles at
    /// render, but only a fresh decode reaches the rest of this thread — names,
    /// notes, cash rows — so a change to the blocked set refetches, exactly as
    /// `PairChatView.handleModerationChange` does.
    @ObservedObject private var moderation = ModerationStore.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    @State private var showPaySheet = false
    @State private var selectedSummary: ChatSummaryItem?
    @State private var pendingTargetedPayRequest: MoneyChatTargetedPayRequest?
    @State private var targetedPayRequest: MoneyChatTargetedPayRequest?
    @State private var showCreateExpenseSheet = false
    @State private var showCreateDebtSheet = false
    /// §3 Duplicate from a timeline bubble.
    @State private var duplicateRequest: GroupDuplicateRequest?
    @State private var showCreateBundleSheet = false
    @State private var pendingCreatedBundleId: Int?
    @State private var createdBundleDetailId: Int?
    @State private var showCreatedBundleDetail = false
    @State private var detailNavigationTarget: DetailNavigationTarget?
    /// The handover whose cancel is in flight, so the card can disable the control.
    @State private var cancellingCashHandoverId: Int?
    @State private var didConsumeInitialPushRoute = false
    @State private var didCompleteInitialLoad = false
    @State private var pendingDestructiveAction: GroupDestructiveAction?
    @State private var actionFailureMessage: String?
    @State private var showOwnerLeaveBlockedAlert = false

    enum GroupDestructiveAction: Identifiable {
        case archive
        case leave

        var id: Self { self }
    }

    private let chatBottomAnchorId = "group-chat-bottom-anchor"

    init(groupId: Int, initialPushRoute: PushNotificationRoute? = nil) {
        self.groupId = groupId
        self.initialPushRoute = initialPushRoute
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .group(groupId)))
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .group(groupId)))
        _bundlesViewModel = StateObject(wrappedValue: BundlesViewModel(groupId: groupId))
        _payViewModel = StateObject(wrappedValue: PayViewModel(scope: .group(groupId)))
        _cashInboxViewModel = StateObject(wrappedValue: ActivityViewModel())
    }

    private var groupTitle: String {
        // A push route, or any entry that cannot hand a title down, still opens on
        // the real name whenever the app has seen this group before — the user tapped
        // "Studio Board", not "Group". Same cache the sibling profile screen reads.
        viewModel.group?.title ?? GroupTitleCache.title(for: groupId) ?? "label_group".localized
    }

    private var isArchived: Bool {
        viewModel.group?.status == .archived
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    /// Role of the signed-in user inside this group, once members are loaded.
    /// Role-gated menu actions (Archive, owner Leave) key off this so members
    /// are never offered actions the backend will silently refuse.
    private var currentUserRole: GroupRole? {
        guard let currentUserId else { return nil }
        return viewModel.members.first { $0.userId == currentUserId }?.role
    }

    /// `groups.owner_id`, once the snapshot lands. `AppGroup.ownerId` decodes to 0
    /// when the payload omits the key, so 0 travels as "unknown" and never as a
    /// user id that could accidentally match.
    private var groupOwnerId: Int? {
        guard let ownerId = viewModel.group?.ownerId, ownerId > 0 else { return nil }
        return ownerId
    }

    private var hasOtherActiveMembers: Bool {
        viewModel.members.contains { member in
            member.userId != currentUserId && member.status == .active
        }
    }

    /// People the create-expense and create-debt pickers may offer.
    ///
    /// `GET /groups/{group}/members` returns LEFT and REMOVED rows too — the profile
    /// list below deliberately shows them, dimmed, as history. A picker must not:
    /// naming someone who has left as a participant or a lender writes an obligation
    /// against a person who is no longer in the group.
    private var selectableMembers: [GroupMember] {
        viewModel.members.filter { $0.status == .active || $0.status == .invited }
    }

    private var scopeContext: ScopeContext {
        .group(groupId)
    }

    var body: some View {
        MoneyChatScreenScaffold(
            title: groupTitle,
            isInitialLoading: chatItems.isEmpty && !didCompleteInitialLoad,
            itemCount: chatItems.count,
            bottomAnchorId: chatBottomAnchorId,
            onBack: { dismiss() }
        ) {
            GroupDetailChatToolbarMenu(
                groupId: groupId,
                groupViewModel: viewModel,
                colorScheme: colorScheme,
                isArchived: isArchived,
                currentUserRole: currentUserRole,
                groupOwnerId: groupOwnerId,
                currentUserId: currentUserId,
                hasOtherActiveMembers: hasOtherActiveMembers,
                onArchiveGroup: {
                    appState.performAfterIdentityVerification {
                        pendingDestructiveAction = .archive
                    }
                },
                // No identity gate, unlike Archive above it. §0.0.22 moved
                // `POST /groups/{group}/leave` off the MyID gate onto the
                // phone-only tier, alongside the rename and member-removal pair
                // the info screen already leaves ungated (GroupDetailView's
                // `performRename` says why). Leaving is not a money fact: the
                // server refuses the cases that are — `group.owner_cannot_leave`
                // and `group.leave_has_open_obligations` — and those refusals
                // are the only ones the user should meet. Gating it locally
                // raised the passport/DOB/face sheet and swallowed the request,
                // so a phone-only member could not get out of a group at all.
                onLeaveGroup: {
                    pendingDestructiveAction = .leave
                },
                onOwnerLeaveBlocked: { showOwnerLeaveBlockedAlert = true }
            )
        } contextCard: {
            GroupDetailChatContextHeaderCard(snapshot: groupContextSnapshot)
        } content: {
            GroupDetailChatTimelineContent(
                groupId: groupId,
                chatItems: chatItems,
                expensesViewModel: expensesViewModel,
                debtsViewModel: debtsViewModel,
                pendingTargetedPayRequest: $pendingTargetedPayRequest,
                selectedSummary: $selectedSummary,
                expensePresentation: expensePresentation(for:),
                debtPresentation: debtPresentation(for:),
                bundlePresentation: bundlePresentation(for:),
                targetedPayRequestForExpense: makeTargetedPayRequest(for:),
                targetedPayRequestForDebt: makeTargetedPayRequest(for:),
                refreshOnSuccess: refreshGroupDetailsNow,
                loadErrorMessage: viewModel.errorMessage,
                loadErrorPayload: viewModel.errorPayload,
                onRetry: { Task { await refreshGroupDetailsNow() } },
                pendingCashHandovers: pendingCashHandovers,
                currentUserId: currentUserId,
                onCancelCashHandover: cancelCashHandover,
                cancellingCashHandoverId: cancellingCashHandoverId,
                fallbackCurrencyCode: viewModel.group?.balancesCurrencyCode,
                incomingCashHandovers: incomingCashHandovers,
                incomingCashCounterpartyNames: cashInboxViewModel.cashRequestCounterpartyNames,
                onIncomingCashAction: performIncomingCashAction(_:request:reason:),
                incomingCashActionRequestId: cashInboxViewModel.cashPaymentRequestActionID,
                // Creating the copy is a write: the tap meets the MyID sheet on
                // a read-only session, exactly like the action bar's Create.
                onDuplicateExpense: { expense in
                    appState.performAfterIdentityVerification {
                        duplicateRequest = GroupDuplicateRequest(
                            kind: .expense(.duplicating(expense, currentUserId: currentUserId))
                        )
                    }
                },
                onDuplicateDebt: { debt in
                    appState.performAfterIdentityVerification {
                        duplicateRequest = GroupDuplicateRequest(
                            kind: .debt(.duplicating(debt, currentUserId: currentUserId))
                        )
                    }
                }
            )
        } bottomBar: {
            if isArchived {
                VStack(spacing: AppSpacing.small) {
                    // Read-only state must be stated, not discovered through
                    // failing actions.
                    Label("archived_read_only".localized, systemImage: "archivebox")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
                        .frame(maxWidth: .infinity, minHeight: 44)

                    // Archiving freezes the group, not the money: paying an existing
                    // obligation is authorized with `Gate::authorize('view', $group)`
                    // (PreviewPayAction.php:119-123) and `GroupPolicy::view` tests
                    // ACTIVE membership only, with no group-status check — so this tap
                    // is accepted server-side. It appears only when the user actually
                    // has something payable here, so a settled archived group does not
                    // sprout a button that would 409.
                    if !payViewModel.targetOptions.isEmpty {
                        Button("menu_pay".localized) {
                            appState.performAfterIdentityVerification {
                                showPaySheet = true
                            }
                        }
                            .buttonStyle(.appPrimary())
                    }
                }
            } else {
                GroupDetailChatActionBar(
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
                    onCreateBundle: {
                        appState.performAfterIdentityVerification {
                            showCreateBundleSheet = true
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
        .groupChatPresentations(
            groupId: groupId,
            scopeContext: scopeContext,
            members: selectableMembers,
            groupName: groupTitle,
            defaultPayCurrencyCode: viewModel.group?.balancesCurrencyCode,
            debtsViewModel: debtsViewModel,
            expensesViewModel: expensesViewModel,
            bundlesViewModel: bundlesViewModel,
            selectedSummary: $selectedSummary,
            targetedPayRequest: $targetedPayRequest,
            showPaySheet: $showPaySheet,
            showCreateExpenseSheet: $showCreateExpenseSheet,
            showCreateDebtSheet: $showCreateDebtSheet,
            duplicateRequest: $duplicateRequest,
            showCreateBundleSheet: $showCreateBundleSheet,
            pendingCreatedBundleId: $pendingCreatedBundleId,
            createdBundleDetailId: $createdBundleDetailId,
            showCreatedBundleDetail: $showCreatedBundleDetail,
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
            refreshNow: refreshGroupDetailsNow
        )
        .onChange(of: moderation.blockedUserIds) { _ in
            handleModerationChange()
        }
        .confirmationDialog(
            destructiveDialogTitle,
            isPresented: Binding(
                get: { pendingDestructiveAction != nil },
                set: { if !$0 { pendingDestructiveAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let action = pendingDestructiveAction {
                Button(
                    destructiveDialogActionTitle(for: action),
                    role: .destructive
                ) {
                    Task { await performDestructiveAction(action) }
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            if let action = pendingDestructiveAction {
                Text(destructiveDialogMessage(for: action))
            }
        }
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { actionFailureMessage != nil },
                set: { if !$0 { actionFailureMessage = nil } }
            )
        ) {
            Button("ok".localized, role: .cancel) {
                // The alert has said it; the view model's single error slot must not
                // keep repeating it as the timeline's staleness banner.
                viewModel.clearError()
            }
        } message: {
            Text(actionFailureMessage ?? "")
        }
        .alert(
            "leave_group_owner_blocked_title".localized,
            isPresented: $showOwnerLeaveBlockedAlert
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text("leave_group_owner_blocked_message".localized)
        }
    }

    private var destructiveDialogTitle: String {
        switch pendingDestructiveAction {
        case .archive: return "archive_group_confirm_title".localized
        case .leave: return "leave_group_confirm_title".localized
        case nil: return ""
        }
    }

    private func destructiveDialogMessage(for action: GroupDestructiveAction) -> String {
        switch action {
        case .archive:
            let message = "archive_group_confirm_message".localized
            // Archiving is irreversible from the app and settles nothing: the open
            // obligations stay live and payable afterwards. The count is the one fact
            // that would change the owner's decision, so it is stated before the tap
            // rather than discovered after it. Same figure the context card above the
            // thread already shows, so the two cannot disagree.
            guard groupOpenItemCount > 0 else { return message }
            return message + "\n\n" + String(
                format: "archive_group_open_money_warning".localized,
                String(
                    format: "open_items_count".localized,
                    locale: LocalizationManager.shared.locale,
                    groupOpenItemCount
                )
            )
        case .leave: return "leave_group_confirm_message".localized
        }
    }

    private func destructiveDialogActionTitle(for action: GroupDestructiveAction) -> String {
        switch action {
        case .archive: return "archive_group_confirm_action".localized
        case .leave: return "leave_group_confirm_action".localized
        }
    }

    private func performDestructiveAction(_ action: GroupDestructiveAction) async {
        let succeeded: Bool
        switch action {
        case .archive:
            succeeded = await viewModel.archiveGroup()
        case .leave:
            succeeded = await viewModel.leaveGroup()
        }
        if succeeded {
            AppHaptics.success()
            dismiss()
        } else {
            AppHaptics.error()
            actionFailureMessage = viewModel.errorMessage
                ?? ErrorMessageResolver.fallbackMessage
        }
    }

    /// Cash handovers this user opened in this group that nobody has confirmed yet.
    /// The group timeline is built only from expenses/debts/bundles, so without this a
    /// requested handover has no representation on the screen that shows the money it
    /// was meant to settle.
    private var pendingCashHandovers: [CashPaymentRequest] {
        appState.pendingOutgoingCashPaymentRequests(in: scopeContext)
    }

    /// Handovers in this group that are waiting on **this** user.
    ///
    /// Filtered to the group because a `CashPaymentRequest` carries only
    /// `scope_type`/`scope_id` — that is the finest grain the row supports, and
    /// the thread must not offer to confirm a handover that belongs to some other
    /// conversation. The receiver test is `receiver_id`, matching
    /// `ListUserCashPaymentRequestsAction.php:26-39`, which returns payer-side rows
    /// on the same route; those belong to the outgoing card above, not this one.
    private var incomingCashHandovers: [CashPaymentRequest] {
        guard let currentUserId else { return [] }
        return cashInboxViewModel.pendingCashPaymentRequests.filter { request in
            request.receiverId == currentUserId
                && request.scopeType == .group
                && request.scopeId == groupId
        }
    }

    private var chatItems: [MoneyChatTimelineItem] {
        MoneyChatFormatSupport.timelineItems(
            expenses: viewModel.expenses,
            debts: viewModel.debts,
            bundles: viewModel.bundles
        )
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
            fallbackName: "member".localized.uppercased(),
            transformPreferredName: { $0.uppercased() }
        )
    }

    private func displayName(for userId: Int) -> String {
        MoneyChatParticipantSupport.memberDisplayName(
            for: userId,
            currentUserId: currentUserId,
            members: viewModel.members,
            currentUserLabel: "label_you_lowercase".localized,
            fallbackName: "member".localized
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

    /// Retreat from a handover requested by mistake. Pair scope has always had
    /// this through the history feed's action set; group scope had no path at
    /// all, so the row sat pending until this device happened to forget it while
    /// the reservation stayed live server-side.
    private func cancelCashHandover(_ request: CashPaymentRequest) {
        guard cancellingCashHandoverId == nil else { return }
        cancellingCashHandoverId = request.id
        Task {
            let success = await payViewModel.cancelCashPaymentRequest(id: request.id)
            cancellingCashHandoverId = nil

            if success {
                AppHaptics.warning()
                // Dropped locally as well as refetched: `POST /cash-payment-requests/{id}/cancel`
                // answers with the terminal row, but `payViewModel` writes it only
                // into its own execution snapshot, so nothing would remove it from
                // the adopted set before the inbox refresh below lands.
                appState.dropCashPaymentRequest(id: request.id)
                await refreshGroupDetailsNow()
            } else {
                AppHaptics.error()
                actionFailureMessage = payViewModel.errorMessage ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    /// Confirm or dispute a handover addressed to this user.
    ///
    /// Routed through the inbox view model rather than `payViewModel` so the row
    /// leaves the card, the store keeps it carrying the server's terminal status,
    /// and the tab badge drops it — `payViewModel.mutateCashPaymentRequest` only
    /// updates its own `execution` snapshot, which in group scope is the payer's.
    private func performIncomingCashAction(
        _ action: CashPaymentRequestUserAction,
        request: CashPaymentRequest,
        reason: String
    ) {
        guard cashInboxViewModel.cashPaymentRequestActionID == nil else { return }
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        Task {
            let updated = await cashInboxViewModel.performCashPaymentRequestAction(
                action,
                requestID: request.id,
                currentUserId: currentUserId,
                reason: trimmedReason.isEmpty ? nil : trimmedReason
            )
            if updated == nil {
                actionFailureMessage = cashInboxViewModel.cashPaymentErrorMessage
                    ?? ErrorMessageResolver.fallbackMessage
                return
            }
            // A confirm is the only event that moves this group's ledger, so the
            // balances behind the thread are stale the moment it lands.
            await refreshGroupDetailsNow()
        }
    }

    /// A block or unblock changed what this thread may show. The bubbles'
    /// render-time mask covers their own titles on the same frame; the refetch
    /// re-decodes everything else against the new set — and restores content on
    /// unblock, which no render-time rule can (a decoder already replaced it).
    private func handleModerationChange() {
        guard appState.currentUser != nil, didCompleteInitialLoad else { return }
        Task { await refreshGroupDetailsNow() }
    }

    private func refreshGroupDetailsNow() async {
        await MoneyChatPresentationSupport.refreshContentAndPayTargets(
            fetchContent: { await viewModel.fetchGroupDetails() },
            fetchTargetOptions: { await payViewModel.fetchTargetOptions(forceRefresh: true) }
        )
        await refreshCashHandoverInbox()
        didCompleteInitialLoad = true
    }

    /// Pulls the account-wide pending-cash inbox so this thread can show the rows
    /// addressed to the reader.
    ///
    /// `GET /me/cash-payment-requests` (`routes/api.php:152-153`) is the only route
    /// that reaches a receiver at all: `ListUserCashPaymentRequestsAction.php:26-39`
    /// returns every PENDING row where the caller is payer **or** receiver, while
    /// `POST /pay` echoes rows to the payer alone
    /// (`ExecutePayCoreAction.php:392-395`) and there is no group history route to
    /// re-emit them the way pair history does. Without this call the group thread
    /// can only ever show handovers this device opened itself.
    ///
    /// `attachInboxStore` is idempotent and re-flushes on each call, which is what
    /// keeps the tab badge and both cards on this screen reading one set.
    private func refreshCashHandoverInbox() async {
        cashInboxViewModel.attachInboxStore(appState)
        await cashInboxViewModel.refreshPendingCashPaymentRequests(currentUserId: currentUserId)
    }

    private func presentPendingTargetedPayIfNeeded() {
        MoneyChatWorkflowSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingTargetedPayRequest,
            activeRequest: &targetedPayRequest,
            blockers: [showPaySheet, showCreateExpenseSheet, showCreateDebtSheet, showCreateBundleSheet]
        )
    }

    private func scheduleRefresh() {
        MoneyChatWorkflowSupport.scheduleRefresh {
            await refreshGroupDetailsNow()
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
        case .expenseBundle:
            return .bundle(entityId)
        case .payment, .groupMember, .unknown:
            return nil
        }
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
