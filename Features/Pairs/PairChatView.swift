import SwiftUI
import UIKit

private struct PairTargetedPayRequest: Identifiable {
    let id = UUID()
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

struct PairChatView: View {
    let pairId: Int
    @StateObject private var viewModel: PairDetailViewModel
    @StateObject private var debtsViewModel: DebtsViewModel
    @StateObject private var expensesViewModel: ExpensesViewModel
    @StateObject private var payViewModel: PayViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase

    @State private var showPaySheet = false
    @State private var draftMessage = ""
    @State private var pendingIntent: ChatIntent?
    @State private var showIntentSheet = false
    @State private var intentError: String?
    @State private var isSubmittingIntent = false
    @State private var selectedSummary: ChatSummaryItem?
    @State private var pendingTargetedPayRequest: PairTargetedPayRequest?
    @State private var targetedPayRequest: PairTargetedPayRequest?
    @State private var showCreateExpenseSheet = false
    @State private var showCreateDebtSheet = false
    @State private var isKeyboardVisible = false
    @State private var keyboardScrollAnimation: Animation = .easeOut(duration: 0.25)

    private let chatBottomAnchorId = "pair-chat-bottom-anchor"

    init(pairId: Int) {
        self.pairId = pairId
        _viewModel = StateObject(wrappedValue: PairDetailViewModel(pairId: pairId))
        _debtsViewModel = StateObject(wrappedValue: DebtsViewModel(scope: .pair(pairId)))
        _expensesViewModel = StateObject(wrappedValue: ExpensesViewModel(scope: .pair(pairId)))
        _payViewModel = StateObject(wrappedValue: PayViewModel(scope: .pair(pairId)))
    }

    private var titleText: String {
        if let other = viewModel.pair?.other?.fullName, !other.isEmpty {
            return other
        }
        if let users = viewModel.pair?.users, let other = users.first(where: { $0.id != viewModel.dueSummary?.actorId }) {
            return other.fullName ?? "chat_default_name".localized
        }
        return "chat_default_name".localized
    }

    private var chatSuggestion: String {
        let name = titleText
        return String(format: "chat_placeholder_try".localized, name)
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    var body: some View {
        ZStack {
            AuthFlowPalette.background.ignoresSafeArea()

            if viewModel.isLoading && viewModel.pair == nil {
                ProgressView()
                    .tint(AuthFlowPalette.textPrimary)
            } else {
                ScrollViewReader { scrollProxy in
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 18) {
                            MoneyChatContextCard(
                                icon: pairContextIcon,
                                title: pairContextTitle,
                                subtitle: pairContextSubtitle,
                                value: pairContextValue,
                                tone: pairContextTone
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
                Text(titleText)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
            }

            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(
                    destination: PairUserInfoView(
                        pair: viewModel.pair,
                        currentUserId: currentUserId,
                        displayCurrencyCode: pairSummaryCurrencyCode
                    )
                ) {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(AuthFlowPalette.textPrimary)
                        .frame(width: 36, height: 36)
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
            refreshPairDetails()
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
            refreshPairDetails()
        }) {
            PayFlowView(scope: .pair(pairId), allowTargetSelection: true, defaultAmount: max(-pairNetAmount, 0), defaultMode: .all)
        }
        .sheet(isPresented: $showCreateExpenseSheet, onDismiss: {
            refreshPairDetails()
        }) {
            CreatePairExpenseView(viewModel: expensesViewModel)
        }
        .sheet(isPresented: $showCreateDebtSheet, onDismiss: {
            refreshPairDetails()
        }) {
            CreatePairDebtView(viewModel: debtsViewModel)
        }
        .refreshable { await refreshPairDetailsNow() }
        .onAppear {
            refreshPairDetails()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                refreshPairDetails()
            }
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
                        let outgoing = expense.creatorId == currentUserId
                        let detail = expenseDetail(for: expense)
                        Button {
                            let canFinalize = expense.status == .draft && expense.creatorId == currentUserId
                            let canPay = expense.status == .finalized && payableAmount(for: expense) != nil
                            let finalizeAction: (() async -> Bool)? = canFinalize ? {
                                let success = await expensesViewModel.finalizeExpense(expenseId: expense.id)
                                if success {
                                    await refreshPairDetailsNow()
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
                                finalizeTitle: "finalize_expense".localized,
                                finalizedStatusText: ExpenseStatus.finalized.title.uppercased(),
                                onFinalize: finalizeAction,
                                canPay: canPay,
                                payTitle: "pay_this_expense".localized,
                                onPay: payAction,
                                detail: detail?.text,
                                meta: expenseMeta(for: expense),
                                sender: outgoing ? "you".localized : titleText,
                                timestamp: timeLabel(expense.createdAt)
                            )
                        } label: {
                            MoneyChatBubble(
                                senderLabel: nil,
                                avatarText: avatarText(isOutgoing: outgoing),
                                title: expense.title,
                                amount: formatCurrency(expenseDisplayAmount(expense), currencyCode: expenseCurrencyCode(expense)),
                                detail: detail,
                                meta: expenseMeta(for: expense),
                                status: expense.status.title.uppercased(),
                                badge: "badge_expense".localized,
                                cardType: .expense,
                                cardStatus: MoneyChatCardStatus(expenseStatus: expense.status),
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
                                    await refreshPairDetailsNow()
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
                                finalizeTitle: "finalize_debt".localized,
                                finalizedStatusText: DebtStatus.active.title.uppercased(),
                                onFinalize: finalizeAction,
                                canPay: canPay,
                                payTitle: "pay_this_debt".localized,
                                onPay: payAction,
                                detail: detail?.text,
                                meta: debtMeta(for: debt),
                                sender: outgoing ? "you".localized : titleText,
                                timestamp: timeLabel(debt.createdAt)
                            )
                        } label: {
                            MoneyChatBubble(
                                senderLabel: nil,
                                avatarText: avatarText(isOutgoing: outgoing),
                                title: debt.title,
                                amount: formatCurrency(debtDisplayAmount(debt), currencyCode: debtCurrencyCode(debt)),
                                detail: detail,
                                meta: debtMeta(for: debt),
                                status: debt.status.title.uppercased(),
                                badge: "badge_debt".localized,
                                cardType: .debt,
                                cardStatus: MoneyChatCardStatus(debtStatus: debt.status),
                                timestamp: timeLabel(debt.createdAt),
                                isOutgoing: outgoing
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var chatItems: [PairChatItem] {
        let items = viewModel.expenses.map(PairChatItem.expense)
            + viewModel.debts.map(PairChatItem.debt)
        return items.sorted { chatItemDate($0) < chatItemDate($1) }
    }

    private func chatItemDate(_ item: PairChatItem) -> Date {
        parseDate(item.createdAt) ?? .distantPast
    }

    private func parseDate(_ isoString: String?) -> Date? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: isoString)
    }

    private enum PairChatItem: Identifiable {
        case expense(Expense)
        case debt(Debt)

        var id: String {
            switch self {
            case .expense(let expense): return "expense-\(expense.id)"
            case .debt(let debt): return "debt-\(debt.id)"
            }
        }

        var createdAt: String? {
            switch self {
            case .expense(let expense): return expense.createdAt
            case .debt(let debt): return debt.createdAt
            }
        }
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
            return MoneyChatDetail(text: "finalize_to_calculate".localized, tone: .neutral)
        }
        guard let net = netAmount(for: expense, userId: currentUserId) else { return nil }
        return detailLine(for: net, currencyCode: expenseCurrencyCode(expense))
    }

    private func debtDetail(for debt: Debt) -> MoneyChatDetail? {
        guard let currentUserId else { return nil }
        if debt.status == .draft {
            return MoneyChatDetail(text: "finalize_to_calculate".localized, tone: .neutral)
        }
        guard let net = netAmount(for: debt, userId: currentUserId) else { return nil }
        return detailLine(for: net, currencyCode: debtCurrencyCode(debt))
    }

    private func expenseMeta(for expense: Expense) -> String? {
        let count = max(splitParticipantTags(for: expense).count, 2)
        return String(format: "expense_meta_format".localized, expense.splitType.title, count)
    }

    private func splitParticipantTags(for expense: Expense) -> [MoneyChatParticipantTag] {
        var tags: [MoneyChatParticipantTag] = []

        if let participants = expense.participants, !participants.isEmpty {
            tags = participants.map { participant in
                participantTag(userId: participant.userId, preferredName: participant.fullName)
            }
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
            tags = ids.map { participantTag(userId: $0, preferredName: nil) }
        } else {
            var fallbackIds: [Int] = [expense.creatorId]
            if let currentUserId {
                fallbackIds.append(currentUserId)
            }
            tags = fallbackIds.map { participantTag(userId: $0, preferredName: nil) }
        }

        return deduplicatedParticipantTags(tags)
    }

    private func participantTag(userId: Int, preferredName: String?) -> MoneyChatParticipantTag {
        let cleanedPreferred = preferredName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = cleanedPreferred?.isEmpty == false
            ? (cleanedPreferred ?? participantDisplayName(for: userId))
            : participantDisplayName(for: userId)
        return MoneyChatParticipantTag(
            id: userId,
            name: resolvedName,
            isCurrentUser: currentUserId == userId
        )
    }

    private func participantDisplayName(for userId: Int) -> String {
        if let currentUserId, currentUserId == userId {
            return "label_you_lowercase".localized
        }

        if let pair = viewModel.pair {
            if let other = pair.other,
               other.id == userId,
               let otherName = cleanedName(other.fullName) {
                return otherName
            }

            if let userName = pair.users?
                .first(where: { $0.id == userId })?
                .fullName
                .flatMap(cleanedName) {
                return userName
            }
        }

        if let currentUserId, userId != currentUserId {
            return titleText
        }

        return String(format: "user_id_format".localized, userId)
    }

    private func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        var seen = Set<Int>()
        return tags.filter { tag in
            seen.insert(tag.id).inserted
        }
    }

    private func cleanedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func debtMeta(for debt: Debt) -> String? {
        return debt.mode.title
    }

    private func detailLine(for net: Int, currencyCode: String?) -> MoneyChatDetail {
        if net > 0 {
            return MoneyChatDetail(
                text: String(format: "you_are_owed".localized, formatCurrency(net, currencyCode: currencyCode)),
                tone: .positive
            )
        }
        if net < 0 {
            return MoneyChatDetail(
                text: String(format: "you_owe".localized, formatCurrency(-net, currencyCode: currencyCode)),
                tone: .negative
            )
        }
        return MoneyChatDetail(text: "settled".localized, tone: .neutral)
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
        return -total
    }

    private func expenseShareAmount(_ expense: Expense, userId: Int) -> Int? {
        let total = expenseDisplayAmount(expense)
        guard total > 0 else { return nil }
        if let participants = expense.participants, !participants.isEmpty {
            if let match = participants.first(where: { $0.userId == userId }), let share = match.shareAmount {
                return share
            }
            return total / participants.count
        }
        return total / 2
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

    private func makeTargetedPayRequest(for expense: Expense) -> PairTargetedPayRequest {
        let currencyCode = expenseCurrencyCode(expense)
        return PairTargetedPayRequest(
            target: PayTarget(sourceType: .expense, sourceId: expense.id),
            defaultAmount: payableAmount(for: expense),
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    private func makeTargetedPayRequest(for debt: Debt) -> PairTargetedPayRequest {
        let currencyCode = debtCurrencyCode(debt)
        return PairTargetedPayRequest(
            target: PayTarget(sourceType: .debt, sourceId: debt.id),
            defaultAmount: payableAmount(for: debt),
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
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

    private func currencyCode(from obligations: [ObligationSnapshot]?) -> String? {
        guard let obligations else { return nil }
        let codes = Set(obligations.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) })
        return codes.count == 1 ? codes.first : nil
    }

    private func timeLabel(_ isoString: String?) -> String? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        guard let date = formatter.date(from: isoString) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today".localized }
        if calendar.isDateInYesterday(date) { return "yesterday".localized }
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
            defaultCounterpartyName: titleText,
            members: nil,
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
                success = await debtsViewModel.createPairDebt(
                    title: intent.title,
                    amount: amountText,
                    mode: intent.debtMode,
                    note: intent.rawText,
                    currencyCode: intent.currency
                )
            case .expense:
                success = await expensesViewModel.createExpense(
                    title: intent.title,
                    amount: amountText,
                    splitType: .equal,
                    participants: [],
                    currencyCode: intent.currency
                )
            }
            await MainActor.run {
                isSubmittingIntent = false
                if success {
                    draftMessage = ""
                    pendingIntent = nil
                    showIntentSheet = false
                    refreshPairDetails()
                } else {
                    intentError = debtsViewModel.errorMessage ?? expensesViewModel.errorMessage ?? "error_something_wrong".localized
                }
            }
        }
    }

    private func avatarText(isOutgoing: Bool) -> String {
        let name: String
        if isOutgoing {
            let current = appState.currentUser?.fullName
            name = current?.isEmpty == false ? current! : "you".localized
        } else {
            name = titleText
        }
        return initials(from: name)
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

    private func refreshPairDetails() {
        Task {
            await refreshPairDetailsNow()
        }
    }

    private func refreshPairDetailsNow() async {
        async let pairDetails: Void = viewModel.fetchPairDetails()
        async let payTargets: Void = payViewModel.fetchTargetOptions(forceRefresh: true)
        _ = await (pairDetails, payTargets)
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
        guard !showPaySheet, !showIntentSheet, !showCreateExpenseSheet, !showCreateDebtSheet else { return }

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

    private var pairNetAmount: Int {
        let gets = max(viewModel.pair?.currentUserTakesSum ?? 0, 0)
        let owes = max(viewModel.pair?.currentUserOwesSum ?? 0, 0)
        return gets - owes
    }

    private var pairNetByCurrency: [String: Int] {
        guard let pair = viewModel.pair else { return [:] }

        var net: [String: Int] = [:]
        for (code, amount) in pair.currentUserTakesByCurrency ?? [:] where amount != 0 {
            net[code, default: 0] += amount
        }
        for (code, amount) in pair.currentUserOwesByCurrency ?? [:] where amount != 0 {
            net[code, default: 0] -= amount
        }
        return net.filter { $0.value != 0 }
    }

    private var pairDisplayNetMinor: Int {
        let byCurrency = pairNetByCurrency
        if byCurrency.count == 1, let single = byCurrency.values.first {
            return single
        }
        return pairNetAmount
    }

    private var pairSummaryCurrencyCode: String? {
        if let pair = viewModel.pair {
            let owesCodes = pair.currentUserOwesByCurrency.map { Array($0.keys) } ?? []
            let takesCodes = pair.currentUserTakesByCurrency.map { Array($0.keys) } ?? []
            let byCurrencyCodes = Set(owesCodes + takesCodes)
            if byCurrencyCodes.count == 1 {
                return byCurrencyCodes.first
            }
        }

        let expenseCodes = viewModel.expenses.compactMap { expenseCurrencyCode($0) }
        let debtCodes = viewModel.debts.compactMap { debtCurrencyCode($0) }
        let codes = Set(expenseCodes + debtCodes)
        return codes.count == 1 ? codes.first : nil
    }

    private var openItemCount: Int {
        let openExpenses = viewModel.expenses.filter { $0.status == .draft || $0.status == .finalized }.count
        let openDebts = viewModel.debts.filter { $0.status == .draft || $0.status == .active }.count
        return openExpenses + openDebts
    }

    private var pairContextTitle: String {
        if pairDisplayNetMinor > 0 { return "you_are_owed".localized.replacingOccurrences(of: "%@", with: "") }
        if pairDisplayNetMinor < 0 { return "you_need_to_pay".localized }
        return "you_are_settled".localized
    }

    private var pairContextSubtitle: String {
        let openItemsText: String? = openItemCount > 0
            ? String(format: "chat_open_items_count".localized, openItemCount)
            : nil

        if let byCurrencySummary = pairNetByCurrencySummary {
            if let openItemsText {
                return "\(openItemsText)\n\(byCurrencySummary)"
            }
            return byCurrencySummary
        }

        if let openItemsText {
            return openItemsText
        }

        return "chat_all_settled".localized
    }

    private var pairContextValue: String {
        if pairDisplayNetMinor == 0 { return "settled".localized }
        return formatCurrency(abs(pairDisplayNetMinor), currencyCode: pairSummaryCurrencyCode)
    }

    private var pairContextTone: MoneyChatContextTone {
        if pairDisplayNetMinor > 0 { return .positive }
        if pairDisplayNetMinor < 0 { return .caution }
        return .neutral
    }

    private var pairContextIcon: String {
        if pairDisplayNetMinor > 0 { return "arrow.down.right.circle.fill" }
        if pairDisplayNetMinor < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }

    private var pairNetByCurrencySummary: String? {
        let byCurrency = pairNetByCurrency
        guard !byCurrency.isEmpty else { return nil }
        return byCurrency
            .sorted { lhs, rhs in
                currencyCodeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                let sign = amount > 0 ? "+" : "-"
                let text = MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
                return "\(sign)\(text)"
            }
            .joined(separator: " • ")
    }

    private func currencyCodeSort(_ lhs: String, _ rhs: String) -> Bool {
        func rank(_ code: String) -> Int {
            switch code {
            case "USD":
                return 0
            case "UZS":
                return 1
            default:
                return 2
            }
        }

        let lhsRank = rank(lhs)
        let rhsRank = rank(rhs)
        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }
        return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
    }
}

private struct PairUserInfoView: View {
    let pair: Pair?
    let currentUserId: Int?
    let displayCurrencyCode: String?
    @StateObject private var usersViewModel = UsersViewModel()
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var otherUserId: Int? {
        if let id = pair?.other?.id {
            return id
        }

        if let currentUserId,
           let users = pair?.users,
           let other = users.first(where: { $0.id != currentUserId }) {
            return other.id
        }

        return pair?.userMinId ?? pair?.userMaxId
    }

    private var otherUserName: String {
        if let resolved = resolvedUserName {
            return resolved
        }

        if let name = pair?.other?.fullName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }

        if let currentUserId,
           let users = pair?.users,
           let name = users
                .first(where: { $0.id != currentUserId })?
                .fullName?
                .trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }

        if let otherUserId {
            return String(format: "user_id_format".localized, otherUserId)
        }

        return "direct_user".localized
    }

    private var resolvedUser: User? {
        guard let otherUserId else { return nil }
        return usersViewModel.users.first(where: { $0.id == otherUserId })
    }

    private var resolvedUserName: String? {
        guard let resolvedUser else { return nil }
        let value = resolvedUser.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private var phoneText: String {
        guard let value = resolvedUser?.phone?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return "no_phone".localized
        }
        return value
    }

    private var roleText: String {
        resolvedUser?.role?.capitalized ?? "member".localized
    }

    private var statusText: String {
        resolvedUser?.status?.title ?? "unknown".localized
    }

    private var initials: String {
        let words = otherUserName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private var owesMinor: Int {
        max(pair?.currentUserOwesSum ?? 0, 0)
    }

    private var getsMinor: Int {
        max(pair?.currentUserTakesSum ?? 0, 0)
    }

    private var netMinor: Int {
        getsMinor - owesMinor
    }

    private var netByCurrency: [String: Int] {
        guard let pair else { return [:] }

        var net: [String: Int] = [:]
        for (code, amount) in pair.currentUserTakesByCurrency ?? [:] where amount != 0 {
            net[code, default: 0] += amount
        }
        for (code, amount) in pair.currentUserOwesByCurrency ?? [:] where amount != 0 {
            net[code, default: 0] -= amount
        }
        return net.filter { $0.value != 0 }
    }

    private var displayNetMinor: Int {
        if netByCurrency.count == 1, let single = netByCurrency.values.first {
            return single
        }
        return netMinor
    }

    private var netTone: MoneyChatContextTone {
        if displayNetMinor > 0 { return .positive }
        if displayNetMinor < 0 { return .caution }
        return .neutral
    }

    private var netIcon: String {
        if displayNetMinor > 0 { return "arrow.down.right.circle.fill" }
        if displayNetMinor < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }

    private var netTitle: String {
        if displayNetMinor > 0 { return "you_are_owed".localized.replacingOccurrences(of: "%@", with: "") }
        if displayNetMinor < 0 { return "you_need_to_pay".localized }
        return "you_are_settled".localized
    }

    private func formattedCurrency(_ amount: Int) -> String {
        MoneyCodec.currencyString(fromMinorUnits: amount, code: displayCurrencyCode ?? "UZS")
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(spacing: 10) {
                        Circle()
                            .fill(palette.surfaceAlt)
                            .frame(width: 84, height: 84)
                            .overlay(
                                Text(initials)
                                    .font(.system(size: 28, weight: .bold))
                                    .foregroundStyle(.primary)
                            )

                        Text(otherUserName)
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: 20)

                    MoneyChatContextCard(
                        icon: netIcon,
                        title: netTitle,
                        subtitle: "direct_profile_balance_subtitle".localized,
                        value: displayNetMinor == 0 ? "settled".localized : formattedCurrency(abs(displayNetMinor)),
                        tone: netTone
                    )

                    VStack(spacing: 10) {
                        if usersViewModel.isLoading, resolvedUser == nil {
                            ProgressView()
                                .tint(.primary)
                                .frame(maxWidth: .infinity)
                        } else {
                            PairInfoDetailRow(title: "label_phone".localized, value: phoneText)
                            PairInfoDetailRow(title: "label_role".localized, value: roleText)
                            PairInfoDetailRow(title: "label_status".localized, value: statusText)

                            if let errorMessage = usersViewModel.errorMessage,
                               resolvedUser == nil {
                                Text(errorMessage)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: 20)

                    VStack(spacing: 10) {
                        PairInfoMetricRow(
                            title: "label_you_owe".localized,
                            value: formattedCurrency(owesMinor),
                            color: AppColors.error
                        )
                        PairInfoMetricRow(
                            title: "label_you_get".localized,
                            value: formattedCurrency(getsMinor),
                            color: AppColors.success
                        )
                        PairInfoMetricRow(
                            title: "label_net_position".localized,
                            value: formattedCurrency(abs(netMinor)),
                            color: netMinor >= 0 ? AppColors.success : AppColors.error,
                            suffix: netMinor >= 0 ? "suffix_receive".localized : "suffix_pay".localized
                        )
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: 20)
                }
                .padding(16)
            }
        }
        .navigationTitle("direct_profile_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard otherUserId != nil else { return }
            await usersViewModel.fetchUsers()
        }
    }
}

private struct PairInfoMetricRow: View {
    let title: String
    let value: String
    let color: Color
    var suffix: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color)

            if let suffix {
                Text(suffix)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PairInfoDetailRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
    }
}
