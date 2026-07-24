import SwiftUI

private struct GroupDetailChatPresentationModifier: ViewModifier {
    let groupId: Int
    let scopeContext: ScopeContext
    let members: [GroupMember]
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    let bundlesViewModel: BundlesViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showPaySheet: Bool
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    @Binding var showCreateBundleSheet: Bool
    @Binding var pendingCreatedBundleId: Int?
    @Binding var createdBundleDetailId: Int?
    @Binding var showCreatedBundleDetail: Bool
    @Binding var detailNavigationTarget: GroupDetailChatView.DetailNavigationTarget?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void

    // Snapshot of the expense ids visible when the create sheet opens, so a
    // successful create can be recognized on dismiss and routed straight to
    // its detail (where Finalize lives) instead of dead-ending as an
    // invisible draft in the thread.
    @State private var expenseIdsBeforeCreate: Set<Int>?

    func body(content: Content) -> some View {
        content
            .moneyChatCommonSheets(
                scopeContext: scopeContext,
                selectedSummary: $selectedSummary,
                targetedPayRequest: $targetedPayRequest,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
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
            .sheet(isPresented: $showCreateExpenseSheet, onDismiss: handleCreateExpenseDismiss) {
                CreateExpenseView(
                    groupId: groupId,
                    viewModel: expensesViewModel,
                    members: members
                )
            }
            .onChange(of: showCreateExpenseSheet) { isPresented in
                if isPresented {
                    expenseIdsBeforeCreate = Set(expensesViewModel.expenses.map(\.id))
                }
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
    }

    private func handleCreateBundleDismiss() {
        _ = MoneyChatNavigationSupport.handleCreatedBundleDismiss(
            pendingCreatedBundleId: &pendingCreatedBundleId,
            createdBundleDetailId: &createdBundleDetailId,
            showCreatedBundleDetail: &showCreatedBundleDetail,
            refresh: scheduleRefresh
        )
    }

    private func handleCreateExpenseDismiss() {
        defer { scheduleRefresh() }

        // Mirror the bundle-create pattern: a successful create must land on
        // the detail screen where the Finalize step is presented, never
        // silently as a draft nobody was asked to approve.
        guard let idsBefore = expenseIdsBeforeCreate else { return }
        expenseIdsBeforeCreate = nil

        guard let createdExpense = expensesViewModel.expenses.first(
            where: { !idsBefore.contains($0.id) }
        ) else { return }

        detailNavigationTarget = .expense(createdExpense.id)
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
        members: [GroupMember],
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        bundlesViewModel: BundlesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        showCreateBundleSheet: Binding<Bool>,
        pendingCreatedBundleId: Binding<Int?>,
        createdBundleDetailId: Binding<Int?>,
        showCreatedBundleDetail: Binding<Bool>,
        detailNavigationTarget: Binding<GroupDetailChatView.DetailNavigationTarget?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void
    ) -> some View {
        modifier(
            GroupDetailChatPresentationModifier(
                groupId: groupId,
                scopeContext: scopeContext,
                members: members,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                bundlesViewModel: bundlesViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                showCreateBundleSheet: showCreateBundleSheet,
                pendingCreatedBundleId: pendingCreatedBundleId,
                createdBundleDetailId: createdBundleDetailId,
                showCreatedBundleDetail: showCreatedBundleDetail,
                detailNavigationTarget: detailNavigationTarget,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
            )
        )
    }
}
