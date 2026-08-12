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
            self.appSymbolBounce(value)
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
    let onRecordCashLoan: () -> Void
    let canConsolidate: Bool
    let onConsolidate: () -> Void
    /// §5: the creditor records cash that arrived. Offered only when this user
    /// is the net creditor AND the receipts feature exists on the server.
    let canReceiveCash: Bool
    let onReceiveCash: () -> Void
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
            ),
            // The lender's half of the same story, and in this market the more
            // common one: the cash is already gone and someone wants it written
            // down. It sits beside the borrower's request rather than inside it,
            // because a lender who has already handed the money over will not
            // think to open a screen called "ask to borrow".
            MoneyChatTransactionAction(
                id: "cash-loan-record",
                title: "loan_record_sheet_title".localized,
                systemImage: "banknote.fill",
                isPrimary: false,
                action: onRecordCashLoan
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

        if canReceiveCash {
            actions.append(
                MoneyChatTransactionAction(
                    id: "receive-cash",
                    title: "receipt_sheet_title".localized,
                    systemImage: "arrow.down.left.circle.fill",
                    action: onReceiveCash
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
    /// What paying a single history row would open, or nil when the row is not
    /// payable by this reader. The host answers from `/me/balances`, which is
    /// the only source that knows what is still owed on it.
    var targetedPayRequestForHistoryItem: (PairHistoryItem) -> MoneyChatTargetedPayRequest? = { _ in nil }
    /// The Pay verb's wording for that row ("Pay this debt" / "Pay this
    /// expense"), nil in step with the request above.
    var payTitleForHistoryItem: (PairHistoryItem) -> String? = { _ in nil }
    /// The reader's own name, for shared receipts.
    var currentUserName: String? = nil
    let performBorrowAction: (CashLoanAvailableAction, BorrowRequest) -> Void
    let performConsolidationDecision: (ConsolidationDecisionValue, ConsolidationProposal) -> Void
    let isUpdatingCashRequest: Bool
    let performCashRequestAction: (CashPaymentRequestUserAction, CashPaymentRequest, String) -> Void
    let onOpenHistoryItem: (PairHistoryItem) -> Void
    let loadMoreHistoryIfNeeded: (String) async -> Void
    let refreshOnSuccess: () async -> Void
    var loadErrorMessage: String? = nil
    var onRetry: (() -> Void)? = nil
    var onBottomVisibilityChange: ((Bool) -> Void)? = nil
    /// §3 Duplicate: offered on debt history rows only — `PairHistoryItem`
    /// carries no split data, and an expense duplicated without its split would
    /// silently re-divide money. Full-fidelity expense duplicates live on the
    /// detail screen this row already opens.
    var onDuplicateHistoryItem: ((PairHistoryItem) -> Void)? = nil
    /// §9: text messages interleaved into the same timeline, plus the
    /// optimistic outgoing tail.
    var messages: [PairMessage] = []
    var outgoingMessages: [PairMessagesModel.OutgoingMessage] = []
    var hasOlderMessages: Bool = false
    var isLoadingOlderMessages: Bool = false
    var onLoadOlderMessages: (() -> Void)? = nil
    var onReportMessage: ((PairMessage) -> Void)? = nil
    var onRetryOutgoingMessage: ((String) -> Void)? = nil
    var onDiscardOutgoingMessage: ((String) -> Void)? = nil

    @ViewBuilder
    var body: some View {
        // Words count as content: a fresh pair whose only exchange is text
        // must render the text, not "no activity" — and an optimistic send
        // must appear the moment it is made.
        if historyItems.isEmpty && chatItems.isEmpty && borrowRequests.isEmpty
            && latestConsolidationProposal == nil
            && messages.isEmpty && outgoingMessages.isEmpty {
            if let loadErrorMessage {
                // A failed load must not read as an empty history.
                MoneyChatEmptyState(
                    // Thread-scoped, not list-scoped: `chats_load_failed` is the
                    // Chats list's sentence ("Your chats couldn't be loaded") and
                    // inside one person's conversation it reports an account-wide
                    // outage that did not happen — one request failed.
                    title: "chat_thread_load_failed".localized,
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

                    olderMessagesButton

                    ForEach(
                        PairThreadTimelineEntry.merge(
                            historyOldestFirst: Array(historyItems.reversed()),
                            messages: messages
                        )
                    ) { entry in
                        switch entry {
                        case .history(let item):
                            if shouldRenderHistoryItem(item) {
                                PairHistoryItemCard(
                                    item: item,
                                    currentUserId: currentUserId,
                                    counterpartyName: counterpartyName,
                                    isUpdatingCashRequest: isUpdatingCashRequest,
                                    onCashRequestAction: performCashRequestAction,
                                    onOpen: { onOpenHistoryItem(item) },
                                    payRequest: targetedPayRequestForHistoryItem(item),
                                    payTitle: payTitleForHistoryItem(item),
                                    onDuplicate: onDuplicateHistoryItem.flatMap { handler in
                                        item.normalizedType == "debt" ? { handler(item) } : nil
                                    },
                                    currentUserName: currentUserName,
                                    agreementEvidenceRequestId: agreementEvidenceRequestId(for: item)
                                )
                            }
                        case .message(let message):
                            PairMessageBubble(
                                message: message,
                                isMine: message.senderId == currentUserId,
                                onReport: message.senderId == currentUserId
                                    ? nil
                                    : onReportMessage.map { handler in { handler(message) } }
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

                    // A thread whose only content is words: the merged
                    // renderer above never mounted, so the words render here.
                    if !messages.isEmpty {
                        olderMessagesButton
                        ForEach(messages) { message in
                            PairMessageBubble(
                                message: message,
                                isMine: message.senderId == currentUserId,
                                onReport: message.senderId == currentUserId
                                    ? nil
                                    : onReportMessage.map { handler in { handler(message) } }
                            )
                        }
                    }
                }

                // The optimistic tail renders WHATEVER branch the thread body
                // took — a send into an empty thread must still appear.
                ForEach(outgoingMessages) { outgoingMessage in
                    PairOutgoingMessageBubble(
                        message: outgoingMessage,
                        onRetry: { onRetryOutgoingMessage?(outgoingMessage.id) },
                        onDiscard: { onDiscardOutgoingMessage?(outgoingMessage.id) }
                    )
                }

                // Pending decisions live at the newest end of the thread, where
                // the user actually lands. Only pending ones: see
                // `pinnedBorrowRequests`.
                if !pinnedBorrowRequests.isEmpty {
                    PairBorrowRequestsSection(
                        requests: pinnedBorrowRequests,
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

    /// The borrow requests that are lifted out of the timeline and pinned to the
    /// bottom.
    ///
    /// Only LIVE decisions belong there. Pinning every request meant a loan
    /// rejected in March sat below today's messages under a heading that reads
    /// as "things awaiting you", and paginating older history made new dead
    /// cards appear at the BOTTOM — the opposite of every chat convention. A
    /// terminal request stays in the timeline at its own date instead.
    ///
    /// The legacy fallback branch is the exception, and has to be: when the
    /// history endpoint fails there are no borrow rows in the timeline at all,
    /// so this section is the only place a request can appear and must keep
    /// showing the finished ones.
    ///
    /// `shouldRenderHistoryItem` reads this same array, so the pinned section
    /// and the timeline cannot disagree about which rows have been lifted.
    /// §9's honesty affordance: older words exist beyond the newest page, so
    /// the timeline offers them instead of posing the newest 50 as everything.
    @ViewBuilder
    private var olderMessagesButton: some View {
        if hasOlderMessages, let onLoadOlderMessages {
            Button(action: onLoadOlderMessages) {
                if isLoadingOlderMessages {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 32)
                } else {
                    Text("chat_earlier_messages".localized)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .disabled(isLoadingOlderMessages)
        }
    }

    private var pinnedBorrowRequests: [BorrowRequest] {
        guard !historyItems.isEmpty else { return borrowRequests }
        return borrowRequests.filter { !PairBorrowRequestStatusRules.isTerminal($0.status) }
    }

    private func shouldRenderHistoryItem(_ item: PairHistoryItem) -> Bool {
        guard item.normalizedType == "borrow_request" else {
            return true
        }
        return !pinnedBorrowRequests.contains { $0.id == item.id }
    }

    /// The loan whose signed statements this timeline row can open, or nil.
    ///
    /// The history payload has no `agreement_evidence_href` of its own —
    /// `BuildBorrowRequestDataAction.php:110-121` emits it only on the detailed
    /// shape, which `GetPairHistoryAction` does not build — so the flag is read
    /// off the matching borrow request instead. The list endpoint asks for the
    /// detailed shape for every row (`ListPairBorrowRequestsController.php:31-35`),
    /// so the href is present for all six evidence-bearing statuses. Without this
    /// lookup a settled or withdrawn loan, which is exactly the one someone comes
    /// back to read, would have no way in at all: those statuses are terminal, so
    /// they leave the pinned section and live only here.
    private func agreementEvidenceRequestId(for item: PairHistoryItem) -> Int? {
        guard item.normalizedType == "borrow_request",
              let request = borrowRequests.first(where: { $0.id == item.id }),
              request.agreementEvidenceHref != nil else {
            return nil
        }
        return request.id
    }
}

/// Whether a cash loan is over.
///
/// Read both by the timeline's pinning rule and by the "everything is settled"
/// summary, because those two must never disagree about whether a record is
/// still live. The authority is the `state` string; the status integers are the
/// fallback for a payload too old to carry one.
///
/// `DISPUTED` and `EXPIRED_UNCONFIRMED` are deliberately **not** terminal.
/// `CashHandoverState.php:26-34` keeps both open on purpose: the borrower can
/// still confirm receipt and the lender can still withdraw. Filing either away
/// as finished is what leaves handed-over cash off the ledger with no visible
/// way back.
enum PairBorrowRequestStatusRules {
    /// 2 DECLINED, 7 SETTLED, 8 CANCELLED, 11 WITHDRAWN_BY_LENDER.
    /// 6 FUNDED is an *active* loan and is not in this set.
    static let terminalStatuses: Set<Int> = [2, 7, 8, 11]

    /// The states where a cash loan still has money outstanding, stated
    /// positively rather than as `!isTerminal` (handoff §15.2, §11.7):
    ///
    ///   1 PENDING · 4 AWAITING_BORROWER_RECEIPT · 6 FUNDED
    ///   9 DISPUTED · 10 EXPIRED_UNCONFIRMED
    ///
    /// Positive because the two sets are not complements in the only case that
    /// matters: a status this build has never seen belongs to neither, and
    /// counting it as an open obligation would put a number on the hero that
    /// nothing on the screen can explain. 9 and 10 are deliberately here —
    /// §11.7 is explicit that both are still unresolved, since the borrower can
    /// still confirm and the lender can still withdraw.
    static let openStatuses: Set<Int> = [1, 4, 6, 9, 10]

    static func isOpen(_ status: Int) -> Bool {
        openStatuses.contains(status)
    }

    static func isTerminal(_ status: Int) -> Bool {
        terminalStatuses.contains(status)
    }

    static func isTerminal(_ request: BorrowRequest) -> Bool {
        if let state = request.loanState { return state.isTerminal }
        return isTerminal(request.status)
    }
}

/// The one place the pair timeline turns a wire status code into a word.
///
/// Contract §1 is explicit: the payload's prose (`message`, and the
/// `status_label` the history rows carry beside every code) is English the
/// server may reword at will, so it is a diagnostic and never copy. Until now
/// the timeline printed `status_label` verbatim, which meant a ru or uz reader
/// met "Approval pending" in the app's most trust-critical screen — and the
/// borrow-request rows, whose payload carries no label at all, read "Unknown".
///
/// The numeric code is the fact. An unmapped code yields nil so the row simply
/// omits the status instead of showing a stale English word or a bare "6".
enum PairTimelineStatusCopy {
    /// The cash-loan `state` string, which is what the contract says to render
    /// (§11.8: "prefer `state` for copy; use `status` for logic"). It also
    /// carries `receipt_confirmation_expired`, a state with no numeric status at
    /// all — the deadline has passed but the 15-minute sweep has not run yet.
    static func cashLoanState(_ state: String?) -> String? {
        CashLoanState(rawValue: state ?? "")?.title
    }

    /// `borrow_requests.status` — wepay `BorrowRequestStatusEnum`. The fallback
    /// for a row whose `state` this build does not recognise. Note the gaps:
    /// there is no 3 and no 5 in the current enum.
    static func borrowRequest(_ status: Int?) -> String? {
        switch status {
        case 1: return "loan_state_requested".localized
        case 2: return "loan_state_declined".localized
        case 4: return "loan_state_awaiting_borrower_receipt".localized
        case 6: return "loan_state_active".localized
        case 7: return "loan_state_settled".localized
        case 8: return "loan_state_cancelled".localized
        case 9: return "loan_state_disputed".localized
        case 10: return "loan_state_expired_unconfirmed".localized
        case 11: return "loan_state_withdrawn_by_lender".localized
        default: return nil
        }
    }

    /// `borrow_requests.cash_handover_status` — wepay `CashHandoverStatusEnum`.
    /// Note the gaps: only 2, 3, 6, 7 and 8 exist. The old 1/4/5 belonged to the
    /// disbursement table, which the cash-loan migration dropped.
    static func cashHandover(_ status: Int?) -> String? {
        switch status {
        case 2: return "cash_status_handed_over".localized
        case 3: return "cash_status_receipt_confirmed".localized
        case 6: return "cash_status_disputed".localized
        case 7: return "cash_status_expired_unconfirmed".localized
        case 8: return "cash_status_withdrawn".localized
        default: return nil
        }
    }

    /// `obligation_consolidations.status` — wepay
    /// `ObligationConsolidationStatusEnum`.
    static func consolidation(_ status: Int?) -> String? {
        switch status {
        case 1: return "consolidation_status_pending".localized
        case 2: return "consolidation_status_accepted".localized
        case 3: return "consolidation_status_rejected".localized
        case 4: return "consolidation_status_cancelled".localized
        case 5: return "consolidation_status_expired".localized
        default: return nil
        }
    }

    /// Each history row type numbers its statuses in its own enum, so the type
    /// has to pick the mapping — a shared "status 4" means CLOSED on an
    /// expense, DISPUTED on a cash request and AWAITING_BORROWER_RECEIPT on a
    /// borrow request (handoff §15.2; note that list skips 3 and 5).
    static func historyItem(_ item: PairHistoryItem) -> String? {
        switch item.normalizedType {
        case "expense":
            return item.status.flatMap(ExpenseStatus.init(rawValue:))?.title
        case "debt":
            return item.status.flatMap(DebtStatus.init(rawValue:))?.title
        case "borrow_request":
            return borrowRequest(item.status)
        case "obligation_consolidation":
            return consolidation(item.status)
        case "cash_payment_request":
            // The embedded request decodes the code into the enum the pay flow
            // already speaks; the row-level `status` is the same number and
            // only answers when the embedded object is missing.
            let status = item.cashPaymentRequest?.status
                ?? item.status.flatMap(CashPaymentRequestStatus.init(rawValue:))
            return PayFlowComponentSupport.cashRequestStatusLabel(status)
        default:
            return nil
        }
    }
}

/// The lender's cash-handover clock — what the receipt window has to say.
///
/// A previous version of this block described the disbursement flow
/// (`APPROVED_AWAITING_DISBURSEMENT`, `FAILED_RETRYABLE`, a sweep into DISPUTED,
/// DISPUTED as terminal). None of it survives: §0.1 C1 deleted every disbursement
/// endpoint, and §11.7 says the opposite about the end states — "**A dispute is
/// not the end.** `DISPUTED` and `EXPIRED_UNCONFIRMED` are both still
/// 'unresolved': the borrower can *still* confirm receipt, and the lender can
/// *still* withdraw. Keep both buttons live in those states — and the server tells
/// you so via `available_actions`."
///
/// The deadline is no longer guessed. `cash_handover.receipt_confirmation_expires_at`
/// is on the wire and non-null (`BuildBorrowRequestDataAction.php:103`), computed
/// per record from `config/borrow_requests.php:6` — which now defaults to **72**
/// hours, not the 24 this file used to assume. Reading the server's own value
/// also means both devices show the same instant regardless of which one
/// declared the handover.
///
/// What happens at the deadline changed too. The sweep
/// (`ExpireStaleCashHandoversAction.php:63-69`) moves the record to
/// `EXPIRED_UNCONFIRMED`, **not** to disputed, and creates no obligation — but it
/// does not close anything: `ConfirmCashHandoverReceiptAction.php:151-157` still
/// accepts a late confirm and still writes the obligation, flagging it
/// `late_confirmation`. So the copy here must not tell anyone the loan is over,
/// and above all must not tell them to record the money again as a new debt.
enum PairBorrowHandoverClock {
    /// The exact wall-clock deadline for this record, as the server set it.
    static func deadline(for handover: CashHandover?) -> Date? {
        handover?.receiptDeadline
    }

    /// The borrower is the one who has to act, so they are addressed directly;
    /// the lender is told who they are waiting on.
    static func deadlineText(for handover: CashHandover?, isBorrower: Bool) -> String? {
        guard let deadline = deadline(for: handover) else { return nil }
        let key = isBorrower ? "loan_receipt_deadline_you" : "loan_receipt_deadline"
        return String(format: key.localized, AppDateFormat.receipt(deadline))
    }

    /// After the window closes. Both actions stay live, and the one thing the
    /// reader must not do is create a second record for the same cash.
    static func expiredText(isBorrower: Bool) -> String {
        let key = isBorrower
            ? "loan_receipt_expired_still_confirmable_you"
            : "loan_receipt_expired_still_confirmable"
        return key.localized
    }

    /// A dispute is the two sides disagreeing, not the end of the loan.
    static var disputedText: String {
        "loan_disputed_still_resolvable".localized
    }
}

/// The pair thread's authored text, re-decided at RENDER so a block takes effect
/// on the frame it is tapped.
///
/// Masking normally happens exactly once, inside the `Decodable` initialisers —
/// `Models/Moderation.swift:300-310` argues that case at length, and it is the
/// right one: roughly a hundred render sites versus one edit per model. But the
/// design has a hole, and the hole is on the one screen that carries the Block
/// verb. A row decoded BEFORE the tap keeps the words it was decoded with, so
/// long-pressing the bubble with the slur and confirming Block left the slur on
/// screen. Apple's wording for this precaution is that blocking "should remove
/// it from the user's feed instantly", which decode-time masking cannot do by
/// construction.
///
/// This screen therefore runs BOTH mechanisms, and needs both:
///
///  • the sweep — `PairChatView.handleModerationChange` re-fetches the thread on
///    every change to `ModerationStore.blockedUserIds`. A fresh decode covers
///    what this enum does not reach: the counterparty's name, the consolidation
///    card, the legacy interactive bubbles, and the un-block direction (nothing
///    at render can restore text a decoder already replaced with a placeholder).
///  • the guarantee — this enum. The sweep alone is not enough twice over.
///    `PairDetailViewModel.refreshedHistoryItems(page:preserving:)` (:454-469)
///    deliberately carries over every already-loaded row older than the
///    refreshed page, and those are the same decoded values — so a reader three
///    pages up would refetch and still be reading the slur. And the refetch can
///    simply fail; `ModerationStore.block` unions the id into the set before it
///    awaits anything, so on a timeout the row must stay hidden rather than come
///    back.
///
/// Every rule below re-runs the SAME author derivation its decoder used, cited
/// per case, so the two can only drift if someone edits one of them alone.
/// Nothing here reads or rewrites an amount, a currency, a date, a status, a
/// balance or an id: a block hides words, never money.
///
/// These read `BlockedContentMasking.Registry` — the lock-guarded mirror — while
/// the cards subscribe to `ModerationStore.blockedUserIds`, the `@Published`
/// original. That is one set behind two doors, and the order they are written in
/// is what keeps them from being seen apart: `applyBlockedIds` mirrors into the
/// registry BEFORE it publishes, so by the time a subscriber's rebuild runs, the
/// value these rules will read has already moved.
enum PairTimelineBlockedText {
    /// The row's title as it must render now.
    ///
    /// `Models/Pair.swift` masked it against `creator_id ?? requester_id` with
    /// the row's own `content_hidden` as the second signal (handoff §13.8);
    /// both are asked again here. Idempotent — a title the decoder already
    /// replaced is a placeholder no rule matches, so it survives unchanged.
    ///
    /// `masked_fields` answers for THIS key, so consolidation rows are trusted
    /// like every other type. They used to ask without the row flag at all: the
    /// server ORs the requester's and the reviewer's authorship into one
    /// `content_hidden`, so trusting it here hid the requester's own title from
    /// them whenever any block existed in the pair. That exception survives only
    /// as the fallback for a server that states no `masked_fields`.
    ///
    /// An EMPTY title stays empty, for the reason the decoder gives: the card
    /// draws a type-based headline for a titleless cash row, and a redaction
    /// notice in that slot would claim words were hidden that were never typed.
    static func title(of item: PairHistoryItem) -> String {
        guard !item.title.isEmpty else { return item.title }
        return BlockedContentMasking.maskAuthored(
            item.title,
            authorId: item.authorId,
            serverFlagged: BlockedContentMasking.isFieldMasked(
                "title",
                maskedFields: item.maskedFields,
                serverFlagged: item.normalizedType == "obligation_consolidation"
                    ? false
                    : item.contentHidden
            )
        ) ?? item.title
    }

    /// Whether a cash handover's `failure_reason` must be withheld from this
    /// reader.
    ///
    /// `failure_reason` is the app's only free text with neither server-side
    /// profanity screening nor server-side block masking (handoff §13.8.1, leak
    /// (b)), so it is the field most likely to be carrying the sentence a
    /// reviewer blocks over — and it is rendered right here in the thread.
    ///
    /// Author, by the rule `Models/PayExecutionModels.swift:465-486` decodes it
    /// with: a dispute writes the RECEIVER's sentence
    /// (`DisputeCashPaymentRequestAction.php:48`), a cancel the PAYER's
    /// (`CancelCashPaymentRequestAction.php:48`). On a confirm the string is not
    /// a person's text at all but the server's own shortfall statement
    /// (`ConfirmCashPaymentRequestAction.php:106-109`) — a money fact, so it is
    /// attributed to nobody and never suppressed. When the status is unreadable
    /// the two parties cannot be told apart and free text here can only have come
    /// from one of them, so either one being blocked is enough.
    static func failureReasonAuthorId(of request: CashPaymentRequest) -> Int? {
        switch request.status {
        case .some(.disputed):
            return request.receiverId
        case .some(.cancelled):
            return request.payerId
        case .some(.confirmed), .some(.expired), .some(.pending):
            return nil
        case .none:
            return BlockedContentMasking.isAuthorBlocked(request.payerId)
                ? request.payerId
                : request.receiverId
        }
    }

    /// The author of a borrow request's `title` and `note`, by the rule
    /// `Models/Obligation.swift:1405-1425` decodes them with: `creator_id` when
    /// the payload states it — the live serializer always does — and otherwise
    /// the party the kind names, since a `borrow_request` is written by the
    /// borrower asking for money and a `cash_loan_record` by the lender recording
    /// cash already handed over (`BorrowRequestInitiationTypeEnum::apiValue`).
    ///
    /// This matters on the pinned card as much as on the ledger rows: a live loan
    /// sits at the newest end of the thread, which is exactly where the reader is
    /// standing when they block.
    static func borrowTextAuthorId(of request: BorrowRequest) -> Int? {
        request.creatorId
            ?? (request.loanKind == .cashLoanRecord ? request.lenderId : request.borrowerId)
    }
}

/// Who a timeline row came from, relative to the reader.
///
/// Every ledger row the pair history builds does name its author — expense
/// rows at `GetPairHistoryAction.php:126`, debt rows at `:161`, borrow rows
/// through `BuildBorrowRequestDataAction`, cash rows through `payer_id` — the
/// client simply never decoded `creator_id`, so all of them fell through to
/// `.shared` and the whole timeline read as authorless. Consolidation rows
/// really do have no `creator_id` (they carry `requester_id`/`reviewer_id`
/// instead, `:216-217`) and stay a shared record rather than be guessed at.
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
    /// The third argument is the dispute reason — empty for every other action,
    /// and empty for a dispute the receiver chose not to explain.
    let onCashRequestAction: (CashPaymentRequestUserAction, CashPaymentRequest, String) -> Void
    let onOpen: () -> Void
    /// What paying this one row would open, or nil when the row is not something
    /// this reader can pay right now. The host resolves it from `/me/balances`,
    /// so a settled, rejected, draft or creditor-side row never offers the verb.
    var payRequest: MoneyChatTargetedPayRequest? = nil
    var payTitle: String? = nil
    /// §3 Duplicate — non-nil only on debt rows; see `onDuplicateHistoryItem`.
    var onDuplicate: (() -> Void)? = nil
    /// The sharer's own name, so a shared receipt names two real people instead
    /// of leaking the thread's "you" sentinel into proof.
    var currentUserName: String? = nil
    /// The borrow request whose signed statements this row can open, when the
    /// server says evidence exists for it. Only ever set on `borrow_request`
    /// rows, which is also the only kind `canOpenDetail` is false for
    /// (`Pair.swift:339-343`) — so the link below is never nested inside the
    /// card's own tap target.
    var agreementEvidenceRequestId: Int? = nil
    /// The viewer's blocked set, OBSERVED rather than read once.
    ///
    /// `blockableAuthorId` used to call `ModerationStore.shared.isBlocked` from a
    /// plain computed property, which reads the right value but declares no
    /// dependency — so SwiftUI had no reason to rebuild this row when the set
    /// changed, and the card that had just offered Block went on offering it for
    /// the same person, above the same text. The property wrapper is the whole
    /// of the subscription; `PairUserInfoView:24` takes it for the same reason.
    @ObservedObject private var moderation = ModerationStore.shared
    @Environment(\.moneyChatInlinePay) private var inlinePay
    @Environment(\.colorScheme) private var colorScheme
    @State private var isShowingAgreementEvidence = false
    @State private var reportTarget: ReportContentTarget?
    @State private var blockCandidateId: Int?
    @State private var blockErrorMessage: String?
    @State private var pendingCashAction: CashPaymentRequestUserAction?
    /// The cash action this row put in flight, so the pill that was tapped is
    /// the one that spins. `isUpdatingCashRequest` is the chat-wide flag and
    /// cannot say which button caused it.
    @State private var performingCashAction: CashPaymentRequestUserAction?
    // The initials scale with the byline they sit beside; a frozen circle
    // clips two characters at the first Dynamic Type step.
    @ScaledMetric(relativeTo: .body) private var avatarDiameter: CGFloat = 28

    /// What a long-press on this timeline row would flag.
    ///
    /// Nil for the two history types with no `ReportableTypeEnum` case —
    /// consolidations and cash-payment requests — so those rows carry no Report
    /// verb rather than offering one that only earns a 422.
    private var reportTargetForItem: ReportContentTarget? {
        guard let reportableType = ReportableType(pairHistoryType: item.type) else { return nil }
        return ReportContentTarget(
            reportableType: reportableType,
            reportableId: item.id,
            context: .pair,
            // The masked headline, not the raw one. Report survives a block —
            // the two verbs are independent, and reporting somebody you have
            // just blocked is ordinary — so the sheet would otherwise reprint
            // the hidden sentence back at the reader. The report itself is
            // addressed by `reportable_id`, so nothing the moderator needs is
            // lost.
            subject: maskedTitle.isEmpty ? nil : maskedTitle
        )
    }

    /// The author of this row, when that is somebody other than the reader and
    /// they are not blocked already.
    ///
    /// Read through the observed store, not through `ModerationStore.shared`, so
    /// the verb disappears on the frame the block lands instead of surviving
    /// until the next fetch.
    private var blockableAuthorId: Int? {
        guard let authorId = item.authorId, authorId != currentUserId else { return nil }
        guard !moderation.isBlocked(authorId) else { return nil }
        return authorId
    }

    /// This row's `title`, re-masked on every render — see `PairTimelineBlockedText`.
    /// Empty stays empty; `headlineTitle` supplies the type-based fallback.
    private var maskedTitle: String {
        PairTimelineBlockedText.title(of: item)
    }

    /// What the card actually prints as its headline. The single place the
    /// empty-title fallback is resolved, so the visible text, the shared
    /// receipt, the report subject and the VoiceOver sentence cannot disagree
    /// about what this row is called.
    private var headlineTitle: String {
        maskedTitle.isEmpty ? fallbackTitle : maskedTitle
    }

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
                        content
                    }
                    .buttonStyle(.plain)
                } else {
                    content
                }
            }
            // The grouping used to live inside the `Button` label, so it reached
            // only the three openable types. Cash-handover and borrow rows fell
            // to the raw branch and read as six or seven separate stops — on the
            // rows that carry Confirm/Dispute and Accept/Reject. The facts are
            // combined inside `content` for both branches now; this container
            // keeps the action capsules beside them individually focusable.
            .accessibilityElement(children: .contain)
            .frame(maxWidth: cardMaxWidth, alignment: .leading)
            // The non-blocking shortcuts that had nowhere to live: pay this one
            // obligation, open the detail, copy the sum, share the receipt. The
            // system lifts the card as preview.
            //
            // Pay and Share are here because in a healthy pair they existed
            // nowhere else: the interactive bubble that carries them renders
            // only in the fallback branch below, which runs when
            // `/pairs/{id}/history` fails. So the settle verb and the
            // proof-grade receipt were reachable only while the server was
            // broken. The capsule Pay button the bubble also has is deliberately
            // NOT copied here — the cash rows already own the card's button
            // slot, and a second competing settle CTA is a design change, not a
            // bug fix.
            // Report and Block belong on THIS card, not only on the interactive
            // bubble: as the comment above says, that bubble renders only in the
            // fallback branch, so wiring them there alone would leave the 1:1
            // pair thread — the screen an App Review tester opens first — with no
            // flag and no block at all.
            .appMoneyContextMenu(
                onPay: inlinePayAction,
                payTitle: payTitle,
                onDetails: item.canOpenDetail ? onOpen : nil,
                onDuplicate: onDuplicate,
                copyAmount: copyableAmount,
                shareText: shareReceiptText,
                onReport: reportTargetForItem.map { target in { reportTarget = target } },
                onBlock: blockableAuthorId.map { authorId in { blockCandidateId = authorId } }
            )
        }
        .frame(maxWidth: .infinity, alignment: sender.isOutgoing ? .trailing : .leading)
        .sheet(item: $reportTarget) { target in
            ReportContentSheet(target: target)
        }
        .confirmationDialog(
            blockCandidateId.map { _ in
                String(
                    format: "block_user_confirm_title".localized,
                    counterpartyName ?? "user_default_name".localized
                )
            } ?? "",
            isPresented: Binding(
                get: { blockCandidateId != nil },
                set: { if !$0 { blockCandidateId = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let blockCandidateId {
                Button("block_user_action".localized, role: .destructive) {
                    self.blockCandidateId = nil
                    Task {
                        // The outcome is read, not discarded. `block` rolls the
                        // optimistic id back out on failure, so swallowing the
                        // result would un-hide the content with nothing on
                        // screen to say the block never happened.
                        if case .failed(let message) = await ModerationStore.shared.block(userId: blockCandidateId) {
                            blockErrorMessage = message
                        }
                    }
                }
            }
            Button("cancel".localized, role: .cancel) { blockCandidateId = nil }
        } message: {
            // The four facts the server states in the block response, said before
            // the tap rather than after it. The last one is the one a debt ledger
            // has to make explicitly: the money does not move.
            Text(BlockedUserEffectsCopy.message(for: nil))
        }
        .alert(
            "block_user_failed_title".localized,
            isPresented: Binding(
                get: { blockErrorMessage != nil },
                set: { if !$0 { blockErrorMessage = nil } }
            )
        ) {
            Button("button_ok".localized, role: .cancel) { blockErrorMessage = nil }
        } message: {
            Text(blockErrorMessage ?? "")
        }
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
            Text(cashConfirmationMessageText)
        }
        // Dispute is terminal and has no appeal, so it is the one action that
        // asks the receiver for their own words before it fires.
        .cashDisputeReasonAlert(
            isPresented: cashDisputePresented,
            message: cashConfirmationMessageText
        ) { reason in
            performConfirmedCashDispute(reason: reason)
        }
        // The request is over — succeeded, failed, or the row was replaced by a
        // refresh — so the spinner stops with it.
        .onChange(of: isUpdatingCashRequest) { isUpdating in
            if !isUpdating { performingCashAction = nil }
        }
        // Deliberately not behind `performAfterIdentityVerification`: the
        // agreements route is gated by `identity.session`, not `identity.verified`
        // — see `CashLoanEvidenceView`.
        .sheet(isPresented: $isShowingAgreementEvidence) {
            if let agreementEvidenceRequestId {
                CashLoanEvidenceView(borrowRequestId: agreementEvidenceRequestId)
            }
        }
    }

    private var content: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        // The card is already narrowed to bubble width, so at an accessibility
        // size a money column beside the facts leaves the title a few characters
        // and it breaks mid-word — on the row that carries Confirm/Dispute, where
        // the reader most needs to know what they are confirming. Stacked, the sum
        // sits under the facts at full width and the column stops competing.
        return AppAdaptiveMoneyRow(spacing: AppSpacing.small) {
            HStack(alignment: .top, spacing: AppSpacing.small) {
                // The tile carries the type on its own, so the row can drop the
                // uppercase caption and let the title lead — but it can only do that
                // if it reads as a container. The pale disc it replaced sat at about
                // 1.04:1 against the card it lived on, while Home, Activity and the
                // balance list all draw this same "obligation type" affordance as a
                // filled squircle. Sized off the avatar metric beside it because a
                // frozen 28pt box under a scaling symbol clips the glyph at the
                // first accessibility text size — and the glyph is the only thing
                // that distinguishes an expense from a debt in a monochrome palette.
                Image(systemName: iconName)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppColors.onPrimary)
                    .frame(width: avatarDiameter, height: avatarDiameter)
                    .background(
                        AppColors.primary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )
                    .pairSettleBounce(item.status)
                    // The type word opens the row's combined announcement instead,
                    // so the tile is not a second stop repeating it.
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    // The facts of the row are one announcement — type, title,
                    // direction, status, lateness, amount and byline are facets of
                    // the same thing, not seven stops in the rotor. Spelled out
                    // rather than left to `.combine` so the trailing money column
                    // and the byline below the buttons are folded in at the right
                    // place, and so the cash capsules stay outside it as their own
                    // focusable controls.
                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        Text(headlineTitle)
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

                        // How late the row is, then the date it was due — the same
                        // pair the balance list draws, through the same component,
                        // so a bucket never reads two ways on two screens. This is
                        // the thread where people actually chase money and it said
                        // nothing at all about lateness. See `overduePresentation`
                        // for why a settled row is silent here.
                        if let overduePresentation {
                            ObligationOverdueBanner(presentation: overduePresentation)
                        }

                        if let dueDateLabel {
                            Text(dueDateLabel)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // The user was forced to type an amount to create this row, and
                        // the row came back with none: say where the number went rather
                        // than leaving the money column blank. See
                        // `showsPendingAmountPlaceholder`.
                        if showsPendingAmountPlaceholder {
                            Text("pair_amount_pending_acceptance".localized)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // Legal-evidence mode is a deployment decision, not a user
                        // choice: with `obligations.legalization.pair_required` on, the
                        // pair create endpoints force `legalization_requested` to true
                        // whatever the client sends (CreatePairDebtController.php:90,
                        // CreatePairExpenseController.php:81), and the creator — who in
                        // the default THEY_OWE_ME direction never sees an acceptance
                        // screen — was told nothing at all. Nothing else can tell them:
                        // the flag lives in server config only (config/obligations.php
                        // :23-26) and is absent from /me and /enums, so the flag on the
                        // row the server wrote back is the client's only evidence.
                        // It stays a statement and never becomes a control, because the
                        // same flag validates the request field as
                        // `['sometimes','accepted']` — posting `false` earns a 422.
                        if item.legalizationRequested == true {
                            Label("pair_legalization_notice".localized, systemImage: "checkmark.seal")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(palette.textSecondary)
                        }

                        // Why a handover ended the way it did, in the disputing
                        // receiver's own words. Without it a terminal cash row in
                        // this thread says only that it did not settle.
                        if let cashFailureReasonText {
                            Text(cashFailureReasonText)
                                .font(.caption2)
                                .foregroundStyle(palette.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(rowAccessibilityLabel)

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

                    if agreementEvidenceRequestId != nil {
                        CashLoanEvidenceLink { isShowingAgreementEvidence = true }
                            .padding(.top, AppSpacing.xSmall)
                    }

                    // Byline last, the way a chat message is read: who, then when.
                    // It closes the combined announcement above rather than trailing
                    // the action capsules as a stray fragment.
                    if let bylineText {
                        Text(bylineText)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                            .accessibilityHidden(true)
                    }
                }
            }
        } trailing: { _ in
            // `displayAmount`, not `amount`: a consolidation row prices
            // itself in `target_amount*` and sends no `amount` at all, so
            // the row that replaces every other debt in the thread used to
            // show no money whatsoever.
            if let amount = item.displayAmount {
                // An attributed card is bubble-width, so the sum yields a
                // little rather than starving the title column. The digits
                // roll when a refresh changes the balance.
                Text(amountSignPrefix + MoneyCodec.currencyString(fromMinorUnits: amount, code: item.displayCurrencyCode ?? "UZS"))
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .numericMoney(amount)
                    // Folded into the row's combined announcement, where it
                    // sits next to the person it concerns instead of being
                    // read as a naked number with no owner.
                    .accessibilityHidden(true)
            } else if showsPendingAmountPlaceholder {
                // An em-dash, never a synthesized 0: the amount is unknown
                // to this row, not zero. The words are in the caption above,
                // so the dash itself stays out of the combined announcement.
                Text("—")
                    .font(.system(.footnote, design: .rounded, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .accessibilityHidden(true)
            }
        } accessory: {
            if item.canOpenDetail {
                // Pure affordance: the surrounding Button already tells
                // VoiceOver the row opens.
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(AppSpacing.cardInset)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }

    @ViewBuilder
    private func cashActionButtons(expand: Bool) -> some View {
        ForEach(cashActions) { action in
            // A disabled pill that renders exactly like an enabled one turns a
            // blocked tap into a bug report: the user confirms a sum of cash,
            // nothing visibly changes, and they tap again. The pressed pill
            // spins and the pills it blocks dim, the same treatment the Activity
            // inbox already gives this pair.
            let isPerforming = performingCashAction == action
            Button {
                pendingCashAction = action
            } label: {
                HStack(spacing: AppSpacing.xSmall) {
                    if isPerforming {
                        ProgressView()
                            .controlSize(.small)
                            .tint(action == .confirm ? AppColors.onPrimary : AppColors.textPrimary)
                    }

                    Text(action.title)
                        .font(.subheadline.bold())
                        .foregroundStyle(action == .confirm ? AppColors.onPrimary : AppColors.textPrimary)
                }
                    // Geometry before the width frame, not after: padding applied
                    // outside `maxWidth: .infinity` grew the capsule wider than the
                    // card it sits in.
                    .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
                    .frame(maxWidth: expand ? .infinity : nil)
                    .background(action == .confirm ? AppColors.primary : AppColors.secondaryBackground)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isUpdatingCashRequest)
            .opacity(isUpdatingCashRequest && !isPerforming ? 0.4 : 1)
            .animation(AppMotion.standard, value: isUpdatingCashRequest)
        }
    }

    /// A borrow request is the borrower's ask and a cash request is opened by
    /// the payer, so those rows are attributed through their own participants.
    /// Everything else falls back to `creator_id`, which expense and debt rows
    /// have carried all along. Consolidation rows have no creator on the wire
    /// and stay full-width shared records instead of guessing.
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

        if let creatorId = item.creatorId {
            // A pair has exactly two members, so "not me" is the partner and
            // the thread title is their name — no directory lookup needed.
            return creatorId == currentUserId ? .you : .partner(counterpartyDisplayName)
        }

        return .shared
    }

    private var counterpartyDisplayName: String {
        MoneyChatFormatSupport.cleanedName(counterpartyName) ?? "user_default_name".localized
    }

    /// The moment of the row's latest event, with no name attached to it.
    ///
    /// It used to read "Aziza • Today 14:32", joining the row's CREATOR to
    /// `event_at` — which `GetPairHistoryAction.php` defines as
    /// `updated_at ?? created_at`. Pay part of a debt Aziza recorded in April
    /// and the row claimed Aziza did something today; the thing that happened
    /// today was your payment. Creator and last-touch are two different facts
    /// and must not be glued into one sentence. `created_at` is on the wire for
    /// expense, debt and consolidation rows but is not decoded, and swapping the
    /// stamp alone would be worse: `event_at` is also the ordering and
    /// pagination key (`PairHistoryItem.stableId`), so a row created in April
    /// and touched today would sit at the newest end of the thread dated April.
    /// Authorship stays where it is already unambiguous — the card is pinned to
    /// its author's edge and the partner's avatar sits beside it.
    private var bylineText: String? {
        eventLabel
    }

    /// Attributed cards are pinned to their author's edge, so they have to stop
    /// short of the opposite one; a shared record still spans the column.
    private var cardMaxWidth: CGFloat {
        switch sender {
        case .shared:
            return .infinity
        case .you, .partner:
            return MoneyChatBubbleSupport.bubbleMaxWidth(
                screenWidth: AppLayoutMetrics.windowWidth
            )
        }
    }

    /// Who owes whom on this row, from the reader's side.
    ///
    /// Debt rows are the case that mattered and had nothing: the history action
    /// states the answer twice — `direction`, already computed for the asking
    /// user (`GetPairHistoryAction.php:165`), and the absolute
    /// `creditor_id`/`debtor_id` pair (`:162`, `:164`) — and the client decoded
    /// neither, so the single most important fact in a debt chat was missing
    /// from every debt card. `direction` leads because it is viewer-relative by
    /// construction; the ids answer when it is absent (consolidation rows,
    /// `:218-219`, carry ids only).
    private enum PairHistoryDirection: Equatable {
        case youOwe
        case owedToYou
    }

    private var viewerDirection: PairHistoryDirection? {
        guard let currentUserId else { return nil }

        // Mirrors `DebtDirectionEnum` (wepay app/Domain/Debts/Enums):
        // THEY_OWE_ME = the reader is the creditor, I_OWE_THEM = the debtor.
        switch item.direction {
        case "they_owe_me":
            return .owedToYou
        case "i_owe_them":
            return .youOwe
        default:
            break
        }

        if let debtorId = item.debtorId, debtorId == currentUserId {
            return .youOwe
        }
        if let creditorId = item.creditorId, creditorId == currentUserId {
            return .owedToYou
        }
        return nil
    }

    // Direction relative to the current user, for the item types whose payload
    // carries participants. Expense history entries omit that data today.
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
            return nil
        }

        guard let viewerDirection else { return nil }

        // A consolidation replaces several debts with one combined obligation,
        // so it gets the wording written for that; a debt names the person who
        // is on the other side of it.
        if item.normalizedType == "obligation_consolidation" {
            return viewerDirection == .youOwe
                ? "consolidation_direction_you_owe".localized
                : "consolidation_direction_owed_to_you".localized
        }

        // A REPAY_EXACT debt runs in BOTH directions across its life: participants
        // pay the recipient (the collect phase, which is all `direction` describes),
        // and then the recipient must return the exact amounts —
        // `DebtDirectionEnum`'s own docblock says so, and
        // `AllocateObligationPaymentCoreAction` creates the reverse claim once the
        // collect leg settles. A flat "X owes you" is therefore true for half the
        // debt's life and backwards for the other half.
        //
        // This row used to answer that by saying NOTHING on those debts. But
        // REPAY_EXACT is the default mode and the picker that changes it is hidden,
        // so "those debts" is very nearly all of them: the single most important
        // fact in a debt chat was blank on the app's primary surface. Naming both
        // legs and their order is true for the whole life of the debt, which is
        // what silence was trying and failing to be.
        if item.mode == .repayExact {
            let key = viewerDirection == .youOwe
                ? "pair_direction_repay_exact_you_pay_first"
                : "pair_direction_repay_exact_they_pay_first"
            return String(format: key.localized, counterpartyDisplayName)
        }

        let key = viewerDirection == .youOwe
            ? "pair_direction_you_repay_person"
            : "pair_direction_person_repays_you"
        return String(format: key.localized, counterpartyDisplayName)
    }

    /// A pair debt carries no money until the counterparty accepts it:
    /// `CreateDebtCoreAction.php:66` writes `finalized_amount => null` and
    /// `GetPairHistoryAction.php:157` forwards that null, so `displayAmount` is
    /// nil for DRAFT, APPROVAL_PENDING and PARTIALLY_ACCEPTED alike. The trailing
    /// money column simply rendered nothing there — on the very row the create
    /// sheet refused to submit until an amount was typed, which reads as a broken
    /// card rather than a pending one.
    ///
    /// Keyed off the missing amount rather than off `status == DRAFT`, because
    /// all three of those statuses arrive amount-less and a status list here
    /// would drift from the server's. Only debt rows qualify: every other type
    /// that legitimately has no amount (a type this build does not know) has
    /// nothing to promise the reader.
    private var showsPendingAmountPlaceholder: Bool {
        guard item.normalizedType == "debt", item.displayAmount == nil else { return false }
        // `finalized_amount` stays null on a rejected or cancelled debt too, so
        // keying off the missing amount alone would promise a number that is never
        // coming — directly under a status word that says the opposite. Only the
        // statuses from which acceptance is still reachable get the placeholder.
        guard let status = item.status.flatMap(DebtStatus.init(rawValue:)) else { return false }
        return [.draft, .active, .partiallyAccepted, .approvalPending].contains(status)
    }

    /// The long-press Pay verb, or nil when either the thread published no way
    /// to raise PayFlow or this row is not payable.
    private var inlinePayAction: (() -> Void)? {
        guard let inlinePay, let payRequest, payTitle != nil else { return nil }
        return { inlinePay(payRequest) }
    }

    /// This row expressed as the shared presentation type, purely so Share can
    /// reuse `MoneyChatFormatSupport.shareReceipt` instead of growing a second
    /// receipt grammar here. Only the fields the receipt reads are meaningful;
    /// the rest describe a card this value never draws.
    ///
    /// Nil without an amount: a receipt whose sum is an em-dash is not evidence
    /// of anything.
    private var receiptPresentation: MoneyChatItemPresentation? {
        guard let amount = item.displayAmount else { return nil }

        // The other party, so a row this reader authored still names both sides.
        // A partner-authored row repeats the name in `sender`, and the receipt
        // de-duplicates. `item.id` is only a local identity for a value that is
        // never rendered as a list.
        let counterpartyTag = MoneyChatFormatSupport.cleanedName(counterpartyName).map {
            [MoneyChatParticipantTag(id: item.id, name: $0, isCurrentUser: false)]
        }

        return MoneyChatItemPresentation(
            id: item.logicalId,
            type: typeTitle,
            // The masked headline: Share writes this string into a message the
            // reader sends to somebody else, and a receipt is the last place a
            // blocked person's words should escape to.
            title: headlineTitle,
            amount: MoneyCodec.currencyString(
                fromMinorUnits: amount,
                code: item.displayCurrencyCode ?? "UZS"
            ),
            status: statusText,
            canFinalize: false,
            finalizeTitle: nil,
            finalizedStatusText: nil,
            canPay: false,
            payTitle: nil,
            detail: nil,
            meta: nil,
            authorId: item.authorId,
            sender: sender.name,
            senderLabel: nil,
            avatarText: nil,
            participantTags: counterpartyTag ?? [],
            timestamp: eventLabel,
            isOutgoing: sender.isOutgoing,
            badge: nil,
            cardType: nil,
            cardStatus: nil,
            // `event_at` is the only instant this projection carries; on a
            // settled row it IS the settle moment, which is what a receipt is
            // evidence of. `created_at` is on the wire but not decoded here.
            createdAtDate: MoneyChatFormatSupport.parseDate(item.eventAt)
        )
    }

    private var shareReceiptText: String? {
        guard let receiptPresentation else { return nil }
        return MoneyChatFormatSupport.shareReceipt(
            for: receiptPresentation,
            currentUserName: currentUserName
        )
    }

    /// The signed, currency-formatted sum for the copy-amount shortcut; nil on
    /// the type-less rows that carry no amount.
    private var copyableAmount: String? {
        guard let amount = item.displayAmount else { return nil }
        return amountSignPrefix + MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: item.displayCurrencyCode ?? "UZS"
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
            // A row type this build does not know used to be title-cased into
            // pseudo-English ("Obligation Consolidation Item #4821") and shown
            // to a Uzbek reader between properly translated rows. `.capitalized`
            // is locale-unaware and a wire token is English by construction, so
            // there is nothing here a translator ever saw. Fall back to the
            // generic, already-translated word instead, the same restraint
            // DebtDetailSupport applies to unknown overdue buckets.
            return "activity_title".localized
        }
    }

    /// The headline for a row the server sent no `title` for.
    ///
    /// Cash handovers are the only type that reaches this in normal operation —
    /// `CashPaymentRequestFormatter::format` emits no `title` at all — and they
    /// are also the app's trust-critical row, the one carrying Confirm/Dispute.
    /// Headlining it with the row's primary key ("Naqd toʻlov #4821") reads as
    /// unfinished software at exactly the moment the user is asked to swear that
    /// money changed hands, and two handovers to the same person were then
    /// distinguishable only by a number that means nothing to them. Name the
    /// counterparty instead, the way Activity's equivalent row already does
    /// (`ActivityPendingCashRow.headlineText`). `#id` stays only on the
    /// unknown-type branch, where there is genuinely nothing else to say.
    private var fallbackTitle: String {
        if item.normalizedType == "cash_payment_request" {
            return cashHandoverTitle
        }
        return "\(typeTitle) #\(item.id)"
    }

    /// "Cash from Aziza" / "Cash to Aziza" — the type word stays inside the
    /// sentence, so the caption below never has to repeat it. Falls back to the
    /// bare type when the payload does not say which side the reader is on.
    private var cashHandoverTitle: String {
        guard let cash = item.cashPaymentRequest, let currentUserId else {
            return typeTitle
        }
        if cash.receiverId == currentUserId {
            return String(format: "activity_cash_from_named".localized, counterpartyDisplayName)
        }
        if cash.payerId == currentUserId {
            return String(format: "activity_cash_to_named".localized, counterpartyDisplayName)
        }
        return typeTitle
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

    /// Whether this row is still an open obligation, for the two types that
    /// carry a due date.
    ///
    /// Deliberately the same vocabulary `PairChatView.isOpenHistoryItem` uses
    /// for the hero's open-item count — draft|finalized for an expense,
    /// draft|active for a debt — so the row cannot claim to be late while the
    /// count beside it says the thread is settled. Widening one means widening
    /// the other.
    private var isOpenLedgerRow: Bool {
        switch item.normalizedType {
        case "expense":
            guard let status = item.status.flatMap(ExpenseStatus.init(rawValue:)) else { return false }
            return status == .draft || status == .finalized
        case "debt":
            guard let status = item.status.flatMap(DebtStatus.init(rawValue:)) else { return false }
            return status == .draft || status == .active
        default:
            return false
        }
    }

    /// Lateness worth stating, or nil.
    ///
    /// Two narrowings, both borrowed from `BalanceListRowSupport`, which renders
    /// this same bucket on the same obligations:
    ///
    /// - A settled or terminal row says nothing. `OverdueBucket` only emits the
    ///   self-suppressing `settled` bucket when it is told the row is settled,
    ///   and the pair history hands it the date alone — so without this guard a
    ///   paid-off expense would start wearing an overdue chip.
    /// - Informational buckets ("Not overdue", "No due date") are dropped: they
    ///   would stamp wallpaper on every row and bury the one item that is three
    ///   months late. The due-date line below already says what an on-time row
    ///   has to say.
    private var overduePresentation: ObligationOverduePresentation? {
        guard isOpenLedgerRow else { return nil }
        guard let presentation = ObligationOverduePresentation.make(from: item.overdue),
              presentation.severity != .informational else { return nil }
        return presentation
    }

    /// The agreed date, formatted exactly as the debt detail and balance-list
    /// rows format it. An unparseable string is dropped rather than shown raw.
    private var dueDateLabel: String? {
        guard isOpenLedgerRow else { return nil }
        guard let date = DateParser.parse(item.dueDate ?? item.overdue?.dueDate) else { return nil }
        return String(format: "due_date_value".localized, AppDateFormat.date(date))
    }

    /// The whole row as one sentence, in reading order.
    ///
    /// Assembled by hand instead of by `.combine` so the trailing money column
    /// and the byline — which sit outside the descriptive column in the layout —
    /// land beside the facts they belong to, and so the Confirm/Dispute capsules
    /// stay out of it and remain their own controls.
    private var rowAccessibilityLabel: String {
        var parts: [String] = [
            typeTitle,
            headlineTitle
        ]

        // Who recorded the row. Sighted readers get this from the card's edge
        // and the partner's avatar, both of which are decorative for VoiceOver,
        // so it is spoken here — next to the title rather than beside the
        // timestamp, which describes the latest event and not this person's act.
        if let senderName = sender.name { parts.append(senderName) }
        if let directionText { parts.append(directionText) }
        if let statusText { parts.append(statusText) }
        if let overduePresentation { parts.append(overduePresentation.accessibilityText) }
        if let dueDateLabel { parts.append(dueDateLabel) }

        if let copyableAmount {
            parts.append(copyableAmount)
        } else if showsPendingAmountPlaceholder {
            // The em-dash in the money column is not speakable; the sentence it
            // stands for is.
            parts.append("pair_amount_pending_acceptance".localized)
        }

        if item.legalizationRequested == true {
            parts.append("pair_legalization_notice".localized)
        }
        if let cashFailureReasonText { parts.append(cashFailureReasonText) }
        if let bylineText { parts.append(bylineText) }

        return parts.joined(separator: ", ")
    }

    /// The disputing receiver's own sentence, when this row is a cash handover
    /// that carries one.
    ///
    /// Re-masked at render like the title, and for a sharper reason: this is the
    /// app's only free-text field the server neither screens for profanity nor
    /// masks for blocks (handoff §13.8.1, leak (b) — `GetPairHistoryAction`'s
    /// `AUTHORED_TEXT` map at `:44-58` has no `cash_payment_request` entry at
    /// all), so the local set is its entire defence and a stale decode is a
    /// blocked person's sentence still on screen.
    ///
    /// The placeholder is substituted INTO `pay_cash_failure_reason` rather than
    /// replacing the whole line, so the row still says a reason was given and
    /// only the words are gone.
    private var cashFailureReasonText: String? {
        guard let request = item.cashPaymentRequest,
              let text = PayFlowComponentSupport.cashRequestFailureReasonText(request) else {
            return nil
        }
        guard BlockedContentMasking.isAuthorBlocked(
            PairTimelineBlockedText.failureReasonAuthorId(of: request)
        ) else {
            return text
        }
        return String(format: "pay_cash_failure_reason".localized, BlockedContentMasking.placeholder)
    }

    /// `item.statusLabel` is deliberately unused: it is English server prose
    /// (see `PairTimelineStatusCopy`), and a code this build does not know is
    /// better left unsaid than rendered as "Unknown".
    private var statusText: String? {
        PairTimelineStatusCopy.historyItem(item)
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
            get: { pendingCashAction != nil && pendingCashAction != .dispute },
            set: { isPresented in
                if !isPresented { pendingCashAction = nil }
            }
        )
    }

    private var cashDisputePresented: Binding<Bool> {
        Binding(
            get: { pendingCashAction == .dispute },
            set: { isPresented in
                if !isPresented { pendingCashAction = nil }
            }
        )
    }

    /// The money the dialog is asking about, restated. A terminal action must
    /// never be taken against a request the reader cannot identify — and this
    /// row can carry two handovers to the same person.
    private var cashConfirmationMessageText: String {
        guard let action = pendingCashAction else { return "" }
        guard let request = item.cashPaymentRequest else { return action.confirmationMessage }
        return action.confirmationMessage(
            amountText: PayFlowComponentSupport.cashRequestAmountText(
                request,
                fallbackCurrencyCode: request.currencyCode ?? item.displayCurrencyCode ?? "UZS"
            )
        )
    }

    private func performConfirmedCashAction(_ action: CashPaymentRequestUserAction) {
        guard let request = item.cashPaymentRequest else { return }
        pendingCashAction = nil
        performingCashAction = action
        onCashRequestAction(action, request, "")
    }

    private func performConfirmedCashDispute(reason: String) {
        guard let request = item.cashPaymentRequest else { return }
        pendingCashAction = nil
        performingCashAction = .dispute
        onCashRequestAction(.dispute, request, reason)
    }
}

private struct PairBorrowRequestsSection: View {
    let requests: [BorrowRequest]
    let currentUserId: Int?
    let performAction: (CashLoanAvailableAction, BorrowRequest) -> Void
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
    let performAction: (CashLoanAvailableAction, BorrowRequest) -> Void
    /// Observed for the same reason `PairHistoryItemCard` observes it: this card
    /// is pinned to the newest end of the thread, right where the reader stands
    /// when they block, and its `title`/`note` were masked at decode. See
    /// `PairTimelineBlockedText`.
    @ObservedObject private var moderation = ModerationStore.shared
    @Environment(\.colorScheme) private var colorScheme
    /// Same scaling rule as the timeline card's tile: a frozen box under a
    /// symbol that scales with Dynamic Type crops the glyph at the first
    /// accessibility step. Capped because this card has no avatar to match and a
    /// tile taking three lines of height at AX5 would own the row.
    @ScaledMetric(relativeTo: .body) private var glyphDiameter: CGFloat = 28
    @State private var isShowingAgreementEvidence = false
    @State private var reportTarget: ReportContentTarget?
    @State private var blockCandidateId: Int?
    @State private var blockErrorMessage: String?

    var body: some View {
        card
            // The pinned card is the one place a LIVE loan's words render — the
            // timeline row only returns once the request is terminal — so the
            // flag and the block must be reachable from the content itself here
            // too, not only on `PairHistoryItemCard`.
            .appMoneyContextMenu(
                onReport: { reportTarget = builtReportTarget },
                onBlock: blockableAuthorId.map { authorId in { blockCandidateId = authorId } }
            )
            // Deliberately not behind `performAfterIdentityVerification`: the
            // agreements route is gated by `identity.session`, not
            // `identity.verified` — see `CashLoanEvidenceView`.
            .sheet(isPresented: $isShowingAgreementEvidence) {
                CashLoanEvidenceView(borrowRequestId: request.id)
            }
            .sheet(item: $reportTarget) { target in
                ReportContentSheet(target: target)
            }
            .confirmationDialog(
                blockCandidateId.map { _ in
                    String(
                        format: "block_user_confirm_title".localized,
                        blockCandidateName ?? "user_default_name".localized
                    )
                } ?? "",
                isPresented: Binding(
                    get: { blockCandidateId != nil },
                    set: { if !$0 { blockCandidateId = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let blockCandidateId {
                    Button("block_user_action".localized, role: .destructive) {
                        self.blockCandidateId = nil
                        Task {
                            // The outcome is read, not discarded, for the reason
                            // `PairHistoryItemCard` gives: `block` rolls the
                            // optimistic id back out on failure, and a silent
                            // rollback would un-hide the content with nothing on
                            // screen to say the block never happened.
                            if case .failed(let message) = await ModerationStore.shared.block(userId: blockCandidateId) {
                                blockErrorMessage = message
                            }
                        }
                    }
                }
                Button("cancel".localized, role: .cancel) { blockCandidateId = nil }
            } message: {
                Text(BlockedUserEffectsCopy.message(for: nil))
            }
            .alert(
                "block_user_failed_title".localized,
                isPresented: Binding(
                    get: { blockErrorMessage != nil },
                    set: { if !$0 { blockErrorMessage = nil } }
                )
            ) {
                Button("button_ok".localized, role: .cancel) { blockErrorMessage = nil }
            } message: {
                Text(blockErrorMessage ?? "")
            }
    }

    /// The report target for this live loan. Always constructible — the server
    /// accepts `borrow_request` for every status, so a hostile title is
    /// reportable while it is pinned, not only after the request turns terminal
    /// and rejoins the timeline.
    private var builtReportTarget: ReportContentTarget {
        ReportContentTarget(
            reportableType: .borrowRequest,
            reportableId: request.id,
            context: .pair,
            // The masked headline, not the raw one, for the reason
            // `PairHistoryItemCard.reportTargetForItem` gives: Report survives a
            // block, and the sheet must not reprint the hidden sentence.
            subject: headlineTitle
        )
    }

    /// The author of the loan's words, when that is somebody other than the
    /// reader and they are not blocked already — the same rule
    /// `PairHistoryItemCard.blockableAuthorId` applies, read through the
    /// observed store so the verb disappears on the frame the block lands.
    private var blockableAuthorId: Int? {
        guard let authorId = PairTimelineBlockedText.borrowTextAuthorId(of: request),
              authorId != currentUserId else { return nil }
        guard !moderation.isBlocked(authorId) else { return nil }
        return authorId
    }

    /// The candidate's name for the confirmation title, from the loan's own
    /// party records. Unmasked deliberately — `participantLine` explains why the
    /// names on a loan stay visible.
    private var blockCandidateName: String? {
        guard let blockCandidateId else { return nil }
        if request.borrower?.id == blockCandidateId { return request.borrower?.fullName }
        if request.lender?.id == blockCandidateId { return request.lender?.fullName }
        return nil
    }

    private var card: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let actions = availableActions

        return VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // Sum and status pill beside a title, a participant line and a note:
            // at an accessibility size the money column takes the width and the
            // three capped lines beside it truncate to nothing worth reading.
            // Stacked, the amount and its pill move under the text at full width.
            AppAdaptiveMoneyRow(spacing: AppSpacing.small) {
                HStack(alignment: .top, spacing: AppSpacing.small) {
                    Image(systemName: "hand.raised.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .frame(width: min(glyphDiameter, 44), height: min(glyphDiameter, 44))
                        .background(
                            AppColors.primary,
                            in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        )
                        .pairSettleBounce(request.status)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        // These three carry no line limit of their own, so giving the
                        // amount the width priority side by side without capping them
                        // would char-stack a long title. Capped, they truncate legibly
                        // and the figure stays whole.
                        Text(headlineTitle)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)

                        Text(participantLine)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)

                        if let note = maskedNote?.trimmingCharacters(in: .whitespacesAndNewlines),
                           !note.isEmpty {
                            Text(note)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(2)
                        }
                    }
                }
            } trailing: { alignment in
                VStack(alignment: alignment, spacing: AppSpacing.xSmall) {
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
                    // A status this build cannot name renders no pill at all.
                    if let statusTitle {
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
            }

            // Repayment terms. On-demand and a fixed date are materially
            // different promises and the amount alone does not say which was
            // agreed.
            if let repaymentLine {
                Text(repaymentLine)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The receipt window. Between the handover and the borrower's
            // confirmation the lender is holding all the risk, and no obligation
            // exists yet — a fact no status word conveys, so it is spelled out.
            if let handoverNotice {
                Label(
                    handoverNotice.text,
                    systemImage: handoverNotice.isWarning ? "exclamationmark.triangle.fill" : "clock.fill"
                )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(handoverNotice.isWarning ? AppColors.error : AppColors.warning)
                    .fixedSize(horizontal: false, vertical: true)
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

            // The server advertises the link on every payload that has evidence
            // behind it — `BuildBorrowRequestDataAction.php:110-121` sets
            // `agreement_evidence_href` for all six evidence-bearing statuses,
            // including AWAITING_BORROWER_RECEIPT, where only the lender has
            // signed. The presence of the href is the whole test; the client
            // never re-derives it from the status.
            if request.agreementEvidenceHref != nil {
                CashLoanEvidenceLink { isShowingAgreementEvidence = true }
            }
        }
        .padding(AppSpacing.cardInset)
        .chatCardStyle(cornerRadius: AppRadius.small)
    }

    @ViewBuilder
    private func actionButtons(
        _ actions: [(action: CashLoanAvailableAction, code: CashLoanActionCode)],
        expand: Bool
    ) -> some View {
        ForEach(actions, id: \.action.id) { entry in
            Button {
                // Everything here either signs a document or needs a reason from
                // a fixed list, so the tap opens the sheet that collects it
                // rather than firing the command. Only the two that take neither
                // get the lightweight confirmation dialog.
                performAction(entry.action, request)
            } label: {
                Text(entry.code.title)
                    .font(.subheadline.bold())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(entry.code.isPrimary ? AppColors.onPrimary : AppColors.textPrimary)
                    .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
                    .frame(maxWidth: expand ? .infinity : nil)
                    .background(entry.code.isPrimary ? AppColors.primary : AppColors.secondaryBackground)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("loan_action_\(entry.code.rawValue)")
        }
    }

    /// Whether the person who typed this loan's `title` and `note` is blocked,
    /// asked of the OBSERVED store rather than of the registry mirror — same set,
    /// but read through the subscription that will rebuild this card when it
    /// changes.
    private var isTextAuthorBlocked: Bool {
        moderation.isBlocked(PairTimelineBlockedText.borrowTextAuthorId(of: request))
    }

    /// The loan's headline, re-masked at render. Empty falls through to the
    /// source-type word exactly as before — `Models/Obligation.swift:1414-1421`
    /// leaves an empty title empty for that reason.
    private var headlineTitle: String {
        let masked = request.title.isEmpty
            ? request.title
            : (BlockedContentMasking.mask(
                request.title,
                isAuthorBlocked: isTextAuthorBlocked
            ) ?? request.title)
        return masked.isEmpty ? ObligationSourceType.borrowRequest.title : masked
    }

    /// The loan's note, re-masked against the same author. `title` and `note`
    /// are written by one person in one form, so they mask together — which is
    /// exactly what the decoder does at `Models/Obligation.swift:1422-1425`.
    private var maskedNote: String? {
        BlockedContentMasking.mask(request.note, isAuthorBlocked: isTextAuthorBlocked)
    }

    /// Deliberately NOT masked. The two names on a loan are the identities of
    /// the parties to it, and the reader is being asked to accept, hand over
    /// cash, confirm receipt or dispute against them — blanking a party out of a
    /// contract the reader is signing is the failure `Models/CashLoan.swift:164-174`
    /// spells out. `PairUser.init(from:)` already decides per person what a name
    /// renders as; this line prints whatever that decision produced.
    private var participantLine: String {
        let borrower = request.borrower?.fullName ?? "label_borrower".localized
        let lender = request.lender?.fullName ?? "label_lender".localized
        return String(format: "borrow_participants".localized, borrower, lender)
    }

    private var statusTitle: String? {
        PairTimelineStatusCopy.cashLoanState(request.state)
            ?? PairTimelineStatusCopy.borrowRequest(request.status)
    }

    /// "Repayable on demand" or "Due <date>", from the server's terms.
    private var repaymentLine: String? {
        guard let repayment = request.repayment,
              let type = CashLoanRepaymentType(rawValue: repayment.type) else {
            return nil
        }
        switch type {
        case .onDemand:
            return "loan_repayment_on_demand".localized
        case .fixedDate:
            guard let dueDate = DateParser.parse(repayment.dueDate) else {
                return "loan_repayment_fixed_date".localized
            }
            return String(format: "loan_repayment_due_on".localized, AppDateFormat.receipt(dueDate))
        }
    }

    /// What the receipt window has to say, and whether it is a warning about a
    /// running clock or a statement about one that has run out.
    ///
    /// Nothing here is terminal. In every branch below the borrower can still
    /// confirm and the lender can still withdraw, and the server keeps
    /// advertising both — so the copy states the situation without implying the
    /// record is closed, and never suggests recording the cash again.
    private var handoverNotice: (text: String, isWarning: Bool)? {
        switch request.loanState {
        case .disputed:
            return (PairBorrowHandoverClock.disputedText, true)
        case .expiredUnconfirmed, .receiptConfirmationExpired:
            return (PairBorrowHandoverClock.expiredText(isBorrower: canActAsBorrower), true)
        case .awaitingBorrowerReceipt:
            guard let text = PairBorrowHandoverClock.deadlineText(
                for: request.cashHandover,
                isBorrower: canActAsBorrower
            ) else {
                return nil
            }
            return (text, false)
        default:
            return nil
        }
    }

    private var statusColor: Color {
        switch request.loanState {
        case .requested, .awaitingBorrowerReceipt:
            return AppColors.warning
        // Cash is out and the record is unresolved past its window, or contested.
        // Neither is merely "pending" and neither is closed.
        case .receiptConfirmationExpired, .expiredUnconfirmed, .disputed:
            return AppColors.error
        case .active, .settled:
            return AppColors.success
        case .declined, .cancelled, .withdrawnByLender:
            return .secondary
        case .none:
            return .secondary
        }
    }

    /// The buttons, exactly as the server listed them.
    ///
    /// This deliberately derives nothing. `BuildBorrowRequestDataAction.php:113-185`
    /// already knows things no client can infer from the status integer: that a
    /// second dispute is refused, that a request predating the rewrite carries no
    /// terms document and so cannot be accepted at all, and that confirm and
    /// withdraw both stay live through DISPUTED and EXPIRED_UNCONFIRMED. An empty
    /// list here means the server offered nothing — which on a history row means
    /// "not loaded yet", not "nothing is possible", so the card waits for the
    /// detail rather than declaring the record closed.
    private var availableActions: [(action: CashLoanAvailableAction, code: CashLoanActionCode)] {
        request.renderableActions
    }

    // Still used to decide who the *copy* addresses — the borrower is told to act,
    // the lender is told who they are waiting on. Never used to decide whether a
    // button appears; that is the server's answer above.
    private var canActAsBorrower: Bool {
        guard let currentUserId else { return false }
        return (request.borrowerId ?? request.borrower?.id) == currentUserId
    }

    private var canActAsLender: Bool {
        guard let currentUserId else { return false }
        return (request.lenderId ?? request.lender?.id) == currentUserId
    }
}

private struct PairConsolidationProposalCard: View {
    let proposal: ConsolidationProposal
    var currentUserId: Int? = nil
    let onAccept: () -> Void
    let onReject: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @State private var hasAcceptedTerms = false
    /// See `PairBorrowRequestCard.glyphDiameter` — same tile, same rule.
    @ScaledMetric(relativeTo: .body) private var glyphDiameter: CGFloat = 28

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
            // The heading of the card that rewrites every debt in the thread must
            // stay readable at an accessibility size, and it cannot while the
            // combined total is being served width first on the same line.
            AppAdaptiveMoneyRow(verticalAlignment: .center, spacing: AppSpacing.small) {
                HStack(spacing: AppSpacing.small) {
                    Image(systemName: "square.stack.3d.down.right.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .frame(width: min(glyphDiameter, 44), height: min(glyphDiameter, 44))
                        .background(
                            AppColors.primary,
                            in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        )
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        // Capped so they truncate rather than char-stack while the
                        // total beside them is served width first.
                        Text("title_consolidation_proposal".localized)
                            .font(.system(.subheadline, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                        Text(String(
                            format: "consolidation_debt_count_replaced".localized,
                            proposal.items?.count ?? 0
                        ))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                    }
                }
            } trailing: { _ in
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
                .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
                .frame(maxWidth: expand ? .infinity : nil)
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
