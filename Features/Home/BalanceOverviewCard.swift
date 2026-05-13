import SwiftUI

struct BalanceOverviewCard: View {
    let title: String
    let subtitle: String
    let amount: String
    let itemCountText: String
    let accentColor: Color
    let icon: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12))
                        .frame(width: 46, height: 46)
                        .overlay(
                            Circle()
                                .stroke(accentColor.opacity(0.30), lineWidth: 1)
                        )
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 10)

                Text(itemCountText)
                    .font(.system(size: 10, weight: .bold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .foregroundStyle(accentColor)
                    .background(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.10))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(accentColor.opacity(0.25), lineWidth: 1)
                    )
            }

            Text(amount)
                .font(.system(size: amount.contains("+") ? 24 : 30, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accentColor)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface)
                .overlay {
                    if !AppColors.usesFlatSurfaces {
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        accentColor.opacity(colorScheme == .dark ? 0.13 : 0.07)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
    }
}
