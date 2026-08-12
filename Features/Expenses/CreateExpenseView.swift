import SwiftUI
import UIKit

struct CreateExpenseView: View {
    enum FocusField: Hashable {
        case title
        case amount
    }

    struct DebugSeed {
        let title: String
        let amount: String
        let currencyCode: String
        let period: String
        let dueDate: String
        let splitType: SplitType
        let selectedMemberIds: Set<Int>
        let customShareInputs: [Int: String]
        let showDiscardDialog: Bool

        init(
            title: String = "",
            amount: String = "",
            currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults(),
            period: String = "",
            dueDate: String = "",
            splitType: SplitType = .equal,
            selectedMemberIds: Set<Int> = [],
            customShareInputs: [Int: String] = [:],
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.amount = amount
            self.currencyCode = currencyCode
            self.period = period
            self.dueDate = dueDate
            self.splitType = splitType
            self.selectedMemberIds = selectedMemberIds
            self.customShareInputs = customShareInputs
            self.showDiscardDialog = showDiscardDialog
        }
    }

    let groupId: Int
    @ObservedObject var viewModel: ExpensesViewModel
    var members: [GroupMember] = []
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var draft = CreateGroupExpenseDraft()
    @State private var loadedMembers: [GroupMember] = []
    @State private var isLoadingMembers = false
    @State private var membersLoadError: String?
    /// The typed failure behind `membersLoadError`. The sentence is a fixed one,
    /// so this is the only thing that can tell the banner what contract §1 allows
    /// next — no Retry when the group refused us (403), a countdown on a 429.
    @State private var membersLoadErrorPayload: APIErrorPayload?
    @State private var showDiscardDialog = false
    @FocusState private var focusedField: FocusField?
    /// The §0.0.2b pre-contract review. Owned here rather than by the sheet
    /// because the minted token has to outlive a dismissal and a failed create.
    @StateObject private var review = ExpenseReviewFlow()

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    private var effectiveMembers: [GroupMember] {
        loadedMembers.isEmpty ? members : loadedMembers
    }

    /// An equal split, computed at the currency's own smallest DISPLAYABLE unit.
    ///
    /// Dividing raw minor units is wrong for a zero-decimal currency: UZS shows no
    /// fractional part, so `MoneyCodec.currencyString` prints a sub-soʻm quantity
    /// as "0 soʻm" and rounds a mid-soʻm share to the nearest whole one — the
    /// preview then claimed each of 3 people pays 333 soʻm of 1 000 with a
    /// "leftover 0" note, and in other shapes rounded the share UP so the parts
    /// added to more than the bill. Quantising to `step` first keeps the invariant
    /// the user can check by eye: share × people + leftover == total.
    private static func evenSplit(
        totalMinor: Int,
        participants: Int,
        currencyCode: String?
    ) -> (shareMinor: Int, remainderMinor: Int)? {
        guard participants > 0, totalMinor > 0 else { return nil }
        let step = MoneyCodec.isZeroDecimal(currencyCode) ? 100 : 1
        let units = totalMinor / step
        // The SHARE is quantised, because that is the figure the row will render.
        // The REMAINDER is not: the server splits raw minor units
        // (FinalizeExpenseCoreAction `intdiv($plannedTotal, $count)`) and hands the
        // leftover out one minor unit at a time, so quantising it too announced a
        // 1 soʻm leftover where the server actually distributes 1 tiyin — an amount
        // no participant is ever asked for. Below one display unit it is invisible
        // on every row and must not be named at all.
        let trueRemainder = totalMinor % participants
        return ((units / participants) * step, trueRemainder < step ? 0 : trueRemainder)
    }

    private var equalSplit: (shareMinor: Int, remainderMinor: Int)? {
        guard draft.splitType == .equal,
              let amountMinor = draft.amountMinor, amountMinor > 0 else { return nil }
        let participantCount = draft.selectedMemberIds.count + 1
        guard participantCount > 1 else { return nil }
        // No preview at all for a total the validator will refuse. It used to
        // promise "each of 3 pays ≈ 33 333 soʻm" for exactly the totals that
        // cannot be submitted — and deliberately hid the leftover line whenever
        // the remainder was under one soʻm, which is precisely that case. So the
        // preview looked its cleanest at the moment submission was impossible.
        guard equalSplitCorrection == nil else { return nil }
        return Self.evenSplit(
            totalMinor: amountMinor,
            participants: participantCount,
            currencyCode: draft.currencyCode
        )
    }

    /// Set only while the typed total cannot be split evenly — the exact condition
    /// `ExpenseCreationSupport.validateInput:73-80` rejects.
    private var equalSplitCorrection: EqualSplitCorrection? {
        draft.equalSplitCorrection(currentUserId: currentUserId)
    }

    private var perPersonShareText: String? {
        guard let equalSplit else { return nil }
        let participantCount = draft.selectedMemberIds.count + 1
        let shareText = MoneyCodec.currencyString(
            fromMinorUnits: equalSplit.shareMinor,
            code: draft.currencyCode
        )
        // `split_each_pays_exact` carries no "≈": the figure is exact by
        // construction now that an indivisible total shows the refusal instead.
        // The old string's "≈" read as a reassurance that rounding was fine.
        return String(format: "split_each_pays_exact".localized, participantCount, shareText)
    }

    /// The inline refusal that replaces the preview, naming the two ways out and
    /// offering one of them as a figure rather than restating the rule.
    private var equalSplitRefusalText: String? {
        guard let equalSplitCorrection, let amountMinor = draft.amountMinor else { return nil }
        let participantCount = draft.selectedMemberIds.count + 1
        return String(
            format: "split_not_divisible_notice".localized,
            MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: draft.currencyCode),
            participantCount,
            MoneyCodec.currencyString(
                fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor),
                code: draft.currencyCode
            )
        )
    }

    private var equalSplitRoundActionTitle: String? {
        guard let equalSplitCorrection, let amountMinor = draft.amountMinor else { return nil }
        return String(
            format: "action_round_amount".localized,
            MoneyCodec.currencyString(
                fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor),
                code: draft.currencyCode
            )
        )
    }

    private func roundTotalToDivisibleAmount() {
        guard let equalSplitCorrection, let amountMinor = draft.amountMinor else { return }
        draft.amount = MoneyInput.normalizedForDisplay(
            MoneyCodec.inputString(fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor)),
            currencyCode: draft.currencyCode
        )
        AppHaptics.selection()
    }

    // An equal split rounds each share down; the stray units left over land on
    // one person. Name the amount so it isn't a silent discrepancy.
    private var splitRemainderText: String? {
        guard let equalSplit, equalSplit.remainderMinor > 0 else { return nil }
        let remainderText = MoneyCodec.currencyString(
            fromMinorUnits: equalSplit.remainderMinor,
            code: draft.currencyCode
        )
        return String(format: "split_remainder_note".localized, remainderText)
    }

    /// People this form may offer as participants.
    ///
    /// "Is not me" is not the whole rule. `GET /groups/{group}/members` returns LEFT
    /// and REMOVED rows by design — `ListGroupMembersAction.php:16-24` loads the
    /// membership relation with no status filter at all, and the group profile list
    /// deliberately renders those rows dimmed as history. Offering one of them here
    /// builds a request the server always refuses: `CreateExpenseAction.php:134-149`
    /// counts participants `whereNull('left_at')` and answers 422
    /// `expense.participants_invalid`, and the debt form's twin gate
    /// (`CreateDebtAction.php:193-206`) answers 403 `debt.participant_not_member`.
    /// Re-adding the departed member first is not an escape either:
    /// `AddGroupMemberAction.php:64-69` looks up existing memberships with no status
    /// filter, so a LEFT row reports back as `group.member_already_exists`.
    ///
    /// The caller may already have narrowed the list (`GroupDetailChatView`
    /// .selectableMembers does), but this view overrides `members` with its own
    /// `GET /groups/{group}/members` fetch whenever the caller passes none — so the
    /// predicate has to live on THIS side of `effectiveMembers` to cover both.
    private var selectableMembers: [GroupMember] {
        effectiveMembers.filter { member in
            member.userId != currentUserId &&
            (member.status == .active || member.status == .invited)
        }
    }

    private var memberNamesById: [Int: String] {
        CreateExpenseSectionSupport.memberNamesById(from: selectableMembers)
    }

    private var participantNamesById: [Int: String] {
        var names = memberNamesById
        if let currentUserId {
            names[currentUserId] = "you".localized
        }
        return names
    }

    private var participantIds: [Int] {
        draft.participantIds(currentUserId: currentUserId)
    }

    private var customShareTotalsMatch: Bool {
        draft.customShareTotalsMatch(currentUserId: currentUserId)
    }

    private var isFormValid: Bool {
        draft.isFormValid(currentUserId: currentUserId)
    }

    private var currencyOptions: [String] {
        CurrencySelectionSupport.options(from: supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        draft.hasUnsavedChanges
    }

    init(
        groupId: Int,
        viewModel: ExpensesViewModel,
        members: [GroupMember] = [],
        autoFocusTitleField: Bool = false,
        // §3 Duplicate: a full draft built by
        // `CreateGroupExpenseDraft.duplicating(_:currentUserId:)`. Carries the
        // fields DebugSeed never did (note, paidByUserId); wins only when no
        // debugSeed is passed, so the rig's fixtures stay untouched.
        prefill: CreateGroupExpenseDraft? = nil,
        debugSeed: DebugSeed? = nil
    ) {
        self.groupId = groupId
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self.members = members
        self.autoFocusTitleField = autoFocusTitleField
        if debugSeed == nil, let prefill {
            _draft = State(initialValue: prefill)
        }
        if let debugSeed {
            _draft = State(
                initialValue: CreateGroupExpenseDraft(
                    title: debugSeed.title,
                    amount: debugSeed.amount,
                    currencyCode: debugSeed.currencyCode,
                    period: debugSeed.period,
                    dueDate: debugSeed.dueDate,
                    splitType: debugSeed.splitType,
                    selectedMemberIds: debugSeed.selectedMemberIds,
                    customShareInputs: debugSeed.customShareInputs
                )
            )
            _showDiscardDialog = State(initialValue: debugSeed.showDiscardDialog)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(spacing: AppSpacing.xxLarge) {
                        CreateExpenseFormSection(
                            draft: $draft,
                            palette: palette,
                            currencyOptions: currencyOptions,
                            refusedContentFields: viewModel.objectionableFields,
                            focusedField: $focusedField
                        )

                        // `note` is `nullable|string` on CreateExpenseController.php:140
                        // and is copied onto the acceptance document participants
                        // sign (BuildObligationAcceptanceDocumentAction.php:172),
                        // whose "Note" line was blank on every expense ever created
                        // here because the request hard-coded nil. It sits outside
                        // the form card rather than under More options because the
                        // shared CreateExpenseFormSection owns that disclosure.
                        CreateExpenseNoteCard(
                            note: $draft.note,
                            palette: palette,
                            contentNotice: ComposerContentCheck.notice(
                                for: draft.note,
                                field: ComposerContentCheck.Field.note,
                                refusedFields: viewModel.objectionableFields
                            )
                        )

                        CreateExpenseParticipantsSection(
                            selectableMembers: selectableMembers,
                            selectedMemberIds: draft.selectedMemberIds,
                            isLoadingMembers: isLoadingMembers,
                            membersLoadError: membersLoadError,
                            membersLoadErrorPayload: membersLoadErrorPayload,
                            memberNamesById: memberNamesById,
                            perPersonShareText: perPersonShareText,
                            splitRemainderText: splitRemainderText,
                            equalSplitRefusalText: equalSplitRefusalText,
                            equalSplitRoundActionTitle: equalSplitRoundActionTitle,
                            onRoundTotal: roundTotalToDivisibleAmount,
                            participantIds: participantIds,
                            participantNamesById: participantNamesById,
                            currentUserId: currentUserId,
                            paidByUserId: $draft.paidByUserId,
                            palette: palette,
                            onRetryLoadMembers: { Task { await loadMembersIfNeeded() } }
                        ) { memberId in
                            draft.toggleParticipant(memberId)
                        }

                        if draft.splitType == .custom {
                            CreateExpenseCustomSharesSection(
                                participantIds: participantIds,
                                participantNamesById: participantNamesById,
                                customShareInputs: $draft.customShareInputs,
                                amountText: draft.amount,
                                currencyCode: draft.currencyCode,
                                totalsMatch: customShareTotalsMatch,
                                palette: palette
                            )
                            // Equal ↔ Custom reshapes the form; slide the custom
                            // card in from the top rather than popping it.
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                    .animation(reduceMotion ? nil : AppMotion.standard, value: draft.splitType)
                }
                .scrollIndicators(.hidden)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: AppSpacing.xSmall) {
                    // A submit failure explains the button that just stopped
                    // spinning, so it rides with the button instead of sitting
                    // below the fold at the end of a long form.
                    if let error = viewModel.errorMessage, !error.isEmpty {
                        AppErrorBanner(message: error)
                    }

                    // A disabled CTA must explain itself; a silently gray button
                    // reads as a broken form.
                    if let disabledReason, !viewModel.isLoading {
                        Text(disabledReason)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                    }

                    submitButton
                }
                .appScreenGutter()
                .padding(.vertical, AppSpacing.small)
                .background(AppColors.background)
            }
            .navigationTitle("new_expense".localized)
            .navigationBarTitleDisplayMode(.inline)
            // The amount field runs a .decimalPad, which carries no Return key,
            // and the Done accessory is compiled out on the simulator — without
            // this the keyboard has no dismissal path at all. Same gesture the
            // debt form and the pay flow already answer to.
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                // One exit grammar for data-entry modals: a "Cancel" text
                // button, the same control New Debt/Group/Bundle carry.
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                        .disabled(viewModel.isLoading)
                }
            }
            .task {
                // This sheet shares the host chat's view model, so a failed list
                // refresh from before it opened would otherwise sit pinned above
                // the Create button from the first frame — an error about
                // something the user has not done yet. Clear it BEFORE the member
                // fetch, which may legitimately set one of its own.
                viewModel.errorMessage = nil
                viewModel.objectionableFields = []
                await loadMembersIfNeeded()
                ensureValidCurrency()
                guard autoFocusTitleField else { return }
                focusedField = .title
            }
        }
        .keyboardToolbar()
        .onChange(of: supportedCurrencyCodesStorage) { _ in
            ensureValidCurrency()
        }
        .onChange(of: preferredPayCurrencyCode) { _ in
            ensureValidCurrency()
        }
        // A content refusal describes the exact text that was submitted; one
        // keystroke later it is accusing a field the user has already corrected.
        .onChange(of: draft.title) { _ in clearContentRefusals(); review.invalidate() }
        .onChange(of: draft.period) { _ in clearContentRefusals(); review.invalidate() }
        .onChange(of: draft.note) { _ in clearContentRefusals(); review.invalidate() }
        // Any change to the terms invalidates the minted token: the document the
        // server hashed describes the OLD figures, and `accepted_document_hash`
        // is checked against exactly that text.
        .onChange(of: draft.amount) { _ in review.invalidate() }
        .onChange(of: draft.currencyCode) { _ in review.invalidate() }
        .onChange(of: draft.dueDate) { _ in review.invalidate() }
        .onChange(of: draft.splitType) { _ in review.invalidate() }
        .onChange(of: draft.paidByUserId) { _ in review.invalidate() }
        .onChange(of: draft.selectedMemberIds) { _ in review.invalidate() }
        .onChange(of: draft.customShareInputs) { _ in review.invalidate() }
        .sheet(isPresented: $review.isPresentingTerms) {
            termsSheet
        }
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A dirty form must not be lost to a stray swipe-down: block the
        // gesture so the only exit is Cancel, which runs the discard dialog.
        .interactiveDismissDisabled(viewModel.isLoading || hasUnsavedChanges)
    }

    private func clearContentRefusals() {
        guard !viewModel.objectionableFields.isEmpty else { return }
        viewModel.objectionableFields = []
    }

    /// The fields both calls of the §0.0.2b round trip are built from — the
    /// review and the create — so the document that was signed and the body that
    /// was posted describe the same split by construction.
    private var submissionFields: ExpenseSubmissionFields? {
        guard let submission = draft.submission(currentUserId: currentUserId) else { return nil }
        return ExpenseSubmissionFields(
            title: submission.title,
            amount: submission.amount,
            splitType: submission.splitType,
            participants: submission.participants,
            customSharesByUserId: submission.customSharesByUserId,
            currencyCode: submission.currencyCode,
            period: submission.period,
            dueDate: submission.dueDate,
            note: submission.note,
            paidByUserId: submission.paidByUserId
        )
    }

    private var isBusy: Bool { viewModel.isLoading || review.isCommitting }

    private var submitButton: some View {
        Button {
            Task { await presentTerms() }
        } label: {
            HStack(spacing: AppSpacing.small) {
                if isBusy {
                    ProgressView()
                    Text("status_creating".localized)
                        .font(.headline.weight(.semibold))
                } else {
                    // Named for what the tap does now: it opens the terms this
                    // expense is created under, and the expense is written only
                    // once they are agreed to.
                    Text("expense_review_cta".localized)
                        .font(.headline.weight(.semibold))
                }
            }
        }
        .buttonStyle(.appPrimary(isLoading: isBusy))
        .disabled(!isFormValid || isBusy)
        // A disabled CTA must not be a silent dead-end for VoiceOver: name the
        // one thing that still blocks it, mirroring the visible reason line.
        .accessibilityHint(disabledReason ?? "")
    }

    /// Step 1: put the server's own reading of the split, and the document that
    /// covers it, in front of the creator before anything is written.
    ///
    /// This is where a group expense first shows the creator that **the payer is
    /// in the split** — create appends `paid_by_user_id` to the participants
    /// when it was not listed, so "300 000 with two friends" is 100 000 each and
    /// not 150 000.
    private func presentTerms() async {
        guard let fields = submissionFields else { return }

        switch await review.presentTerms(viewModel: viewModel, fields: fields) {
        case .presentedTerms:
            break
        case .failed:
            // Nothing was written. The form's own banner carries the reason —
            // this used to have a third arm that created the expense unsigned
            // when the review route answered 404, which is the one outcome a
            // button labelled "review the terms" must never produce.
            AppHaptics.error()
        }
    }

    /// Step 2: create against the signed terms.
    private func commit(acceptedDocumentHash: String) async {
        // The currency comes off the REVIEWED body, not the form: the flow
        // creates from what was reviewed, so the preference this writes has to
        // name the same money.
        let currencyCode = review.reviewedFields?.currencyCode ?? submissionFields?.currencyCode
        if await review.commit(
            viewModel: viewModel,
            acceptedDocumentHash: acceptedDocumentHash
        ) {
            finishCreated(currencyCode: currencyCode ?? CurrencyPreferences.defaultSelectionFromDefaults())
        } else if review.reminted {
            // A silent re-mint: the token was dead, nothing was written, and
            // fresh terms are already on screen. Not an error to report.
            //
            // Read off the flag the flow sets for exactly this, not off "is the
            // sheet still up". The two agree today only because every failing
            // branch now takes the sheet down, and inferring an outcome from a
            // presentation state is how a future branch that keeps it up gets
            // its hard failure reported with the gentle haptic.
            AppHaptics.warning()
        } else {
            AppHaptics.error()
        }
    }

    private func finishCreated(currencyCode: String) {
        // The currency is only a lasting preference once it has actually been
        // used to create something; mid-edit exploration must not rewrite the
        // app-wide default.
        preferredPayCurrencyCode = currencyCode
        AppHaptics.success()
        dismiss()
    }

    @ViewBuilder
    private var termsSheet: some View {
        if let pending = review.pending {
            ExpenseReviewSheet(
                document: pending.document,
                terms: pending.terms,
                reviewExpiresAt: pending.expiresAt,
                confirmTitle: "expense_review_confirm_cta".localized,
                isSubmitting: review.isCommitting,
                onConfirm: { hash in Task { await commit(acceptedDocumentHash: hash) } },
                onCancel: { review.isPresentingTerms = false }
            )
            // Identity keyed on the hash so a silently re-minted review
            // (`ExpenseReviewRecovery.remint`) rebuilds the sheet from scratch.
            // Without it the checkbox is `@State` on a view whose identity never
            // changed, so it would stay ON for a document the reader has not
            // seen — an accepted signature on unread terms, which is the one
            // thing this whole flow exists to prevent.
            .id(pending.document.contentHash)
        }
    }

    // Same reason grammar as the pair forms: name the one thing that still
    // blocks the CTA, in the order the user fills the form.
    private var disabledReason: String? {
        guard !isFormValid, !isLoadingMembers else { return nil }
        if draft.normalizedTitle.isEmpty {
            return "form_reason_enter_title".localized
        }
        if draft.amountMinor == nil {
            return "form_reason_enter_amount".localized
        }
        if draft.selectedMemberIds.isEmpty {
            return "select_participant".localized
        }
        // Name the fix, not the rule: a total that does not divide has exactly two
        // ways out, and one of them is a figure the form can state.
        if let equalSplitCorrection, let amountMinor = draft.amountMinor {
            return String(
                format: "form_reason_equal_split_round".localized,
                MoneyCodec.currencyString(
                    fromMinorUnits: equalSplitCorrection.nearestMinor(to: amountMinor),
                    code: draft.currencyCode
                )
            )
        }
        if draft.splitType == .custom {
            return customShareTotalsMatch
                ? "custom_share_invalid".localized
                : "custom_shares_total_mismatch".localized
        }
        return nil
    }

    private func loadMembersIfNeeded() async {
        guard members.isEmpty else { return }
        guard loadedMembers.isEmpty else { return }

        isLoadingMembers = true
        membersLoadError = nil
        membersLoadErrorPayload = nil
        defer { isLoadingMembers = false }

        do {
            loadedMembers = try await viewModel.fetchGroupMembers()
        } catch {
            membersLoadError = "error_load_members".localized
            membersLoadErrorPayload = APIErrorPayload.from(error)
        }
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
        if hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private func ensureValidCurrency() {
        draft.currencyCode = CurrencySelectionSupport.validatedSelection(
            current: draft.currencyCode,
            preferredRaw: preferredPayCurrencyCode,
            supportedRaw: supportedCurrencyCodesStorage
        )
    }
}

/// The optional free-text line, in the same chrome the rest of the sheet uses.
///
/// It is its own card rather than a row under More options because
/// `CreateExpenseFormSection` owns that disclosure and takes no note binding; the
/// pair sheet, which builds its fields inline, does put it under More options.
private struct CreateExpenseNoteCard: View {
    @Binding var note: String
    let palette: ChatPalette
    /// The client's advisory warning, or the server's refusal of `note` itself.
    var contentNotice: ComposerContentNotice? = nil

    private var counterText: String? {
        ComposerTextClamp.counterText(for: note, limit: CreateDebtFieldLimits.note)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text("label_note_optional".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
                // The field below carries the same name as its accessibility
                // label, so announcing the caption too would read it twice.
                .accessibilityHidden(true)

            // `note` is `max:2000` (`CreateExpenseController.php:151`); this was
            // a raw binding with no clamp, so a pasted paragraph reached the
            // server and came back as a 422 that named no field at all.
            TextField(
                "",
                text: $note.composerClamped(to: CreateDebtFieldLimits.note),
                prompt: Text("placeholder_note".localized).foregroundColor(palette.textSecondary),
                axis: .vertical
            )
            .lineLimit(2...4)
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .tint(AppColors.primary)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.medium)
            .frame(minHeight: 58)
            .background(palette.surfaceAlt)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: 0.75)
            )
            .accessibilityLabel("label_note_optional".localized)

            if let counterText {
                Text(counterText)
                    .font(.footnote.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    // A live hint on a field the user is already reading;
                    // VoiceOver gets the cap through the field's own value.
                    .accessibilityHidden(true)
            }

            if let contentNotice {
                ComposerContentNoticeLabel(notice: contentNotice)
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}
