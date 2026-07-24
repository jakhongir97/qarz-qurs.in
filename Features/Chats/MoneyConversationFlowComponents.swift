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
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isSelected ? AppColors.primary : .primary)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption.weight(.medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer()
            }
            .padding(12)
            .chatCardStyle(cornerRadius: 14)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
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
                    }
                    Text(buttonTitle)
                        .font(.headline.weight(.semibold))
                }
            }
            .buttonStyle(.appPrimary(isLoading: isLoading))
            .disabled(isLoading)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}
