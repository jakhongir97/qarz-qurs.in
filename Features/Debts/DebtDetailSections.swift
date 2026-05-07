import SwiftUI

struct DebtPaymentView: View {
    let debtId: Int
    @ObservedObject var viewModel: DebtsViewModel

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var amount = ""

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

                    Button(action: submitPayment) {
                        if viewModel.isLoading {
                            ProgressView()
                                .tint(AppColors.background)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        } else {
                            Text("submit".localized)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(AppColors.background)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                    }
                    .background(
                        LinearGradient(
                            colors: [AppColors.primary, AppColors.primary],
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
                    Button("cancel".localized, action: dismiss.callAsFunction)
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func submitPayment() {
        Task {
            if await viewModel.payDebt(debtId: debtId, amount: amount) {
                dismiss()
            }
        }
    }
}

struct DebtDetailContent: View {
    let snapshot: DebtDetailSnapshot
    let isLoading: Bool
    let onNextStep: (DebtDetailAction) -> Void
    let onCancel: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 24) {
            DebtDetailHeader(snapshot: snapshot)
                .padding(.top, 20)

            MoneyFlowTimeline(steps: snapshot.statusSteps)
                .padding(.horizontal, 24)

            if let progress = snapshot.progress {
                DebtDetailProgressCard(progress: progress)
                    .padding(.horizontal, 24)
            }

            if !snapshot.participants.isEmpty {
                DebtDetailParticipantsSection(participants: snapshot.participants)
            }

            if let document = snapshot.acceptanceDocument {
                DebtAcceptanceDocumentCard(
                    document: document,
                    isLoading: isLoading,
                    onAccept: { onNextStep(.accept) },
                    onReject: { onNextStep(.reject) }
                )
                .padding(.horizontal, 24)
            } else if let nextStep = snapshot.nextStep {
                MoneyNextStepCard(
                    title: "next_step".localized,
                    subtitle: nextStep.subtitle,
                    buttonTitle: nextStep.buttonTitle,
                    isLoading: isLoading,
                    action: { onNextStep(nextStep.action) }
                )
                .padding(.horizontal, 24)
            }

            if snapshot.canCancel {
                Button(role: .destructive, action: onCancel) {
                    Text("debt_cancel".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                }
                .buttonStyle(.bordered)
                .padding(.horizontal, 24)
            }

            if let informationalMessage = snapshot.informationalMessage {
                Text(informationalMessage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 24)
            }

            Spacer(minLength: 16)
        }
    }
}

private struct DebtAcceptanceDocumentCard: View {
    let document: ObligationAcceptanceDocument
    let isLoading: Bool
    let onAccept: () -> Void
    let onReject: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 14) {
            Text("Obligation terms")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(AppColors.muted)

            if let acceptanceText = document.acceptanceText {
                Text(acceptanceText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            if let summary = document.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(summary, id: \.self) { item in
                        Text("• \(item)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }

            if let legalNote = document.legalNote {
                Text(legalNote)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            HStack(spacing: 10) {
                Button(role: .destructive, action: onReject) {
                    Text("Reject")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                }
                .buttonStyle(.bordered)
                .disabled(isLoading)

                Button(action: onAccept) {
                    Text(document.checkboxLabel ?? "Accept terms")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(AppColors.background)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(AppColors.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }
        }
        .padding(18)
        .chatCardStyle(cornerRadius: 22)
    }
}

struct DebtCancellationSheet: View {
    @Binding var reasonCode: DebtCancelReasonCode
    @Binding var reasonNote: String
    let isSubmitting: Bool
    let onClose: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("debt_cancellation_reason".localized) {
                    Picker("debt_cancellation_reason".localized, selection: $reasonCode) {
                        ForEach(DebtCancelReasonCode.allCases) { reason in
                            Text(reason.title).tag(reason)
                        }
                    }
                }

                Section("debt_cancellation_note_optional".localized) {
                    TextField(
                        "debt_cancellation_note_placeholder".localized,
                        text: $reasonNote,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                }
            }
            .navigationTitle("debt_cancel".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: onConfirm) {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("button_confirm".localized)
                        }
                    }
                    .disabled(isSubmitting)
                }
            }
        }
    }
}

private struct DebtDetailHeader: View {
    let snapshot: DebtDetailSnapshot

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 12) {
            Text(snapshot.title)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(.primary)

            Text(snapshot.statusText.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(statusColor(snapshot.status))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(palette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )

            if let amountText = snapshot.amountText {
                Text(amountText)
                    .font(.system(size: 32, weight: .bold))
                    .foregroundStyle(.primary)
            }
        }
    }

    private func statusColor(_ status: DebtStatus) -> Color {
        switch status {
        case .draft:
            return AppColors.warning
        case .active:
            return AppColors.primary
        case .settled:
            return AppColors.success
        case .cancelled:
            return .gray
        }
    }
}

private struct DebtDetailProgressCard: View {
    let progress: DebtDetailProgressSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("payment_progress".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(AppColors.muted)

            VStack(spacing: 8) {
                ProgressView(value: progress.progress)
                    .tint(AppColors.primary)

                HStack {
                    Text(progress.paidText)
                        .font(.system(size: 13, weight: .medium))
                    Spacer()
                    Text(progress.totalText)
                        .font(.system(size: 13, weight: .medium))
                }
                .foregroundStyle(AppColors.muted)
            }
        }
        .padding(20)
        .chatCardStyle(cornerRadius: 24)
    }
}

private struct DebtDetailParticipantsSection: View {
    let participants: [DebtDetailParticipantPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("participants_caps".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(AppColors.muted)
                .padding(.horizontal, 24)

            VStack(spacing: 12) {
                ForEach(participants) { participant in
                    DebtDetailParticipantRow(participant: participant)
                }
            }
            .padding(.horizontal, 24)
        }
    }
}

private struct DebtDetailParticipantRow: View {
    let participant: DebtDetailParticipantPresentation

    var body: some View {
        HStack {
            Image(systemName: "person.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(AppColors.muted)

            Text(participant.displayName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)

            Spacer()

            if let plannedAmountText = participant.plannedAmountText {
                Text(plannedAmountText)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
            }
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 20)
    }
}
