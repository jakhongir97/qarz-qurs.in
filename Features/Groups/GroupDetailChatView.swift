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
                                amount: formatCurrency(expenseDisplayAmount(expense), currencyCode: expenseCurrencyCode(expense)),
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
                                timestamp: timeLabel(expense.createdAt)
                            )
                        } label: {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: expense.creatorId),
                                avatarText: avatarText(for: expense.creatorId),
                                title: expense.title,
                                amount: formatCurrency(expenseDisplayAmount(expense), currencyCode: expenseCurrencyCode(expense)),
                                detail: detail,
                                meta: expenseMeta(for: expense),
                                status: expense.status.title.uppercased(),
                                badge: "badge_expense".localized,
                                cardType: .expense,
                                cardStatus: MoneyChatCardStatus(expenseStatus: expense.status),
                                participantTags: participantTags,
                                timestamp: timeLabel(expense.createdAt),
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
                                amount: formatCurrency(debtDisplayAmount(debt), currencyCode: debtCurrencyCode(debt)),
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
                                timestamp: timeLabel(debt.createdAt)
                            )
                        } label: {
                            MoneyChatBubble(
                                senderLabel: senderLabel(for: debt.creatorId),
                                avatarText: avatarText(for: debt.creatorId),
                                title: debt.title,
                                amount: formatCurrency(debtDisplayAmount(debt), currencyCode: debtCurrencyCode(debt)),
                                detail: detail,
                                meta: debtMeta(for: debt),
                                status: debt.status.title.uppercased(),
                                badge: "badge_debt".localized,
                                cardType: .debt,
                                cardStatus: MoneyChatCardStatus(debtStatus: debt.status),
                                participantTags: participantTags(for: debt),
                                timestamp: timeLabel(debt.createdAt),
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
                                timestamp: timeLabel(bundle.createdAt),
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
        return items.sorted { chatItemDate($0) < chatItemDate($1) }
    }

    private func chatItemDate(_ item: GroupChatItem) -> Date {
        parseDate(item.createdAt) ?? .distantPast
    }

    private func parseDate(_ isoString: String?) -> Date? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: isoString)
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
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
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
        let cleanedName = preferredName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = (cleanedName?.isEmpty == false) ? cleanedName! : fallbackName
        return MoneyChatParticipantTag(
            id: userId,
            name: resolvedName,
            isCurrentUser: currentUserId == userId
        )
    }

    private func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        var seen = Set<Int>()
        return tags.filter { tag in
            seen.insert(tag.id).inserted
        }
    }

    private func creatorFilteredTags(_ tags: [MoneyChatParticipantTag], creatorId: Int) -> [MoneyChatParticipantTag] {
        let unique = deduplicatedParticipantTags(tags)
        let withoutCreator = unique.filter { $0.id != creatorId }
        return withoutCreator.isEmpty ? unique : withoutCreator
    }

    private func expenseDisplayAmount(_ expense: Expense) -> Int {
        if expense.totalPaid > 0 { return expense.totalPaid }
        if expense.plannedAmount > 0 { return expense.plannedAmount }
        return 0
    }

    private func debtDisplayAmount(_ debt: Debt) -> Int {
        if let value = parseAmount(debt.finalizedAmount) { return value }
        if let value = parseAmount(debt.targetAmount) { return value }
        if let perMember = parseAmount(debt.perMemberAmount), let count = debt.participants?.count, count > 0 {
            return perMember * count
        }
        if let perMember = parseAmount(debt.perMemberAmount) { return perMember }
        if let fallbackAmount = debtsViewModel.fallbackAmount(for: debt.id) { return fallbackAmount }
        return 0
    }

    private func expenseDetail(for expense: Expense) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        if expense.status == .draft {
            return MoneyChatDetail(text: "detail_finalize_calculate".localized, tone: .neutral)
        }
        guard let net = netAmount(for: expense, userId: currentUserId) else { return nil }
        return detailLine(for: net, currencyCode: expenseCurrencyCode(expense))
    }

    private func debtDetail(for debt: Debt) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        if debt.status == .draft {
            return MoneyChatDetail(text: "detail_finalize_calculate".localized, tone: .neutral)
        }
        guard let net = netAmount(for: debt, userId: currentUserId) else { return nil }
        return detailLine(for: net, currencyCode: debtCurrencyCode(debt))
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
                    formatCurrency(summary.totalPlannedAmount, currencyCode: bundleCurrencyCode(bundle))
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

    private func detailLine(for net: Int, currencyCode: String?) -> MoneyChatDetail {
        if net > 0 {
            return MoneyChatDetail(
                text: String(format: "detail_you_owed".localized, formatCurrency(net, currencyCode: currencyCode)),
                tone: .positive
            )
        }
        if net < 0 {
            return MoneyChatDetail(
                text: String(format: "detail_you_owe".localized, formatCurrency(-net, currencyCode: currencyCode)),
                tone: .negative
            )
        }
        return MoneyChatDetail(text: "label_settled".localized, tone: .neutral)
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
        let total = debtDisplayAmount(debt)
        guard total > 0 else { return nil }
        if debt.borrowerId == userId { return total }
        if let participants = debt.participants,
           let match = participants.first(where: { $0.userId == userId }),
           let planned = parseAmount(match.plannedAmount) {
            return -planned
        }
        if debt.participants != nil { return nil }
        return -total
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
        var net = 0
        var involved = false
        for obligation in obligations {
            let amount = obligation.remainingAmount ?? obligation.amount
            if obligation.creditorId == userId || obligation.toUserId == userId {
                net += amount
                involved = true
            }
            if obligation.debtorId == userId || obligation.fromUserId == userId {
                net -= amount
                involved = true
            }
        }
        return involved ? net : nil
    }

    private func parseAmount(_ amount: String?) -> Int? {
        guard let amount else { return nil }
        return MoneyCodec.minorUnits(fromMajorString: amount)
    }

    private func payableAmount(for expense: Expense) -> Int? {
        if let remaining = targetRemainingAmount(sourceType: .expense, sourceId: expense.id) {
            return remaining
        }
        guard let currentUserId,
              let net = netAmount(for: expense, userId: currentUserId),
              net < 0 else { return nil }
        return -net
    }

    private func payableAmount(for debt: Debt) -> Int? {
        if let remaining = targetRemainingAmount(sourceType: .debt, sourceId: debt.id) {
            return remaining
        }
        guard let currentUserId,
              let net = netAmount(for: debt, userId: currentUserId) else { return nil }
        if net < 0 { return -net }
        if debt.mode == .repayExact, debt.borrowerId == currentUserId {
            let fallback = debtDisplayAmount(debt)
            return fallback > 0 ? fallback : nil
        }
        return nil
    }

    private func makeTargetedPayRequest(for expense: Expense) -> TargetedPayRequest {
        let currencyCode = expenseCurrencyCode(expense)
        return TargetedPayRequest(
            target: PayTarget(sourceType: .expense, sourceId: expense.id),
            defaultAmount: payableAmount(for: expense),
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    private func makeTargetedPayRequest(for debt: Debt) -> TargetedPayRequest {
        let currencyCode = debtCurrencyCode(debt)
        return TargetedPayRequest(
            target: PayTarget(sourceType: .debt, sourceId: debt.id),
            defaultAmount: payableAmount(for: debt),
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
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

    private func formatCurrency(_ amount: Int, currencyCode: String? = nil) -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: currencyCode ?? "UZS")
    }

    private func expenseCurrencyCode(_ expense: Expense) -> String? {
        expense.currencyCode ?? currencyCode(from: expense.obligations)
    }

    private func debtCurrencyCode(_ debt: Debt) -> String? {
        debt.currencyCode ?? currencyCode(from: debt.obligations)
    }

    private func bundleCurrencyCode(_ bundle: ExpenseBundle) -> String? {
        if let code = MoneyCodec.normalizedCurrencyCode(bundle.summary?.currencyCode) {
            return code
        }
        let codes = Set(bundle.expenses?.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) } ?? [])
        return codes.count == 1 ? codes.first : nil
    }

    private func currencyCode(from obligations: [ObligationSnapshot]?) -> String? {
        guard let obligations else { return nil }
        let codes = Set(obligations.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) })
        return codes.count == 1 ? codes.first : nil
    }

    private func timeLabel(_ isoString: String?) -> String? {
        guard let date = parseDate(isoString) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "time_today".localized }
        if calendar.isDateInYesterday(date) { return "time_yesterday".localized }
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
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
            let amountText = String(intent.amount)
            let success: Bool
            switch intent.type {
            case .debt:
                guard let borrowerId = borrowerId(from: intent),
                      let lenderIds = lenderIds(from: intent, borrowerId: borrowerId),
                      !lenderIds.isEmpty else {
                    await MainActor.run {
                        isSubmittingIntent = false
                        intentError = "error_select_lender".localized
                    }
                    return
                }
                success = await debtsViewModel.createDebt(
                    title: intent.title,
                    amount: amountText,
                    borrowerId: borrowerId,
                    lenderIds: lenderIds,
                    mode: intent.debtMode,
                    splitType: intent.debtSplitType,
                    customAmountsByLenderId: intent.debtCustomAmounts.mapValues { String($0) },
                    note: intent.rawText,
                    currencyCode: intent.currency
                )
            case .expense:
                guard let participants = expenseParticipants(from: intent), !participants.isEmpty else {
                    await MainActor.run {
                        isSubmittingIntent = false
                        intentError = "error_select_participants".localized
                    }
                    return
                }
                let splitType = intent.debtSplitType
                let customSharePayload = expenseCustomShares(from: intent, participants: participants)
                success = await expensesViewModel.createExpense(
                    title: intent.title,
                    amount: amountText,
                    splitType: splitType,
                    participants: participants,
                    customSharesByUserId: customSharePayload,
                    currencyCode: intent.currency
                )
            }
            await MainActor.run {
                isSubmittingIntent = false
                if success {
                    draftMessage = ""
                    pendingIntent = nil
                    showIntentSheet = false
                    refreshGroupDetails()
                } else {
                    intentError = debtsViewModel.errorMessage ?? expensesViewModel.errorMessage ?? "error_something_wrong".localized
                }
            }
        }
    }

    private func borrowerId(from intent: ChatIntent) -> Int? {
        if intent.isBorrowerCurrentUser {
            return currentUserId
        }
        return intent.counterpartyId
    }

    private func lenderIds(from intent: ChatIntent, borrowerId: Int) -> [Int]? {
        let validMemberIds = Set(viewModel.members.map(\.userId))
        var selected = intent.participantIds.intersection(validMemberIds)
        selected.remove(borrowerId)

        if selected.isEmpty {
            if intent.isBorrowerCurrentUser,
               let counterpartyId = intent.counterpartyId,
               counterpartyId != borrowerId,
               validMemberIds.contains(counterpartyId) {
                selected = [counterpartyId]
            } else if let currentUserId,
                      currentUserId != borrowerId,
                      validMemberIds.contains(currentUserId) {
                selected = [currentUserId]
            }
        }

        let lenderIds = Array(selected).sorted()
        return lenderIds.isEmpty ? nil : lenderIds
    }

    private func expenseParticipants(from intent: ChatIntent) -> [Int]? {
        let validMemberIds = Set(viewModel.members.map(\.userId))
        var participants = intent.participantIds.intersection(validMemberIds)
        if let currentUserId {
            participants.insert(currentUserId)
        }
        let resolvedParticipants = Array(participants).sorted()
        guard let currentUserId else { return resolvedParticipants.isEmpty ? nil : resolvedParticipants }
        let hasOtherParticipant = resolvedParticipants.contains { $0 != currentUserId }
        return hasOtherParticipant ? resolvedParticipants : nil
    }

    private func expenseCustomShares(from intent: ChatIntent, participants: [Int]) -> [Int: String] {
        guard intent.debtSplitType == .custom else { return [:] }
        return Dictionary(uniqueKeysWithValues: participants.compactMap { userId in
            guard let amount = intent.debtCustomAmounts[userId], amount > 0 else { return nil }
            return (userId, String(amount))
        })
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

    private func targetRemainingAmount(sourceType: ObligationSourceType, sourceId: Int) -> Int? {
        guard let option = payViewModel.targetOptions.first(where: { option in
            option.sourceType == sourceType && option.sourceId == sourceId
        }) else {
            return nil
        }
        let remaining = max(option.remainingAmount, 0)
        return remaining > 0 ? remaining : nil
    }

    private func presentPendingTargetedPayIfNeeded() {
        guard let pending = pendingTargetedPayRequest else { return }
        guard targetedPayRequest == nil else { return }
        guard !showPaySheet, !showIntentSheet, !showCreateExpenseSheet, !showCreateDebtSheet, !showCreateBundleSheet else { return }

        pendingTargetedPayRequest = nil
        targetedPayRequest = pending
    }

    private func handleKeyboardFrameChange(_ notification: Notification, scrollProxy: ScrollViewProxy) {
        keyboardScrollAnimation = keyboardAnimation(from: notification)
        let keyboardVisible = isKeyboardVisibleFromFrame(notification)
        isKeyboardVisible = keyboardVisible
        scrollToBottom(
            using: scrollProxy,
            animation: keyboardVisible ? keyboardScrollAnimation : nil
        )
    }

    private func keyboardAnimationDuration(from notification: Notification) -> Double {
        let value = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber
        return value?.doubleValue ?? 0.25
    }

    private func isKeyboardVisibleFromFrame(_ notification: Notification) -> Bool {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return false
        }
        return keyboardFrame.minY < UIScreen.main.bounds.height
    }

    private func keyboardAnimation(from notification: Notification) -> Animation {
        let duration = keyboardAnimationDuration(from: notification)
        guard let rawValue = (notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue,
              let curve = UIView.AnimationCurve(rawValue: rawValue) else {
            return .easeOut(duration: duration)
        }

        switch curve {
        case .easeInOut:
            return .easeInOut(duration: duration)
        case .easeIn:
            return .easeIn(duration: duration)
        case .easeOut:
            return .easeOut(duration: duration)
        case .linear:
            return .linear(duration: duration)
        @unknown default:
            return .easeOut(duration: duration)
        }
    }

    private func scrollToBottom(using scrollProxy: ScrollViewProxy, animated: Bool) {
        scrollToBottom(using: scrollProxy, animation: animated ? .easeOut(duration: 0.2) : nil)
    }

    private func scrollToBottom(using scrollProxy: ScrollViewProxy, animation: Animation?) {
        let performScroll = {
            scrollProxy.scrollTo(chatBottomAnchorId, anchor: .bottom)
        }

        if let animation {
            withAnimation(animation) {
                performScroll()
            }
        } else {
            performScroll()
        }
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

        var net: [String: Int] = [:]
        for (code, amount) in takesByCurrency where amount != 0 {
            net[code, default: 0] += amount
        }
        for (code, amount) in owesByCurrency where amount != 0 {
            net[code, default: 0] -= amount
        }
        return net.filter { $0.value != 0 }
    }

    private var groupDisplayNetMinor: Int {
        let byCurrency = groupNetByCurrency
        if byCurrency.count == 1, let single = byCurrency.values.first {
            return single
        }
        return groupNetAmount
    }

    private var groupSummaryCurrencyCode: String? {
        if let group = viewModel.group {
            let owesCodes = Array((group.currentUserOwesByCurrency ?? group.currentUserObligations?.owesByCurrency ?? [:]).keys)
            let takesCodes = Array((group.currentUserTakesByCurrency ?? group.currentUserObligations?.takesByCurrency ?? [:]).keys)
            let byCurrencyCodes = Set(owesCodes + takesCodes)
            if byCurrencyCodes.count == 1 {
                return byCurrencyCodes.first
            }
            if byCurrencyCodes.isEmpty {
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
        return formatCurrency(abs(groupDisplayNetMinor), currencyCode: groupSummaryCurrencyCode)
    }

    private var groupContextTone: MoneyChatContextTone {
        if groupDisplayNetMinor > 0 { return .positive }
        if groupDisplayNetMinor < 0 { return .caution }
        return .neutral
    }

    private var groupContextIcon: String {
        if groupDisplayNetMinor > 0 { return "arrow.down.right.circle.fill" }
        if groupDisplayNetMinor < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }
}
