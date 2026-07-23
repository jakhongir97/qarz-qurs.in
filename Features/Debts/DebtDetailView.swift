import SwiftUI

struct DebtDetailView: View {
    let scope: ScopeContext
    let debtId: Int

    @StateObject private var viewModel: DebtsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var showPaymentSheet = false
    @State private var showDeleteConfirmation = false
    @State private var actionFailureMessage: String?

    private var isInitialLoading: Bool {
        viewModel.isLoading && viewModel.selectedDebt == nil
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
                ProgressView()
                    .tint(.primary)
            } else if let snapshot {
                ScrollView {
                    DebtDetailContent(
                        snapshot: snapshot,
                        isLoading: viewModel.isLoading,
                        onNextStep: handleNextStep,
                        onCancel: { showDeleteConfirmation = true }
                    )
                }
                .refreshable {
                    await loadDebtDetails()
                }
            } else {
                // A failed load is not the same as a missing debt; say which,
                // and always offer a way to try again in place.
                VStack(spacing: AppSpacing.medium) {
                    Text(viewModel.errorMessage ?? "debt_not_found".localized)
                        .foregroundStyle(AppColors.muted)
                        .multilineTextAlignment(.center)

                    Button("retry".localized) {
                        Task { await loadDebtDetails() }
                    }
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                }
                .padding(.horizontal, AppSpacing.xxLarge)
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
            "debt_cancel".localized,
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("debt_cancel".localized, role: .destructive) {
                Task { await deleteDraftDebt() }
            }
            Button("cancel".localized, role: .cancel) {}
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
            guard let documentHash = viewModel.selectedDebt?.acceptanceDocument?.contentHash else { return }
            performDebtAction {
                await viewModel.decideDebtParticipant(
                    debtId: debtId,
                    request: .accept(documentHash: documentHash)
                )
            }
        case .reject:
            performDebtAction {
                await viewModel.decideDebtParticipant(
                    debtId: debtId,
                    request: .reject()
                )
            }
        case .pay:
            showPaymentSheet = true
        }
    }

    private func deleteDraftDebt() async {
        guard let debt = viewModel.selectedDebt else { return }
        if await viewModel.deleteDraftDebt(debtId: debt.id) {
            AppHaptics.success()
            dismiss()
        } else {
            AppHaptics.error()
            actionFailureMessage = viewModel.errorMessage
                ?? ErrorMessageResolver.fallbackMessage
        }
    }
}
