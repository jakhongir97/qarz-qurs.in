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
    /// §3 Duplicate: the source expense captured at the tap, driving a
    /// `sheet(item:)` so the create form opens seeded.
    @State private var duplicateSource: Expense?

    init(scope: ScopeContext, expense: Expense) {
        self.init(scope: scope, expenseId: expense.id, seedExpense: expense)
    }

    /// §8: photos on the expense. A non-ledger attachable is write-tier.
    @StateObject private var attachmentsModel: RecordAttachmentsModel

    init(scope: ScopeContext, expenseId: Int, seedExpense: Expense? = nil) {
        self.scope = scope
        self.expenseId = expenseId
        self.seedExpense = seedExpense
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: scope))
        _attachmentsModel = StateObject(wrappedValue: RecordAttachmentsModel(
            attachableType: .expense,
            attachableId: expenseId
        ))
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

    /// Only decides which words the delete control and its confirmation use — the
    /// delete itself is gated on `canDeleteExpense`, which no longer requires a
    /// draft (§0.0.3).
    private var isDraftExpense: Bool {
        currentExpense?.status == .draft
    }

    /// Whether this reader is one of the two people the agreement is between —
    /// the payer, who is the creditor of every share, or one of the
    /// participants who owe one.
    ///
    /// A group expense is listed to every member, so a bystander reaches this
    /// screen, and `GET /agreements` answers `403 agreement.not_a_party` to them
    /// (§0.0.13). Withholding the control beats offering one that can only
    /// refuse.
    private func isParty(to expense: Expense) -> Bool {
        guard let currentUserId else { return false }
        if (expense.paidByUserId ?? expense.creatorId) == currentUserId { return true }
        return (expense.participants ?? []).contains { $0.userId == currentUserId }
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
                                    request: .accept(
                                        documentHash: document.contentHash,
                                        documentLocale: document.displayLocale
                                    ),
                                    documentLocale: document.displayLocale
                                ) {
                                    AppHaptics.success()
                                }
                            }
                        },
                        onReject: { showRejectConfirmation = true },
                        onForgive: { obligationId in
                            Task {
                                if await viewModel.forgiveObligation(
                                    obligationId: obligationId,
                                    expenseId: currentExpense.id
                                ) {
                                    AppHaptics.success()
                                } else {
                                    AppHaptics.error()
                                }
                            }
                        }
                    )

                    // The keepable copy of what the two of them agreed
                    // (§0.0.13). Offered from the moment the terms stop being
                    // editable, not only once they are signed — an unsigned
                    // record downloads too and says so in a banner.
                    if !isDraftExpense, isParty(to: currentExpense) {
                        AgreementEntryButton(
                            request: AgreementRequest(
                                sourceType: .expense,
                                sourceId: currentExpense.id
                            ),
                            // A payer with several participants is a creditor
                            // with several debtors, and the server refuses to
                            // guess which agreement they mean.
                            participantOptions: (currentExpense.participants ?? [])
                                .filter { $0.userId != currentExpense.paidByUserId }
                                .map { AgreementParticipantOption(userId: $0.userId, name: $0.fullName) },
                            // Ledger state the agreement payload does not carry.
                            // The creditor on an expense is whoever paid, and
                            // falls back to the creator exactly as the server
                            // resolves it (`BuildAgreementAction::forExpense`).
                            facts: AgreementDocumentFacts.make(
                                obligations: currentExpense.obligations,
                                creditorId: currentExpense.paidByUserId ?? currentExpense.creatorId,
                                currencyCode: currentExpense.currencyCode
                            )
                        )
                        .appScreenGutter()
                        .padding(.top, AppSpacing.large)
                    }

                    // §8: receipt photos, party-visible, content lazy.
                    if isParty(to: currentExpense) {
                        RecordAttachmentsSection(
                            model: attachmentsModel,
                            performWrite: { work in
                                appState.performAfterIdentityVerification { work() }
                            }
                        )
                        .appScreenGutter()
                        .padding(.top, AppSpacing.large)
                    }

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

                        // §3: opens the matching create form prefilled with this
                        // expense's terms. Creating is a write, so the tap meets
                        // the MyID sheet on a read-only session.
                        Button {
                            appState.performAfterIdentityVerification {
                                duplicateSource = currentExpense
                            }
                        } label: {
                            Label("duplicate_action".localized, systemImage: "plus.square.on.square")
                        }

                        if canDeleteExpense(currentExpense) {
                            Button(role: .destructive) {
                                showDeleteConfirmation = true
                            } label: {
                                Label(
                                    (isDraftExpense ? "expense_delete_draft" : "expense_delete_record").localized,
                                    systemImage: "trash"
                                )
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
        .sheet(item: $duplicateSource) { expense in
            DuplicateExpenseSheet(
                scope: scope,
                expense: expense,
                currentUserId: currentUserId
            )
        }
        .confirmationDialog(
            (isDraftExpense ? "expense_delete_draft_confirmation" : "expense_delete_record_confirmation").localized,
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button((isDraftExpense ? "expense_delete_draft" : "expense_delete_record").localized, role: .destructive) {
                Task { await deleteDraftExpense() }
            }
            Button("cancel".localized, role: .cancel) {}
        }
        // Rejecting is reversible since §0.0.4 — REJECTED → ACCEPTED is allowed,
        // and only ACCEPTED is locked — but it still tells the other side that
        // nobody owes anything, so it keeps the friction, exactly as
        // DebtDetailView gates the identical decision.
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
        // Keyed on the id: a second in-thread push swaps the expense under a
        // retained detail view, and an unkeyed `.task` never re-runs — the
        // screen would keep expense A's snapshot while its Pay button targets B.
        .task(id: expenseId) {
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
        // A rejected share is NOT redistributed (§0.0.5): raising what the other
        // participants already signed for would invalidate their acceptance, so
        // it falls on whoever paid. Claimed before every other notice because it
        // is the only one that changes what somebody is out of pocket — without
        // it the payer is quietly further down than the screen says and finds
        // out never.
        if let absorbedNotice = rejectedShareNotice(expense) {
            return absorbedNotice
        }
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

    /// "Bobur declined 30 000 — you are covering it."
    ///
    /// Addressed to the person actually carrying it, so the payer is told they
    /// are out of pocket and everyone else is told who absorbed it. `nil` unless
    /// the server states both a non-zero `rejected_amount` and an
    /// `absorbed_by_user_id` — an unnamed absorber would make the sentence a
    /// guess about somebody's money.
    private func rejectedShareNotice(_ expense: Expense) -> ExpenseDetailNotice? {
        guard let rejected = expense.rejectedAmount, rejected > 0,
              let absorbedBy = expense.absorbedByUserId else { return nil }

        let amountText = MoneyCodec.currencyString(
            fromMinorUnits: rejected,
            code: MoneyCodec.normalizedCurrencyCode(expense.currencyCode) ?? "UZS"
        )

        if absorbedBy == currentUserId {
            return ExpenseDetailNotice(
                message: String(format: "expense_rejected_share_you_cover".localized, amountText),
                systemImage: "exclamationmark.circle.fill"
            )
        }

        let absorberName = expense.participants?
            .first { $0.userId == absorbedBy }?
            .fullName?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let absorberName, !absorberName.isEmpty else {
            return ExpenseDetailNotice(
                message: String(format: "expense_rejected_share_absorbed_unknown".localized, amountText),
                systemImage: "exclamationmark.circle.fill"
            )
        }
        return ExpenseDetailNotice(
            message: String(format: "expense_rejected_share_absorbed".localized, amountText, absorberName),
            systemImage: "exclamationmark.circle.fill"
        )
    }

    /// DELETE is gated on the money truth alone since §0.0.3 — whether an
    /// obligation exists — not on the record still being a draft. So the creator
    /// keeps a real undo window across DRAFT, finalized-but-undecided and
    /// counterparty-REJECTED, and loses it the moment somebody accepts
    /// (409 `expense.delete_has_obligations`). `expense.not_draft` is no longer
    /// emitted for this route; 403 `expense.only_creator_allowed` still is.
    ///
    /// `hasLoadedExpenseDetails` is load-bearing, not caution. This screen can be
    /// pushed with a seed row (and is, from a bundle) whose payload carries no
    /// `obligations` key at all, so `?? []` reads "not fetched" as "nothing owed".
    /// The `.draft` guard used to stand in front of that; without it, an accepted
    /// expense would offer a Delete that must 409. The participant check is the
    /// primary predicate for the same reason — ACCEPTED is what creates the
    /// obligation.
    private func canDeleteExpense(_ expense: Expense) -> Bool {
        guard expense.creatorId == currentUserId else { return false }
        guard expense.status == .draft || viewModel.hasLoadedExpenseDetails else { return false }
        guard (expense.obligations ?? []).isEmpty else { return false }
        return !(expense.participants ?? []).contains { $0.status == .accepted }
    }

    /// A refused rejection was previously silent while its acceptance twin taps
    /// on success, so the failure gets the matching error tap; the message
    /// itself still lands in the inline error banner.
    private func rejectExpense() async {
        guard let currentExpense else { return }
        let documentLocale = currentExpense.acceptanceDocument?.displayLocale
        if await viewModel.decideExpenseParticipant(
            expenseId: currentExpense.id,
            request: .reject(documentLocale: documentLocale),
            documentLocale: documentLocale
        ) == false {
            AppHaptics.error()
        }
    }

    private func deleteDraftExpense() async {
        guard let currentExpense, canDeleteExpense(currentExpense) else { return }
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
    /// Writes off what is left of one obligation (§0.0.6), by its id.
    let onForgive: (Int) -> Void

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
                    fallbackCurrencyCode: expense.currencyCode,
                    isLoading: isLoading,
                    onForgive: onForgive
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
    /// Writes off what is left of one obligation (§0.0.6), by its id.
    var isLoading: Bool = false
    var onForgive: ((Int) -> Void)? = nil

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
                        fallbackCurrencyCode: fallbackCurrencyCode,
                        isLoading: isLoading,
                        onForgive: onForgive.map { forgive in { forgive(obligation.id) } }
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
    var isLoading: Bool = false
    var onForgive: (() -> Void)? = nil

    @State private var showsForgiveConfirmation = false

    /// Whether this viewer may write off what is left of this leg (§0.0.6).
    ///
    /// Identical to `DebtDetailObligationPresentation.canForgive`, deliberately:
    /// creditor only, `.open` only — not "not settled", because an unknown
    /// status (§19.1) must never unlock a write-off and neither must CLOSED —
    /// and only while something is actually left to waive. The server answers
    /// `403 obligation.only_creditor_allowed` and `409 obligation.not_open` to
    /// the other cases, so the control is withheld rather than offered into an
    /// error.
    private var canForgive: Bool {
        guard onForgive != nil, let currentUserId else { return false }
        return (obligation.creditorId ?? obligation.toUserId) == currentUserId
            && obligation.status == .open
            && (obligation.remainingAmount ?? obligation.amount) > 0
    }

    private var remainingText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: obligation.remainingAmount ?? obligation.amount,
            code: MoneyCodec.normalizedCurrencyCode(obligation.currencyCode)
                ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
                ?? "UZS"
        )
    }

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
        } trailing: { alignment in
            VStack(alignment: alignment, spacing: AppSpacing.xSmall) {
                Text(amountText)
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .numericMoney(amountText)

                // Payment used to be an accepted obligation's only exit (§0.0.6):
                // if the participant never paid, the expense could be neither
                // closed (close needs SETTLED) nor deleted (an obligation exists).
                // Only the creditor sees this, and only on an open leg.
                //
                // It sits IN the money column rather than in an `.overlay`: an
                // overlay reserves no space, so the red verb was painted straight
                // across the one figure this row exists to state, once the reader
                // is at an accessibility text size. The label carries its own 44pt
                // box because `.buttonStyle(.plain)` on a bare `Text` otherwise
                // collapses the tap target to the glyph rect. Same shape as
                // `DebtDetailSections.swift`.
                if canForgive {
                    Button(role: .destructive) {
                        showsForgiveConfirmation = true
                    } label: {
                        Text("obligation_forgive".localized)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.error)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading)
                }
            }
        }
        .padding(.vertical, AppSpacing.medium)
        .confirmationDialog(
            "obligation_forgive_confirm_title".localized,
            isPresented: $showsForgiveConfirmation,
            titleVisibility: .visible
        ) {
            Button("obligation_forgive".localized, role: .destructive) { onForgive?() }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            // States the amount, because forgiving waives the REMAINDER — a
            // part-paid obligation keeps its existing allocations — and "write
            // off this expense" without a figure invites the payer to guess.
            Text(String(format: "obligation_forgive_confirm_message".localized, remainingText))
        }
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

            if let acceptanceText = document.acceptanceText {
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
            if let legalNote = document.legalNote {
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

/// §3 Duplicate, launched from the expense detail screen. Owns a scope-bound
/// `ExpensesViewModel` (the create forms insert into their own view model's
/// list on success). The group form self-loads its member roster when handed an
/// empty one, so no fetch has to happen here; the pair form resolves its two
/// participants from the pair itself.
private struct DuplicateExpenseSheet: View {
    private let scope: ScopeContext
    private let expense: Expense
    private let currentUserId: Int?
    @StateObject private var viewModel: ExpensesViewModel

    init(scope: ScopeContext, expense: Expense, currentUserId: Int?) {
        self.scope = scope
        self.expense = expense
        self.currentUserId = currentUserId
        _viewModel = StateObject(wrappedValue: ExpensesViewModel(scope: scope))
    }

    var body: some View {
        switch scope {
        case .pair:
            CreatePairExpenseView(
                viewModel: viewModel,
                prefill: .duplicating(expense, currentUserId: currentUserId)
            )
        case .group(let groupId):
            CreateExpenseView(
                groupId: groupId,
                viewModel: viewModel,
                prefill: .duplicating(expense, currentUserId: currentUserId)
            )
        }
    }
}
