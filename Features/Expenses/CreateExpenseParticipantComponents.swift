import SwiftUI

struct CreateExpenseMemberToggleRow: View {
    let initials: String
    let name: String
    let subtitle: String
    let isSelected: Bool
    let isLocked: Bool

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 12) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .overlay(
                    Text(initials)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.primary)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            if isLocked {
                Image(systemName: "lock.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
            } else {
                ZStack {
                    // The unselected ring must clear the 3:1 non-text contrast
                    // minimum on the card in both modes — the hairline border
                    // token all but vanishes in light mode, making the row
                    // read as dead rather than includable.
                    Circle()
                        .stroke(Color.primary.opacity(0.45), lineWidth: 2)
                        .frame(width: 22, height: 22)
                    if isSelected {
                        Circle()
                            .fill(AppColors.primary)
                            .frame(width: 22, height: 22)
                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                    }
                }
            }
        }
        .padding(.vertical, AppSpacing.small)
        .background(isLocked ? palette.surfaceAlt.opacity(0.5) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
    }
}
