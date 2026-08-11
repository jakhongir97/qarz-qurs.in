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

            // The menu itself stays mounted whatever the group's status: only the
            // entries that WRITE to the group's ledger are archived-gated. Leaving
            // is not one of them — `LeaveGroupAction` checks membership, the row's
            // own status and the owner rule and never looks at `group.status`
            // (GroupPolicy::leave has no status check either), so hiding Leave with
            // the rest of the menu stranded every member in an archived group with
            // no way out of a thread they can no longer act in.
            Menu {
                // Adding members is authorized with the OWNER-ONLY `archive`
                // ability (wepay dev: AddGroupMemberController.php:25 →
                // GroupPolicy::archive). The 403 it raises is Laravel's own and
                // carries no `code`, so ErrorMessageResolver has nothing to
                // localize and the refusal surfaces as "check your connection".
                // A non-owner is never shown the entry point.
                if isOwner && !isArchived {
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
                    // The backend restricts archiving to the owner and to ACTIVE
                    // groups; showing the action to everyone, or on a group that is
                    // already archived, just manufactures failing taps.
                    if isOwner && !isArchived {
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
                // leads — but recording a plain debt is the same everyday act it is
                // in a 1:1 thread, and demoting it here put the identical action one
                // menu level deeper in a group than in a pair. It sits at the top
                // level on both surfaces now; only the combined bill nests behind
                // "More ways to record…".
                MoneyChatTransactionAction(
                    id: "debt",
                    // One vocabulary across pair and group: intent ("Record a
                    // Debt"), not entity ("New Debt"), exactly as the pair bar
                    // reads so the label can't drift between the two surfaces.
                    title: "menu_new_debt_plain".localized,
                    systemImage: "banknote.fill",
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
    /// The typed failure behind `loadErrorMessage`. Without it the banner would offer
    /// an unconditional Retry, which the contract's recovery grammar forbids for a 403
    /// (the answer will not change) and defers for a 429 (the server named a window).
    var loadErrorPayload: APIErrorPayload? = nil
    var onRetry: (() -> Void)? = nil
    /// The signed-in user's own cash handovers in this group that nobody has confirmed
    /// yet. A `CashPaymentRequest` carries only `scope_type`/`scope_id`, so this is a
    /// scope-level statement and deliberately not a per-bubble one.
    var pendingCashHandovers: [CashPaymentRequest] = []
    /// Payer identity + action for the handover card's Cancel control. Group
    /// scope had no retreat from a mistaken handover at all; pair scope always did.
    var currentUserId: Int? = nil
    var onCancelCashHandover: ((CashPaymentRequest) -> Void)? = nil
    var cancellingCashHandoverId: Int? = nil
    /// Used only when a handover row omits its own `currency_code`; never a default
    /// that could put a figure in the wrong currency.
    var fallbackCurrencyCode: String? = nil
    /// Handovers in this group awaiting **this** user's confirmation. Sourced from
    /// `GET /me/cash-payment-requests`, the only route that reaches a receiver at
    /// all — see `GroupDetailIncomingCashHandoverCard`.
    var incomingCashHandovers: [CashPaymentRequest] = []
    /// Who handed the cash over, resolved through the group's member list. Best
    /// effort: a row with no name still renders, it just says less.
    var incomingCashCounterpartyNames: [Int: String] = [:]
    /// The third argument is the dispute reason — empty for a confirm, and empty
    /// for a dispute the receiver chose not to explain.
    var onIncomingCashAction: ((CashPaymentRequestUserAction, CashPaymentRequest, String) -> Void)? = nil
    var incomingCashActionRequestId: Int? = nil
    /// §3 Duplicate: full models are in hand at this construction site, so both
    /// record kinds duplicate at full fidelity (split, shares, note, who-paid).
    var onDuplicateExpense: ((Expense) -> Void)? = nil
    var onDuplicateDebt: ((Debt) -> Void)? = nil

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            // A failure has to be visible even when the timeline already has content:
            // on a debt ledger, silently keeping yesterday's bubbles on screen presents
            // stale balances — and stale Pay buttons — as current. The banner sits above
            // the thread as a staleness notice; the thread below it stays readable.
            if let loadErrorMessage, !loadErrorMessage.isEmpty, !chatItems.isEmpty {
                AppErrorBanner(
                    message: loadErrorMessage,
                    onRetry: onRetry,
                    serverError: loadErrorPayload
                )
            }

            // Above the payer's own card: money waiting on the reader's decision
            // outranks a reminder that someone else has yet to make theirs.
            if !incomingCashHandovers.isEmpty {
                GroupDetailIncomingCashHandoverCard(
                    requests: incomingCashHandovers,
                    fallbackCurrencyCode: fallbackCurrencyCode,
                    currentUserId: currentUserId,
                    counterpartyNames: incomingCashCounterpartyNames,
                    onAction: onIncomingCashAction,
                    actionRequestId: incomingCashActionRequestId
                )
            }

            if !pendingCashHandovers.isEmpty {
                GroupDetailCashHandoverStatusCard(
                    requests: pendingCashHandovers,
                    fallbackCurrencyCode: fallbackCurrencyCode,
                    currentUserId: currentUserId,
                    onCancelRequest: onCancelCashHandover,
                    cancellingRequestId: cancellingCashHandoverId
                )
            }

            timeline
        }
    }

    @ViewBuilder
    private var timeline: some View {
        if chatItems.isEmpty {
            if let loadErrorMessage {
                // A failed load must not read as an empty group.
                MoneyChatEmptyState(
                    title: "chats_load_failed".localized,
                    subtitle: loadErrorMessage,
                    actionTitle: onRetry == nil || loadErrorPayload?.recovery.allowsRetry == false
                        ? nil
                        : "retry".localized,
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
                // Keyed on the item's own id, not its position: `MoneyChatTimelineItem`
                // already carries one that is unique across kinds, and under array
                // offsets a cancelled item mid-thread makes SwiftUI treat every card
                // below it as "same row, new content" — so the bubble's own
                // insert/remove transition would fire on the wrong card.
                ForEach(chatItems) { item in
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
                            onDuplicate: onDuplicateExpense.map { handler in
                                { handler(expense) }
                            },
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
                            onDuplicate: onDuplicateDebt.map { handler in
                                { handler(debt) }
                            },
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

/// Every group payment is a CASH handover, and until this session there was no trace of
/// one anywhere on the group screen: the payer requested it, the thread kept showing the
/// debt as owed, and the money sat in limbo with nothing on screen to name it.
///
/// The statement is deliberately made at scope level, not per bubble. A
/// `CashPaymentRequest` carries only `scope_type`/`scope_id` (there are no per-obligation
/// ids on the row), so the client genuinely cannot say WHICH debt or expense a pending
/// request reserves — claiming one would be a guess about money.
struct GroupDetailCashHandoverStatusCard: View {
    let requests: [CashPaymentRequest]
    var fallbackCurrencyCode: String? = nil
    /// Needed to tell the payer from anyone else: only the payer may cancel.
    var currentUserId: Int? = nil
    /// Nil leaves the card read-only, which is what it used to be everywhere.
    var onCancelRequest: ((CashPaymentRequest) -> Void)? = nil
    /// The row whose cancel is in flight, so the control can stop inviting a
    /// second tap on a money action.
    var cancellingRequestId: Int? = nil
    @State private var requestPendingCancelConfirmation: CashPaymentRequest?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Label {
                Text("pay_cash_confirmation_pending".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: "clock.badge.exclamationmark")
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
            }

            ForEach(requests) { request in
                // The date is the first thing to lose the width fight, and at an
                // accessibility size it lost all of it — the amount alone wants the
                // row. On its own line below it keeps every character, and the
                // figure keeps the priority it has always had while the two still
                // do share a row.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        amountLabel(for: request)
                            .layoutPriority(1)

                        Spacer(minLength: 0)

                        dateLabel(for: request, palette: palette)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        amountLabel(for: request)
                        dateLabel(for: request, palette: palette)
                    }
                }

                // Group scope had no retreat at all: a handover requested by
                // mistake stayed pending until this device forgot it, while pair
                // scope has offered Cancel all along through the history feed's
                // own action set. Same rule decides it — only the payer, and only
                // while the request is still live.
                if canCancel(request) {
                    Button(role: .destructive) {
                        requestPendingCancelConfirmation = request
                    } label: {
                        if cancellingRequestId == request.id {
                            ProgressView()
                        } else {
                            // Never a plain "Cancel" — see the note on
                            // CashPaymentRequestUserAction.title.
                            Text(CashPaymentRequestUserAction.cancel.title)
                                .font(.footnote.weight(.semibold))
                        }
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(AppColors.moneyNegative)
                    .disabled(cancellingRequestId != nil)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Text("pay_cash_confirmation_desc".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            // No client-side expiry claim belongs here any more:
            // `cash_payment_requests.expires_at` is never populated
            // (`ExecutePayCoreAction.php:297-309` omits it and no scheduler sweeps
            // it), and `GET /me/cash-payment-requests` now restores the account's
            // PENDING rows, so the app no longer has to vouch only for what this
            // device happened to see.
            Text("group_cash_handover_pending_hint".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.small, shadow: .none)
        // Not `.combine` any more: with a Cancel control inside, collapsing the
        // card into one element would bury a destructive money action.
        .accessibilityElement(children: .contain)
        .confirmationDialog(
            CashPaymentRequestUserAction.cancel.confirmationTitle,
            isPresented: cancelConfirmationPresented,
            titleVisibility: .visible
        ) {
            Button(CashPaymentRequestUserAction.cancel.title, role: .destructive) {
                guard let request = requestPendingCancelConfirmation else { return }
                requestPendingCancelConfirmation = nil
                onCancelRequest?(request)
            }
            Button("cancel".localized, role: .cancel) {
                requestPendingCancelConfirmation = nil
            }
        } message: {
            // Restates the money at stake rather than asking a generic question.
            Text(
                CashPaymentRequestUserAction.cancel.confirmationMessage(
                    amountText: requestPendingCancelConfirmation.flatMap(amountText(for:))
                )
            )
        }
    }

    /// The figure is the point of the row, so it leads — but only when the row
    /// itself names both the amount and a currency. A handover whose currency is
    /// unknown is stated without a number rather than being printed in a currency
    /// nobody chose.
    @ViewBuilder
    private func amountLabel(for request: CashPaymentRequest) -> some View {
        if let amountText = amountText(for: request) {
            Text(amountText)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    /// Only ever the server's own `requested_at`; a handover with no timestamp
    /// shows none rather than a synthesized "now".
    @ViewBuilder
    private func dateLabel(for request: CashPaymentRequest, palette: ChatPalette) -> some View {
        if let dateLabel = DateParser.shortDateLabel(from: request.requestedAt ?? request.createdAt) {
            Text(dateLabel)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
    }

    /// Only the payer, only while the request is still resolvable, and only when
    /// the host actually wired an action in.
    private func canCancel(_ request: CashPaymentRequest) -> Bool {
        guard onCancelRequest != nil else { return false }
        return CashPaymentRequestActionSupport
            .availableActions(for: request, currentUserId: currentUserId)
            .contains(.cancel)
    }

    private var cancelConfirmationPresented: Binding<Bool> {
        Binding(
            get: { requestPendingCancelConfirmation != nil },
            set: { isPresented in
                if !isPresented { requestPendingCancelConfirmation = nil }
            }
        )
    }

    private func amountText(for request: CashPaymentRequest) -> String? {
        guard let amount = request.amount else { return nil }
        guard let code = MoneyCodec.normalizedCurrencyCode(request.currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode) else {
            return nil
        }
        return MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }
}

/// The receiver's half of a group cash handover — the half that did not exist.
///
/// A group `POST /pay` settles nothing on its own: it opens one PENDING
/// `cash_payment_request` per creditor and reserves the obligation
/// (`PreviewPayCoreAction.php:322-328`), and only
/// `POST /cash-payment-requests/{id}/confirm|dispute` (`routes/api.php:364-369`)
/// closes it. But the rows are echoed to the **payer** alone
/// (`ExecutePayCoreAction.php:392-395`), and unlike pair scope there is no group
/// history route to re-emit them the way `GetPairHistoryAction.php:243-259` does.
/// So the group thread showed only the payer's own outgoing card, the receiver had
/// no surface anywhere that could reach either verb, and a group handover could
/// never be settled — the cash was gone and the debt stayed reserved with nobody
/// able to close it.
///
/// Which verbs a given reader gets is `CashPaymentRequestActionSupport`'s answer,
/// exactly as in the pair thread and the Activity inbox. Deriving it here as
/// "receiver, so confirm and dispute" would be a fourth copy of a money rule that
/// already has one home.
struct GroupDetailIncomingCashHandoverCard: View {
    let requests: [CashPaymentRequest]
    var fallbackCurrencyCode: String? = nil
    var currentUserId: Int? = nil
    var counterpartyNames: [Int: String] = [:]
    /// Nil leaves the card read-only, which is still better than absent: it at
    /// least tells the receiver that cash is waiting on them.
    var onAction: ((CashPaymentRequestUserAction, CashPaymentRequest, String) -> Void)? = nil
    /// The row whose confirm or dispute is in flight, so the pill that was
    /// pressed is the one that spins and the rest stop inviting a second tap.
    var actionRequestId: Int? = nil

    @State private var pendingAction: CashPaymentRequestUserAction?
    @State private var pendingRequest: CashPaymentRequest?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Label {
                Text("group_cash_handover_incoming_title".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: "banknote.fill")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.primary)
            }

            ForEach(requests) { request in
                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    // Who handed it over leads: "Cash payment" alone cannot tell
                    // two handovers in the same group apart, and the reader is
                    // about to swear one of them happened.
                    Text(headline(for: request))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    // Same width rule as the payer's card below: the date is the
                    // first thing to lose the row, and at an accessibility size it
                    // lost all of it.
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                            amountLabel(for: request)
                                .layoutPriority(1)

                            Spacer(minLength: 0)

                            dateLabel(for: request, palette: palette)
                        }

                        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                            amountLabel(for: request)
                            dateLabel(for: request, palette: palette)
                        }
                    }

                    let actions = availableActions(for: request)
                    if !actions.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: AppSpacing.small) {
                                actionButtons(actions, for: request, expand: false)
                            }

                            VStack(spacing: AppSpacing.small) {
                                actionButtons(actions, for: request, expand: true)
                            }
                        }
                        .padding(.top, AppSpacing.xSmall)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Text("activity_cash_receiver_hint".localized)
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.small, shadow: .none)
        // Never `.combine`: the confirm and dispute controls inside are the point
        // of the card and must stay individually reachable.
        .accessibilityElement(children: .contain)
        .confirmationDialog(
            pendingAction?.confirmationTitle ?? "",
            isPresented: confirmationPresented,
            titleVisibility: .visible
        ) {
            if let action = pendingAction {
                Button(action.title, role: action == .confirm ? nil : .destructive) {
                    performConfirmedAction(action)
                }
            }
            Button("cancel".localized, role: .cancel) { clearPending() }
        } message: {
            Text(confirmationMessageText)
        }
        // Dispute is terminal and has no appeal, so it is the one action that
        // asks the receiver for their own words before it fires.
        .cashDisputeReasonAlert(
            isPresented: disputePresented,
            message: confirmationMessageText
        ) { reason in
            performConfirmedDispute(reason: reason)
        }
    }

    @ViewBuilder
    private func actionButtons(
        _ actions: [CashPaymentRequestUserAction],
        for request: CashPaymentRequest,
        expand: Bool
    ) -> some View {
        ForEach(actions) { action in
            let isPerforming = actionRequestId == request.id
            Button {
                pendingAction = action
                pendingRequest = request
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
                .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
                .frame(maxWidth: expand ? .infinity : nil)
                .background(action == .confirm ? AppColors.primary : AppColors.secondaryBackground)
                .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            // A disabled pill that renders exactly like an enabled one turns a
            // blocked tap into a bug report on a money action.
            .disabled(onAction == nil || actionRequestId != nil)
            .opacity(actionRequestId != nil && !isPerforming ? 0.4 : 1)
            .animation(AppMotion.standard, value: actionRequestId)
            .accessibilityIdentifier("group_cash_request_\(action.rawValue)")
        }
    }

    @ViewBuilder
    private func amountLabel(for request: CashPaymentRequest) -> some View {
        if let amountText = amountText(for: request) {
            Text(amountText)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    @ViewBuilder
    private func dateLabel(for request: CashPaymentRequest, palette: ChatPalette) -> some View {
        if let dateLabel = DateParser.shortDateLabel(from: request.requestedAt ?? request.createdAt) {
            Text(dateLabel)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .lineLimit(1)
        }
    }

    private func availableActions(for request: CashPaymentRequest) -> [CashPaymentRequestUserAction] {
        CashPaymentRequestActionSupport.availableActions(
            for: request,
            currentUserId: currentUserId
        )
    }

    private func headline(for request: CashPaymentRequest) -> String {
        guard let name = counterpartyNames[request.id]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else {
            return "type_cash_payment".localized
        }
        return String(format: "activity_cash_from_named".localized, name)
    }

    /// The figure the receiver is being asked to swear to, at the precision the
    /// row carries it — a terminal action must never be taken against a sum the
    /// reader cannot see, and one group can hold several handovers at once.
    private var confirmationMessageText: String {
        guard let action = pendingAction else { return "" }
        guard let request = pendingRequest else { return action.confirmationMessage }

        let amount = PayFlowComponentSupport.cashRequestAmountText(
            request,
            fallbackCurrencyCode: request.currencyCode ?? fallbackCurrencyCode ?? "UZS"
        )

        guard action == .confirm else {
            return action.confirmationMessage(amountText: amount)
        }

        switch (amount, counterpartyNames[request.id]) {
        case let (amount?, name?):
            return String(format: "cash_request_confirm_message_detail".localized, amount, name)
        case let (amount?, nil):
            return String(format: "cash_request_confirm_message_amount".localized, amount)
        default:
            return action.confirmationMessage
        }
    }

    private var confirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingAction != nil && pendingAction != .dispute && pendingRequest != nil },
            set: { isPresented in
                if !isPresented { clearPending() }
            }
        )
    }

    private var disputePresented: Binding<Bool> {
        Binding(
            get: { pendingAction == .dispute && pendingRequest != nil },
            set: { isPresented in
                if !isPresented { clearPending() }
            }
        )
    }

    private func performConfirmedAction(_ action: CashPaymentRequestUserAction) {
        guard let request = pendingRequest else { return }
        clearPending()
        onAction?(action, request, "")
    }

    private func performConfirmedDispute(reason: String) {
        guard let request = pendingRequest else { return }
        clearPending()
        onAction?(.dispute, request, reason)
    }

    private func clearPending() {
        pendingAction = nil
        pendingRequest = nil
    }

    private func amountText(for request: CashPaymentRequest) -> String? {
        guard let amount = request.amount else { return nil }
        guard let code = MoneyCodec.normalizedCurrencyCode(request.currencyCode)
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode) else {
            return nil
        }
        return MoneyCodec.currencyString(fromMinorUnits: amount, code: code)
    }
}
