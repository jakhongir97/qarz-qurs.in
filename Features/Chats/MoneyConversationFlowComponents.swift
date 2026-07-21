import SwiftUI

struct MoneyFlowStep: Identifiable {
    let id: String
    let title: String
    let isDone: Bool
    let isCurrent: Bool
}

struct MoneyFlowTimeline: View {
    let steps: [MoneyFlowStep]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let currentStep = steps.first(where: \.isCurrent) ?? steps.last
        let completedCount = steps.filter(\.isDone).count
        let progress = steps.isEmpty ? 0 : Double(completedCount) / Double(steps.count)

        VStack(alignment: .leading, spacing: AppSpacing.small) {
            if let currentStep {
                Text(currentStep.title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
            }

            ProgressView(value: progress)
                .tint(AppColors.primary)
                .accessibilityValue("\(completedCount) / \(steps.count)")
        }
        .padding(AppSpacing.large)
        .appSurface(
            cornerRadius: AppRadius.medium,
            shadow: .none,
            fill: palette.surface,
            border: palette.border
        )
    }

    private func dotColor(for step: MoneyFlowStep) -> Color {
        if step.isDone { return AppColors.success }
        if step.isCurrent { return .primary }
        return .secondary.opacity(0.35)
    }

    private func labelColor(for step: MoneyFlowStep) -> Color {
        if step.isDone || step.isCurrent { return .primary }
        return .secondary
    }

    private func connectorColor(from step: MoneyFlowStep) -> Color {
        if step.isDone { return AppColors.success.opacity(0.7) }
        return .secondary.opacity(0.25)
    }
}

struct MoneyConversationListRow: View {
    let avatar: String
    let title: String
    let subtitle: String
    let subtitleColor: Color
    let typeLabel: String
    let typeIcon: String
    let typeColor: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(typeColor.opacity(colorScheme == .dark ? 0.20 : 0.13))
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .overlay(
                        Circle()
                            .stroke(typeColor.opacity(0.26), lineWidth: 1)
                    )
                Text(avatar)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(typeColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(2)
            }

            Spacer()

            Label(typeLabel, systemImage: typeIcon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(typeColor)
                .labelStyle(.titleAndIcon)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(typeColor.opacity(colorScheme == .dark ? 0.16 : 0.09))
                .clipShape(Capsule())
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.medium)
        .contentShape(Rectangle())
    }
}

struct MoneyTagSelectionRow: View {
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(isSelected ? AppColors.primary.opacity(0.18) : palette.surfaceAlt)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: isSelected ? "checkmark" : "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(isSelected ? AppColors.primary : .primary)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer()
            }
            .padding(12)
            .chatCardStyle(cornerRadius: 14)
        }
        .buttonStyle(.plain)
    }
}

struct MoneyNextStepCard: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let isLoading: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textSecondary)

            Text(subtitle)
                .font(.body)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .tint(AppColors.onPrimary)
                    }
                    Text(buttonTitle)
                        .font(.headline.weight(.semibold))
                }
                .foregroundStyle(AppColors.onPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 56)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}
