import SwiftUI

private struct GroupDetailChatPresentationModifier: ViewModifier {
    let groupId: Int
    let scopeContext: ScopeContext
    let currentUserId: Int?
    let members: [GroupMember]
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    let bundlesViewModel: BundlesViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showIntentSheet: Bool
    @Binding var pendingIntent: ChatIntent?
    @Binding var isSubmittingIntent: Bool
    @Binding var showPaySheet: Bool
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    @Binding var showCreateBundleSheet: Bool
    @Binding var pendingCreatedBundleId: Int?
    @Binding var createdBundleDetailId: Int?
    @Binding var showCreatedBundleDetail: Bool
    @Binding var detailNavigationTarget: GroupDetailChatView.DetailNavigationTarget?
    @Binding var intentError: String?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void
    let submitIntent: () -> Void

    func body(content: Content) -> some View {
        content
            .moneyChatCommonSheets(
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                members: members,
                selectedSummary: $selectedSummary,
                targetedPayRequest: $targetedPayRequest,
                showIntentSheet: $showIntentSheet,
                pendingIntent: $pendingIntent,
                isSubmittingIntent: $isSubmittingIntent,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
            )
            .navigationDestination(
                isPresented: MoneyChatNavigationSupport.detailNavigationBinding(
                    target: $detailNavigationTarget
                )
            ) {
                GroupChatDetailDestination(
                    groupId: groupId,
                    detailNavigationTarget: detailNavigationTarget
                )
            }
            .navigationDestination(isPresented: $showCreatedBundleDetail) {
                if let bundleId = createdBundleDetailId {
                    BundleDetailView(groupId: groupId, bundleId: bundleId)
                }
            }
            .sheet(isPresented: $showPaySheet, onDismiss: scheduleRefresh) {
                PayFlowView(scope: scopeContext)
            }
            .sheet(isPresented: $showCreateExpenseSheet, onDismiss: scheduleRefresh) {
                CreateExpenseView(
                    groupId: groupId,
                    viewModel: expensesViewModel,
                    members: members
                )
            }
            .sheet(isPresented: $showCreateDebtSheet, onDismiss: scheduleRefresh) {
                CreateDebtView(
                    groupId: groupId,
                    viewModel: debtsViewModel,
                    members: members
                )
            }
            .sheet(isPresented: $showCreateBundleSheet, onDismiss: handleCreateBundleDismiss) {
                CreateBundleView(
                    viewModel: bundlesViewModel,
                    onCreated: { createdBundle in
                        pendingCreatedBundleId = createdBundle.id
                    }
                )
            }
            .onChange(of: showCreatedBundleDetail) { isPresented in
                MoneyChatNavigationSupport.clearCreatedBundleDetailIfNeeded(
                    isPresented: isPresented,
                    createdBundleDetailId: &createdBundleDetailId
                )
            }
            .moneyChatIntentErrorAlert(
                title: "alert_understand_error".localized,
                dismissButtonTitle: "button_ok".localized,
                intentError: $intentError
            )
    }

    private func handleCreateBundleDismiss() {
        _ = MoneyChatNavigationSupport.handleCreatedBundleDismiss(
            pendingCreatedBundleId: &pendingCreatedBundleId,
            createdBundleDetailId: &createdBundleDetailId,
            showCreatedBundleDetail: &showCreatedBundleDetail,
            refresh: scheduleRefresh
        )
    }
}

private struct GroupChatDetailDestination: View {
    let groupId: Int
    let detailNavigationTarget: GroupDetailChatView.DetailNavigationTarget?

    var body: some View {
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
}

extension View {
    func groupChatPresentations(
        groupId: Int,
        scopeContext: ScopeContext,
        currentUserId: Int?,
        members: [GroupMember],
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        bundlesViewModel: BundlesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showIntentSheet: Binding<Bool>,
        pendingIntent: Binding<ChatIntent?>,
        isSubmittingIntent: Binding<Bool>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        showCreateBundleSheet: Binding<Bool>,
        pendingCreatedBundleId: Binding<Int?>,
        createdBundleDetailId: Binding<Int?>,
        showCreatedBundleDetail: Binding<Bool>,
        detailNavigationTarget: Binding<GroupDetailChatView.DetailNavigationTarget?>,
        intentError: Binding<String?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void,
        submitIntent: @escaping () -> Void
    ) -> some View {
        modifier(
            GroupDetailChatPresentationModifier(
                groupId: groupId,
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                members: members,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                bundlesViewModel: bundlesViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showIntentSheet: showIntentSheet,
                pendingIntent: pendingIntent,
                isSubmittingIntent: isSubmittingIntent,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                showCreateBundleSheet: showCreateBundleSheet,
                pendingCreatedBundleId: pendingCreatedBundleId,
                createdBundleDetailId: createdBundleDetailId,
                showCreatedBundleDetail: showCreatedBundleDetail,
                detailNavigationTarget: detailNavigationTarget,
                intentError: intentError,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
            )
        )
    }
}
