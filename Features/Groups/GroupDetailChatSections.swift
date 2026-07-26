import SwiftUI

struct GroupDetailChatToolbarMenu: View {
    let groupId: Int
    let groupViewModel: GroupDetailViewModel
    let colorScheme: ColorScheme
    var isArchived: Bool = false
    var currentUserRole: GroupRole? = nil
    /// `groups.owner_id` — the column every owner-only policy on the server actually
    /// tests (`GroupPolicy::archive`, wepay dev app/Http/Policies/GroupPolicy.php:23-27).
    /// Nil until the group snapshot lands, in which case the membership role below
    /// stands in.
    var groupOwnerId: Int? = nil
    var currentUserId: Int? = nil
    var hasOtherActiveMembers: Bool = false
    let onArchiveGroup: () -> Void
    let onLeaveGroup: () -> Void
    var onOwnerLeaveBlocked: () -> Void = {}

    private var isOwner: Bool {
        if let groupOwnerId, let currentUserId {
            return groupOwnerId == currentUserId
        }
        return currentUserRole == .owner
    }

    var body: some View {
        HStack(spacing: AppSpacing.xSmall) {
            // "Who am I dealing with" is one labelled tap here, exactly as it
            // is in pair chat — not a discovery hidden inside an unnamed
            // ellipsis that also holds Archive and Leave.
            NavigationLink(
                destination: GroupDetailView(
                    groupId: groupId,
                    initialTitle: groupViewModel.group?.title
                )
            ) {
                toolbarGlyph("person.3.fill")
            }
            .accessibilityLabel("label_group_info".localized)

            // Archived groups are read-only server-side; offering mutating
            // actions here would just fail after the tap, and with nothing
            // left to offer the menu itself goes away.
            if !isArchived {
                Menu {
                    // Adding members is authorized with the OWNER-ONLY `archive`
                    // ability (wepay dev: AddGroupMemberController.php:25 →
                    // GroupPolicy::archive). The 403 it raises is Laravel's own and
                    // carries no `code`, so ErrorMessageResolver has nothing to
                    // localize and the refusal surfaces as "check your connection".
                    // A non-owner is never shown the entry point.
                    if isOwner {
                        Section {
                            NavigationLink(
                                destination: AddMembersView(groupId: groupId, groupViewModel: groupViewModel)
                            ) {
                                Label("menu_add_members".localized, systemImage: "person.badge.plus")
                            }
                        }
                    }

                    // Actions that change who can reach this group sit in
                    // their own block, so leaving is never the neighbour of
                    // an everyday "Add members" tap.
                    Section {
                        // The backend restricts archiving to the owner;
                        // showing the action to everyone just manufactures
                        // failing taps.
                        if isOwner {
                            Button(action: onArchiveGroup) {
                                Label("menu_archive_group".localized, systemImage: "archivebox")
                            }
                        }

                        if isOwner && hasOtherActiveMembers {
                            // The server refuses an owner's leave while other
                            // active members exist — explain the rule instead
                            // of no-op'ing.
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
                    toolbarGlyph("ellipsis")
                }
                .accessibilityLabel("menu_group_options".localized)
            }
        }
    }

    /// Bar glyphs carry a full 44pt target of their own: two of them now share
    /// the trailing slot.
    private func toolbarGlyph(_ systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.headline.weight(.semibold))
            .foregroundStyle(ChatPalette(colorScheme: colorScheme).textSecondary)
            .frame(width: AppIconSize.medium, height: AppIconSize.medium)
            .contentShape(Rectangle())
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
                // In a group the everyday act is splitting a shared cost, so Expense
                // stays at the top level and the specialist instruments (a plain
                // debt, a combined bill) nest behind "More ways to record…" — the
                // same two-primaries grammar the pair bar uses.
                MoneyChatTransactionAction(
                    id: "debt",
                    // One vocabulary across pair and group: intent ("Record a
                    // Debt"), not entity ("New Debt"), exactly as the pair bar
                    // reads so the label can't drift between the two surfaces.
                    title: "menu_new_debt_plain".localized,
                    systemImage: "banknote.fill",
                    isPrimary: false,
                    action: onCreateDebt
                ),
                MoneyChatTransactionAction(
                    id: "bundle",
                    title: "menu_new_bundle".localized,
                    systemImage: "square.stack.3d.up.fill",
                    isPrimary: false,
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
                // One key pair for one sentence: the pair chat and the group
                // chat say the same thing, so they must not drift apart in
                // two separate catalogs entries.
                MoneyChatEmptyState(
                    title: "chat_no_activity".localized,
                    subtitle: "chat_no_activity_desc".localized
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
