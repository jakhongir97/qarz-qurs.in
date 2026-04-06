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
    let onPay: () -> Void
    let onSend: () -> Void

    var body: some View {
        MoneyChatComposer(
            text: $draftMessage,
            menuActions: [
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
                    id: "pay",
                    title: "menu_pay".localized,
                    systemImage: "arrow.up.right.circle.fill",
                    action: onPay
                )
            ],
            suggestion: suggestion,
            onSend: onSend
        )
    }
}

struct PairChatTimelineContent: View {
    let chatItems: [MoneyChatTimelineItem]
    let expensesViewModel: ExpensesViewModel
    let debtsViewModel: DebtsViewModel
    @Binding var pendingTargetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var selectedSummary: ChatSummaryItem?
    let expensePresentation: (Expense) -> MoneyChatItemPresentation
    let debtPresentation: (Debt) -> MoneyChatItemPresentation
    let targetedPayRequestForExpense: (Expense) -> MoneyChatTargetedPayRequest
    let targetedPayRequestForDebt: (Debt) -> MoneyChatTargetedPayRequest
    let refreshOnSuccess: () async -> Void

    @ViewBuilder
    var body: some View {
        if chatItems.isEmpty {
            MoneyChatEmptyState(
                title: "chat_no_activity".localized,
                subtitle: "chat_no_activity_desc".localized
            )
        } else {
            LazyVStack(spacing: 14) {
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
