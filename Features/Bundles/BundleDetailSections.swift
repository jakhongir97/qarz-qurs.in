import SwiftUI

struct BundleDetailContent: View {
    let groupId: Int
    let bundle: ExpenseBundle
    let snapshot: BundleDetailSnapshot
    let obligations: [ObligationSnapshot]
    let isLoading: Bool
    var memberNames: [Int: String] = [:]
    var currentUserId: Int? = nil
    let onNextStep: (BundleDetailAction) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xxLarge) {
            BundleDetailHeaderCard(snapshot: snapshot)

            if let expenses = bundle.expenses, !expenses.isEmpty {
                BundleDetailExpensesSection(groupId: groupId, expenses: expenses)
            }

            if !obligations.isEmpty {
                BundleDetailObligationsSection(
                    obligations: obligations,
                    memberNames: memberNames,
                    currentUserId: currentUserId
                )
            }

            if let nextStep = snapshot.nextStep {
                MoneyNextStepCard(
                    title: "next_step".localized,
                    subtitle: nextStep.subtitle,
                    buttonTitle: nextStep.buttonTitle,
                    isLoading: isLoading,
                    action: { onNextStep(nextStep.action) }
                )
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
                .font(.footnote.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, 24)
    }
}

private struct BundleDetailHeaderCard: View {
    let snapshot: BundleDetailSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            HStack(spacing: AppSpacing.medium) {
                Label(snapshot.statusText, systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.vertical, AppSpacing.small)
                    .background(AppColors.onPrimary, in: Capsule())

                Spacer(minLength: AppSpacing.small)

                Image(systemName: "square.stack.3d.up.fill")
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .background(AppColors.onPrimary, in: RoundedRectangle(cornerRadius: AppRadius.small))
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(snapshot.title)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(AppColors.onPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let note = snapshot.note {
                    Text(note)
                        .font(.body)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let plannedAmountText = snapshot.plannedAmountText {
                Text(plannedAmountText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppColors.onPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            HStack(spacing: AppSpacing.large) {
                BundleDetailStatRow(title: "label_created".localized, value: snapshot.createdAtText)
                BundleDetailStatRow(title: "label_expenses".localized, value: "\(snapshot.expenseCount)")
                if let paidAmountText = snapshot.paidAmountText {
                    BundleDetailStatRow(title: "label_paid".localized, value: paidAmountText)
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
}

private struct BundleDetailExpensesSection: View {
    let groupId: Int
    let expenses: [Expense]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("section_expenses".localized)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(expenses.enumerated()), id: \.element.id) { index, expense in
                    NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)

                    if index < expenses.count - 1 {
                        Divider().padding(.leading, 58)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.small)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct BundleDetailObligationsSection: View {
    let obligations: [ObligationSnapshot]
    var memberNames: [Int: String] = [:]
    var currentUserId: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("section_obligations".localized)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(obligations.enumerated()), id: \.element.id) { index, obligation in
                    BundleDetailObligationRow(
                        obligation: obligation,
                        memberNames: memberNames,
                        currentUserId: currentUserId
                    )

                    if index < obligations.count - 1 {
                        Divider().padding(.leading, 58)
                    }
                }
            }
            .padding(.horizontal, AppSpacing.small)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct BundleDetailObligationRow: View {
    let obligation: ObligationSnapshot
    var memberNames: [Int: String] = [:]
    var currentUserId: Int? = nil

    // "Aziza owes You" beats an anonymous "Obligation" in a debt product;
    // fall back to the generic label only when names are unavailable.
    private var directionText: String {
        let debtorId = obligation.debtorId ?? obligation.fromUserId
        let creditorId = obligation.creditorId ?? obligation.toUserId
        guard let debtorName = displayName(for: debtorId),
              let creditorName = displayName(for: creditorId) else {
            return "label_obligation".localized
        }
        return String(format: "obligation_direction".localized, debtorName, creditorName)
    }

    private func displayName(for userId: Int?) -> String? {
        guard let userId else { return nil }
        if userId == currentUserId { return "obligation_you".localized }
        return memberNames[userId]
    }

    var body: some View {
        HStack {
            Image(systemName: "arrow.up.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small))

            Text(directionText)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Spacer()

            Text(
                MoneyCodec.currencyString(
                    fromMinorUnits: obligation.remainingAmount ?? obligation.amount,
                    code: obligation.currencyCode ?? "UZS"
                )
            )
                .font(.headline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
        .padding(AppSpacing.medium)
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
                .font(.footnote.weight(.bold))
                .foregroundStyle(tint)

            Text(message)
                .font(.footnote.weight(.medium))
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
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.68))

            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
