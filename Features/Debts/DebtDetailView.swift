import SwiftUI

struct DebtDetailView: View {
    let scope: ScopeContext
    let debtId: Int

    @StateObject private var viewModel: DebtsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var showPaymentSheet = false
    @State private var showDeleteConfirmation = false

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
                Text("debt_not_found".localized)
                    .foregroundStyle(AppColors.muted)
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
            Task {
                _ = await viewModel.finalizeDebt(debtId: debtId)
            }
        case .accept:
            Task {
                guard let documentHash = viewModel.selectedDebt?.acceptanceDocument?.contentHash else { return }
                _ = await viewModel.decideDebtParticipant(
                    debtId: debtId,
                    request: .accept(documentHash: documentHash)
                )
            }
        case .reject:
            Task {
                _ = await viewModel.decideDebtParticipant(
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
            dismiss()
        }
    }
}
