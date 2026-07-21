import SwiftUI

struct DebtDetailContent: View {
    let snapshot: DebtDetailSnapshot
    let isLoading: Bool
    let onNextStep: (DebtDetailAction) -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.xxLarge) {
            DebtDetailSummaryCard(snapshot: snapshot)

            DebtDetailFactsSection(snapshot: snapshot)

            if !snapshot.participants.isEmpty {
                DebtDetailParticipantsSection(participants: snapshot.participants)
            }

            if !snapshot.payments.isEmpty {
                DebtDetailPaymentsSection(payments: snapshot.payments)
            }

            if let document = snapshot.acceptanceDocument {
                DebtAcceptanceDocumentCard(
                    document: document,
                    isLoading: isLoading,
                    onAccept: { onNextStep(.accept) },
                    onReject: { onNextStep(.reject) }
                )
            } else if let nextStep = snapshot.nextStep {
                DebtNextStepSection(
                    nextStep: nextStep,
                    isLoading: isLoading,
                    action: { onNextStep(nextStep.action) }
                )
            }

            if snapshot.canCancel {
                Button(role: .destructive, action: onCancel) {
                    Text("debt_cancel".localized)
                        .font(.headline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: AppIconSize.control)
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }

            if let informationalMessage = snapshot.informationalMessage {
                Label(informationalMessage, systemImage: "checkmark.circle.fill")
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 16)
        }
        .padding(.horizontal, 20)
        .padding(.top, AppSpacing.medium)
        .padding(.bottom, 40)
    }
}

private struct DebtAcceptanceDocumentCard: View {
    let document: ObligationAcceptanceDocument
    let isLoading: Bool
    let onAccept: () -> Void
    let onReject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            Text("obligation_terms".localized)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)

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

            if let legalNote = document.legalNote {
                Text(legalNote)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onAccept) {
                HStack(spacing: AppSpacing.small) {
                    if isLoading {
                        ProgressView().tint(AppColors.onPrimary)
                    }
                    Text(document.checkboxLabel ?? "button_accept_terms".localized)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary)
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: 56)
                .padding(.horizontal, AppSpacing.medium)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.medium))
            }
            .buttonStyle(.plain)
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

private struct DebtDetailSummaryCard: View {
    let snapshot: DebtDetailSnapshot

    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize: CGFloat = 46

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            HStack(spacing: AppSpacing.medium) {
                Label(snapshot.statusText, systemImage: statusIcon)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(snapshot.status == .rejected ? AppColors.error : AppColors.primary)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.vertical, AppSpacing.small)
                    .background(AppColors.onPrimary, in: Capsule())

                Spacer(minLength: AppSpacing.small)

                Image(systemName: "banknote.fill")
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .background(AppColors.onPrimary, in: RoundedRectangle(cornerRadius: AppRadius.small))
            }

            Text(snapshot.title)
                .font(.title.weight(.bold))
                .foregroundStyle(AppColors.onPrimary)
                .fixedSize(horizontal: false, vertical: true)

            if let amountText = snapshot.amountText {
                Text(amountText)
                    .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(AppColors.onPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
            }

            if let progress = snapshot.progress {
                Divider().overlay(AppColors.onPrimary.opacity(0.24))
                ProgressView(value: progress.progress).tint(AppColors.onPrimary)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.large) {
                        DebtHeroStat(title: "label_paid".localized, value: progress.paidText)
                        DebtHeroStat(
                            title: "remaining".localized.trimmingCharacters(in: CharacterSet(charactersIn: ":")),
                            value: progress.remainingText
                        )
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        DebtHeroStat(title: "label_paid".localized, value: progress.paidText)
                        DebtHeroStat(
                            title: "remaining".localized.trimmingCharacters(in: CharacterSet(charactersIn: ":")),
                            value: progress.remainingText
                        )
                    }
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
        switch snapshot.status {
        case .draft: return "pencil"
        case .active, .partiallyAccepted, .approvalPending: return "clock.fill"
        case .settled: return "checkmark"
        case .cancelled: return "xmark"
        case .rejected: return "exclamationmark"
        }
    }
}

private struct DebtHeroStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.68))
            Text(value)
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DebtDetailFactsSection: View {
    let snapshot: DebtDetailSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("debt_details".localized)
                .font(.title2.weight(.bold))
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                DebtFactRow(title: "label_mode".localized, value: snapshot.modeText)

                if let splitTypeText = snapshot.splitTypeText {
                    Divider()
                    DebtFactRow(title: "split_type".localized, value: splitTypeText)
                }

                if let period = cleaned(snapshot.period) {
                    Divider()
                    DebtFactRow(title: "label_period".localized, value: period)
                }

                if let dueDate = cleaned(snapshot.dueDate) {
                    Divider()
                    DebtFactRow(title: "label_due_date".localized, value: dueDate)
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

private struct DebtFactRow: View {
    let title: String
    let value: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.large) {
                label
                Spacer(minLength: AppSpacing.large)
                detail.multilineTextAlignment(.trailing)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                label
                detail.multilineTextAlignment(.leading)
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

private struct DebtDetailParticipantsSection: View {
    let participants: [DebtDetailParticipantPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("participants".localized)
                .font(.title2.weight(.bold))
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(participants.enumerated()), id: \.element.id) { index, participant in
                    DebtDetailParticipantRow(participant: participant)
                    if index < participants.count - 1 {
                        Divider().padding(.leading, 62)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct DebtDetailParticipantRow: View {
    let participant: DebtDetailParticipantPresentation

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Image(systemName: "person.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small))

            Text(participant.displayName)
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: AppSpacing.small)

            if let plannedAmountText = participant.plannedAmountText {
                Text(plannedAmountText)
                    .font(.body.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .padding(.vertical, AppSpacing.medium)
    }
}

private struct DebtDetailPaymentsSection: View {
    let payments: [DebtDetailPaymentPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("payments".localized.localizedCapitalized)
                .font(.title2.weight(.bold))
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(payments.enumerated()), id: \.element.id) { index, payment in
                    DebtDetailPaymentRow(sequence: index + 1, payment: payment)
                    if index < payments.count - 1 {
                        Divider().padding(.leading, 62)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct DebtDetailPaymentRow: View {
    let sequence: Int
    let payment: DebtDetailPaymentPresentation

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Image(systemName: "arrow.down.left")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small))

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text("\("payment".localized) \(sequence)")
                    .font(.body.weight(.semibold))
                Text(payment.statusText)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
            }

            Spacer(minLength: AppSpacing.small)

            Text(payment.amountText)
                .font(.body.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(.vertical, AppSpacing.medium)
    }
}

private struct DebtNextStepSection: View {
    let nextStep: DebtDetailNextStep
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text(nextStep.subtitle)
                .font(.body)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: action) {
                HStack(spacing: AppSpacing.small) {
                    if isLoading {
                        ProgressView().tint(AppColors.onPrimary)
                    }
                    Text(nextStep.buttonTitle)
                        .font(.headline.weight(.semibold))
                }
                .foregroundStyle(AppColors.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.medium))
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
        }
    }
}
