import SwiftUI

struct DebtPaymentView: View {
    let debtId: Int
    @ObservedObject var viewModel: DebtsViewModel
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var amount: String = ""

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                VStack(spacing: 24) {
                    TextField("amount_placeholder".localized, text: $amount)
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(.primary)
                        .padding(18)
                        .chatCardStyle(cornerRadius: 16)
                        .keyboardType(.decimalPad)

                    Button {
                        Task {
                            if await viewModel.payDebt(debtId: debtId, amount: amount) {
                                dismiss()
                            }
                        }
                    } label: {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        } else {
                            Text("submit".localized)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                    }
                    .background(
                        LinearGradient(
                            colors: [AppColors.info, AppColors.info],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                    Spacer()
                }
                .padding(24)
            }
            .navigationTitle("pay_debt".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbarColorScheme(colorScheme, for: .navigationBar)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct DebtDetailView: View {
    let scope: ScopeContext
    let debtId: Int
    @StateObject private var viewModel: DebtsViewModel
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var showPaymentSheet: Bool = false

    init(scope: ScopeContext, debtId: Int) {
        self.scope = scope
        self.debtId = debtId
        _viewModel = StateObject(wrappedValue: DebtsViewModel(scope: scope))
    }

    var body: some View {
        ZStack {
            ChatBackground()

            if viewModel.isLoading && viewModel.selectedDebt == nil {
                ProgressView()
                    .tint(.primary)
            } else if let debt = viewModel.selectedDebt {
                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 12) {
                            Text(debt.title)
                                .font(.system(size: 28, weight: .bold))
                                .foregroundStyle(.primary)

                            Text(debt.status.title.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(statusColor(debt.status))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(statusColor(debt.status).opacity(0.2))
                                .clipShape(RoundedRectangle(cornerRadius: 8))

                            if let amountMinor = parseAmount(debt.finalizedAmount ?? debt.targetAmount) {
                                Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor))
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundStyle(.primary)
                            } else if let amountRaw = debt.finalizedAmount ?? debt.targetAmount {
                                Text("\(amountRaw) UZS")
                                    .font(.system(size: 32, weight: .bold))
                                    .foregroundStyle(.primary)
                            }
                        }
                        .padding(.top, 20)

                        MoneyFlowTimeline(steps: debtFlowSteps(for: debt.status))
                            .padding(.horizontal, 24)

                        if let obligations = debt.obligations, !obligations.isEmpty {
                            let total = obligations.reduce(0) { $0 + $1.amount }
                            let paid = obligations.reduce(0) { $0 + ($1.amountPaid ?? 0) }
                            let progress = total > 0 ? min(Double(paid) / Double(total), 1.0) : 0

                            VStack(alignment: .leading, spacing: 16) {
                                Text("payment_progress".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(AppColors.muted)

                                VStack(spacing: 8) {
                                    ProgressView(value: progress)
                                        .tint(AppColors.info)

                                    HStack {
                                        Text(MoneyCodec.currencyString(fromMinorUnits: paid))
                                            .font(.system(size: 13, weight: .medium))
                                        Spacer()
                                        Text(MoneyCodec.currencyString(fromMinorUnits: total))
                                            .font(.system(size: 13, weight: .medium))
                                    }
                                    .foregroundStyle(AppColors.muted)
                                }
                            }
                            .padding(20)
                            .chatCardStyle(cornerRadius: 24)
                            .padding(.horizontal, 24)
                        }

                        if let participants = debt.participants, !participants.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("participants_caps".localized)
                                    .font(.system(size: 11, weight: .bold))
                                    .tracking(1.5)
                                    .foregroundStyle(AppColors.muted)
                                    .padding(.horizontal, 24)

                                VStack(spacing: 12) {
                                    ForEach(participants) { participant in
                                        HStack {
                                            Image(systemName: "person.circle.fill")
                                                .font(.system(size: 24))
                                                .foregroundStyle(AppColors.muted)

                                            Text(participant.fullName?.isEmpty == false ? participant.fullName! : "User #\(participant.userId)")
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(.primary)

                                            Spacer()

                                            if let planned = participant.plannedAmount {
                                                Text(MoneyCodec.currencyString(fromMinorUnits: parseAmount(planned) ?? 0))
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(.primary)
                                            }
                                        }
                                        .padding(16)
                                        .chatCardStyle(cornerRadius: 20)
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        }

                        if let nextStep = debtNextStep(for: debt) {
                            MoneyNextStepCard(
                                title: "next_step".localized,
                                subtitle: nextStep.subtitle,
                                buttonTitle: nextStep.buttonTitle,
                                isLoading: viewModel.isLoading,
                                action: nextStep.action
                            )
                            .padding(.horizontal, 24)
                        }

                        if debt.status == .active && suggestedPayAmount == nil {
                            Text("no_open_obligations_debt".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        if debt.status == .settled || debt.status == .cancelled {
                            Text("debt_inactive".localized)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 24)
                        }

                        Spacer(minLength: 16)
                    }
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
        .onAppear {
            Task { await viewModel.fetchDebtDetails(debtId: debtId) }
        }
        .sheet(isPresented: $showPaymentSheet, onDismiss: {
            Task { await viewModel.fetchDebtDetails(debtId: debtId) }
        }) {
            PayFlowView(
                scope: scope,
                allowTargetSelection: false,
                defaultAmount: suggestedPayAmount,
                defaultMode: .target,
                fixedTarget: PayTarget(sourceType: .debt, sourceId: debtId)
            )
        }
    }

    private func statusColor(_ status: DebtStatus) -> Color {
        switch status {
        case .draft: return AppColors.warning
        case .active: return AppColors.info
        case .settled: return AppColors.success
        case .cancelled: return .gray
        }
    }

    private func debtFlowSteps(for status: DebtStatus) -> [MoneyFlowStep] {
        let stage: Int
        switch status {
        case .draft: stage = 0
        case .active: stage = 1
        case .settled, .cancelled: stage = 2
        }

        let labels = ["Drafted", "Active", "Settled"]
        return labels.enumerated().map { index, label in
            MoneyFlowStep(
                id: label,
                title: label.localized,
                isDone: index < stage || status == .settled || status == .cancelled,
                isCurrent: (status == .draft || status == .active) && index == stage
            )
        }
    }

    private func debtNextStep(for debt: Debt) -> (subtitle: String, buttonTitle: String, action: () -> Void)? {
        switch debt.status {
        case .draft:
            guard debt.creatorId == appState.currentUser?.id else { return nil }
            return (
                "finalize_debt_desc".localized,
                "finalize_debt".localized,
                { Task { _ = await viewModel.finalizeDebt(debtId: debt.id) } }
            )
        case .active:
            guard suggestedPayAmount != nil else { return nil }
            return (
                "record_repayment_desc".localized,
                "record_repayment".localized,
                { showPaymentSheet = true }
            )
        case .settled, .cancelled:
            return nil
        }
    }

    private var suggestedPayAmount: Int? {
        guard let currentUserId = appState.currentUser?.id else { return nil }
        guard let debt = viewModel.selectedDebt else { return nil }
        guard let obligations = debt.obligations, !obligations.isEmpty else { return nil }
        let remaining = obligations.reduce(0) { partial, obligation in
            guard obligation.debtorId == currentUserId || obligation.fromUserId == currentUserId else {
                return partial
            }
            return partial + (obligation.remainingAmount ?? max(obligation.amount - (obligation.amountPaid ?? 0), 0))
        }
        return remaining > 0 ? remaining : nil
    }

    private func parseAmount(_ amount: String?) -> Int? {
        guard let amount else { return nil }
        return MoneyCodec.minorUnits(fromMajorString: amount)
    }
}
