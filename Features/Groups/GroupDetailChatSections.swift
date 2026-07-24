import SwiftUI

struct GroupDetailChatToolbarMenu: View {
    let groupId: Int
    let groupViewModel: GroupDetailViewModel
    let colorScheme: ColorScheme
    var isArchived: Bool = false
    var currentUserRole: GroupRole? = nil
    var hasOtherActiveMembers: Bool = false
    let onArchiveGroup: () -> Void
    let onLeaveGroup: () -> Void
    var onOwnerLeaveBlocked: () -> Void = {}

    private var isOwner: Bool {
        currentUserRole == .owner
    }

    var body: some View {
        Menu {
            NavigationLink(
                destination: GroupDetailView(
                    groupId: groupId,
                    initialTitle: groupViewModel.group?.title
                )
            ) {
                Label("label_group_info".localized, systemImage: "person.3")
            }

            // Archived groups are read-only server-side; offering mutating
            // actions here would just fail after the tap.
            if !isArchived {
                NavigationLink(destination: AddMembersView(groupId: groupId, groupViewModel: groupViewModel)) {
                    Label("menu_add_members".localized, systemImage: "person.badge.plus")
                }

                // The backend restricts archiving to the owner; showing the
                // action to everyone just manufactures failing taps.
                if isOwner {
                    Button(action: onArchiveGroup) {
                        Label("menu_archive_group".localized, systemImage: "archivebox")
                    }
                }

                if isOwner && hasOtherActiveMembers {
                    // The server refuses an owner's leave while other active
                    // members exist — explain the rule instead of no-op'ing.
                    Button(action: onOwnerLeaveBlocked) {
                        Label("menu_leave_group".localized, systemImage: "rectangle.portrait.and.arrow.right")
                    }
                } else {
                    Button(role: .destructive, action: onLeaveGroup) {
                        Label("menu_leave_group".localized, systemImage: "rectangle.portrait.and.arrow.right")
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.title3.weight(.semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
        }
    }
}

struct GroupDetailChatContextHeaderCard: View {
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

struct GroupDetailChatActionBar: View {
    let onCreateExpense: () -> Void
    let onCreateDebt: () -> Void
    let onCreateBundle: () -> Void
    let onPay: () -> Void

    var body: some View {
        MoneyChatTransactionActions(
            actions: [
                MoneyChatTransactionAction(
                    id: "expense",
                    title: "menu_new_expense".localized,
                    systemImage: "cart.fill",
                    action: onCreateExpense
                ),
                MoneyChatTransactionAction(
                    id: "debt",
                    title: "menu_new_debt".localized,
                    systemImage: "banknote.fill",
                    action: onCreateDebt
                ),
                MoneyChatTransactionAction(
                    id: "bundle",
                    title: "menu_new_bundle".localized,
                    systemImage: "square.stack.3d.up.fill",
                    action: onCreateBundle
                ),
                MoneyChatTransactionAction(
                    id: "pay",
                    title: "menu_pay".localized,
                    systemImage: "arrow.up.right.circle.fill",
                    action: onPay
                )
            ]
        )
    }
}

struct GroupDetailChatTimelineContent: View {
    let groupId: Int
    let chatItems: [MoneyChatTimelineItem]
    let expensesViewModel: ExpensesViewModel
    let debtsViewModel: DebtsViewModel
    @Binding var pendingTargetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var selectedSummary: ChatSummaryItem?
    let expensePresentation: (Expense) -> MoneyChatItemPresentation
    let debtPresentation: (Debt) -> MoneyChatItemPresentation
    let bundlePresentation: (ExpenseBundle) -> MoneyChatItemPresentation
    let targetedPayRequestForExpense: (Expense) -> MoneyChatTargetedPayRequest
    let targetedPayRequestForDebt: (Debt) -> MoneyChatTargetedPayRequest
    let refreshOnSuccess: () async -> Void
    var loadErrorMessage: String? = nil
    var onRetry: (() -> Void)? = nil

    @ViewBuilder
    var body: some View {
        if chatItems.isEmpty {
            if let loadErrorMessage {
                // A failed load must not read as an empty group.
                MoneyChatEmptyState(
                    title: "chats_load_failed".localized,
                    subtitle: loadErrorMessage,
                    actionTitle: onRetry == nil ? nil : "retry".localized,
                    action: onRetry
                )
            } else {
                MoneyChatEmptyState(
                    title: "label_no_activity".localized,
                    subtitle: "subtitle_no_activity".localized
                )
            }
        } else {
            LazyVStack(spacing: 14) {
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
                    case .bundle(let bundle):
                        MoneyChatNavigationBubble(
                            presentation: bundlePresentation(bundle),
                            destination: BundleDetailView(groupId: groupId, bundleId: bundle.id)
                        )
                    }
                }
            }
        }
    }
}
