import SwiftUI
import UIKit

private struct TargetedPayRequest: Identifiable {
    let id = UUID()
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

struct GroupDetailChatView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @StateObject private var debtsViewModel: DebtsViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var bundlesViewModel: BundlesViewModel
    @StateObject private var payViewModel: PayViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var showPaySheet = false
    @State private var draftMessage = ""
    @State private var pendingIntent: ChatIntent?
    @State private var showIntentSheet = false
    @State private var intentError: String?
    @State private var isSubmittingIntent = false
    @State private var selectedSummary: ChatSummaryItem?
    @State private var pendingTargetedPayRequest: TargetedPayRequest?
    @State private var targetedPayRequest: TargetedPayRequest?
    @State private var showCreateExpenseSheet = false
    @State private var showCreateDebtSheet = false
    @State private var showCreateBundleSheet = false
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.25)

    private let chatBottomAnchorId = "group-chat-bottom-anchor"

    init(groupId: Int) {
        self.groupId = groupId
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

    var body: some View {
        ZStack {
            AuthFlowPalette.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.group == nil {
                ProgressView()
                    .tint(AuthFlowPalette.textPrimary)
            } else {
                ScrollViewReader { scrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 18) {
                            MoneyChatContextCard(
                                icon: groupContextIcon,
                                title: groupContextTitle,
                                subtitle: groupContextSubtitle,
                                value: groupContextValue,
                                tone: groupContextTone
                            )
                            .padding(.horizontal, 20)
                            .padding(.top, 2)

                            chatContent
                                .padding(.horizontal, 20)
                                .padding(.bottom, 20)

                            Color.clear
                                .frame(height: 1)
                                .id(chatBottomAnchorId)
                        }
                    }
                    .scrollDismissesKeyboard(.interactively)
                    .onAppear {
                        scrollToBottom(using: scrollProxy, animated: false)
                    }
                    .onChange(of: chatItems.count) { _ in
                        scrollToBottom(
                            using: scrollProxy,
                            animation: isKeyboardVisible ? keyboardScrollAnimation : .easeOut(duration: 0.2)
                        )
                    }
                    .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
                        handleKeyboardFrameChange(notification, scrollProxy: scrollProxy)
                    }
                }
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(AuthFlowPalette.textPrimary)
                        .frame(width: 28, height: 28)
                }
            }

            ToolbarItem(placement: .principal) {
                Text(groupTitle)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
            }

            ToolbarItem(placement: .topBarTrailing) {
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
                        .foregroundStyle(AuthFlowPalette.textPrimary)
                        .frame(width: 28, height: 28)
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .safeAreaInset(edge: .bottom, spacing: 0) {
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
        .sheet(item: $selectedSummary, onDismiss: {
            presentPendingTargetedPayIfNeeded()
        }) { summary in
            ChatItemSummarySheet(summary: summary)
        }
        .sheet(item: $targetedPayRequest, onDismiss: {
            refreshGroupDetails()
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
            refreshGroupDetails()
        }) {
            PayFlowView(scope: .group(groupId))
        }
        .sheet(isPresented: $showCreateExpenseSheet, onDismiss: {
            refreshGroupDetails()
        }) {
            CreateExpenseView(
                groupId: groupId,
                viewModel: expensesViewModel,
                members: viewModel.members
            )
        }
        .sheet(isPresented: $showCreateDebtSheet, onDismiss: {
            refreshGroupDetails()
        }) {
            CreateDebtView(
                groupId: groupId,
                viewModel: debtsViewModel,
                members: viewModel.members
            )
        }
        .sheet(isPresented: $showCreateBundleSheet, onDismiss: {
            refreshGroupDetails()
        }) {
            CreateBundleView(viewModel: bundlesViewModel)
        }
        .refreshable { await refreshGroupDetailsNow() }
        .onAppear {
            refreshGroupDetails()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                refreshGroupDetails()
            }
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
                        let outgoing = expense.creatorId == currentUserId
                        let detail = expenseDetail(for: expense)
                        let participantTags = participantTags(for: expense)
                        Button {
                            let canFinalize = expense.status == .draft && expense.creatorId == currentUserId
                            let canPay = expense.status == .finalized && payableAmount(for: expense) != nil
                            let finalizeAction: (() async -> Bool)? = canFinalize ? {
                                let success = await expensesViewModel.finalizeExpense(expenseId: expense.id)
                                if success {
                                    await refreshGroupDetailsNow()
                                }
                                return success
                            } : nil
                            let payAction: (() -> Void)? = canPay ? {
                                pendingTargetedPayRequest = makeTargetedPayRequest(for: expense)
                                selectedSummary = nil
                            } : nil
                            selectedSummary = ChatSummaryItem(
                                id: "expense-\(expense.id)",
                                type: "type_expense".localized,
                                title: expense.title,
                                amount: MoneyCodec.currencyString(
                                    fromMinorUnits: expenseDisplayAmount(expense),
                                    code: MoneyChatPaymentSupport.expenseCurrencyCode(expense) ?? "UZS"
                                ),
                                status: expense.status.title.uppercased(),
                                canFinalize: canFinalize,
                                finalizeTitle: "title_finalize_expense".localized,
                                finalizedStatusText: ExpenseStatus.finalized.title.uppercased(),
                                onFinalize: finalizeAction,
                                canPay: canPay,
                                payTitle: "title_pay_expense".localized,
                                onPay: payAction,
                                detail: detail?.text,
                                meta: expenseMeta(for: expense),
                                sender: displayName(for: expense.creatorId),
                                timestamp: MoneyChatFormatSupport.timeLabel(
                                    expense.createdAt,
                                    todayLocalizationKey: "time_today",
                                    yesterdayLocalizationKey: "time_yesterday"
                                )
                            )
                        } label: {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: expense.creatorId),
                                avatarText: avatarText(for: expense.creatorId),
                                title: expense.title,
                                amount: MoneyCodec.currencyString(
                                    fromMinorUnits: expenseDisplayAmount(expense),
                                    code: MoneyChatPaymentSupport.expenseCurrencyCode(expense) ?? "UZS"
                                ),
                                detail: detail,
                                meta: expenseMeta(for: expense),
                                status: expense.status.title.uppercased(),
                                badge: "badge_expense".localized,
                                cardType: .expense,
                                cardStatus: MoneyChatCardStatus(expenseStatus: expense.status),
                                participantTags: participantTags,
                                timestamp: MoneyChatFormatSupport.timeLabel(
                                    expense.createdAt,
                                    todayLocalizationKey: "time_today",
                                    yesterdayLocalizationKey: "time_yesterday"
                                ),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    case .debt(let debt):
                        let outgoing = debt.creatorId == currentUserId
                        let detail = debtDetail(for: debt)
                        Button {
                            let canFinalize = debt.status == .draft && debt.creatorId == currentUserId
                            let canPay = debt.status == .active && payableAmount(for: debt) != nil
                            let finalizeAction: (() async -> Bool)? = canFinalize ? {
                                let success = await debtsViewModel.finalizeDebt(debtId: debt.id)
                                if success {
                                    await refreshGroupDetailsNow()
                                }
                                return success
                            } : nil
                            let payAction: (() -> Void)? = canPay ? {
                                pendingTargetedPayRequest = makeTargetedPayRequest(for: debt)
                                selectedSummary = nil
                            } : nil
                            selectedSummary = ChatSummaryItem(
                                id: "debt-\(debt.id)",
                                type: "type_debt".localized,
                                title: debt.title,
                                amount: MoneyCodec.currencyString(
                                    fromMinorUnits: debtDisplayAmount(debt),
                                    code: MoneyChatPaymentSupport.debtCurrencyCode(debt) ?? "UZS"
                                ),
                                status: debt.status.title.uppercased(),
                                canFinalize: canFinalize,
                                finalizeTitle: "title_finalize_debt".localized,
                                finalizedStatusText: DebtStatus.active.title.uppercased(),
                                onFinalize: finalizeAction,
                                canPay: canPay,
                                payTitle: "title_pay_debt".localized,
                                onPay: payAction,
                                detail: detail?.text,
                                meta: debtMeta(for: debt),
                                sender: displayName(for: debt.creatorId),
                                timestamp: MoneyChatFormatSupport.timeLabel(
                                    debt.createdAt,
                                    todayLocalizationKey: "time_today",
                                    yesterdayLocalizationKey: "time_yesterday"
                                )
                            )
                        } label: {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: debt.creatorId),
                                avatarText: avatarText(for: debt.creatorId),
                                title: debt.title,
                                amount: MoneyCodec.currencyString(
                                    fromMinorUnits: debtDisplayAmount(debt),
                                    code: MoneyChatPaymentSupport.debtCurrencyCode(debt) ?? "UZS"
                                ),
                                detail: detail,
                                meta: debtMeta(for: debt),
                                status: debt.status.title.uppercased(),
                                badge: "badge_debt".localized,
                                cardType: .debt,
                                cardStatus: MoneyChatCardStatus(debtStatus: debt.status),
                                participantTags: participantTags(for: debt),
                                timestamp: MoneyChatFormatSupport.timeLabel(
                                    debt.createdAt,
                                    todayLocalizationKey: "time_today",
                                    yesterdayLocalizationKey: "time_yesterday"
                                ),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    case .bundle(let bundle):
                        let outgoing = bundle.creatorId == currentUserId
                        NavigationLink(destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)) {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: bundle.creatorId),
                                avatarText: avatarText(for: bundle.creatorId),
                                title: bundle.title,
                                amount: bundleAmountText(bundle),
                                detail: nil,
                                meta: bundleMeta(for: bundle),
                                status: bundle.status.title.uppercased(),
                                badge: "badge_bundle".localized,
                                cardType: .bundle,
                                cardStatus: MoneyChatCardStatus(bundleStatus: bundle.status),
                                participantTags: participantTags(for: bundle),
                                timestamp: MoneyChatFormatSupport.timeLabel(
                                    bundle.createdAt,
                                    todayLocalizationKey: "time_today",
                                    yesterdayLocalizationKey: "time_yesterday"
                                ),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var chatItems: [GroupChatItem] {
        let items = viewModel.expenses.map(GroupChatItem.expense)
            + viewModel.debts.map(GroupChatItem.debt)
            + viewModel.bundles.map(GroupChatItem.bundle)
        return MoneyChatFormatSupport.sortedByCreatedAtAscending(items) { $0.createdAt }
    }

    private enum GroupChatItem: Identifiable {
        case expense(Expense)
        case debt(Debt)
        case bundle(ExpenseBundle)

        var id: String {
            switch self {
            case .expense(let expense): return "expense-\(expense.id)"
            case .debt(let debt): return "debt-\(debt.id)"
            case .bundle(let bundle): return "bundle-\(bundle.id)"
            }
        }

        var creatorId: Int {
            switch self {
            case .expense(let expense): return expense.creatorId
            case .debt(let debt): return debt.creatorId
            case .bundle(let bundle): return bundle.creatorId
            }
        }

        var createdAt: String? {
            switch self {
            case .expense(let expense): return expense.createdAt
            case .debt(let debt): return debt.createdAt
            case .bundle(let bundle): return bundle.createdAt
            }
        }
    }

    private func senderLabel(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "label_you_caps".localized
        }
        if let member = viewModel.members.first(where: { $0.userId == userId }) {
            if let name = member.resolvedFullName {
                return name.uppercased()
            }
        }
        return String(format: "label_member_caps".localized, userId)
    }

    private func displayName(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "label_you_lowercase".localized
        }
        if let member = viewModel.members.first(where: { $0.userId == userId }) {
            if let name = member.resolvedFullName {
                return name
            }
        }
        return String(format: "label_member_id".localized, userId)
    }

    private func avatarText(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            let currentName = appState.currentUser?.fullName
            return initials(from: currentName?.isEmpty == false ? currentName! : "label_you_lowercase".localized)
        }
        if let member = viewModel.members.first(where: { $0.userId == userId }) {
            if let name = member.resolvedFullName {
                return initials(from: name)
            }
        }
        return "?"
    }

    private func initials(from name: String) -> String {
        MoneyChatFormatSupport.initials(from: name)
    }

    private func participantTags(for expense: Expense) -> [MoneyChatParticipantTag] {
        var tags: [MoneyChatParticipantTag] = []

        if let participants = expense.participants, !participants.isEmpty {
            tags = participants.map { participantTag(userId: $0.userId, preferredName: $0.fullName) }
        } else if let obligations = expense.obligations, !obligations.isEmpty {
            let ids = obligations.flatMap { obligation -> [Int] in
                var ids: [Int] = []
                if let debtorId = obligation.debtorId ?? obligation.fromUserId {
                    ids.append(debtorId)
                }
                if let creditorId = obligation.creditorId ?? obligation.toUserId {
                    ids.append(creditorId)
                }
                return ids
            }
            tags = participantTags(fromUserIds: ids)
        }

        return creatorFilteredTags(tags, creatorId: expense.creatorId)
    }

    private func splitParticipantUserIds(for expense: Expense) -> [Int] {
        var ids: [Int] = []

        if let participants = expense.participants, !participants.isEmpty {
            ids.append(contentsOf: participants.map(\.userId))
        }

        if ids.isEmpty, let obligations = expense.obligations, !obligations.isEmpty {
            ids.append(contentsOf: obligations.flatMap { obligation -> [Int] in
                var values: [Int] = []
                if let debtorId = obligation.debtorId ?? obligation.fromUserId {
                    values.append(debtorId)
                }
                if let creditorId = obligation.creditorId ?? obligation.toUserId {
                    values.append(creditorId)
                }
                return values
            })
        }

        if let overrideIds = expensesViewModel.participantOverridesByExpenseId[expense.id], !overrideIds.isEmpty {
            ids.append(contentsOf: overrideIds)
        }

        if expense.creatorId > 0 {
            ids.append(expense.creatorId)
        }

        var seen = Set<Int>()
        return ids.filter { seen.insert($0).inserted }
    }

    private func participantTags(for debt: Debt) -> [MoneyChatParticipantTag] {
        var tags: [MoneyChatParticipantTag] = [participantTag(userId: debt.borrowerId, preferredName: nil)]

        if let participants = debt.participants, !participants.isEmpty {
            tags.append(contentsOf: participants.map { participantTag(userId: $0.userId, preferredName: $0.fullName) })
        } else if let obligations = debt.obligations, !obligations.isEmpty {
            let ids = obligations.flatMap { obligation -> [Int] in
                var ids: [Int] = []
                if let debtorId = obligation.debtorId ?? obligation.fromUserId {
                    ids.append(debtorId)
                }
                if let creditorId = obligation.creditorId ?? obligation.toUserId {
                    ids.append(creditorId)
                }
                return ids
            }
            tags.append(contentsOf: participantTags(fromUserIds: ids))
        }

        return creatorFilteredTags(tags, creatorId: debt.creatorId)
    }

    private func participantTags(for bundle: ExpenseBundle) -> [MoneyChatParticipantTag] {
        guard let expenses = bundle.expenses, !expenses.isEmpty else { return [] }
        var tags: [MoneyChatParticipantTag] = []

        for expense in expenses {
            if let participants = expense.participants, !participants.isEmpty {
                tags.append(contentsOf: participants.map { participantTag(userId: $0.userId, preferredName: $0.fullName) })
            }
        }

        return creatorFilteredTags(tags, creatorId: bundle.creatorId)
    }

    private func participantTags(fromUserIds ids: [Int]) -> [MoneyChatParticipantTag] {
        deduplicatedParticipantTags(
            ids.map { participantTag(userId: $0, preferredName: nil) }
        )
    }

    private func participantTag(userId: Int, preferredName: String?) -> MoneyChatParticipantTag {
        let fallbackName = displayName(for: userId)
        let cleanedName = MoneyChatFormatSupport.cleanedName(preferredName)
        let resolvedName = cleanedName ?? fallbackName
        return MoneyChatParticipantTag(
            id: userId,
            name: resolvedName,
            isCurrentUser: currentUserId == userId
        )
    }

    private func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        MoneyChatFormatSupport.deduplicatedParticipantTags(tags)
    }

    private func creatorFilteredTags(_ tags: [MoneyChatParticipantTag], creatorId: Int) -> [MoneyChatParticipantTag] {
        let unique = deduplicatedParticipantTags(tags)
        let withoutCreator = unique.filter { $0.id != creatorId }
        return withoutCreator.isEmpty ? unique : withoutCreator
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
        guard let currentUserId else { return nil }
        if expense.status == .draft {
            return MoneyChatDetail(text: "detail_finalize_calculate".localized, tone: .neutral)
        }
        guard let net = netAmount(for: expense, userId: currentUserId) else { return nil }
        return MoneyChatDetailSupport.detailLine(
            for: net,
            currencyCode: MoneyChatPaymentSupport.expenseCurrencyCode(expense),
            textConfig: MoneyChatDetailTextConfig(
                positiveFormatKey: "detail_you_owed",
                negativeFormatKey: "detail_you_owe",
                settledKey: "label_settled"
            )
        )
    }

    private func debtDetail(for debt: Debt) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        if debt.status == .draft {
            return MoneyChatDetail(text: "detail_finalize_calculate".localized, tone: .neutral)
        }
        guard let net = netAmount(for: debt, userId: currentUserId) else { return nil }
        return MoneyChatDetailSupport.detailLine(
            for: net,
            currencyCode: MoneyChatPaymentSupport.debtCurrencyCode(debt),
            textConfig: MoneyChatDetailTextConfig(
                positiveFormatKey: "detail_you_owed",
                negativeFormatKey: "detail_you_owe",
                settledKey: "label_settled"
            )
        )
    }

    private func expenseMeta(for expense: Expense) -> String? {
        let participantCount = expenseParticipantCount(expense) ?? 2
        let count = max(participantCount, 2)
        return String(format: "meta_people_count".localized, expense.splitType.title, count)
    }

    private func debtMeta(for debt: Debt) -> String? {
        return debt.mode.title
    }

    private func bundleAmountText(_ bundle: ExpenseBundle) -> String {
        let count = bundle.summary?.expensesCount ?? bundle.expenses?.count ?? 0
        return String(format: "meta_items_count".localized, count)
    }

    private func bundleMeta(for bundle: ExpenseBundle) -> String? {
        var parts: [String] = []
        if let summary = bundle.summary {
            parts.append(
                String(
                    format: "meta_planned".localized,
                    MoneyCodec.currencyString(
                        fromMinorUnits: summary.totalPlannedAmount,
                        code: bundleCurrencyCode(bundle) ?? "UZS"
                    )
                )
            )
        }
        if bundle.status == .draft, bundle.creatorId != currentUserId {
            parts.append("meta_waiting_finalize".localized)
        } else if bundle.status == .draft, !canFinalize(bundle: bundle) {
            parts.append("meta_finalize_expenses_first".localized)
        }
        return parts.isEmpty ? nil : parts.joined(separator: " | ")
    }

    private func netAmount(for expense: Expense, userId: Int) -> Int? {
        if let obligations = expense.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        let total = expenseDisplayAmount(expense)
        guard total > 0 else { return nil }
        guard let share = expenseShareAmount(expense, userId: userId) else { return nil }
        return expense.creatorId == userId ? total - share : -share
    }

    private func netAmount(for debt: Debt, userId: Int) -> Int? {
        if let obligations = debt.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        return MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: userId,
            totalAmount: debtDisplayAmount(debt),
            allowNonParticipantFallback: false
        )
    }

    private func expenseShareAmount(_ expense: Expense, userId: Int) -> Int? {
        let total = expenseDisplayAmount(expense)
        guard total > 0 else { return nil }

        let participantIds = splitParticipantUserIds(for: expense)
        let uniqueParticipantIds = Set(participantIds)

        if let participants = expense.participants, !participants.isEmpty {
            if let match = participants.first(where: { $0.userId == userId }), let share = match.shareAmount {
                return share
            }

            if uniqueParticipantIds.contains(userId) {
                let participantCount = max(uniqueParticipantIds.count, 2)
                return total / participantCount
            }
            return nil
        }

        guard uniqueParticipantIds.contains(userId) || expense.creatorId == userId else { return nil }
        let fallbackCount = max(uniqueParticipantIds.count, 2)
        return total / fallbackCount
    }

    private func expenseParticipantCount(_ expense: Expense) -> Int? {
        let ids = splitParticipantUserIds(for: expense)
        return ids.isEmpty ? nil : ids.count
    }

    private func netAmount(from obligations: [ObligationSnapshot], userId: Int) -> Int? {
        MoneyChatPaymentSupport.netAmount(from: obligations, userId: userId)
    }

    private func payableAmount(for expense: Expense) -> Int? {
        MoneyChatPaymentSupport.payableAmountForExpense(
            expense: expense,
            currentUserId: currentUserId,
            targetOptions: payViewModel.targetOptions,
            netAmount: { expense, userId in
                netAmount(for: expense, userId: userId)
            }
        )
    }

    private func payableAmount(for debt: Debt) -> Int? {
        MoneyChatPaymentSupport.payableAmountForDebt(
            debt: debt,
            currentUserId: currentUserId,
            targetOptions: payViewModel.targetOptions,
            debtDisplayAmount: { debtDisplayAmount(debt) },
            netAmount: { debt, userId in
                netAmount(for: debt, userId: userId)
            }
        )
    }

    private func makeTargetedPayRequest(for expense: Expense) -> TargetedPayRequest {
        let defaults = MoneyChatPaymentSupport.targetedPayDefaults(
            sourceType: .expense,
            sourceId: expense.id,
            defaultAmount: payableAmount(for: expense),
            currencyCode: MoneyChatPaymentSupport.expenseCurrencyCode(expense)
        )
        return TargetedPayRequest(
            target: defaults.target,
            defaultAmount: defaults.defaultAmount,
            defaultPayCurrencyCode: defaults.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaults.defaultSourceCurrencyCode
        )
    }

    private func makeTargetedPayRequest(for debt: Debt) -> TargetedPayRequest {
        let defaults = MoneyChatPaymentSupport.targetedPayDefaults(
            sourceType: .debt,
            sourceId: debt.id,
            defaultAmount: payableAmount(for: debt),
            currencyCode: MoneyChatPaymentSupport.debtCurrencyCode(debt)
        )
        return TargetedPayRequest(
            target: defaults.target,
            defaultAmount: defaults.defaultAmount,
            defaultPayCurrencyCode: defaults.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaults.defaultSourceCurrencyCode
        )
    }

    private func canFinalize(bundle: ExpenseBundle) -> Bool {
        guard bundle.status == .draft else { return false }
        guard bundle.creatorId == currentUserId else { return false }
        guard let expenses = bundle.expenses else {
            let knownCount = bundle.summary?.expensesCount ?? 0
            return knownCount > 0
        }
        guard !expenses.isEmpty else { return false }
        return expenses.allSatisfy { $0.status == .finalized }
    }

    private func bundleCurrencyCode(_ bundle: ExpenseBundle) -> String? {
        if let code = MoneyCodec.normalizedCurrencyCode(bundle.summary?.currencyCode) {
            return code
        }
        let codes = Set(bundle.expenses?.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) } ?? [])
        return codes.count == 1 ? codes.first : nil
    }

    private func handleSend() {
        let text = draftMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        dismissKeyboard()
        switch ChatIntentParser.parse(
            text,
            defaultCounterpartyName: nil,
            members: viewModel.members,
            currentUserName: appState.currentUser?.fullName
        ) {
        case .success(let intent):
            pendingIntent = intent
            showIntentSheet = true
        case .failure(let error):
            intentError = error.localizedDescription
        }
    }

    private func submitIntent() {
        guard let intent = pendingIntent else { return }
        isSubmittingIntent = true
        Task {
            let submissionOutcome = await ChatIntentSubmitCoordinator.submitGroup(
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

            await MainActor.run {
                isSubmittingIntent = false
                if submissionOutcome == .success {
                    draftMessage = ""
                    pendingIntent = nil
                    showIntentSheet = false
                    refreshGroupDetails()
                } else {
                    if case .failure(let message) = submissionOutcome {
                        intentError = message
                    }
                }
            }
        }
    }

    private func refreshGroupDetails() {
        Task {
            await refreshGroupDetailsNow()
        }
    }

    private func refreshGroupDetailsNow() async {
        async let groupDetails: Void = viewModel.fetchGroupDetails()
        async let payTargets: Void = payViewModel.fetchTargetOptions(forceRefresh: true)
        _ = await (groupDetails, payTargets)
    }

    private func presentPendingTargetedPayIfNeeded() {
        MoneyChatPresentationSupport.presentPendingTargetedPayIfNeeded(
            pendingRequest: &pendingTargetedPayRequest,
            activeRequest: &targetedPayRequest,
            blockers: [showPaySheet, showIntentSheet, showCreateExpenseSheet, showCreateDebtSheet, showCreateBundleSheet]
        )
    }

    private func handleKeyboardFrameChange(_ notification: Notification, scrollProxy: ScrollViewProxy) {
        keyboardScrollAnimation = MoneyChatPresentationSupport.keyboardAnimation(from: notification)
        let keyboardVisible = MoneyChatPresentationSupport.isKeyboardVisibleFromFrame(notification)
        isKeyboardVisible = keyboardVisible
        scrollToBottom(
            using: scrollProxy,
            animation: keyboardVisible ? keyboardScrollAnimation : nil
        )
    }

    private func scrollToBottom(using scrollProxy: ScrollViewProxy, animated: Bool) {
        MoneyChatPresentationSupport.scrollToBottom(
            anchorId: chatBottomAnchorId,
            using: scrollProxy,
            animated: animated
        )
    }

    private func scrollToBottom(using scrollProxy: ScrollViewProxy, animation: Animation?) {
        MoneyChatPresentationSupport.scrollToBottom(
            anchorId: chatBottomAnchorId,
            using: scrollProxy,
            animation: animation
        )
    }

    private var groupNetAmount: Int {
        let gets = max(viewModel.group?.currentUserTakesSum ?? viewModel.group?.currentUserObligations?.takes ?? 0, 0)
        let owes = max(viewModel.group?.currentUserOwesSum ?? viewModel.group?.currentUserObligations?.owes ?? 0, 0)
        return gets - owes
    }

    private var groupNetByCurrency: [String: Int] {
        guard let group = viewModel.group else { return [:] }

        let takesByCurrency = group.currentUserTakesByCurrency ?? group.currentUserObligations?.takesByCurrency ?? [:]
        let owesByCurrency = group.currentUserOwesByCurrency ?? group.currentUserObligations?.owesByCurrency ?? [:]
        return MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takesByCurrency,
            owesByCurrency: owesByCurrency
        )
    }

    private var groupDisplayNetMinor: Int {
        MoneyChatBalanceSupport.displayNetMinor(
            netAmount: groupNetAmount,
            netByCurrency: groupNetByCurrency
        )
    }

    private var groupSummaryCurrencyCode: String? {
        if let group = viewModel.group {
            let owesCodes = Array((group.currentUserOwesByCurrency ?? group.currentUserObligations?.owesByCurrency ?? [:]).keys)
            let takesCodes = Array((group.currentUserTakesByCurrency ?? group.currentUserObligations?.takesByCurrency ?? [:]).keys)
            let allCodes = owesCodes + takesCodes
            let byCurrencyCode = MoneyChatBalanceSupport.uniqueCurrencyCode(from: allCodes.map(Optional.some))
            if let byCurrencyCode {
                return byCurrencyCode
            }
            if allCodes.isEmpty {
                return MoneyCodec.normalizedCurrencyCode(group.currentUserObligations?.currencyCode)
            }
        }
        return nil
    }

    private var groupOpenItemCount: Int {
        let openExpenses = viewModel.expenses.filter { $0.status == .draft || $0.status == .finalized }.count
        let openDebts = viewModel.debts.filter { $0.status == .draft || $0.status == .active }.count
        let openBundles = viewModel.bundles.filter { $0.status != .settled }.count
        return openExpenses + openDebts + openBundles
    }

    private var groupContextTitle: String {
        if groupDisplayNetMinor > 0 { return "label_group_owes_you".localized }
        if groupDisplayNetMinor < 0 { return "label_you_owe_group".localized }
        return "label_group_settled".localized
    }

    private var groupContextSubtitle: String {
        if groupOpenItemCount > 0 {
            return String(format: "subtitle_open_items".localized, groupOpenItemCount)
        }
        return "subtitle_no_pending".localized
    }

    private var groupContextValue: String {
        if groupDisplayNetMinor == 0 { return "label_settled".localized }
        return MoneyCodec.currencyString(
            fromMinorUnits: abs(groupDisplayNetMinor),
            code: groupSummaryCurrencyCode ?? "UZS"
        )
    }

    private var groupContextTone: MoneyChatContextTone {
        MoneyChatContextSupport.tone(for: groupDisplayNetMinor)
    }

    private var groupContextIcon: String {
        MoneyChatContextSupport.iconName(for: groupDisplayNetMinor)
    }
}
