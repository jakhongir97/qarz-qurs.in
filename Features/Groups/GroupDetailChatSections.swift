import SwiftUI

struct GroupDetailChatToolbarMenu: View {
    let groupId: Int
    let groupViewModel: GroupDetailViewModel
    let colorScheme: ColorScheme
    let archiveGroup: () async -> Void
    let leaveGroup: () async -> Void

    var body: some View {
        Menu {
            NavigationLink(destination: GroupDetailView(groupId: groupId)) {
                Label("label_group_info".localized, systemImage: "person.3")
            }

            NavigationLink(destination: AddMembersView(groupId: groupId, groupViewModel: groupViewModel)) {
                Label("menu_add_members".localized, systemImage: "person.badge.plus")
            }

            Button {
                Task {
                    await archiveGroup()
                }
            } label: {
                Label("menu_archive_group".localized, systemImage: "archivebox")
            }

            Button(role: .destructive) {
                Task {
                    await leaveGroup()
                }
            } label: {
                Label("menu_leave_group".localized, systemImage: "rectangle.portrait.and.arrow.right")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
                .appToolbarGlassIconStyle()
        }
        .buttonStyle(.plain)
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

struct GroupDetailChatComposerBar: View {
    @Binding var draftMessage: String
    let suggestion: String
    let onCreateExpense: () -> Void
    let onCreateDebt: () -> Void
    let onCreateBundle: () -> Void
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
                    id: "bundle",
                    title: "menu_new_bundle".localized,
                    systemImage: "square.stack.3d.up.fill",
                    action: onCreateBundle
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

    @ViewBuilder
    var body: some View {
        if chatItems.isEmpty {
            MoneyChatEmptyState(
                title: "label_no_activity".localized,
                subtitle: "subtitle_no_activity".localized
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
