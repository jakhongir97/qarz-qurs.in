import SwiftUI
import UIKit

struct CreateDebtView: View {
    enum FocusField: Hashable {
        case title
        case amount
        case period
        case note
    }

    struct DebugSeed {
        let title: String
        let mode: DebtMode
        let splitType: SplitType
        let currencyCode: String
        /// Seeds the hero amount. The label predates the hero becoming the
        /// total; catalog fixtures still pass it under the old name.
        let perMemberAmount: String
        let period: String
        let dueDate: String
        let selectedMemberIds: Set<Int>
        let customAmountInputs: [Int: String]
        let showDiscardDialog: Bool

        init(
            title: String = "",
            mode: DebtMode = .repayExact,
            splitType: SplitType = .equal,
            currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults(),
            perMemberAmount: String = "",
            period: String = "",
            dueDate: String = "",
            selectedMemberIds: Set<Int> = [],
            customAmountInputs: [Int: String] = [:],
            showDiscardDialog: Bool = false
        ) {
            self.title = title
            self.mode = mode
            self.splitType = splitType
            self.currencyCode = currencyCode
            self.perMemberAmount = perMemberAmount
            self.period = period
            self.dueDate = dueDate
            self.selectedMemberIds = selectedMemberIds
            self.customAmountInputs = customAmountInputs
            self.showDiscardDialog = showDiscardDialog
        }
    }

    let groupId: Int
    @ObservedObject var viewModel: DebtsViewModel
    let members: [GroupMember]
    /// The group this sheet writes into. The header used to say only "New Debt",
    /// so nothing on screen named the ledger while the amount was being typed.
    let groupName: String?
    let autoFocusTitleField: Bool
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @State private var draft = CreateGroupDebtDraft()
    @State private var showMemberSelection = false
    @State private var showDiscardDialog = false
    @State private var createdDebtId: Int?
    @State private var showApprovalPrompt = false
    @State private var finalizeFailureMessage: String?
    @FocusState private var focusedField: FocusField?

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// The creditor the request will carry: the picker's choice, or the author
    /// when it is untouched.
    private var resolvedCreditorId: Int? {
        draft.creditorId ?? appState.currentUser?.id
    }

    private var availableLenders: [GroupMember] {
        members.filter { $0.userId != resolvedCreditorId }
    }

    private var lenderNamesById: [Int: String] {
        CreateDebtSectionSupport.lenderNamesById(from: availableLenders)
    }

    /// Names every candidate the creditor picker can offer — `lenderNamesById`
    /// deliberately excludes the creditor, so it cannot name them.
    private var memberNamesById: [Int: String] {
        CreateDebtSectionSupport.lenderNamesById(from: members)
    }

    /// `nil` while the creditor is the author, which is what keeps the direction
    /// sentence reading "…will owe you" on the common path.
    private var creditorDisplayName: String? {
        guard let creditorId = draft.creditorId else { return nil }
        return memberNamesById[creditorId]
    }

    private var navigationTitleText: String {
        let name = groupName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !name.isEmpty else { return "new_debt_title".localized }
        return String(format: "title_with_context".localized, "new_debt_title".localized, name)
    }

    private var isFormValid: Bool {
        draft.isFormValid
    }

    /// A grayed-out CTA that never says why reads as a broken form.
    private var disabledReason: String? {
        guard !isFormValid else { return nil }
        if draft.normalizedTitle.isEmpty {
            return "form_reason_enter_title".localized
        }
        if draft.selectedMemberIds.isEmpty {
            return "form_reason_select_lenders".localized
        }
        // Under a custom split the Total hero is read-only and the number that is
        // actually missing lives on a participant row, so "Enter an amount to
        // continue" pointed at a field the user cannot type into. Name the rows.
        if draft.splitType == .custom {
            let missingNames = CreateDebtSectionSupport.missingCustomAmountLenderIds(
                lenderIds: draft.selectedLenderIds,
                customAmountInputs: draft.customAmountInputs
            ).compactMap { lenderNamesById[$0] }
            if let summary = CreateDebtSectionSupport.namesSummary(missingNames) {
                return String(format: "form_reason_enter_share_for".localized, summary)
            }
        }
        return "form_reason_enter_amount".localized
    }

    private var currencyOptions: [String] {
        CurrencySelectionSupport.options(from: supportedCurrencyCodesStorage)
    }

    private var hasUnsavedChanges: Bool {
        draft.hasUnsavedChanges
    }

    // The two-sided contract — lenders must accept before the debt is real —
    // is stated in words before submit, not discovered later in the chat.
    private var acceptanceFootnote: String {
        if let names = CreateDebtSectionSupport.acceptanceNamesSummary(
            selectedMemberIds: draft.selectedMemberIds,
            lenderNamesById: lenderNamesById
        ) {
            return String(format: "debt_must_accept_named".localized, names)
        }
        return "debt_must_accept_generic".localized
    }

    init(
        groupId: Int,
        viewModel: DebtsViewModel,
        members: [GroupMember],
        groupName: String? = nil,
        // A creation form that opens with a dead keyboard costs every user an
        // extra tap; only the test runner wants the field left unfocused.
        autoFocusTitleField: Bool = !RuntimeEnvironment.isRunningTests,
        // §3 Duplicate: a full draft built by
        // `CreateGroupDebtDraft.duplicating(_:currentUserId:)`. Carries the
        // fields DebugSeed never did (note, creditorId); wins only when no
        // debugSeed is passed, so the rig's fixtures stay untouched.
        prefill: CreateGroupDebtDraft? = nil,
        debugSeed: DebugSeed? = nil
    ) {
        self.groupId = groupId
        self._viewModel = ObservedObject(wrappedValue: viewModel)
        self.members = members
        self.groupName = groupName
        self.autoFocusTitleField = autoFocusTitleField
        if debugSeed == nil, let prefill {
            _draft = State(initialValue: prefill)
        }
        if let debugSeed {
            _draft = State(
                initialValue: CreateGroupDebtDraft(
                    title: debugSeed.title,
                    mode: debugSeed.mode,
                    splitType: debugSeed.splitType,
                    currencyCode: debugSeed.currencyCode,
                    totalAmount: debugSeed.perMemberAmount,
                    period: debugSeed.period,
                    dueDate: debugSeed.dueDate,
                    selectedMemberIds: debugSeed.selectedMemberIds,
                    customAmountInputs: debugSeed.customAmountInputs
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
                        CreateDebtFormSection(
                            draft: $draft,
                            palette: palette,
                            currencyOptions: currencyOptions,
                            lenderNamesById: lenderNamesById,
                            creditorCandidates: members,
                            currentUserId: appState.currentUser?.id,
                            creditorDisplayName: creditorDisplayName,
                            refusedContentFields: viewModel.objectionableFields,
                            focusedField: $focusedField
                        ) {
                            showMemberSelection = true
                        }

                        if draft.splitType == .custom, !draft.selectedMemberIds.isEmpty {
                            CreateDebtCustomAmountsSection(
                                selectedMemberIds: Array(draft.selectedMemberIds).sorted(),
                                customAmountInputs: $draft.customAmountInputs,
                                lenderNamesById: lenderNamesById,
                                currencyCode: draft.currencyCode,
                                palette: palette
                            )
                        }

                        // §0.0.21. The array is inside the HASHED content, so
                        // these names can only be collected here: a debt with
                        // witnesses hashes differently from the same debt
                        // without, and nothing after the signature can add them.
                        // The value now travels the whole way —
                        // `CreateGroupDebtDraft.witnesses` →
                        // `CreateGroupDebtSubmission.witnesses` →
                        // `DebtsViewModel.createDebt(witnesses:)` →
                        // `DebtCreationSupport.validateGroupInput` →
                        // `normalizedWitnesses` → the `witnesses` key on the
                        // create body — which is what makes it safe to ask.
                        CreateDebtWitnessesSection(
                            witnesses: $draft.witnesses,
                            palette: palette,
                            validationMessage: draft.witnessValidationMessage
                        )
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .scrollIndicators(.hidden)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: AppSpacing.xSmall) {
                    // A failed submit has to be visible at the moment of the
                    // tap, so the message sits with the button, not below a
                    // scroll the keyboard is covering.
                    if let error = viewModel.errorMessage, !error.isEmpty {
                        AppErrorBanner(message: error)
                            .padding(.bottom, AppSpacing.xSmall)
                    }

                    if let disabledReason, !viewModel.isLoading {
                        Text(disabledReason)
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .multilineTextAlignment(.center)
                    }

                    Button {
                        Task { await submitDebt() }
                    } label: {
                        HStack(spacing: 8) {
                            if viewModel.isLoading {
                                ProgressView()
                                Text("status_creating".localized)
                                    .font(.headline.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            } else {
                                // Same CTA anatomy as the sibling expense form.
                                Image(systemName: "checkmark.circle.fill")
                                Text("create_debt_button".localized)
                                    .font(.headline.weight(.semibold))
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .buttonStyle(.appPrimary(isLoading: viewModel.isLoading))
                    .disabled(!isFormValid || viewModel.isLoading || createdDebtId != nil)

                    Text(acceptanceFootnote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    // Every group debt is created with legal evidence mode on —
                    // `CreateDebtAction.php:130` passes `legalizationRequested: true`
                    // with no client say in it — and the only place that ever said
                    // so was the acceptance document, read after the fact by the
                    // other party. Said here, at creation, on both debt forms.
                    Text("debt_legalization_note".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .appScreenGutter()
                .padding(.top, AppSpacing.medium)
                .padding(.bottom, AppSpacing.small)
                // Cards resolve into the pinned bar through a short fade, but the
                // bar's OWN content always sits on solid paper. A proportional
                // gradient made the transparent zone grow with the bar, so on a tall
                // bar (error + disabled reason + CTA + footnote) the bar's own text
                // landed in the see-through part and collided with the card behind it.
                .background(alignment: .top) {
                    AppColors.background
                        .ignoresSafeArea(.container, edges: .bottom)
                        .overlay(alignment: .top) {
                            LinearGradient(
                                colors: [AppColors.background.opacity(0), AppColors.background],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: AppSpacing.xLarge)
                            .alignmentGuide(.top) { $0[.bottom] }
                            // The fade is painted outside the bar's own frame, over
                            // the scroll view — it must not swallow taps meant for
                            // the card underneath it.
                            .allowsHitTesting(false)
                        }
                }
                .animation(reduceMotion ? nil : AppMotion.standard, value: viewModel.errorMessage)
                .animation(reduceMotion ? nil : AppMotion.standard, value: disabledReason)
            }
            .navigationTitle(navigationTitleText)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .sheet(isPresented: $showMemberSelection) {
                SelectLendersView(
                    members: availableLenders,
                    selectedMemberIds: $draft.selectedMemberIds,
                    customAmountInputs: $draft.customAmountInputs
                )
                .appSheetChrome(detents: [.medium, .large])
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { handleDismiss() }
                        .foregroundStyle(.secondary)
                        .disabled(viewModel.isLoading)
                }
            }
        }
        .keyboardToolbar()
        .onChange(of: supportedCurrencyCodesStorage) { _ in
            ensureValidCurrency()
        }
        .onChange(of: preferredPayCurrencyCode) { _ in
            ensureValidCurrency()
        }
        // A per-draft currency choice is not a settings change; the Profile
        // row stays authoritative over the global preference.
        .onChange(of: draft) { _ in
            // The content refusal is per-field and per-text: once the user has
            // touched the form it no longer describes what is on screen, and a
            // red notice under a rewritten note is worse than none.
            if !viewModel.objectionableFields.isEmpty {
                viewModel.objectionableFields = []
            }
            // A stale validation error must stop accusing a form the user has
            // already corrected.
            guard viewModel.errorMessage != nil else { return }
            viewModel.errorMessage = nil
        }
        // The author is only knowable here — `draft` is built in `init`, where
        // `appState` does not exist yet — and the debtor set has to be reconciled
        // against the creditor it resolves to, not only against the picker's raw
        // value. Covers the late-arriving `currentUser` as well as every switch
        // back to "Siz", which used to leave the author ticked as a debtor of
        // their own debt and halve every previewed share.
        .onChange(of: resolvedCreditorId) { _ in
            reconcileCreditorExclusion()
        }
        .onAppear {
            // errorMessage is shared with the chat-scoped view model, so a
            // failed list fetch must not greet a brand-new form.
            viewModel.errorMessage = nil
            viewModel.objectionableFields = []
            reconcileCreditorExclusion()
            ensureValidCurrency()
            guard autoFocusTitleField else { return }
            // The form arrives in a sheet: focus claimed during the presentation
            // transition is dropped and the keyboard never rises, so wait it out
            // (same beat CreateBundleView uses).
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                focusedField = .title
            }
        }
        .discardChangesDialog(isPresented: $showDiscardDialog) {
            dismiss()
        }
        // A dirty form may only leave through Cancel (which offers the discard
        // dialog); a stray swipe-down must never silently destroy typed input.
        .interactiveDismissDisabled(
            viewModel.isLoading || (createdDebtId == nil && hasUnsavedChanges)
        )
        .alert(
            "debt_created_draft_title".localized,
            isPresented: $showApprovalPrompt
        ) {
            Button("debt_send_for_approval".localized) {
                sendForApproval()
            }
            Button("debt_keep_as_draft".localized, role: .cancel) {
                dismiss()
            }
        } message: {
            Text(acceptanceFootnote + "\n" + "debt_send_now_question".localized)
        }
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { finalizeFailureMessage != nil },
                set: { if !$0 { finalizeFailureMessage = nil } }
            )
        ) {
            // The debt itself was created; only sending failed, so leaving the
            // sheet is safe — the draft stays available in the chat.
            Button("ok".localized, role: .cancel) { dismiss() }
        } message: {
            Text(
                [finalizeFailureMessage, "debt_draft_kept_note".localized]
                    .compactMap { $0 }
                    .joined(separator: "\n")
            )
        }
    }

    private func handleDismiss() {
        guard !viewModel.isLoading else { return }
        if createdDebtId == nil, hasUnsavedChanges {
            showDiscardDialog = true
        } else {
            dismiss()
        }
    }

    private func submitDebt() async {
        // The group shape has one creditor and many debtors and carries no
        // direction, so `creditor_id` is the whole statement of who is owed. It is
        // the picker's choice, falling back to the author when untouched — it used
        // to be the author unconditionally, with no control on the form.
        guard createdDebtId == nil,
              let creditorId = resolvedCreditorId,
              let submission = draft.submission(creditorId: creditorId) else {
            return
        }

        let created = await viewModel.createDebt(
            title: submission.title,
            amount: submission.amount,
            creditorId: submission.creditorId,
            lenderIds: submission.lenderIds,
            mode: submission.mode,
            splitType: submission.splitType,
            customAmountsByLenderId: submission.customAmountsByLenderId,
            note: submission.note,
            currencyCode: submission.currencyCode,
            period: submission.period,
            dueDate: submission.dueDate,
            witnesses: submission.witnesses
        )

        guard created else {
            AppHaptics.error()
            return
        }

        AppHaptics.success()
        // createDebt inserts the freshly created debt at the front of the list.
        if let debtId = viewModel.debts.first?.id {
            createdDebtId = debtId
            showApprovalPrompt = true
        } else {
            dismiss()
        }
    }

    private func sendForApproval() {
        guard let debtId = createdDebtId else {
            dismiss()
            return
        }
        Task {
            if await viewModel.finalizeDebt(debtId: debtId) {
                AppHaptics.success()
                dismiss()
            } else {
                AppHaptics.error()
                finalizeFailureMessage = viewModel.errorMessage
                    ?? ErrorMessageResolver.fallbackMessage
            }
        }
    }

    /// Hands the draft the author's id and lets it drop whoever is now the
    /// creditor out of the debtor set. Idempotent on purpose: it runs on every
    /// creditor change and on appear, and it must not un-say the caption a real
    /// removal put on screen, so it only ever prunes — `setCreditor` owns the
    /// reset.
    private func reconcileCreditorExclusion() {
        draft.authorUserId = appState.currentUser?.id
        draft.pruneResolvedCreditorFromDebtors()
    }

    private func ensureValidCurrency() {
        draft.currencyCode = CurrencySelectionSupport.validatedSelection(
            current: draft.currencyCode,
            preferredRaw: preferredPayCurrencyCode,
            supportedRaw: supportedCurrencyCodesStorage
        )
    }
}
