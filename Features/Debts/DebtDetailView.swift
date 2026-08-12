import SwiftUI

struct DebtDetailView: View {
    let scope: ScopeContext
    let debtId: Int

    @StateObject private var viewModel: DebtsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var showPaymentSheet = false
    @State private var showDeleteConfirmation = false
    /// §3 Duplicate: the source debt captured at the tap, driving a
    /// `sheet(item:)` so the create form opens seeded (a Bool flag has no
    /// payload channel).
    @State private var duplicateSource: Debt?
    /// §6 "Eslatish": app-wide cooldown state + this screen's transient result.
    @ObservedObject private var remindCenter = DebtRemindCenter.shared
    @State private var remindConfirmation: String?
    /// §11.1: the two-sided cancel.
    @ObservedObject private var voidCenter = DebtVoidCenter.shared
    @State private var showVoidRequestConfirmation = false
    /// The DECIDING side's dialog. The party who asks for the void has always
    /// had one; the party whose tap actually cancels the obligation — the
    /// irreversible half, with no un-void endpoint anywhere — had none. It lives
    /// here rather than inside `DebtVoidSection` because that subview is wrapped
    /// in `.disabled` while a call is in flight.
    @State private var showVoidConfirmDecision = false
    @State private var showCorrectConfirmation = false
    @State private var showRejectConfirmation = false
    @State private var actionFailureMessage: String?

    private var isInitialLoading: Bool {
        viewModel.isLoading && viewModel.selectedDebt == nil
    }

    /// Tags the report for the moderator. The server defaults it to `pair`, so
    /// this only has to be right for the group case.
    private var reportContext: ReportContext {
        if case .group = scope { return .group }
        return .pair
    }

    private var snapshot: DebtDetailSnapshot? {
        guard let debt = viewModel.selectedDebt else { return nil }
        return DebtDetailSnapshot.make(debt: debt, currentUserId: appState.currentUser?.id)
    }

    /// Only decides which words the delete confirmation uses — the delete itself
    /// is gated on `snapshot.canDelete`, which no longer requires a draft.
    private var isDraftDebt: Bool {
        snapshot?.isDraft ?? true
    }

    /// Whether this reader is one of the two people the agreement is between.
    ///
    /// A group debt is listed to every member, not only to its participants, so
    /// a bystander reaches this screen — and `GET /agreements` answers
    /// `403 agreement.not_a_party` to them (§0.0.13). Withholding the control is
    /// better than offering one that can only refuse: a 403 is a screen that
    /// tells a member of the group they did something wrong by tapping.
    private var isPartyToThisDebt: Bool {
        guard let debt = viewModel.selectedDebt, let currentUserId else { return false }
        if debt.isCreditor(currentUserId) { return true }
        return (debt.participants ?? []).contains { $0.userId == currentUserId }
    }

    private var currentUserId: Int? {
        appState.currentUser?.id
    }

    /// §6's gate, mirroring `canForgive`'s shape: the actor is the creditor
    /// (via `Debt.isCreditor`, never `suggestedPayAmount`, which is also nil
    /// for bystanders) and the debt is live. A nil status is an UNKNOWN wire
    /// status and never acts (§19.1).
    private var canRemind: Bool {
        guard let debt = viewModel.selectedDebt,
              let currentUserId,
              debt.isCreditor(currentUserId) else {
            return false
        }
        switch snapshot?.status {
        case .active, .partiallyAccepted:
            return true
        default:
            return false
        }
    }

    /// §11.1's gate: a party to a LIVE debt. Bystanders in a group see nothing;
    /// unknown status acts on nothing.
    private var canOfferVoid: Bool {
        guard isPartyToThisDebt else { return false }
        switch snapshot?.status {
        case .active, .partiallyAccepted:
            return true
        default:
            return false
        }
    }

    private func performVoidRequest(thenCorrect: Bool) {
        appState.performAfterIdentityVerification {
            Task {
                switch await voidCenter.requestVoid(debtId: debtId) {
                case .succeeded:
                    AppHaptics.success()
                    await loadDebtDetails()
                    if thenCorrect, let debt = viewModel.selectedDebt {
                        // §11.1's "correct": the old record is cancelled (once
                        // the counterparty agrees), a corrected one is created
                        // — never an in-place edit of a signed obligation.
                        //
                        // The replacement is written off the REQUEST, so a
                        // declined void leaves two live records for one debt.
                        // Remembered here so the original can say so instead of
                        // letting both quietly count into the same balance.
                        voidCenter.recordCorrection(debtId: debtId)
                        duplicateSource = debt
                    }
                case .failed:
                    AppHaptics.error()
                    if let message = voidCenter.errorMessage(debtId: debtId) {
                        actionFailureMessage = message
                    }
                }
            }
        }
    }

    private func performVoidDecision(confirm: Bool) {
        appState.performAfterIdentityVerification {
            Task {
                let outcome = confirm
                    ? await voidCenter.confirmVoid(debtId: debtId)
                    : await voidCenter.declineVoid(debtId: debtId)
                switch outcome {
                case .succeeded:
                    confirm ? AppHaptics.warning() : AppHaptics.selection()
                    await loadDebtDetails()
                case .failed:
                    AppHaptics.error()
                    if let message = voidCenter.errorMessage(debtId: debtId) {
                        actionFailureMessage = message
                    }
                }
            }
        }
    }

    /// The deciding tap, taken only if the request is still the one the card was
    /// drawn from. A background refresh can confirm or decline it while the
    /// dialog sits on screen — the same hazard `deleteDraftDebt` re-checks for —
    /// and firing anyway earns a 409 (`debt.void_already_requested` /
    /// `debt.not_voidable`) for a decision the server has already recorded.
    private func confirmVoidIfStillAsked() {
        guard let request = viewModel.selectedDebt?.voidRequest,
              request.status == .pending else {
            return
        }
        let isMine = request.requestedBy != nil && request.requestedBy == currentUserId
        guard !isMine else { return }
        // Same re-check for an agreement THIS reader already gave: on a group
        // debt the request stays PENDING until the last party answers (§0.0.20),
        // so "still pending" is not on its own proof that a decision is owed.
        if let currentUserId, request.confirmedBy.contains(currentUserId) { return }
        performVoidDecision(confirm: true)
    }

    private func performRemind() {
        appState.performAfterIdentityVerification {
            Task {
                switch await remindCenter.remind(debtId: debtId) {
                case .sent:
                    AppHaptics.success()
                    remindConfirmation = "debt_remind_sent".localized
                case .coolingDown:
                    // The cooldown line renders from the center's state; no
                    // second sentence needed here.
                    AppHaptics.warning()
                case .failed(let message):
                    AppHaptics.error()
                    actionFailureMessage = message
                }
            }
        }
    }

    /// Paid-to-date per debtor, for the agreement document.
    ///
    /// Read off `debt.obligations` rather than off the progress card: that card
    /// reports ONE leg of the whole debt, and an agreement is between two named
    /// people. `AgreementDocumentFacts.make` keeps the two apart, and drops the
    /// reverse leg a REPAY_EXACT debt opens after the collect leg settles.
    private var agreementFacts: AgreementDocumentFacts {
        guard let debt = viewModel.selectedDebt else { return .init() }
        return AgreementDocumentFacts.make(
            obligations: debt.obligations,
            creditorId: debt.creditorId,
            currencyCode: debt.currencyCode
        )
    }

    /// §8: photos on the debt. A non-ledger attachable is write-tier.
    @StateObject private var attachmentsModel: RecordAttachmentsModel

    init(scope: ScopeContext, debtId: Int) {
        self.scope = scope
        self.debtId = debtId
        _viewModel = StateObject(wrappedValue: DebtsViewModel(scope: scope))
        _attachmentsModel = StateObject(wrappedValue: RecordAttachmentsModel(
            attachableType: .debt,
            attachableId: debtId
        ))
    }

    var body: some View {
        ZStack {
            ChatBackground()

            if isInitialLoading {
                DebtDetailLoadingSkeleton()
            } else if let snapshot {
                ScrollView {
                    VStack(spacing: 0) {
                        // A refresh that failed over existing content has to say
                        // so in place. The spinner retracting on unchanged
                        // figures otherwise reads as a confirmation of numbers
                        // that may be days old, on the one screen whose whole job
                        // is reporting money state. It sits inside the scroll
                        // rather than in a top safe-area inset so it cannot
                        // compete with the pinned action bar for vertical budget.
                        if let refreshError = viewModel.errorMessage {
                            AppErrorBanner(
                                message: refreshError,
                                onRetry: { Task { await loadDebtDetails() } },
                                serverError: viewModel.errorPayload
                            )
                            .appScreenGutter(top: true)
                        }

                        DebtDetailContent(
                            snapshot: snapshot,
                            isLoading: viewModel.isLoading,
                            onNextStep: handleNextStep,
                            onDeleteDraft: { showDeleteConfirmation = true },
                            onForgive: { obligationId in
                                performDebtAction {
                                    await viewModel.forgiveObligation(
                                        obligationId: obligationId,
                                        debtId: debtId
                                    )
                                }
                            }
                        )

                        // The keepable copy of what the two of them agreed
                        // (§0.0.13). Offered from the moment the terms stop
                        // being editable, not only once they are signed: an
                        // unsigned record downloads too and says so in a
                        // banner, and somebody who needs to produce evidence
                        // should not have to wait on the other side to act.
                        if !snapshot.isDraft, isPartyToThisDebt {
                            AgreementEntryButton(
                                request: AgreementRequest(sourceType: .debt, sourceId: debtId),
                                participantOptions: snapshot.participants.map {
                                    AgreementParticipantOption(userId: $0.id, name: $0.displayName)
                                },
                                // How much of this agreement has been paid is
                                // ledger state, and the agreement payload does
                                // not carry it — this screen is where it lives.
                                facts: agreementFacts
                            )
                            .appScreenGutter()
                            .padding(.top, AppSpacing.large)
                        }

                        // The visible flag, on the screen a pair-thread tap
                        // actually lands on.
                        //
                        // `ChatItemSummarySheet` carries one too, but it is only
                        // ever raised from `MoneyChatInteractiveBubble`, which a
                        // 1:1 thread never renders while `/pairs/{id}/history`
                        // is working — so in the direct conversations App Review
                        // opens first, THIS is the report control a tester can
                        // find without knowing to long-press.
                        // §8: receipt photos, party-visible, content lazy.
                        if isPartyToThisDebt {
                            RecordAttachmentsSection(
                                model: attachmentsModel,
                                performWrite: { work in
                                    appState.performAfterIdentityVerification { work() }
                                }
                            )
                            .appScreenGutter()
                            .padding(.top, AppSpacing.large)
                        }

                        // §11.1: void / correct. A live obligation never
                        // mutates in place — one side asks, the other decides —
                        // and "correct" is void-request plus §3's duplicate.
                        //
                        // Mounted for a live debt OR for one whose void already
                        // confirmed: §0.0.22 lands a mutually voided debt on
                        // `status: 4` CLOSED, so `canOfferVoid` goes false the
                        // moment the counterparty agrees. Gating the section on
                        // it alone made the thread vanish at the exact step the
                        // reader was waiting on, with the `.confirmed` arm never
                        // drawing once.
                        if let debt = viewModel.selectedDebt,
                           canOfferVoid || (isPartyToThisDebt && debt.voidRequest?.status == .confirmed) {
                            DebtVoidSection(
                                debt: debt,
                                currentUserId: currentUserId,
                                voidCenter: voidCenter,
                                onRequestVoid: { showVoidRequestConfirmation = true },
                                onCorrect: { showCorrectConfirmation = true },
                                onConfirmVoid: { showVoidConfirmDecision = true },
                                onDeclineVoid: { performVoidDecision(confirm: false) }
                            )
                            .appScreenGutter()
                            .padding(.top, AppSpacing.large)
                        }

                        // §6: the creditor's nudge. Rendered for the creditor of
                        // a live debt. A cooldown is a plain sentence, never an
                        // error — the throttle IS the feature working.
                        if canRemind {
                            DebtRemindButton(
                                debtId: debtId,
                                remindCenter: remindCenter,
                                confirmation: $remindConfirmation,
                                onRemind: performRemind
                            )
                            .appScreenGutter()
                            .padding(.top, AppSpacing.large)
                        }

                        ReportContentButton(
                            target: ReportContentTarget(
                                reportableType: .debt,
                                reportableId: debtId,
                                context: reportContext,
                                subject: snapshot.title
                            )
                        )
                        .appScreenGutter()
                        .padding(.top, AppSpacing.large)
                        .padding(.bottom, AppSpacing.medium)
                    }
                }
                // A read/detail screen should only bounce when it actually
                // overflows — the app's standard scroll dress.
                .appBoundedScroll()
                .refreshable {
                    await loadDebtDetails()
                }
                // The one action this screen exists for stays reachable without
                // scrolling past facts, participants and obligations.
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    // The bar stands down only for a document the reader can
                    // actually act on — `DebtDetailSnapshot.resolveAcceptanceDocument`
                    // has already dropped the one a draft serves, whose
                    // Accept/Reject the server refuses (409 `debt.not_finalized`).
                    // Before that gate a lender on a draft got neither the bar
                    // nor a working card: a screen with no way forward at all.
                    if snapshot.acceptanceDocument == nil, let nextStep = snapshot.nextStep {
                        DebtDetailPrimaryActionBar(
                            nextStep: nextStep,
                            isLoading: viewModel.isLoading,
                            action: { handleNextStep(nextStep.action) }
                        )
                    }
                }
            } else {
                // A failed load is not the same as a missing debt; say which,
                // and always offer a way to try again in place.
                // The typed payload rides along so the affordance obeys the
                // contract's status policy: a debt the counterparty just deleted
                // comes back 404, and a Retry there can only 404 again.
                AppErrorBanner(
                    message: viewModel.errorMessage ?? "debt_not_found".localized,
                    onRetry: { Task { await loadDebtDetails() } },
                    serverError: viewModel.errorPayload
                )
                .appScreenGutter()
            }
        }
        .navigationTitle("debt_details".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let debt = viewModel.selectedDebt {
                    Menu {
                        // Creating the copy is a write: the tap meets the MyID
                        // sheet on a read-only session, like every create.
                        Button {
                            appState.performAfterIdentityVerification {
                                duplicateSource = debt
                            }
                        } label: {
                            Label("duplicate_action".localized, systemImage: "plus.square.on.square")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("debt_more_actions".localized)
                    .disabled(viewModel.isLoading)
                }
            }
        }
        .sheet(item: $duplicateSource) { debt in
            DuplicateDebtSheet(scope: scope, debt: debt, currentUserId: currentUserId)
        }
        // Keyed on the id: a second in-thread push swaps the debt under a
        // retained detail view, and an unkeyed `.task` never re-runs — the
        // screen would keep debt A's snapshot while its Pay button targets B.
        .task(id: debtId) {
            await loadDebtDetails()
        }
        .sheet(isPresented: $showPaymentSheet, onDismiss: reloadDebtDetailsAfterSheet) {
            if let snapshot {
                PayFlowView(
                    scope: scope,
                    allowTargetSelection: false,
                    defaultAmount: snapshot.suggestedPayAmount,
                    defaultMode: .target,
                    fixedTarget: PayTarget(sourceType: .debt, sourceId: debtId),
                    defaultPayCurrencyCode: viewModel.selectedDebt?.currencyCode,
                    defaultSourceCurrencyCode: viewModel.selectedDebt?.currencyCode
                )
            }
        }
        .confirmationDialog(
            (isDraftDebt ? "debt_delete_draft_confirmation" : "debt_delete_record_confirmation").localized,
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button((isDraftDebt ? "debt_delete_draft" : "debt_delete_record").localized, role: .destructive) {
                Task { await deleteDraftDebt() }
            }
            // "Cancel debt" beside "Cancel" made the user parse which cancel
            // means abort; the safe option names what it keeps instead. On a
            // record that is no longer a draft, "Keep as draft" would be a lie
            // about the state it is being kept in.
            Button((isDraftDebt ? "debt_keep_as_draft" : "cancel").localized, role: .cancel) {}
        } message: {
            Text((isDraftDebt ? "debt_delete_draft_message" : "debt_delete_record_message").localized)
        }
        // Rejecting is reversible (§0.0.4), but it still tells the other side
        // nobody owes anything, so it keeps the same friction the delete has.
        .confirmationDialog(
            "debt_reject_confirm_title".localized,
            isPresented: $showRejectConfirmation,
            titleVisibility: .visible
        ) {
            Button("button_reject".localized, role: .destructive) {
                let documentLocale = snapshot?.acceptanceDocument?.displayLocale
                performDebtAction {
                    await viewModel.decideDebtParticipant(
                        debtId: debtId,
                        // A rejection signs nothing, so no hash is echoed and the
                        // locale cannot be refused — it is carried for evidence
                        // consistency with the accept beside it.
                        request: .reject(documentLocale: documentLocale),
                        documentLocale: documentLocale
                    )
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("debt_reject_confirm_message".localized)
        }
        .confirmationDialog(
            "debt_void_confirm_title".localized,
            isPresented: $showVoidRequestConfirmation,
            titleVisibility: .visible
        ) {
            Button("debt_void_request_action".localized, role: .destructive) {
                performVoidRequest(thenCorrect: false)
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("debt_void_two_sided_rule".localized)
        }
        // The deciding side's friction. Its own strings, not the requester's:
        // "Ask to cancel this debt?" / "The other side will be asked to confirm"
        // are written in the asking voice and read as nonsense to the person
        // being asked.
        .confirmationDialog(
            "debt_void_decide_confirm_title".localized,
            isPresented: $showVoidConfirmDecision,
            titleVisibility: .visible
        ) {
            Button("debt_void_agree".localized, role: .destructive) {
                confirmVoidIfStillAsked()
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("debt_void_decide_confirm_message".localized)
        }
        .confirmationDialog(
            "debt_correct_confirm_title".localized,
            isPresented: $showCorrectConfirmation,
            titleVisibility: .visible
        ) {
            Button("debt_correct_action".localized) {
                performVoidRequest(thenCorrect: true)
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("debt_correct_explainer".localized)
        }
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { actionFailureMessage != nil },
                set: { if !$0 { actionFailureMessage = nil } }
            )
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(actionFailureMessage ?? "")
        }
    }

    private func performDebtAction(_ action: @escaping () async -> Bool) {
        Task {
            if await action() {
                AppHaptics.success()
            } else {
                AppHaptics.error()
                actionFailureMessage = viewModel.errorMessage
                    ?? ErrorMessageResolver.fallbackMessage
                // The alert now owns this sentence. Leaving it on the view model
                // would draw the in-place refresh banner for the same failure,
                // so the screen would report one tap twice in two grammars.
                viewModel.clearError()
            }
        }
    }

    private func loadDebtDetails() async {
        // A void refusal describes the state this fetch is about to replace, so
        // it must not survive it — the center is app-wide and clears nothing on
        // its own.
        voidCenter.clearError(debtId: debtId)
        await viewModel.fetchDebtDetails(debtId: debtId)
        // A confirmed void means the replacement is now the only live record, so
        // the correction has nothing left to reconcile.
        if viewModel.selectedDebt?.voidRequest?.status == .confirmed {
            voidCenter.clearCorrection(debtId: debtId)
        }
    }

    private func reloadDebtDetailsAfterSheet() {
        Task {
            await loadDebtDetails()
        }
    }

    private func handleNextStep(_ action: DebtDetailAction) {
        switch action {
        case .finalize:
            performDebtAction { await viewModel.finalizeDebt(debtId: debtId) }
        case .accept:
            // Read from the snapshot, not the raw debt: the snapshot has already
            // dropped a document served on a draft, whose decision the server
            // refuses (409 `debt.not_finalized`).
            guard let document = snapshot?.acceptanceDocument else { return }
            // The document's own language, carried into both the header and the
            // evidence row, so the signature names the words that were on screen
            // rather than whatever the app is set to when the POST goes out.
            let documentLocale = document.displayLocale
            performDebtAction {
                await viewModel.decideDebtParticipant(
                    debtId: debtId,
                    request: .accept(
                        documentHash: document.contentHash,
                        documentLocale: documentLocale
                    ),
                    documentLocale: documentLocale
                )
            }
        case .reject:
            showRejectConfirmation = true
        case .pay:
            showPaymentSheet = true
        case .close:
            performDebtAction { await viewModel.closeDebt(debtId: debtId) }
        }
    }

    private func deleteDraftDebt() async {
        guard let debt = viewModel.selectedDebt else { return }
        // The dialog can still be on screen when a refresh finalizes the debt
        // underneath it; re-check against the current snapshot so a confirmed
        // tap cannot fire a call the backend will reject with `debt.not_draft`.
        guard snapshot?.canDelete == true else { return }
        if await viewModel.deleteDraftDebt(debtId: debt.id) {
            AppHaptics.success()
            dismiss()
        } else {
            AppHaptics.error()
            actionFailureMessage = viewModel.errorMessage
                ?? ErrorMessageResolver.fallbackMessage
            viewModel.clearError()
        }
    }
}

/// §3 Duplicate, launched from the debt detail screen. Owns a scope-bound
/// `DebtsViewModel` exactly like `HomeNewDebtSheet`, because the create forms
/// insert into their own view model's list on success. The group form requires
/// the member roster the detail screen never holds, so the sheet fetches it
/// first and opens the form only on a loaded roster — a retry on failure, never
/// a blank form.
private struct DuplicateDebtSheet: View {
    private let scope: ScopeContext
    private let debt: Debt
    private let currentUserId: Int?
    @StateObject private var viewModel: DebtsViewModel
    @State private var members: [GroupMember] = []
    @State private var membersLoadFailed = false

    init(scope: ScopeContext, debt: Debt, currentUserId: Int?) {
        self.scope = scope
        self.debt = debt
        self.currentUserId = currentUserId
        _viewModel = StateObject(wrappedValue: DebtsViewModel(scope: scope))
    }

    var body: some View {
        switch scope {
        case .pair:
            CreatePairDebtView(
                viewModel: viewModel,
                prefill: .duplicating(debt)
            )
        case .group(let groupId):
            if !members.isEmpty {
                CreateDebtView(
                    groupId: groupId,
                    viewModel: viewModel,
                    members: members,
                    prefill: .duplicating(debt, currentUserId: currentUserId)
                )
            } else {
                membersPlaceholder
            }
        }
    }

    private var membersPlaceholder: some View {
        Group {
            if membersLoadFailed {
                AppErrorBanner(
                    message: "error_load_members".localized,
                    onRetry: { Task { await loadMembers() } }
                )
                .appScreenGutter()
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .task { await loadMembers() }
    }

    @MainActor
    private func loadMembers() async {
        membersLoadFailed = false
        do {
            let loaded = try await viewModel.fetchGroupMembers()
            members = loaded
            membersLoadFailed = loaded.isEmpty
        } catch {
            membersLoadFailed = true
        }
    }
}

/// §6's one control: "Eslatish" while allowed, the plain when-again sentence
/// while cooling down, a transient "sent" line after success.
private struct DebtRemindButton: View {
    let debtId: Int
    @ObservedObject var remindCenter: DebtRemindCenter
    @Binding var confirmation: String?
    let onRemind: () -> Void

    private var cooldownEnd: Date? {
        remindCenter.cooldownEnd(debtId: debtId)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            if let confirmation {
                Label(confirmation, systemImage: "checkmark.circle")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.textSecondary)
                    .task {
                        try? await Task.sleep(nanoseconds: 3_500_000_000)
                        self.confirmation = nil
                    }
            } else if let cooldownEnd {
                // "Ertaga yana eslatish mumkin" — a fact, not a failure.
                Label(
                    String(
                        format: "debt_remind_cooldown".localized,
                        // The receipt format — date, time and GMT offset — is
                        // for figures somebody may have to prove later. This is
                        // "you can nudge again tomorrow", and it read as a
                        // timestamp on a court document.
                        DateParser.shortDateLabel(from: cooldownEnd)
                    ),
                    systemImage: "clock"
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            } else {
                Button(action: onRemind) {
                    Label("debt_remind_button".localized, systemImage: "bell")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                        .contentShape(Rectangle())
                        .padding(.horizontal, AppSpacing.large)
                }
                .buttonStyle(.plain)
                .foregroundStyle(AppColors.primary)
                .disabled(remindCenter.inFlightDebtId != nil)
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }
        }
    }
}

/// §11.1's one surface: the ask, the wait, the decision, the outcome — rendered
/// from the payload's nullable `void_request` alone, so a pre-deploy server
/// (which never sends it) shows only the request buttons, and those hide via
/// the center's own 404 latch after the first refusal.
private struct DebtVoidSection: View {
    let debt: Debt
    let currentUserId: Int?
    @ObservedObject var voidCenter: DebtVoidCenter
    let onRequestVoid: () -> Void
    let onCorrect: () -> Void
    let onConfirmVoid: () -> Void
    let onDeclineVoid: () -> Void

    private var request: DebtVoidRequest? {
        debt.voidRequest
    }

    private var isMineRequest: Bool {
        request?.requestedBy != nil && request?.requestedBy == currentUserId
    }

    private enum VoidSectionState {
        case waitingOnCounterparty
        case askedOfMe
        case confirmed
        case offerable(wasDeclined: Bool)
        case unknown
    }

    /// Whether this reader has already said yes. §0.0.20 counts the ask itself
    /// as the requester's own agreement, so `requested_by` is folded in here
    /// rather than trusted to appear in `confirmed_by` — the two ways of saying
    /// the same thing must not disagree if a server sends only one of them.
    private var hasAlreadyAgreed: Bool {
        guard let currentUserId, let request else { return false }
        return isMineRequest || request.confirmedBy.contains(currentUserId)
    }

    private var resolvedState: VoidSectionState {
        guard let request else { return .offerable(wasDeclined: false) }
        switch request.status {
        case .pending:
            // A group debt needs EVERY party, so the request sits at PENDING
            // through each intermediate yes. Asking a party to decide again on
            // every refresh is the same tap they already made.
            return hasAlreadyAgreed ? .waitingOnCounterparty : .askedOfMe
        case .confirmed:
            return .confirmed
        case .declined:
            return .offerable(wasDeclined: true)
        case nil:
            return .unknown
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            switch resolvedState {
            case .waitingOnCounterparty:
                Label("debt_void_waiting_counterparty".localized, systemImage: "hourglass")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

            case .askedOfMe:
                // The counterparty's card — the same accept/decline shape as
                // the cash inbox.
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    Text("debt_void_asked_of_you".localized)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)

                    // Emphasis follows consequence, not grammar. Agreeing erases
                    // a live money claim with no un-void endpoint anywhere;
                    // keeping the debt changes nothing and is reversible — a
                    // declined request re-arms the offer. So "keep" leads and
                    // carries the weight, and the destructive verb is the quiet,
                    // red, trailing one, exactly as forgive does it.
                    HStack(spacing: AppSpacing.small) {
                        Button(action: onDeclineVoid) {
                            Label("debt_void_decline".localized, systemImage: "xmark.circle")
                                .font(.subheadline.weight(.semibold))
                                // `.borderedProminent` paints its label white
                                // whatever the tint, and `AppColors.primary` IS
                                // near-white in dark mode — the leading verb
                                // went blank beside a legible destructive one.
                                // The prominent style stays: it carries the
                                // emphasis this decision is arranged around.
                                .foregroundStyle(AppColors.onPrimary)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppColors.primary)

                        Button(role: .destructive, action: onConfirmVoid) {
                            Label("debt_void_agree".localized, systemImage: "checkmark.circle")
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .lineLimit(2)
                                .multilineTextAlignment(.center)
                        }
                        .buttonStyle(.bordered)
                        .tint(AppColors.error)
                    }
                }

            case .confirmed:
                Label("debt_void_was_confirmed".localized, systemImage: "checkmark.circle")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

            case .offerable(let wasDeclined):
                // No live request; a declined one re-arms the offer and says
                // what happened to the last ask.
                if wasDeclined {
                    Label("debt_void_was_declined".localized, systemImage: "xmark.circle")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    // "Correct" wrote the replacement off the REQUEST, and the
                    // request was refused — so this debt and its corrected twin
                    // are both live and both counting into the same balance,
                    // with nothing on either record naming the other.
                    if voidCenter.hasCorrectionAwaitingVoid(debtId: debt.id) {
                        Label(
                            "debt_correct_declined_pair_notice".localized,
                            systemImage: "exclamationmark.triangle"
                        )
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(AppColors.warning)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }

                HStack(spacing: AppSpacing.small) {
                    Button(action: onRequestVoid) {
                        Label("debt_void_request_action".localized, systemImage: "arrow.uturn.backward.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.bordered)

                    Button(action: onCorrect) {
                        Label("debt_correct_action".localized, systemImage: "pencil.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.bordered)
                }

            case .unknown:
                // A status this build cannot name is not acted on (§19.1) —
                // render nothing rather than offer verbs that can only 409.
                EmptyView()
            }

            // This debt's refusal only. The center is app-wide, so an unkeyed
            // sentence followed the reader from the debt that earned it onto the
            // next one they opened.
            if let error = voidCenter.errorMessage(debtId: debt.id) {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .disabled(voidCenter.inFlightDebtId != nil)
    }
}
