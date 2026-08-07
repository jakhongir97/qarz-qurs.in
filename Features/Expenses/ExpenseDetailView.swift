import SwiftUI
import UIKit

struct ExpenseDetailView: View {
    let scope: ScopeContext
    let expenseId: Int
    private let seedExpense: Expense?
    @StateObject private var viewModel: ExpensesViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var showPaymentSheet = false
    @State private var showDeleteConfirmation = false
    @State private var showRejectConfirmation = false

    init(scope: ScopeContext, expense: Expense) {
        self.init(scope: scope, expenseId: expense.id, seedExpense: expense)
    }

    init(scope: ScopeContext, expenseId: Int, seedExpense: Expense? = nil) {
        self.scope = scope
        self.expenseId = expenseId
        self.seedExpense = seedExpense
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: scope))
    }

    /// Tags the report for the moderator. The server defaults it to `pair`, so
    /// this only has to be right for the group case.
    private var reportContext: ReportContext {
        if case .group = scope { return .group }
        return .pair
    }

    private var currentExpense: Expense? {
        viewModel.selectedExpense ?? seedExpense
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    var body: some View {
        ZStack {
            ChatBackground()

            if viewModel.isLoading && currentExpense == nil {
                ExpenseDetailLoadingSkeleton()
            } else if let currentExpense {
                ScrollView {
                    ExpenseDetailContent(
                        expense: currentExpense,
                        scope: scope,
                        currentUserId: currentUserId,
                        nextStep: expenseNextStep(for: currentExpense.status),
                        isLoading: viewModel.isLoading,
                        notice: expenseNotice(currentExpense),
                        errorMessage: viewModel.errorMessage,
                        onAccept: { document in
                            Task {
                                // Accepting the terms is a positive, committed
                                // outcome; confirm it with a success tap.
                                if await viewModel.decideExpenseParticipant(
                                    expenseId: currentExpense.id,
                                    request: .accept(documentHash: document.contentHash)
                                ) {
                                    AppHaptics.success()
                                }
                            }
                        },
                        onReject: { showRejectConfirmation = true }
                    )

                    // The visible flag, for the same reason as on
                    // `DebtDetailView`: a tap on a 1:1 timeline row lands here,
                    // and `ChatItemSummarySheet`'s Report control is only ever
                    // raised from the interactive bubble a pair thread does not
                    // render while the history endpoint is healthy.
                    ReportContentButton(
                        target: ReportContentTarget(
                            reportableType: .expense,
                            reportableId: currentExpense.id,
                            context: reportContext,
                            subject: currentExpense.title
                        )
                    )
                    .appScreenGutter()
                    .padding(.top, AppSpacing.large)
                    .padding(.bottom, AppSpacing.medium)
                }
                .appBoundedScroll()
                .refreshable {
                    await viewModel.fetchExpenseDetails(expenseId: expenseId)
                }
            } else {
                // Failure must never dead-end on the screen title: show the
                // resolved error plus a Retry that re-runs the fetch,
                // mirroring the bundle-detail unavailable pattern.
                ExpenseDetailUnavailableState(errorMessage: viewModel.errorMessage) {
                    Task { await viewModel.fetchExpenseDetails(expenseId: expenseId) }
                }
            }
        }
        .navigationTitle("expense_details".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let currentExpense {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            UIPasteboard.general.string = ExpenseAmountPresentationSupport.primaryAmountText(for: currentExpense)
                        } label: {
                            Label("copy_amount".localized, systemImage: "doc.on.doc")
                        }

                        if canDeleteDraftExpense(currentExpense) {
                            Button(role: .destructive) {
                                showDeleteConfirmation = true
                            } label: {
                                Label("expense_delete_draft".localized, systemImage: "trash")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    // An icon-only menu has no accessible name, so VoiceOver read
                    // the SF Symbol's own English description — on the sole route
                    // to this screen's destructive action.
                    .accessibilityLabel("expense_more_actions".localized)
                    .disabled(viewModel.isLoading)
                }
            }
        }
        .sheet(isPresented: $showPaymentSheet, onDismiss: {
            Task {
                await viewModel.fetchExpenseDetails(expenseId: expenseId)
            }
        }) {
            if let currentExpense {
                PayFlowView(
                    scope: scope,
                    allowTargetSelection: false,
                    defaultAmount: suggestedPayAmount,
                    defaultMode: .target,
                    fixedTarget: PayTarget(sourceType: .expense, sourceId: currentExpense.id),
                    defaultPayCurrencyCode: currentExpense.currencyCode,
                    defaultSourceCurrencyCode: currentExpense.currencyCode
                )
            }
        }
        .confirmationDialog(
            "expense_delete_draft_confirmation".localized,
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("expense_delete_draft".localized, role: .destructive) {
                Task { await deleteDraftExpense() }
            }
            Button("cancel".localized, role: .cancel) {}
        }
        // Rejecting is irreversible for this participant — the server answers
        // `expense.participant_decision_closed` on any second attempt — so it
        // gets at least the friction the far milder draft deletion already has,
        // exactly as DebtDetailView gates the identical decision.
        .confirmationDialog(
            "expense_reject_confirm_title".localized,
            isPresented: $showRejectConfirmation,
            titleVisibility: .visible
        ) {
            Button("button_reject".localized, role: .destructive) {
                Task { await rejectExpense() }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("expense_reject_confirm_message".localized)
        }
        .task {
            await viewModel.fetchExpenseDetails(expenseId: expenseId)
        }
    }

    private func expenseNextStep(for status: ExpenseStatus?) -> ExpenseDetailNextStep? {
        guard let currentExpense else { return nil }
        // A status this build does not know (handoff §19.1): no next-step CTA.
        // Offering finalize or pay under a state the app cannot name would act
        // on a guess about money.
        guard let status else { return nil }

        switch status {
        case .draft:
            guard currentExpense.creatorId == currentUserId else { return nil }
            return ExpenseDetailNextStep(
                subtitle: "finalize_desc".localized,
                buttonTitle: "finalize_expense".localized,
                action: { Task { if await viewModel.finalizeExpense(expenseId: currentExpense.id) { AppHaptics.success() } } }
            )
        case .finalized:
            guard suggestedPayAmount != nil else { return nil }
            return ExpenseDetailNextStep(
                subtitle: "make_payment_desc".localized,
                buttonTitle: "make_payment".localized,
                action: { showPaymentSheet = true }
            )
        case .partiallyAccepted:
            guard suggestedPayAmount != nil else { return nil }
            return ExpenseDetailNextStep(
                subtitle: "make_payment_desc".localized,
                buttonTitle: "make_payment".localized,
                action: { showPaymentSheet = true }
            )
        case .approvalPending, .rejected:
            return nil
        case .settled:
            guard currentExpense.creatorId == currentUserId else { return nil }
            return ExpenseDetailNextStep(
                subtitle: "close_desc".localized,
                buttonTitle: "close_expense".localized,
                action: { Task { if await viewModel.closeExpense(expenseId: currentExpense.id) { AppHaptics.success() } } }
            )
        case .closed:
            return nil
        }
    }

    private func expenseNotice(_ expense: Expense) -> ExpenseDetailNotice? {
        // A draft has no acceptance card any more (it could only 409) and the
        // finalize block is creator-only, so a participant opening a draft would
        // otherwise be told nothing at all about why the screen has no action.
        if expense.status == .draft && expense.creatorId != currentUserId {
            return ExpenseDetailNotice(
                message: "meta_waiting_finalize".localized,
                systemImage: "clock.fill"
            )
        }
        if expense.status == .closed {
            return ExpenseDetailNotice(
                message: "expense_closed_message".localized,
                systemImage: "checkmark.circle.fill"
            )
        }
        // Attaching an expense to a bundle deletes its per-expense obligations —
        // payments land on the bundle's own EXPENSE_BUNDLE obligations instead
        // (Features/Bundles/BundleDetailSupport.swift:200-208) — so
        // ShowExpenseCoreAction returns `obligations: []` for every bundled
        // expense. Falling through to the "nothing unpaid" line with a finished
        // checkmark would tell a payer their share is settled when the money has
        // merely moved to the bundle, so this case is claimed first and wears a
        // bundle glyph rather than a checkmark.
        if expense.bundleId != nil {
            return ExpenseDetailNotice(
                message: "expense_moved_to_bundle_notice".localized,
                systemImage: "square.stack.3d.up.fill"
            )
        }
        // "Nothing unpaid for you" is a statement about money, and the seed this
        // screen can be pushed with carries no `obligations` key at all — an
        // absent list is not an empty one. Only assert it once a detail payload
        // has actually been decoded; the seeded content itself still renders.
        if expense.status == .finalized && suggestedPayAmount == nil && viewModel.hasLoadedExpenseDetails {
            return ExpenseDetailNotice(
                message: "no_open_obligations".localized,
                systemImage: "checkmark.circle.fill"
            )
        }
        return nil
    }

    /// `DeleteExpenseCoreAction` refuses anything but an obligation-free draft
    /// owned by the caller (403 `expense.only_creator_allowed`, 409
    /// `expense.not_draft`, 409 `expense.delete_has_obligations`). The last
    /// guard was missing, so the menu could offer a delete that must 409.
    private func canDeleteDraftExpense(_ expense: Expense) -> Bool {
        expense.status == .draft
            && expense.creatorId == currentUserId
            && (expense.obligations ?? []).isEmpty
    }

    /// A refused rejection was previously silent while its acceptance twin taps
    /// on success, so the failure gets the matching error tap; the message
    /// itself still lands in the inline error banner.
    private func rejectExpense() async {
        guard let currentExpense else { return }
        if await viewModel.decideExpenseParticipant(
            expenseId: currentExpense.id,
            request: .reject()
        ) == false {
            AppHaptics.error()
        }
    }

    private func deleteDraftExpense() async {
        guard let currentExpense, canDeleteDraftExpense(currentExpense) else { return }
        if await viewModel.deleteDraftExpense(expenseId: currentExpense.id) {
            dismiss()
        }
    }

    private var suggestedPayAmount: Int? {
        guard let currentExpense else { return nil }
        guard let currentUserId else { return nil }
        guard let obligations = currentExpense.obligations, !obligations.isEmpty else { return nil }
        let remaining = obligations.reduce(0) { partial, obligation in
            guard obligation.debtorId == currentUserId || obligation.fromUserId == currentUserId else {
                return partial
            }
            let outstanding = obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0)
            return partial + max(outstanding, 0)
        }
        return remaining > 0 ? remaining : nil
    }
}

private struct ExpenseDetailNextStep {
    let subtitle: String
    let buttonTitle: String
    let action: () -> Void
}

/// A non-blocking status line under the detail body. The glyph is part of the
/// message: the checkmark belongs to states that are genuinely finished, and a
/// "waiting on someone else" line must not wear it.
private struct ExpenseDetailNotice {
    let message: String
    let systemImage: String
}

/// Loading placeholder shaped like the content it precedes (near-black hero
/// block plus row capsules), sharing the skeleton vocabulary of
/// `BundleDetailLoadingSkeleton` and `GroupDetailLoadingSkeleton`. A lone
/// unlabeled spinner announced only "In progress" to VoiceOver and gave the
/// screen a second, silent loading language.
private struct ExpenseDetailLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xxLarge) {
            RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous)
                .fill(AppColors.primary.opacity(0.88))
                .frame(height: 224)

            VStack(spacing: AppSpacing.medium) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                        .fill(palette.surfaceAlt)
                        .frame(height: 64)
                }
            }
        }
        .appScreenGutter(top: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(isDimmed ? 0.6 : 1)
        // WCAG 2.3.3: a forever-looping shimmer becomes a still, redacted
        // skeleton under Reduce Motion, matching GroupDetailLoadingSkeleton.
        // The latch has to be gated too — animating nothing would still snap the
        // whole screen to 0.6 opacity in one frame.
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}

/// Failure state for a detail record that could not be loaded: a transient
/// load error gets the resolved message plus Retry; only a genuinely missing
/// expense (no error to recover from) says "not found".
private struct ExpenseDetailUnavailableState: View {
    let errorMessage: String?
    let onRetry: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let transientMessage = errorMessage.flatMap {
            $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0
        }

        VStack(spacing: AppSpacing.large) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 58, height: 58)

                Image(systemName: transientMessage != nil ? "arrow.clockwise" : "questionmark.folder")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
            }

            Text(transientMessage ?? "expense_not_found".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if transientMessage != nil {
                Button {
                    onRetry()
                } label: {
                    Text("retry".localized)
                        .font(.headline.weight(.semibold))
                }
                .buttonStyle(.appPrimary())
            }
        }
        .appScreenGutter()
        .frame(maxWidth: 420)
    }
}

private struct ExpenseDetailContent: View {
    let expense: Expense
    let scope: ScopeContext
    let currentUserId: Int?
    let nextStep: ExpenseDetailNextStep?
    let isLoading: Bool
    let notice: ExpenseDetailNotice?
    let errorMessage: String?
    let onAccept: (ObligationAcceptanceDocument) -> Void
    let onReject: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.xxLarge) {
            ExpenseDetailHeroCard(expense: expense)

            // Same overdue line, same wording, same severity ladder as the debt
            // detail screen — the payload carries the block on expenses too.
            if let overdue = ObligationOverduePresentation.make(from: expense.overdue) {
                ObligationOverdueBanner(presentation: overdue)
            }

            ExpenseDetailFactsSection(expense: expense, scope: scope)

            if let participants = expense.participants, !participants.isEmpty {
                ExpenseDetailParticipantsSection(participants: participants, currencyCode: expense.currencyCode)
            }

            if let obligations = expense.obligations, !obligations.isEmpty {
                ExpenseDetailObligationsSection(
                    obligations: obligations,
                    participants: expense.participants ?? [],
                    currentUserId: currentUserId,
                    fallbackCurrencyCode: expense.currencyCode
                )
            }

            // The acceptance card is gated on the expense being out of draft.
            // `acceptance_document` is built from nothing but the viewer's PENDING
            // participant row (ShowExpenseCoreAction.php:56-59), so the server
            // serves it on DRAFTS too — while
            // DecideExpenseParticipantAction.php:72-77 refuses every decision on a
            // draft with 409 `expense.not_finalized`. Un-gated, the card offered
            // an Accept and a Reject that could only ever fail.
            //
            // A KNOWN status, positively: `nil != .draft` is true, and a
            // legally-framed "I accept this obligation" card must not be offered
            // under a money state the app cannot name — the same rule
            // `DebtDetailSnapshot.acceptanceDocument` states for the debt side.
            if let document = expense.acceptanceDocument,
               let status = expense.status, status != .draft {
                ExpenseAcceptanceDocumentCard(
                    document: document,
                    isLoading: isLoading,
                    onAccept: { onAccept(document) },
                    onReject: onReject
                )
            } else if let nextStep {
                ExpenseNextStepSection(nextStep: nextStep, isLoading: isLoading)
            }

            if let notice {
                Label(notice.message, systemImage: notice.systemImage)
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let errorMessage,
               !errorMessage.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                AppErrorBanner(message: errorMessage)
            }
        }
        .appScreenGutter(top: true)
        .padding(.bottom, 40)
    }
}

private struct ExpenseDetailHeroCard: View {
    let expense: Expense

    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize: CGFloat = 46

    private var paidText: String {
        ExpenseAmountPresentationSupport.amountText(expense.totalPaid, currencyCode: expense.currencyCode)
    }

    private var remainingText: String {
        ExpenseAmountPresentationSupport.amountText(
            expense.remainingAmount ?? max(expense.plannedAmount - expense.totalPaid, 0),
            currencyCode: expense.currencyCode
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            HStack(spacing: AppSpacing.medium) {
                // No pill at all for a status this build does not know
                // (handoff §19.1) — same rule as `PairBorrowRequestCard`.
                if let statusTitle = expense.status?.title {
                    Label(statusTitle, systemImage: statusIcon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(expense.status == .rejected ? AppColors.error : AppColors.primary)
                        // A long localized status (uz "Tasdiqlash kutilmoqda")
                        // must not wrap into a two-line stack inside the capsule;
                        // keep it on one line and let it shrink a touch on the
                        // narrowest phones before the icon.
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        // The status glyph tracks the lifecycle (pencil → clock →
                        // checkmark → lock); cross-fade it as the state advances.
                        .expenseSymbolReplaceTransition()
                        .padding(.horizontal, AppSpacing.medium)
                        .padding(.vertical, AppSpacing.small)
                        .background(AppColors.onPrimary, in: Capsule())
                }

                Spacer(minLength: AppSpacing.small)

                Image(systemName: "cart.fill")
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .background(
                        AppColors.onPrimary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(expense.title)
                    .font(.title.weight(.bold))
                    .foregroundStyle(AppColors.onPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
                    .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppColors.onPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                    .numericMoney(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
                    .accessibilityLabel("planned_amount_label".localized)
                    // A label alone replaces the spoken text — the amount
                    // itself must be the value.
                    .accessibilityValue(ExpenseAmountPresentationSupport.primaryAmountText(for: expense))
            }

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.large) {
                    ExpenseHeroStat(title: "label_paid".localized, value: paidText)
                    ExpenseHeroStat(title: "remaining_label".localized, value: remainingText)
                }

                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    ExpenseHeroStat(title: "label_paid".localized, value: paidText)
                    ExpenseHeroStat(title: "remaining_label".localized, value: remainingText)
                }
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
    }

    private var statusIcon: String {
        switch expense.status {
        case .draft: return "pencil"
        case .finalized, .partiallyAccepted, .approvalPending: return "clock.fill"
        case .settled: return "checkmark"
        case .closed: return "lock.fill"
        case .rejected: return "xmark"
        // Unreachable in practice — the pill is hidden for a status this build
        // does not know — but the honest glyph is a question mark.
        case nil: return "questionmark"
        }
    }
}

private struct ExpenseHeroStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.68))
                // Two of these sit side by side; a long localized caption that
                // wraps to two lines would push the paired values out of
                // vertical alignment. Keep the caption to one line.
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(value)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .numericMoney(value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ExpenseDetailFactsSection: View {
    let expense: Expense
    let scope: ScopeContext

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "expense_details".localized)
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                // The row goes missing for a split type this build does not
                // know (handoff §19.1) — a wrong claim about how the money
                // divides is worse than no row.
                if let splitTypeTitle = expense.splitType?.title {
                    DetailFactRow(title: "split_type".localized, value: splitTypeTitle)
                }

                // The creator's own words about what this was for. It is on the
                // wire on every expense payload and the list rows render it, but
                // this screen — the one place with room for it, and the same text
                // the acceptance document carries
                // (BuildObligationAcceptanceDocumentAction.php:172) — dropped it.
                if let note = cleaned(expense.note) {
                    Divider()
                    DetailFactRow(title: "label_note".localized, value: note)
                }

                // Where the obligations for this expense actually live. Only a
                // group can own a bundle, and BundleDetailView needs the group
                // id — a pair-scoped expense can carry no bundle, so the row is
                // gated on the scope rather than on `bundleId` alone.
                if let bundleId = expense.bundleId, case .group(let groupId) = scope {
                    Divider()
                    DetailFactNavigationRow(
                        title: "type_bundle".localized,
                        value: String(format: "format_bundle_id".localized, bundleId),
                        destination: BundleDetailView(groupId: groupId, bundleId: bundleId)
                    )
                }

                if let period = cleaned(expense.period) {
                    Divider()
                    DetailFactRow(title: "label_period".localized, value: period)
                }

                if let dueDate = cleaned(expense.dueDate) {
                    Divider()
                    DetailFactRow(title: "label_due_date".localized, value: dueDate)
                }

                // Legal-evidence mode. Group scope switches it on by default
                // (config/obligations.php:25 `group_required` = true), so most
                // expenses record consent against binding terms and the screen
                // said nothing about it. Surfaced only when true: the flag is
                // read-only here — the client never offers it as a toggle,
                // because CreateExpenseController.php:156 validates it as
                // `['sometimes','accepted']` and a `false` is a 422 — so the row's
                // presence is the whole statement and its absence is not a claim
                // that terms are non-binding.
                if expense.legalizationRequested == true {
                    Divider()
                    ExpenseLegalizationRow()
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }

    private func cleaned(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// The legal-evidence marker for `legalization_requested`. It is a label rather
/// than a fact row because the flag has no honest second column: the app has no
/// yes/no vocabulary of its own, and rendering a raw "true" would be worse than
/// the sealed badge that says the obligation terms are recorded.
private struct ExpenseLegalizationRow: View {
    var body: some View {
        Label("obligation_terms".localized, systemImage: "checkmark.seal.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppColors.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, AppSpacing.large)
    }
}

private struct DetailFactRow: View {
    let title: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.large) {
                label
                Spacer(minLength: AppSpacing.large)
                detail
                    .multilineTextAlignment(.trailing)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                label
                detail
                    .multilineTextAlignment(.leading)
            }
        }
        .padding(.vertical, AppSpacing.large)
    }

    private var label: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(AppColors.textSecondary)
    }

    private var detail: some View {
        Text(value)
            .font(.body.weight(.semibold))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The same label/value pair as `DetailFactRow`, but the whole row is the tap
/// target. `DetailFactRow` is a plain text pair with no gesture of its own, so a
/// fact that points somewhere needs this variant — and the chevron is what tells
/// the reader the row leads anywhere at all.
private struct DetailFactNavigationRow<Destination: View>: View {
    let title: String
    let value: String
    let destination: Destination

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                DetailFactRow(title: title, value: value)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
            }
        }
        .buttonStyle(.plain)
    }
}

private struct ExpenseDetailParticipantsSection: View {
    let participants: [ExpenseParticipant]
    let currencyCode: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "participants".localized, count: participants.count)
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(participants.enumerated()), id: \.element.id) { index, participant in
                    ExpenseParticipantRow(participant: participant, currencyCode: currencyCode)
                    if index < participants.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct ExpenseParticipantRow: View {
    let participant: ExpenseParticipant
    let currencyCode: String?

    var body: some View {
        // A name and the share it owes are two columns only while both fit. At
        // accessibility sizes the share drops under the name, full width, rather
        // than the two of them dividing a row neither can live in.
        AppAdaptiveMoneyRow(verticalAlignment: .center) {
            HStack(spacing: AppSpacing.medium) {
                AppAvatar(name: displayName)

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text(displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)

                    // Knowing the expense is "partially accepted" is useless
                    // without knowing whom to chase; red is reserved for the one
                    // status that actually blocks.
                    if let status = participant.status {
                        Text(status.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(
                                status == .rejected ? AppColors.error : AppColors.textSecondary
                            )
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } trailing: { _ in
            // One figure, so it has no column of its own to align and the row's
            // handed alignment is discarded.
            if let shareAmount = participant.shareAmount {
                Text(ExpenseAmountPresentationSupport.amountText(shareAmount, currencyCode: currencyCode))
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .numericMoney(ExpenseAmountPresentationSupport.amountText(shareAmount, currencyCode: currencyCode))
            }
        }
        .padding(.vertical, AppSpacing.medium)
    }

    private var displayName: String {
        let name = participant.fullName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return name.isEmpty ? "member".localized : name
    }
}

/// Who owes what on this expense — NOT its payment history.
///
/// The rows come from `expense.obligations` and their figure is the OUTSTANDING
/// amount (`remaining_amount`, ShowExpenseCoreAction.php:102), so the old
/// "Payments (N)" heading read as a list of money already handed over and made a
/// brand-new expense look fully paid. The real payments endpoint is a separate
/// call (ListExpensePaymentsCoreAction) and is deliberately not wired here.
private struct ExpenseDetailObligationsSection: View {
    let obligations: [ObligationSnapshot]
    let participants: [ExpenseParticipant]
    let currentUserId: Int?
    let fallbackCurrencyCode: String?

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "section_obligations".localized, count: obligations.count)
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(obligations.enumerated()), id: \.element.id) { index, obligation in
                    ExpenseObligationRow(
                        sequence: index + 1,
                        obligation: obligation,
                        participants: participants,
                        currentUserId: currentUserId,
                        fallbackCurrencyCode: fallbackCurrencyCode
                    )
                    if index < obligations.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct ExpenseObligationRow: View {
    let sequence: Int
    let obligation: ObligationSnapshot
    let participants: [ExpenseParticipant]
    let currentUserId: Int?
    let fallbackCurrencyCode: String?

    /// Open points outward, settled gets the checkmark, and a status this build
    /// does not know (handoff §19.1) gets the question mark — the checkmark
    /// would claim money moved that may not have.
    private var obligationGlyph: String {
        switch obligation.status {
        case .open: return "arrow.up.right"
        case .settled, .closed: return "checkmark"
        case nil: return "questionmark"
        }
    }

    var body: some View {
        // "You → Ali" is a sentence and the outstanding sum is a figure; beside
        // each other at an accessibility size neither survives, so the figure
        // takes its own full-width line under the pair it belongs to.
        AppAdaptiveMoneyRow(verticalAlignment: .center) {
            HStack(spacing: AppSpacing.medium) {
                // Unknown status (handoff §19.1) gets the question mark: the
                // checkmark would claim the leg settled.
                Image(systemName: obligationGlyph)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
                    // The glyph flips as a payment settles; cross-fade the two
                    // marks instead of hard-swapping them.
                    .expenseSymbolReplaceTransition()
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .background(
                        AppColors.primary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    // No line at all for a status this build does not know.
                    if let statusTitle = obligation.status?.title {
                        Text(statusTitle)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
        } trailing: { _ in
            // One figure, so it has no column of its own to align.
            Text(amountText)
                .font(.body.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .numericMoney(amountText)
        }
        .padding(.vertical, AppSpacing.medium)
    }

    /// Who pays whom is the row's whole point — the sequence number only
    /// survives as a fallback when neither side of the obligation resolves to
    /// a name we can show.
    private var title: String {
        guard let debtor = name(for: obligation.debtorId ?? obligation.fromUserId),
              let creditor = name(for: obligation.creditorId ?? obligation.toUserId) else {
            return "\("label_obligation".localized) \(sequence)"
        }
        return String(format: "payment_direction_format".localized, debtor, creditor)
    }

    private func name(for userId: Int?) -> String? {
        guard let userId else { return nil }
        if let currentUserId, userId == currentUserId { return "you".localized }
        let resolved = participants
            .first { $0.userId == userId }?
            .fullName?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let resolved, !resolved.isEmpty else { return nil }
        return resolved
    }

    private var amountText: String {
        ExpenseAmountPresentationSupport.amountText(
            obligation.remainingAmount ?? obligation.amount,
            currencyCode: obligation.currencyCode ?? fallbackCurrencyCode
        )
    }
}

private struct ExpenseNextStepSection: View {
    let nextStep: ExpenseDetailNextStep
    let isLoading: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text(nextStep.subtitle)
                .font(.body)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: nextStep.action) {
                HStack(spacing: AppSpacing.small) {
                    if isLoading {
                        ProgressView()
                    }
                    Text(nextStep.buttonTitle)
                        .font(.headline.weight(.semibold))
                }
            }
            .buttonStyle(.appPrimary(isLoading: isLoading))
            .disabled(isLoading)
        }
    }
}

private struct ExpenseAcceptanceDocumentCard: View {
    let document: ObligationAcceptanceDocument
    let isLoading: Bool
    let onAccept: () -> Void
    let onReject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            AppSectionHeader(title: "obligation_terms".localized)

            if let acceptanceText = document.displayAcceptanceText {
                Text(acceptanceText)
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let summary = document.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    ForEach(summary, id: \.self) { item in
                        Label(item, systemImage: "checkmark")
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            // The terms being consented to, in full. The sibling debt card has
            // always rendered this (DebtDetailSections.swift:149-154); dropping it
            // here meant a group expense — which defaults to legal-evidence mode,
            // config/obligations.php:25 — recorded an acceptance against text the
            // person was never shown.
            if let legalNote = document.displayLegalNote {
                Text(legalNote)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onAccept) {
                HStack(spacing: AppSpacing.small) {
                    if isLoading {
                        ProgressView()
                    }
                    Text(document.checkboxLabel ?? "button_accept_terms".localized)
                        .font(.headline.weight(.semibold))
                }
            }
            .buttonStyle(.appPrimary(isLoading: isLoading))
            .disabled(isLoading)

            Button(role: .destructive, action: onReject) {
                Text("button_reject".localized)
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: AppIconSize.control)
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}
