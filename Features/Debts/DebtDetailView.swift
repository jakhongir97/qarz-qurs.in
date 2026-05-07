import SwiftUI

struct DebtDetailView: View {
    let scope: ScopeContext
    let debtId: Int

    @StateObject private var viewModel: DebtsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var showPaymentSheet = false
    @State private var showCancelSheet = false
    @State private var cancelReasonCode: DebtCancelReasonCode = .userRequest
    @State private var cancelReasonNote = ""
    @State private var isCancellingDebt = false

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
                        onCancel: { showCancelSheet = true }
                    )
                }
            } else {
                Text("debt_not_found".localized)
                    .foregroundStyle(AppColors.muted)
            }
        }
        .navigationTitle("debt_details".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            await loadDebtDetails()
        }
        .sheet(isPresented: $showPaymentSheet, onDismiss: reloadDebtDetailsAfterSheet) {
            DebtPaymentView(debtId: debtId, viewModel: viewModel)
        }
        .sheet(isPresented: $showCancelSheet) {
            DebtCancellationSheet(
                reasonCode: $cancelReasonCode,
                reasonNote: $cancelReasonNote,
                isSubmitting: isCancellingDebt,
                onClose: { showCancelSheet = false },
                onConfirm: submitDebtCancellation
            )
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

    private func submitDebtCancellation() {
        Task {
            guard let debt = viewModel.selectedDebt else { return }
            isCancellingDebt = true
            let success = await viewModel.cancelDebt(
                debtId: debt.id,
                reasonCode: cancelReasonCode.rawValue,
                reasonNote: cancelReasonNote
            )
            isCancellingDebt = false

            if success {
                showCancelSheet = false
                cancelReasonNote = ""
                await loadDebtDetails()
            }
        }
    }
}
