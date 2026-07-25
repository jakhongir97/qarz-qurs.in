import SwiftUI
import UIKit

extension View {
    /// Selection feedback for the Pairs segmented pickers and consent toggles:
    /// the native `.sensoryFeedback(.selection)` on iOS 17+, and the
    /// generator-backed `AppHaptics.selection()` on iOS 16 via an
    /// equatable-change closure so the deployment floor still gets the tap.
    @ViewBuilder
    func pairSelectionFeedback<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self.onChange(of: value) { _ in AppHaptics.selection() }
        }
    }

    /// One-shot bounce for a timeline glyph when its obligation crosses into a
    /// new state (a settle, an acceptance) — the same signature cue Activity
    /// gives its settle icons. iOS 17+ only; a no-op on the iOS 16 floor.
    @ViewBuilder
    func pairSettleBounce<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17, *) {
            self.symbolEffect(.bounce, value: value)
        } else {
            self
        }
    }
}

/// Relationship-management overflow next to the profile button: mute this
/// conversation's nudges or archive it out of the active list — both keep the
/// shared ledger intact and are reversible from here.
struct PairChatToolbarMenu: View {
    let isMuted: Bool
    let isArchived: Bool
    let onToggleMute: () -> Void
    let onToggleArchive: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Menu {
            Button {
                onToggleMute()
            } label: {
                Label(
                    isMuted ? "pair_menu_unmute".localized : "pair_menu_mute".localized,
                    systemImage: isMuted ? "bell.fill" : "bell.slash.fill"
                )
            }

            Button {
                onToggleArchive()
            } label: {
                Label(
                    isArchived ? "pair_menu_unarchive".localized : "pair_menu_archive".localized,
                    systemImage: isArchived ? "tray.and.arrow.up.fill" : "archivebox.fill"
                )
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .font(.headline.weight(.semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
        }
        .accessibilityLabel("pair_menu_more".localized)
    }
}

struct PairChatToolbarProfileButton: View {
    let pair: Pair?
    let currentUserId: Int?
    let displayCurrencyCode: String?
    let colorScheme: ColorScheme

    var body: some View {
        NavigationLink(
            destination: PairUserInfoView(
                pair: pair,
                currentUserId: currentUserId,
                displayCurrencyCode: displayCurrencyCode
            )
        ) {
            Image(systemName: "person.fill")
                .font(.headline.weight(.semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
        }
        .accessibilityLabel("profile_title".localized)
    }
}

struct PairChatContextHeaderCard: View {
    let snapshot: MoneyChatContextSnapshot

    var body: some View {
        MoneyChatContextCard(
            icon: snapshot.icon,
            title: snapshot.title,
            subtitle: snapshot.subtitle,
            value: snapshot.value,
            tone: snapshot.tone
        )
    }
}

struct PairChatActionBar: View {
    let onCreateExpense: () -> Void
    let onCreateDebt: () -> Void
    let onBorrowRequest: () -> Void
    let canConsolidate: Bool
    let onConsolidate: () -> Void
    let onPay: () -> Void

    var body: some View {
        MoneyChatTransactionActions(actions: actions)
    }

    private var actions: [MoneyChatTransactionAction] {
        // In a 1:1 thread the everyday act is recording money owed between two
        // people; splitting a shared cost, asking to borrow and combining debts are
        // specialist follow-ups and nest behind "More ways to record…".
        var actions = [
            MoneyChatTransactionAction(
                id: "debt",
                // Intent, not entity: "New Debt" next to "Ask to borrow cash"
                // gives no clue which flow records an already-agreed debt.
                title: "menu_new_debt_plain".localized,
                systemImage: "banknote.fill",
                action: onCreateDebt
            ),
            MoneyChatTransactionAction(
                id: "expense",
                title: "menu_new_expense".localized,
                systemImage: "cart.fill",
                isPrimary: false,
                action: onCreateExpense
            ),
            MoneyChatTransactionAction(
                id: "borrow-request",
                // Task language, not finance jargon: "Borrow request" is
                // indistinguishable from "New Debt" for a normal user.
                title: "menu_borrow_request_plain".localized,
                systemImage: "hand.raised.fill",
                isPrimary: false,
                action: onBorrowRequest
            )
        ]

        if canConsolidate {
            actions.append(
                MoneyChatTransactionAction(
                    id: "consolidate",
                    title: "menu_consolidate_plain".localized,
                    systemImage: "square.stack.3d.down.right.fill",
                    isPrimary: false,
                    action: onConsolidate
                )
            )
        }

        actions.append(
            MoneyChatTransactionAction(
                id: "pay",
                title: "menu_pay".localized,
                systemImage: "arrow.up.right.circle.fill",
                action: onPay
            )
        )

        return actions
    }
}

struct PairChatTimelineContent: View {
    let historyItems: [PairHistoryItem]
    let isLoadingMoreHistory: Bool
    let chatItems: [MoneyChatTimelineItem]
    let borrowRequests: [BorrowRequest]
    let latestConsolidationProposal: ConsolidationProposal?
    let currentUserId: Int?
    /// The partner's display name. A thread has to be able to say who acted,
    /// and the history payload only names people on the borrow-request rows.
    var counterpartyName: String? = nil
    let expensesViewModel: ExpensesViewModel
    let debtsViewModel: DebtsViewModel
    @Binding var pendingTargetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var selectedSummary: ChatSummaryItem?
    let expensePresentation: (Expense) -> MoneyChatItemPresentation
    let debtPresentation: (Debt) -> MoneyChatItemPresentation
    let targetedPayRequestForExpense: (Expense) -> MoneyChatTargetedPayRequest
    let targetedPayRequestForDebt: (Debt) -> MoneyChatTargetedPayRequest
    let performBorrowAction: (PairBorrowRequestAction, BorrowRequest) -> Void
    let performConsolidationDecision: (ConsolidationDecisionValue, ConsolidationProposal) -> Void
    let isUpdatingCashRequest: Bool
    let performCashRequestAction: (CashPaymentRequestUserAction, CashPaymentRequest) -> Void
    let onOpenHistoryItem: (PairHistoryItem) -> Void
    let loadMoreHistoryIfNeeded: (String) async -> Void
    let refreshOnSuccess: () async -> Void
    var loadErrorMessage: String? = nil
    var onRetry: (() -> Void)? = nil
    var onBottomVisibilityChange: ((Bool) -> Void)? = nil

    @ViewBuilder
    var body: some View {
        if historyItems.isEmpty && chatItems.isEmpty && borrowRequests.isEmpty && latestConsolidationProposal == nil {
            if let loadErrorMessage {
                // A failed load must not read as an empty history.
                MoneyChatEmptyState(
                    title: "chats_load_failed".localized,
                    subtitle: loadErrorMessage,
                    actionTitle: onRetry == nil ? nil : "retry".localized,
                    action: onRetry
                )
            } else {
                MoneyChatEmptyState(
                    title: "chat_no_activity".localized,
                    subtitle: "chat_no_activity_desc".localized
                )
            }
        } else {
            LazyVStack(spacing: AppSpacing.medium) {
                if !historyItems.isEmpty {
                    // The API returns history newest-first; a chat reads oldest
                    // at the top and newest at the bottom, where the scaffold's
                    // scroll-to-bottom lands. Older pages load from the TOP edge
                    // so landing at the newest item never chains page loads.
                    if isLoadingMoreHistory {
                        ProgressView()
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, AppSpacing.small)
                    }

                    if let oldestHistoryItem = historyItems.last {
                        Color.clear
                            .frame(height: 1)
                            .task(id: oldestHistoryItem.stableId) {
                                await loadMoreHistoryIfNeeded(oldestHistoryItem.stableId)
                            }
                    }

                    ForEach(historyItems.reversed(), id: \.stableId) { item in
                        if shouldRenderHistoryItem(item) {
                            PairHistoryItemCard(
                                item: item,
                                currentUserId: currentUserId,
                                counterpartyName: counterpartyName,
                                isUpdatingCashRequest: isUpdatingCashRequest,
                                onCashRequestAction: performCashRequestAction,
                                onOpen: { onOpenHistoryItem(item) }
                            )
                        }
                    }
                } else {
                    ForEach(Array(chatItems.enumerated()), id: \.offset) { _, item in
                        switch item {
                        case .expense(let expense):
                            MoneyChatInteractiveBubble(
                                presentation: expensePresentation(expense),
                                finalizeId: expense.id,
                                performFinalize: {
                                    await expensesViewModel.finalizeExpense(
                                        expenseId: $0,
                                        refreshAfterSuccess: false
                                    )
                                },
                                finalizeErrorMessage: { expensesViewModel.errorMessage },
                                refreshOnSuccess: refreshOnSuccess,
                                targetedPayRequest: targetedPayRequestForExpense(expense),
                                pendingRequest: $pendingTargetedPayRequest,
                                selectedSummary: $selectedSummary
                            )
                        case .debt(let debt):
                            MoneyChatInteractiveBubble(
                                presentation: debtPresentation(debt),
                                finalizeId: debt.id,
                                performFinalize: {
                                    await debtsViewModel.finalizeDebt(
                                        debtId: $0,
                                        refreshAfterSuccess: false
                                    )
                                },
                                finalizeErrorMessage: { debtsViewModel.errorMessage },
                                refreshOnSuccess: refreshOnSuccess,
                                targetedPayRequest: targetedPayRequestForDebt(debt),
                                pendingRequest: $pendingTargetedPayRequest,
                                selectedSummary: $selectedSummary
                            )
                        case .bundle:
                            EmptyView()
                        }
                    }
                }

                // Pending decisions live at the newest end of the thread, where
                // the user actually lands.
                if !borrowRequests.isEmpty {
                    PairBorrowRequestsSection(
                        requests: borrowRequests,
                        currentUserId: currentUserId,
                        performAction: performBorrowAction
                    )
                }

                if let latestConsolidationProposal {
                    PairConsolidationProposalCard(
                        proposal: latestConsolidationProposal,
                        currentUserId: currentUserId,
                        onAccept: { performConsolidationDecision(.accept, latestConsolidationProposal) },
                        onReject: { performConsolidationDecision(.reject, latestConsolidationProposal) }
                    )
                }

                // Bottom-proximity beacon: the parent only auto-scrolls on new
                // items while the reader is already near the newest end.
                Color.clear
                    .frame(height: 1)
                    .onAppear { onBottomVisibilityChange?(true) }
                    .onDisappear { onBottomVisibilityChange?(false) }
            }
        }
    }

    private func shouldRenderHistoryItem(_ item: PairHistoryItem) -> Bool {
        guard item.normalizedType == "borrow_request" else {
            return true
        }
        return !borrowRequests.contains { $0.id == item.id }
    }
}

enum PairBorrowRequestAction: String, CaseIterable, Identifiable {
    case accept
    case reject
    case startCash
    case markCashHandedOver
    case confirmReceipt
    case disputeReceipt
    case cancelDisbursement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .accept: return "borrow_action_accept".localized
        case .reject: return "borrow_action_reject".localized
        case .startCash: return "borrow_action_start_cash".localized
        case .markCashHandedOver: return "borrow_action_mark_cash_handed_over".localized
        case .confirmReceipt: return "borrow_action_confirm_receipt".localized
        case .disputeReceipt: return "borrow_action_dispute_receipt".localized
        case .cancelDisbursement: return "borrow_action_cancel_cash".localized
        }
    }

    var systemImage: String {
        switch self {
        case .accept: return "checkmark.circle.fill"
        case .reject: return "xmark.circle.fill"
        case .startCash: return "banknote.fill"
        case .markCashHandedOver: return "hand.point.up.left.fill"
        case .confirmReceipt: return "checkmark.seal.fill"
        case .disputeReceipt: return "exclamationmark.triangle.fill"
        case .cancelDisbursement: return "arrow.uturn.backward.circle.fill"
        }
    }

    /// The forward move of the handshake, rendered as the filled capsule.
    var isPrimary: Bool {
        switch self {
        case .accept, .startCash, .markCashHandedOver, .confirmReceipt:
            return true
        case .reject, .disputeReceipt, .cancelDisbursement:
            return false
        }
    }

    var isDestructive: Bool {
        switch self {
        case .reject, .disputeReceipt, .cancelDisbursement:
            return true
        case .accept, .startCash, .markCashHandedOver, .confirmReceipt:
            return false
        }
    }

    /// Every borrow decision moves real money or ends a live request, so it
    /// gets the same confirmation the cash-payment actions already get.
    /// Starting a handover is the one recoverable step (it can be cancelled),
    /// so it stays a single tap.
    var confirmation: (title: String, message: String)? {
        switch self {
        case .startCash:
            return nil
        case .accept:
            return ("borrow_confirm_accept_title".localized, "borrow_confirm_accept_message".localized)
        case .reject:
            return ("borrow_confirm_reject_title".localized, "borrow_confirm_reject_message".localized)
        case .markCashHandedOver:
            return ("borrow_confirm_handover_title".localized, "borrow_confirm_handover_message".localized)
        case .confirmReceipt:
            return ("borrow_confirm_receipt_title".localized, "borrow_confirm_receipt_message".localized)
        case .disputeReceipt:
            return ("borrow_confirm_dispute_title".localized, "borrow_confirm_dispute_message".localized)
        case .cancelDisbursement:
            return ("borrow_confirm_cancel_title".localized, "borrow_confirm_cancel_message".localized)
        }
    }
}

/// Who a timeline row came from, relative to the reader. Expense and debt
/// history rows carry no author on the wire, so they stay an unattributed
/// shared record rather than being mislabelled as somebody's message.
private enum PairHistorySender {
    case you
    case partner(String)
    case shared

    var isOutgoing: Bool {
        if case .you = self { return true }
        return false
    }

    var name: String? {
        switch self {
        case .you: return "you".localized
        case .partner(let name): return name
        case .shared: return nil
        }
    }
}

private struct PairHistoryItemCard: View {
    let item: PairHistoryItem
    let currentUserId: Int?
    var counterpartyName: String? = nil
    let isUpdatingCashRequest: Bool
    let onCashRequestAction: (CashPaymentRequestUserAction, CashPaymentRequest) -> Void
    let onOpen: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var pendingCashAction: CashPaymentRequestUserAction?
    // The initials scale with the byline they sit beside; a frozen circle
    // clips two characters at the first Dynamic Type step.
    @ScaledMetric(relativeTo: .body) private var avatarDiameter: CGFloat = 28

    var body: some View {
        // Same sender grammar as MoneyChatBubble: a face on the side that is
        // not you, the card pinned to its author's edge, a name in the byline.
        HStack(alignment: .bottom, spacing: AppSpacing.small) {
            if case .partner(let name) = sender {
                AppAvatar(name: name, size: avatarDiameter)
            }

            Group {
                if item.canOpenDetail {
                    Button(action: onOpen) {
                        // One destination, one announcement: type, title,
                        // direction, status, amount and byline are facets of
                        // the same row, not six stops in the rotor.
                        content
                            .accessibilityElement(children: .combine)
                    }
                    .buttonStyle(.plain)
                } else {
                    content
                }
            }
            .frame(maxWidth: cardMaxWidth, alignment: .leading)
            // The non-blocking shortcuts that had nowhere to live: open the
            // detail and copy the sum. The system lifts the card as preview.
            .appMoneyContextMenu(
                onDetails: item.canOpenDetail ? onOpen : nil,
                copyAmount: copyableAmount
            )
        }
        .frame(maxWidth: .infinity, alignment: sender.isOutgoing ? .trailing : .leading)
        .confirmationDialog(
            pendingCashAction?.confirmationTitle ?? "",
            isPresented: cashActionConfirmationPresented,
            titleVisibility: .visible
        ) {
            if let action = pendingCashAction {
                if action == .confirm {
                    Button(action.title) { performConfirmedCashAction(action) }
                } else {
                    Button(action.title, role: .destructive) { performConfirmedCashAction(action) }
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text(pendingCashAction?.confirmationMessage ?? "")
        }
    }

    private var content: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return HStack(alignment: .top, spacing: AppSpacing.small) {
            // The tinted tile now carries the type on its own, so the row can
            // drop the uppercase caption and let the title lead. The glyph
            // takes the type word as its VoiceOver label (it folds into the
            // combined announcement) and pulses when the status advances.
            Image(systemName: iconName)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(toneColor)
                .frame(width: 28, height: 28)
                .background(palette.surfaceAlt)
                .clipShape(Circle())
                .pairSettleBounce(item.status)
                .accessibilityLabel(typeTitle)

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(item.title.isEmpty ? fallbackTitle : item.title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                // In a debt chat, who owes whom is the single most important
                // fact on every card; state it in words where the data exists.
                if let directionText {
                    Text(directionText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                }

                if let statusText {
                    Text(statusText)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                }

                if item.cashPaymentRequest != nil, !cashActions.isEmpty {
                    // Confirming cash is the app's trust-critical action; it
                    // gets the same >=44pt capsule pair here as in Activity.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: AppSpacing.small) {
                            cashActionButtons(expand: false)
                        }

                        VStack(spacing: AppSpacing.small) {
                            cashActionButtons(expand: true)
                        }
                    }
                    .padding(.top, AppSpacing.xSmall)
                }

                // Byline last, the way a chat message is read: who, then when.
                if let bylineText {
                    Text(bylineText)
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }
            }

            Spacer(minLength: AppSpacing.xSmall)

            VStack(alignment: .trailing, spacing: AppSpacing.xSmall) {
                if let amount = item.amount {
                    // An attributed card is bubble-width, so the sum yields a
                    // little rather than starving the title column. The digits
                    // roll when a refresh changes the balance.
                    Text(amountSignPrefix + MoneyCodec.currencyString(fromMinorUnits: amount, code: item.currencyCode ?? "UZS"))
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .numericMoney(amount)
                }

                if item.canOpenDetail {
                    // Pure affordance: the surrounding Button already tells
                    // VoiceOver the row opens.
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .padding(AppSpacing.cardInset)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }

    @ViewBuilder
    private func cashActionButtons(expand: Bool) -> some View {
        ForEach(cashActions) { action in
            Button {
                pendingCashAction = action
            } label: {
                Text(action.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(action == .confirm ? AppColors.onPrimary : AppColors.textPrimary)
                    .frame(maxWidth: expand ? .infinity : nil)
                    .frame(minHeight: 44)
                    .padding(.horizontal, AppSpacing.large)
                    .background(action == .confirm ? AppColors.primary : AppColors.secondaryBackground)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isUpdatingCashRequest)
        }
    }

    /// A borrow request is the borrower's ask and a cash request is opened by
    /// the payer, so those rows have a real author. Expense/debt/consolidation
    /// rows do not, and stay full-width shared records instead of guessing.
    private var sender: PairHistorySender {
        guard let currentUserId else { return .shared }

        if let request = item.borrowRequest {
            guard let borrowerId = request.borrower?.id else { return .shared }
            if borrowerId == currentUserId {
                return .you
            }
            return .partner(
                MoneyChatFormatSupport.cleanedName(request.borrower?.fullName)
                    ?? counterpartyDisplayName
            )
        }

        if let cash = item.cashPaymentRequest {
            guard let payerId = cash.payerId else { return .shared }
            return payerId == currentUserId ? .you : .partner(counterpartyDisplayName)
        }

        return .shared
    }

    private var counterpartyDisplayName: String {
        MoneyChatFormatSupport.cleanedName(counterpartyName) ?? "user_default_name".localized
    }

    /// A person-authored card reads "Aziza • Today"; a shared ledger row keeps
    /// the bare timestamp it always had.
    private var bylineText: String? {
        let parts = [sender.name, eventLabel].compactMap { $0 }
        guard !parts.isEmpty else { return nil }
        return parts.joined(separator: " • ")
    }

    /// Attributed cards are pinned to their author's edge, so they have to stop
    /// short of the opposite one; a shared record still spans the column.
    private var cardMaxWidth: CGFloat {
        switch sender {
        case .shared:
            return .infinity
        case .you, .partner:
            return MoneyChatBubbleSupport.bubbleMaxWidth(
                screenWidth: UIScreen.main.bounds.width
            )
        }
    }

    // Direction relative to the current user, for the item types whose payload
    // carries participants. Expense/debt history entries omit that data today.
    private var directionText: String? {
        guard let currentUserId else { return nil }

        if let request = item.borrowRequest {
            // Family-facing, repayment-framed wording instead of "%@ is your
            // debtor" — and the warm chat-partner name as the fallback rather
            // than the cold "Borrower"/"Lender" role label.
            if request.borrower?.id == currentUserId {
                let lender = request.lender?.fullName ?? counterpartyDisplayName
                return String(format: "pair_direction_you_repay_person".localized, lender)
            }
            if request.lender?.id == currentUserId {
                let borrower = request.borrower?.fullName ?? counterpartyDisplayName
                return String(format: "pair_direction_person_repays_you".localized, borrower)
            }
            return nil
        }

        if let cash = item.cashPaymentRequest {
            if cash.payerId == currentUserId {
                return "cash_direction_you_pay".localized
            }
            if cash.receiverId == currentUserId {
                return "cash_direction_you_receive".localized
            }
        }

        return nil
    }

    /// The signed, currency-formatted sum for the copy-amount shortcut; nil on
    /// the type-less rows that carry no amount.
    private var copyableAmount: String? {
        guard let amount = item.amount else { return nil }
        return amountSignPrefix + MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: item.currencyCode ?? "UZS"
        )
    }

    private var amountSignPrefix: String {
        guard let currentUserId else { return "" }

        if let request = item.borrowRequest {
            if request.borrower?.id == currentUserId { return "-" }
            if request.lender?.id == currentUserId { return "+" }
            return ""
        }

        if let cash = item.cashPaymentRequest {
            if cash.payerId == currentUserId { return "-" }
            if cash.receiverId == currentUserId { return "+" }
        }

        return ""
    }

    private var typeTitle: String {
        switch item.normalizedType {
        case "expense":
            return "type_expense".localized
        case "debt":
            return "type_debt".localized
        case "borrow_request":
            return "menu_borrow_request".localized
        case "obligation_consolidation":
            return "label_consolidation".localized
        case "cash_payment_request":
            return "type_cash_payment".localized
        default:
            return item.type.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    private var fallbackTitle: String {
        "\(typeTitle) #\(item.id)"
    }

    private var iconName: String {
        switch item.normalizedType {
        case "expense":
            return "cart.fill"
        case "debt":
            return "banknote.fill"
        case "borrow_request":
            return "hand.raised.fill"
        case "obligation_consolidation":
            return "square.stack.3d.down.right.fill"
        case "cash_payment_request":
            return "checkmark.seal.fill"
        default:
            return "circle.grid.2x2.fill"
        }
    }

    private var toneColor: Color {
        switch item.normalizedType {
        case "expense":
            return AppColors.primary
        case "debt":
            return AppColors.warning
        case "borrow_request", "cash_payment_request":
            return AppColors.success
        case "obligation_consolidation":
            return AppColors.primary
        default:
            return .secondary
        }
    }

    private var statusText: String? {
        if let label = item.statusLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
           !label.isEmpty {
            return label
        }
        if item.status != nil {
            return "unknown".localized
        }
        return nil
    }

    private var eventLabel: String? {
        MoneyChatFormatSupport.timeLabel(
            item.eventAt,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
    }

    private var cashActions: [CashPaymentRequestUserAction] {
        guard let request = item.cashPaymentRequest else { return [] }
        return CashPaymentRequestActionSupport.availableActions(
            for: request,
            currentUserId: currentUserId
        )
    }

    private var cashActionConfirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingCashAction != nil },
            set: { isPresented in
                if !isPresented { pendingCashAction = nil }
            }
        )
    }

    private func performConfirmedCashAction(_ action: CashPaymentRequestUserAction) {
        guard let request = item.cashPaymentRequest else { return }
        pendingCashAction = nil
        onCashRequestAction(action, request)
    }
}

private struct PairBorrowRequestsSection: View {
    let requests: [BorrowRequest]
    let currentUserId: Int?
    let performAction: (PairBorrowRequestAction, BorrowRequest) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("title_borrow_requests".localized)
                .font(.system(.subheadline, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(requests) { request in
                PairBorrowRequestCard(
                    request: request,
                    currentUserId: currentUserId,
                    performAction: performAction
                )
            }
        }
    }
}

private struct PairBorrowRequestCard: View {
    let request: BorrowRequest
    let currentUserId: Int?
    let performAction: (PairBorrowRequestAction, BorrowRequest) -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var pendingAction: PairBorrowRequestAction?

    var body: some View {
        card
            .confirmationDialog(
                pendingAction?.confirmation?.title ?? "",
                isPresented: confirmationPresented,
                titleVisibility: .visible
            ) {
                if let action = pendingAction {
                    if action.isDestructive {
                        Button(action.title, role: .destructive) { performConfirmedAction(action) }
                    } else {
                        Button(action.title) { performConfirmedAction(action) }
                    }
                }
                Button("cancel".localized, role: .cancel) {}
            } message: {
                Text(pendingAction?.confirmation?.message ?? "")
            }
    }

    private var card: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let actions = availableActions

        return VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .top, spacing: AppSpacing.small) {
                Image(systemName: "hand.raised.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppColors.primary)
                    .frame(width: 28, height: 28)
                    .background(palette.surfaceAlt)
                    .clipShape(Circle())
                    .pairSettleBounce(request.status)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text(request.title.isEmpty ? ObligationSourceType.borrowRequest.title : request.title)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)

                    Text(participantLine)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSecondary)

                    if let note = request.note?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !note.isEmpty {
                        Text(note)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
                // The title/participant column keeps the room so a long status
                // pill can never squeeze it into a per-character vertical stack.
                .layoutPriority(1)

                Spacer(minLength: AppSpacing.small)

                VStack(alignment: .trailing, spacing: AppSpacing.xSmall) {
                    Text(MoneyCodec.currencyString(fromMinorUnits: request.amount, code: request.currencyCode ?? "UZS"))
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .numericMoney(request.amount)

                    // A settle recolors and reshapes the pill; let it ease in
                    // rather than snap so the state change reads as an event.
                    // A long localized status ("Tasdiqlash kutilmoqda") stays on
                    // one shrink-to-fit line instead of wrapping vertically.
                    Text(statusTitle)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(statusColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(statusColor.opacity(0.12))
                        .clipShape(Capsule())
                        .animation(AppMotion.standard, value: request.status)
                }
            }

            if let disbursement = request.latestDisbursement {
                // The status word alone carries the meaning; the disbursement
                // row ID is a database internal that reads as broken.
                Text(String(
                    format: "cash_attempt_status_plain".localized,
                    disbursementStatusTitle(disbursement.status)
                ))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
            }

            if !actions.isEmpty {
                // Accepting or rejecting a loan is the app's core trust move;
                // it belongs on the card as a visible >=44pt capsule pair, not
                // hidden behind a generic "Actions ⋯" menu.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.small) {
                        actionButtons(actions, expand: false)
                    }

                    VStack(spacing: AppSpacing.small) {
                        actionButtons(actions, expand: true)
                    }
                }
            }
        }
        .padding(AppSpacing.cardInset)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }

    @ViewBuilder
    private func actionButtons(_ actions: [PairBorrowRequestAction], expand: Bool) -> some View {
        ForEach(actions) { action in
            Button {
                if action.confirmation == nil {
                    performAction(action, request)
                } else {
                    pendingAction = action
                }
            } label: {
                Text(action.title)
                    .font(.subheadline.bold())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(action.isPrimary ? AppColors.onPrimary : AppColors.textPrimary)
                    .frame(maxWidth: expand ? .infinity : nil)
                    .frame(minHeight: 44)
                    .padding(.horizontal, AppSpacing.large)
                    .background(action.isPrimary ? AppColors.primary : AppColors.secondaryBackground)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var confirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingAction != nil },
            set: { isPresented in
                if !isPresented { pendingAction = nil }
            }
        )
    }

    private func performConfirmedAction(_ action: PairBorrowRequestAction) {
        pendingAction = nil
        performAction(action, request)
    }

    private var participantLine: String {
        let borrower = request.borrower?.fullName ?? "label_borrower".localized
        let lender = request.lender?.fullName ?? "label_lender".localized
        return String(format: "borrow_participants".localized, borrower, lender)
    }

    private var statusTitle: String {
        switch request.status {
        case 1: return "borrow_status_pending".localized
        case 2: return "borrow_status_rejected".localized
        case 3: return "borrow_status_awaiting_disbursement".localized
        case 4: return "borrow_status_disbursement_in_progress".localized
        case 5: return "borrow_status_retry_available".localized
        case 6: return "borrow_status_funded".localized
        case 7: return "borrow_status_settled".localized
        case 8: return "borrow_status_cancelled".localized
        case 9: return "borrow_status_disputed".localized
        default: return "unknown".localized
        }
    }

    private var statusColor: Color {
        switch request.status {
        case 1, 3, 4, 5:
            return AppColors.warning
        case 6, 7:
            return AppColors.success
        case 2, 8, 9:
            return AppColors.error
        default:
            return .secondary
        }
    }

    private var availableActions: [PairBorrowRequestAction] {
        if request.status == 1 {
            return canActAsLender ? [.accept, .reject] : []
        }

        guard ![2, 6, 7, 8, 9].contains(request.status) else {
            return []
        }

        if request.status == 3 || request.status == 5 {
            return canActAsLender ? [.startCash] : []
        }

        guard request.status == 4 else { return [] }

        switch request.latestDisbursement?.status {
        case 1:
            return canActAsLender ? [.markCashHandedOver, .cancelDisbursement] : []
        case 2:
            return canActAsBorrower ? [.confirmReceipt, .disputeReceipt] : []
        case 4, 5:
            return canActAsLender ? [.startCash] : []
        default:
            return []
        }
    }

    private var canActAsBorrower: Bool {
        guard let currentUserId else { return true }
        return request.borrower?.id == nil || request.borrower?.id == currentUserId
    }

    private var canActAsLender: Bool {
        guard let currentUserId else { return true }
        return request.lender?.id == nil || request.lender?.id == currentUserId
    }

    private func disbursementStatusTitle(_ status: Int?) -> String {
        guard let status else { return "" }
        switch status {
        case 1: return "cash_status_started".localized
        case 2: return "cash_status_handed_over".localized
        case 3: return "cash_status_succeeded".localized
        case 4: return "cash_status_failed".localized
        case 5: return "cash_status_cancelled".localized
        case 6: return "cash_status_disputed".localized
        default: return "unknown".localized
        }
    }
}

private struct PairConsolidationProposalCard: View {
    let proposal: ConsolidationProposal
    var currentUserId: Int? = nil
    let onAccept: () -> Void
    let onReject: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var hasAcceptedTerms = false

    /// The legal sentence the server wants ticked, when there is one.
    private var checkboxLabel: String? {
        guard let label = proposal.acceptanceDocument?.checkboxLabel?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !label.isEmpty else { return nil }
        return label
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: AppSpacing.small) {
                Image(systemName: "square.stack.3d.down.right.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppColors.primary)
                    .frame(width: 28, height: 28)
                    .background(palette.surfaceAlt)
                    .clipShape(Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text("title_consolidation_proposal".localized)
                        .font(.system(.subheadline, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)
                    Text(String(
                        format: "consolidation_debt_count_replaced".localized,
                        proposal.items?.count ?? 0
                    ))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                }
                // The heading column holds its width so the total never crushes
                // a long localized title into a vertical character stack.
                .layoutPriority(1)

                Spacer(minLength: AppSpacing.small)

                if let amount = proposal.targetTotal {
                    Text(PairConsolidationPresentationSupport.amountText(amount, currencyCode: proposal.targetCurrencyCode))
                        .font(.system(.footnote, design: .rounded, weight: .bold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                        .numericMoney(amount)
                }
            }

            PairConsolidationTermsView(
                proposal: proposal,
                currentUserId: currentUserId,
                showsAcceptanceCheckbox: checkboxLabel == nil
            )

            // The affordance that looks like a checkbox is now the one that
            // acts: the legal sentence is a real Toggle, and the button that
            // commits carries a short verb instead of the whole sentence.
            if let checkboxLabel {
                Toggle(isOn: $hasAcceptedTerms) {
                    Text(checkboxLabel)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .tint(AppColors.primary)
                .pairSelectionFeedback(hasAcceptedTerms)
            }

            // Accepting a consolidation rewrites every debt in the thread; it
            // gets the same >=44pt capsule pair as its sibling borrow card,
            // not a ~34pt system control.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.small) {
                    decisionButtons(expand: false)
                }

                VStack(spacing: AppSpacing.small) {
                    decisionButtons(expand: true)
                }
            }
        }
        .padding(AppSpacing.cardInset)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }

    private var isAcceptEnabled: Bool {
        checkboxLabel == nil || hasAcceptedTerms
    }

    @ViewBuilder
    private func decisionButtons(expand: Bool) -> some View {
        decisionButton(
            title: "button_reject".localized,
            isPrimary: false,
            isEnabled: true,
            expand: expand,
            action: onReject
        )

        decisionButton(
            title: "button_accept".localized,
            isPrimary: true,
            isEnabled: isAcceptEnabled,
            expand: expand,
            action: onAccept
        )
    }

    private func decisionButton(
        title: String,
        isPrimary: Bool,
        isEnabled: Bool,
        expand: Bool,
        action: @escaping () -> Void
    ) -> some View {
        // .plain keeps the capsule, so the disabled appearance has to be spelled
        // out here rather than inherited from a system style.
        Button(action: action) {
            Text(title)
                .font(.subheadline.bold())
                .multilineTextAlignment(.center)
                .foregroundStyle(foreground(isPrimary: isPrimary, isEnabled: isEnabled))
                .frame(maxWidth: expand ? .infinity : nil)
                .frame(minHeight: 44)
                .padding(.horizontal, AppSpacing.large)
                .background(background(isPrimary: isPrimary, isEnabled: isEnabled))
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }

    private func foreground(isPrimary: Bool, isEnabled: Bool) -> Color {
        guard isEnabled else { return AppColors.textSecondary }
        return isPrimary ? AppColors.onPrimary : AppColors.textPrimary
    }

    private func background(isPrimary: Bool, isEnabled: Bool) -> Color {
        guard isEnabled else { return AppColors.tertiaryBackground }
        return isPrimary ? AppColors.primary : AppColors.secondaryBackground
    }
}
