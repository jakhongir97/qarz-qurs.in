import SwiftUI

enum MoneyChatContextTone {
    case neutral
    case positive
    case caution

    var accent: Color {
        switch self {
        case .neutral:
            return AppColors.primary
        case .positive:
            return AppColors.success
        case .caution:
            return AppColors.warning
        }
    }
}

struct MoneyChatContextCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let value: String
    let tone: MoneyChatContextTone
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.large) {
            HStack(spacing: AppSpacing.medium) {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .overlay {
                        Image(systemName: icon)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(AppColors.onPrimary)
                    }

                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)

                Spacer(minLength: AppSpacing.small)
            }

            Text(value)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .accessibilityLabel("\(title), \(value)")

            if !subtitle.isEmpty {
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: palette.surface,
            border: palette.border
        )
    }
}
