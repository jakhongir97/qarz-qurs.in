import SwiftUI

struct BundleDetailContent: View {
    let groupId: Int
    let bundle: ExpenseBundle
    let snapshot: BundleDetailSnapshot
    let obligations: [ObligationSnapshot]
    let isLoading: Bool
    let onNextStep: (BundleDetailAction) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 20) {
            BundleDetailHeaderCard(bundle: bundle, snapshot: snapshot)

            if let expenses = bundle.expenses, !expenses.isEmpty {
                BundleDetailExpensesSection(groupId: groupId, expenses: expenses)
            }

            if !obligations.isEmpty {
                BundleDetailObligationsSection(obligations: obligations)
            }

            if let nextStep = snapshot.nextStep {
                MoneyNextStepCard(
                    title: "next_step".localized,
                    subtitle: nextStep.subtitle,
                    buttonTitle: nextStep.buttonTitle,
                    isLoading: isLoading,
                    action: { onNextStep(nextStep.action) }
                )
                .padding(.horizontal, 24)
            } else if let statusFootnote = snapshot.statusFootnote {
                Text(statusFootnote)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            Spacer(minLength: 16)
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 40)
    }
}

struct BundleDetailUnavailableState: View {
    let errorMessage: String?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 14) {
            if let errorMessage, !errorMessage.isEmpty {
                BundleDetailStatusCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage
                )
            }

            Text("bundle_not_found".localized)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, 24)
    }
}

private struct BundleDetailHeaderCard: View {
    let bundle: ExpenseBundle
    let snapshot: BundleDetailSnapshot

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 16) {
            VStack(spacing: 10) {
                Text(snapshot.title)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)

                Text(snapshot.statusText.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.4)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.chipFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(palette.chipStroke, lineWidth: 1)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                if let note = snapshot.note {
                    Text(note)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }

            MoneyFlowTimeline(steps: snapshot.statusSteps)

            HStack(spacing: 16) {
                BundleDetailStatRow(
                    title: "label_created".localized,
                    value: snapshot.createdAtText
                )
                BundleDetailStatRow(
                    title: "label_expenses".localized,
                    value: "\(snapshot.expenseCount)"
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let plannedAmountText = snapshot.plannedAmountText,
               let paidAmountText = snapshot.paidAmountText {
                Rectangle()
                    .fill(palette.border)
                    .frame(height: 1)

                HStack(spacing: 16) {
                    BundleDetailStatRow(
                        title: "label_planned".localized,
                        value: plannedAmountText
                    )
                    BundleDetailStatRow(
                        title: "label_paid".localized,
                        value: paidAmountText
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .chatCardStyle(cornerRadius: 24)
    }
}

private struct BundleDetailExpensesSection: View {
    let groupId: Int
    let expenses: [Expense]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            Text("section_expenses".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            VStack(spacing: 12) {
                ForEach(expenses) { expense in
                    NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(14)
            .chatCardStyle(cornerRadius: 20)
        }
    }
}

private struct BundleDetailObligationsSection: View {
    let obligations: [ObligationSnapshot]

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            Text("section_obligations".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.5)
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            VStack(spacing: 12) {
                ForEach(obligations) { obligation in
                    BundleDetailObligationRow(obligation: obligation)
                }
            }
            .padding(14)
            .chatCardStyle(cornerRadius: 20)
        }
    }
}

private struct BundleDetailObligationRow: View {
    let obligation: ObligationSnapshot

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(
                    String(
                        format: "obligation_format".localized,
                        String(obligation.fromUserId ?? 0),
                        String(obligation.toUserId ?? 0)
                    )
                )
                .font(.subheadline)
                .foregroundStyle(.primary)
            }

            Spacer()

            Text(MoneyCodec.currencyString(fromMinorUnits: obligation.remainingAmount ?? obligation.amount))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.primary)
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 18)
    }
}

private struct BundleDetailStatusCard: View {
    let icon: String
    let tint: Color
    let message: String

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceAlt)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct BundleDetailStatRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
