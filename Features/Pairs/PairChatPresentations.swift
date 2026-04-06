import SwiftUI

private struct PairChatPresentationModifier: ViewModifier {
    let pairId: Int
    let scopeContext: ScopeContext
    let currentUserId: Int?
    let defaultPayAmount: Int
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showIntentSheet: Bool
    @Binding var pendingIntent: ChatIntent?
    @Binding var isSubmittingIntent: Bool
    @Binding var showPaySheet: Bool
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    @Binding var detailNavigationTarget: PairChatView.DetailNavigationTarget?
    @Binding var intentError: String?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void
    let submitIntent: () -> Void

    func body(content: Content) -> some View {
        content
            .moneyChatCommonSheets(
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                members: [],
                selectedSummary: $selectedSummary,
                targetedPayRequest: $targetedPayRequest,
                showIntentSheet: $showIntentSheet,
                pendingIntent: $pendingIntent,
                isSubmittingIntent: $isSubmittingIntent,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
            )
            .sheet(isPresented: $showPaySheet, onDismiss: scheduleRefresh) {
                PayFlowView(
                    scope: scopeContext,
                    allowTargetSelection: true,
                    defaultAmount: defaultPayAmount,
                    defaultMode: .all
                )
            }
            .sheet(isPresented: $showCreateExpenseSheet, onDismiss: scheduleRefresh) {
                CreatePairExpenseView(viewModel: expensesViewModel)
            }
            .sheet(isPresented: $showCreateDebtSheet, onDismiss: scheduleRefresh) {
                CreatePairDebtView(viewModel: debtsViewModel)
            }
            .navigationDestination(
                isPresented: MoneyChatNavigationSupport.detailNavigationBinding(
                    target: $detailNavigationTarget
                )
            ) {
                PairChatDetailDestination(
                    pairId: pairId,
                    detailNavigationTarget: detailNavigationTarget
                )
            }
            .moneyChatIntentErrorAlert(
                title: "chat_error_understand".localized,
                dismissButtonTitle: "ok".localized,
                intentError: $intentError
            )
    }
}

private struct PairChatDetailDestination: View {
    let pairId: Int
    let detailNavigationTarget: PairChatView.DetailNavigationTarget?

    var body: some View {
        switch detailNavigationTarget {
        case .expense(let expenseId):
            ExpenseDetailView(scope: .pair(pairId), expenseId: expenseId)
        case .debt(let debtId):
            DebtDetailView(scope: .pair(pairId), debtId: debtId)
        case .none:
            EmptyView()
        }
    }
}

extension View {
    func pairChatPresentations(
        pairId: Int,
        scopeContext: ScopeContext,
        currentUserId: Int?,
        defaultPayAmount: Int,
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showIntentSheet: Binding<Bool>,
        pendingIntent: Binding<ChatIntent?>,
        isSubmittingIntent: Binding<Bool>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        detailNavigationTarget: Binding<PairChatView.DetailNavigationTarget?>,
        intentError: Binding<String?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void,
        submitIntent: @escaping () -> Void
    ) -> some View {
        modifier(
            PairChatPresentationModifier(
                pairId: pairId,
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                defaultPayAmount: defaultPayAmount,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showIntentSheet: showIntentSheet,
                pendingIntent: pendingIntent,
                isSubmittingIntent: isSubmittingIntent,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                detailNavigationTarget: detailNavigationTarget,
                intentError: intentError,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
            )
        )
    }
}
