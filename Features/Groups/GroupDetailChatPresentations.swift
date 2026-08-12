import SwiftUI

/// Identifiable payload for the §3 duplicate sheet in a group thread — one
/// sheet serves both record kinds, carrying the ready-made prefill draft.
struct GroupDuplicateRequest: Identifiable {
    enum Kind {
        case debt(CreateGroupDebtDraft)
        case expense(CreateGroupExpenseDraft)
    }

    let id = UUID()
    let kind: Kind
}

private struct GroupDetailChatPresentationModifier: ViewModifier {
    let groupId: Int
    let scopeContext: ScopeContext
    /// Candidates for the expense-participant and debt-lender pickers below — NOT the
    /// raw membership list. `GET /groups/{group}/members` includes LEFT and REMOVED
    /// rows, and both pickers narrow only on "is not me", so a departed member was
    /// still offered as someone to split a bill with or to owe money to. Callers pass
    /// an already-narrowed list (see `GroupDetailChatView.selectableMembers`).
    let members: [GroupMember]
    /// The group's own name, so the create-debt sheet can say which ledger it is
    /// writing into while the amount is being typed.
    let groupName: String?
    /// The group's balance currency — `ShowGroupAction.php:31,35`, surfaced by
    /// `ShowGroupController.php:34-36` as `current_user_obligations.currency_code`.
    /// The group Pay sheet opens with no prefilled amount, but it still has to
    /// open on the currency this group's balances are stated in: `PayFlowView`
    /// otherwise defaults to "UZS" (`PayFlowView.swift:216`) and now sends that
    /// as `pay_currency_code`. Nil until the snapshot lands.
    let defaultPayCurrencyCode: String?
    let debtsViewModel: DebtsViewModel
    let expensesViewModel: ExpensesViewModel
    let bundlesViewModel: BundlesViewModel
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showPaySheet: Bool
    @Binding var showCreateExpenseSheet: Bool
    @Binding var showCreateDebtSheet: Bool
    /// §3 Duplicate: the seeded draft captured at the tap on a timeline bubble.
    @Binding var duplicateRequest: GroupDuplicateRequest?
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
                // A second in-thread push replaces one record id with another while
                // the presented Bool never moves, and `.debt` → `.debt` stays the
                // same `switch` branch — so the leaf detail keeps record A's loaded
                // snapshot while its Pay button reads the live id. The target's own
                // stable id is the identity, so a different record rebuilds the
                // leaf; the same record leaves it alone. Twin of the fix in
                // `PairChatPresentations.swift`.
                GroupChatDetailDestination(
                    groupId: groupId,
                    detailNavigationTarget: detailNavigationTarget
                )
                .id(detailNavigationTarget?.id)
            }
            .navigationDestination(isPresented: $showCreatedBundleDetail) {
                if let bundleId = createdBundleDetailId {
                    BundleDetailView(groupId: groupId, bundleId: bundleId)
                }
            }
            .sheet(isPresented: $showPaySheet, onDismiss: scheduleRefresh) {
                PayFlowView(
                    scope: scopeContext,
                    defaultPayCurrencyCode: defaultPayCurrencyCode
                )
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
                    members: members,
                    groupName: groupName
                )
            }
            .sheet(item: $duplicateRequest, onDismiss: scheduleRefresh) { request in
                // A duplicated expense deliberately skips the created-expense
                // detail routing the primary create sheet does: the copy lands
                // back in the thread it was made from, as a visible new draft.
                switch request.kind {
                case .debt(let draft):
                    CreateDebtView(
                        groupId: groupId,
                        viewModel: debtsViewModel,
                        members: members,
                        groupName: groupName,
                        prefill: draft
                    )
                case .expense(let draft):
                    CreateExpenseView(
                        groupId: groupId,
                        viewModel: expensesViewModel,
                        members: members,
                        prefill: draft
                    )
                }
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
    /// `members` are picker candidates only: LEFT/REMOVED rows must already be
    /// filtered out by the caller (see `GroupDetailChatPresentationModifier.members`).
    func groupChatPresentations(
        groupId: Int,
        scopeContext: ScopeContext,
        members: [GroupMember],
        groupName: String?,
        defaultPayCurrencyCode: String?,
        debtsViewModel: DebtsViewModel,
        expensesViewModel: ExpensesViewModel,
        bundlesViewModel: BundlesViewModel,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showPaySheet: Binding<Bool>,
        showCreateExpenseSheet: Binding<Bool>,
        showCreateDebtSheet: Binding<Bool>,
        duplicateRequest: Binding<GroupDuplicateRequest?>,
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
                groupName: groupName,
                defaultPayCurrencyCode: defaultPayCurrencyCode,
                debtsViewModel: debtsViewModel,
                expensesViewModel: expensesViewModel,
                bundlesViewModel: bundlesViewModel,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showPaySheet: showPaySheet,
                showCreateExpenseSheet: showCreateExpenseSheet,
                showCreateDebtSheet: showCreateDebtSheet,
                duplicateRequest: duplicateRequest,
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
