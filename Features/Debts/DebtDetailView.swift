import SwiftUI

struct DebtDetailView: View {
    let scope: ScopeContext
    let debtId: Int

    @StateObject private var viewModel: DebtsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var showPaymentSheet = false
    @State private var showDeleteConfirmation = false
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

    init(scope: ScopeContext, debtId: Int) {
        self.scope = scope
        self.debtId = debtId
        _viewModel = StateObject(wrappedValue: DebtsViewModel(scope: scope))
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
                            onDeleteDraft: { showDeleteConfirmation = true }
                        )

                        // The visible flag, on the screen a pair-thread tap
                        // actually lands on.
                        //
                        // `ChatItemSummarySheet` carries one too, but it is only
                        // ever raised from `MoneyChatInteractiveBubble`, which a
                        // 1:1 thread never renders while `/pairs/{id}/history`
                        // is working — so in the direct conversations App Review
                        // opens first, THIS is the report control a tester can
                        // find without knowing to long-press.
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
        .task {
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
            "debt_delete_draft_confirmation".localized,
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("debt_delete_draft".localized, role: .destructive) {
                Task { await deleteDraftDebt() }
            }
            // "Cancel debt" beside "Cancel" made the user parse which cancel
            // means abort; the safe option names what it keeps instead.
            Button("debt_keep_as_draft".localized, role: .cancel) {}
        } message: {
            // The screen used to promise a cancellation the API does not have.
            // Say plainly that this is the draft going away and that a
            // finalized debt has no undo — only repayment.
            Text("debt_delete_draft_message".localized)
        }
        // Rejecting is irreversible for this participant, so it gets at least
        // the friction the far milder draft deletion already has.
        .confirmationDialog(
            "debt_reject_confirm_title".localized,
            isPresented: $showRejectConfirmation,
            titleVisibility: .visible
        ) {
            Button("button_reject".localized, role: .destructive) {
                performDebtAction {
                    await viewModel.decideDebtParticipant(
                        debtId: debtId,
                        request: .reject()
                    )
                }
            }
            Button("cancel".localized, role: .cancel) {}
        } message: {
            Text("debt_reject_confirm_message".localized)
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
        await viewModel.fetchDebtDetails(debtId: debtId)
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
            guard let documentHash = snapshot?.acceptanceDocument?.contentHash else { return }
            performDebtAction {
                await viewModel.decideDebtParticipant(
                    debtId: debtId,
                    request: .accept(documentHash: documentHash)
                )
            }
        case .reject:
            showRejectConfirmation = true
        case .pay:
            showPaymentSheet = true
        }
    }

    private func deleteDraftDebt() async {
        guard let debt = viewModel.selectedDebt else { return }
        // The dialog can still be on screen when a refresh finalizes the debt
        // underneath it; re-check against the current snapshot so a confirmed
        // tap cannot fire a call the backend will reject with `debt.not_draft`.
        guard snapshot?.canDeleteDraft == true else { return }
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
