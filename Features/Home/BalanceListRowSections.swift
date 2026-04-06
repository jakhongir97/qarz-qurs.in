import SwiftUI

struct BalanceListRowCard: View {
    let presentation: BalanceListRowPresentation
    let onPayNow: (() -> Void)?

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette {
        ChatPalette(colorScheme: colorScheme)
    }

    private var accentColor: Color {
        presentation.accentRole.color
    }

    private var amountColor: Color {
        presentation.cardState.amountColor(colorScheme: colorScheme, accentColor: accentColor)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BalanceListRowHeaderSection(
                presentation: presentation,
                palette: palette,
                statusColor: accentColor,
                amountColor: amountColor
            )

            if !presentation.metaBadges.isEmpty {
                BalanceListRowMetaSection(badges: presentation.metaBadges)
            }

            if !presentation.participantTags.isEmpty {
                BalanceListRowParticipantsSection(tags: presentation.participantTags)
            }

            if let progress = presentation.paymentProgress {
                BalanceListRowProgressSection(
                    progress: progress,
                    accentColor: accentColor,
                    palette: palette
                )
            }

            if let footer = presentation.footer {
                BalanceListRowFooterSection(
                    footer: footer,
                    statusColor: accentColor,
                    onPayNow: onPayNow
                )
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.04),
            radius: colorScheme == .dark ? 14 : 9,
            x: 0,
            y: 6
        )
    }
}

private struct BalanceListRowHeaderSection: View {
    let presentation: BalanceListRowPresentation
    let palette: ChatPalette
    let statusColor: Color
    let amountColor: Color

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 38, height: 38)
                    .overlay(
                        Circle()
                            .stroke(palette.border, lineWidth: 1)
                    )
                Image(systemName: presentation.directionIconName)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
            }
            .padding(.top, 2)

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(presentation.primaryTitle)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let statusLabel = presentation.statusLabel {
                        BalanceStatusPill(text: statusLabel, color: statusColor)
                    }
                }

                if let subtitle = presentation.subtitle {
                    Text(subtitle)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Text(presentation.directionText)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 10)

            VStack(alignment: .trailing, spacing: 4) {
                Text(presentation.amountText)
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(amountColor)
                    .multilineTextAlignment(.trailing)

                if let createdAtLabel = presentation.createdAtLabel {
                    Text(createdAtLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
    }
}

private struct BalanceListRowMetaSection: View {
    let badges: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(badges, id: \.self) { badge in
                    BalanceMetaPill(text: badge)
                }
            }
        }
    }
}

private struct BalanceListRowParticipantsSection: View {
    let tags: [BalanceListRowPersonTag]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(tags) { tag in
                    BalancePersonPill(tag: tag)
                }
            }
        }
    }
}

private struct BalanceListRowProgressSection: View {
    let progress: BalanceListRowProgress
    let accentColor: Color
    let palette: ChatPalette

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(progress.text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            ProgressView(value: Double(progress.paid), total: Double(progress.total))
                .tint(accentColor)
        }
    }
}

private struct BalanceListRowFooterSection: View {
    let footer: BalanceListRowFooter
    let statusColor: Color
    let onPayNow: (() -> Void)?

    var body: some View {
        switch footer {
        case .payNow(let amountText):
            if let onPayNow {
                BalancePayNowButton(amountText: amountText, onPayNow: onPayNow)
            }
        case .status(let text):
            HStack {
                Spacer(minLength: 0)
                BalanceStatusPill(text: text, color: statusColor)
                Spacer(minLength: 0)
            }
        }
    }
}

private struct BalancePayNowButton: View {
    let amountText: String
    let onPayNow: () -> Void

    var body: some View {
        Button(action: onPayNow) {
            HStack(spacing: 8) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("button_pay_now".localized)
                    .font(.system(size: 13, weight: .bold))
                Spacer(minLength: 8)
                Text(amountText)
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundStyle(AppColors.background)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(AppColors.primary)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

private struct BalancePersonPill: View {
    let tag: BalanceListRowPersonTag

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette {
        ChatPalette(colorScheme: colorScheme)
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(tag.initials)
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: 15, height: 15)
                .background(
                    Circle()
                        .fill(palette.surfaceAlt)
                )

            Text(tag.name)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(.primary.opacity(tag.isCurrentUser ? 0.82 : 0.9))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(palette.surfaceAlt)
        )
        .overlay(
            Capsule()
                .stroke(palette.border, lineWidth: 0.9)
        )
    }
}

private struct BalanceMetaPill: View {
    let text: String

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette {
        ChatPalette(colorScheme: colorScheme)
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.border, lineWidth: 1)
            )
    }
}

private struct BalanceStatusPill: View {
    let text: String
    let color: Color

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette {
        ChatPalette(colorScheme: colorScheme)
    }

    var body: some View {
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .tracking(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(color.opacity(0.88))
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.border, lineWidth: 1)
            )
    }
}

private extension BalanceListRowAccentRole {
    var color: Color {
        switch self {
        case .primary:
            return AppColors.primary
        case .success:
            return AppColors.success
        case .warning:
            return AppColors.warning
        case .muted:
            return AppColors.muted
        }
    }
}

private extension BalanceListRowCardState {
    func amountColor(colorScheme: ColorScheme, accentColor: Color) -> Color {
        switch self {
        case .closed:
            return colorScheme == .dark ? Color.white.opacity(0.84) : Color.primary.opacity(0.72)
        default:
            return accentColor
        }
    }
}
