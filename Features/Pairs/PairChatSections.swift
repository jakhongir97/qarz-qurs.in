import SwiftUI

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
            Image(systemName: "person.crop.circle")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
                .appToolbarGlassIconStyle()
        }
        .buttonStyle(.plain)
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

struct PairChatComposerBar: View {
    @Binding var draftMessage: String
    let suggestion: String
    let onCreateExpense: () -> Void
    let onCreateDebt: () -> Void
    let onBorrowRequest: () -> Void
    let canConsolidate: Bool
    let onConsolidate: () -> Void
    let onPay: () -> Void
    let onSend: () -> Void

    var body: some View {
        MoneyChatComposer(
            text: $draftMessage,
            menuActions: menuActions,
            suggestion: suggestion,
            onSend: onSend
        )
    }

    private var menuActions: [MoneyChatComposerAction] {
        var actions = [
            MoneyChatComposerAction(
                id: "expense",
                title: "menu_new_expense".localized,
                systemImage: "cart.fill",
                action: onCreateExpense
            ),
            MoneyChatComposerAction(
                id: "debt",
                title: "menu_new_debt".localized,
                systemImage: "banknote.fill",
                action: onCreateDebt
            ),
            MoneyChatComposerAction(
                id: "borrow-request",
                title: "Borrow request",
                systemImage: "hand.raised.fill",
                action: onBorrowRequest
            )
        ]

        if canConsolidate {
            actions.append(
                MoneyChatComposerAction(
                    id: "consolidate",
                    title: "Consolidate",
                    systemImage: "square.stack.3d.down.right.fill",
                    action: onConsolidate
                )
            )
        }

        actions.append(
            MoneyChatComposerAction(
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
    let chatItems: [MoneyChatTimelineItem]
    let borrowRequests: [BorrowRequest]
    let latestConsolidationProposal: ConsolidationProposal?
    let currentUserId: Int?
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
    let onOpenHistoryItem: (PairHistoryItem) -> Void
    let refreshOnSuccess: () async -> Void

    @ViewBuilder
    var body: some View {
        if historyItems.isEmpty && chatItems.isEmpty && borrowRequests.isEmpty && latestConsolidationProposal == nil {
            MoneyChatEmptyState(
                title: "chat_no_activity".localized,
                subtitle: "chat_no_activity_desc".localized
            )
        } else {
            LazyVStack(spacing: 14) {
                if let latestConsolidationProposal {
                    PairConsolidationProposalCard(
                        proposal: latestConsolidationProposal,
                        onAccept: { performConsolidationDecision(.accept, latestConsolidationProposal) },
                        onReject: { performConsolidationDecision(.reject, latestConsolidationProposal) }
                    )
                }

                if !historyItems.isEmpty {
                    ForEach(historyItems, id: \.stableId) { item in
                        if item.normalizedType == "borrow_request",
                           let request = borrowRequests.first(where: { $0.id == item.id }) {
                            PairBorrowRequestCard(
                                request: request,
                                currentUserId: currentUserId,
                                performAction: performBorrowAction
                            )
                        } else {
                            PairHistoryItemCard(
                                item: item,
                                onOpen: { onOpenHistoryItem(item) }
                            )
                        }
                    }
                } else {
                    if !borrowRequests.isEmpty {
                        PairBorrowRequestsSection(
                            requests: borrowRequests,
                            currentUserId: currentUserId,
                            performAction: performBorrowAction
                        )
                    }

                    ForEach(Array(chatItems.enumerated()), id: \.offset) { _, item in
                        switch item {
                        case .expense(let expense):
                            MoneyChatInteractiveBubble(
                                presentation: expensePresentation(expense),
                                finalizeId: expense.id,
                                performFinalize: expensesViewModel.finalizeExpense(expenseId:),
                                refreshOnSuccess: refreshOnSuccess,
                                targetedPayRequest: targetedPayRequestForExpense(expense),
                                pendingRequest: $pendingTargetedPayRequest,
                                selectedSummary: $selectedSummary
                            )
                        case .debt(let debt):
                            MoneyChatInteractiveBubble(
                                presentation: debtPresentation(debt),
                                finalizeId: debt.id,
                                performFinalize: debtsViewModel.finalizeDebt(debtId:),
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
            }
        }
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
        case .accept: return "Accept request"
        case .reject: return "Reject request"
        case .startCash: return "Start cash handover"
        case .markCashHandedOver: return "Mark cash handed over"
        case .confirmReceipt: return "Confirm receipt"
        case .disputeReceipt: return "Dispute receipt"
        case .cancelDisbursement: return "Cancel cash attempt"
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
}

private struct PairHistoryItemCard: View {
    let item: PairHistoryItem
    let onOpen: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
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
    }

    private var content: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: iconName)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(toneColor)
                .frame(width: 28, height: 28)
                .background(palette.surfaceAlt)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(typeTitle)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(toneColor)
                        .textCase(.uppercase)

                    if let eventLabel {
                        Text(eventLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Text(item.title.isEmpty ? fallbackTitle : item.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)

                if let statusText {
                    Text(statusText)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 6) {
                if let amount = item.amount {
                    Text(MoneyCodec.currencyString(fromMinorUnits: amount, code: item.currencyCode ?? "UZS"))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                }

                if item.canOpenDetail {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var typeTitle: String {
        switch item.normalizedType {
        case "expense":
            return "Expense"
        case "debt":
            return "Debt"
        case "borrow_request":
            return "Borrow request"
        case "obligation_consolidation":
            return "Consolidation"
        case "cash_payment_request":
            return "Cash payment"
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
            return .indigo
        default:
            return .secondary
        }
    }

    private var statusText: String? {
        if let label = item.statusLabel?.trimmingCharacters(in: .whitespacesAndNewlines),
           !label.isEmpty {
            return label
        }
        if let status = item.status {
            return "Status \(status)"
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
}

private struct PairBorrowRequestsSection: View {
    let requests: [BorrowRequest]
    let currentUserId: Int?
    let performAction: (PairBorrowRequestAction, BorrowRequest) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Borrow requests")
                .font(.system(size: 15, weight: .bold, design: .rounded))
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

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let actions = availableActions

        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppColors.primary)
                    .frame(width: 28, height: 28)
                    .background(palette.surfaceAlt)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(request.title.isEmpty ? "Borrow request #\(request.id)" : request.title)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(participantLine)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)

                    if let note = request.note?.trimmingCharacters(in: .whitespacesAndNewlines),
                       !note.isEmpty {
                        Text(note)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 6) {
                    Text(MoneyCodec.currencyString(fromMinorUnits: request.amount, code: request.currencyCode ?? "UZS"))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)

                    Text(statusTitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(statusColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(statusColor.opacity(0.12))
                        .clipShape(Capsule())
                }
            }

            if let disbursement = request.latestDisbursement {
                Text("Cash attempt #\(disbursement.id) \(disbursementStatusTitle(disbursement.status))")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }

            if !actions.isEmpty {
                Menu {
                    ForEach(actions) { action in
                        Button {
                            performAction(action, request)
                        } label: {
                            Label(action.title, systemImage: action.systemImage)
                        }
                    }
                } label: {
                    Label("Actions", systemImage: "ellipsis.circle.fill")
                        .font(.system(size: 13, weight: .bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var participantLine: String {
        let borrower = request.borrower?.fullName ?? "Borrower"
        let lender = request.lender?.fullName ?? "Lender"
        return "\(borrower) borrows from \(lender)"
    }

    private var statusTitle: String {
        switch request.status {
        case 1: return "Pending"
        case 2: return "Rejected"
        case 3: return "Awaiting disbursement"
        case 4: return "Disbursement in progress"
        case 5: return "Retry available"
        case 6: return "Funded"
        case 7: return "Settled"
        case 8: return "Cancelled"
        case 9: return "Disputed"
        default: return "Status \(request.status)"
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
        case 1: return "started"
        case 2: return "handed over"
        case 3: return "succeeded"
        case 4: return "failed"
        case 5: return "cancelled"
        case 6: return "disputed"
        default: return "status \(status)"
        }
    }
}

private struct PairConsolidationProposalCard: View {
    let proposal: ConsolidationProposal
    let onAccept: () -> Void
    let onReject: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "square.stack.3d.down.right.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(AppColors.primary)
                    .frame(width: 28, height: 28)
                    .background(palette.surfaceAlt)
                    .clipShape(Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text("Consolidation proposal")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                    Text("\(proposal.items?.count ?? 0) obligations will be replaced")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: 8)

                if let amount = proposal.targetTotal {
                    Text(MoneyCodec.currencyString(fromMinorUnits: amount, code: proposal.targetCurrencyCode ?? "UZS"))
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                }
            }

            if let dueDate = proposal.dueDate {
                Text("Due \(dueDate)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }

            if let summary = proposal.acceptanceDocument?.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(summary, id: \.self) { item in
                        Text("- \(item)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }

            HStack(spacing: 10) {
                Button("Reject", role: .destructive, action: onReject)
                    .buttonStyle(.bordered)
                Button("Accept", action: onAccept)
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}
