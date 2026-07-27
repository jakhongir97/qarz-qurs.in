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
                    // Read as the bar's name instead of as its own element, so
                    // the step is not announced twice.
                    .accessibilityHidden(true)
            }

            // The bar carried a value with no name: VoiceOver said "2 slash 3"
            // and nothing about what was being counted. The current step is that
            // name, and it is already the visible heading of this card.
            ProgressView(value: progress)
                .tint(AppColors.primary)
                .accessibilityLabel(currentStep?.title ?? "")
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: AppSpacing.medium) {
                Circle()
                    .fill(isSelected ? AppColors.primary.opacity(0.18) : palette.surfaceAlt)
                    .frame(width: AppIconSize.small, height: AppIconSize.small)
                    .overlay(
                        Image(systemName: isSelected ? "checkmark" : "plus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isSelected ? AppColors.primary : .primary)
                            // Plus morphs into the checkmark as a tag is added,
                            // matching the state-glyph motion used elsewhere in chat.
                            .modifier(TagSelectionGlyphTransition(reduceMotion: reduceMotion))
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer()
            }
            .padding(AppSpacing.medium)
            .frame(minHeight: AppIconSize.medium)
            .chatCardStyle(cornerRadius: AppRadius.small)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// Reduce-Motion-gated symbol replace for the tag add/selected glyph. iOS 16
/// keeps the plain hard-swap between plus and checkmark.
private struct TagSelectionGlyphTransition: ViewModifier {
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        if #available(iOS 17, *), !reduceMotion {
            content.contentTransition(.symbolEffect(.replace))
        } else {
            content
        }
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
                HStack(spacing: AppSpacing.small) {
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
