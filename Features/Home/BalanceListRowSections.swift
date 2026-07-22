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
        VStack(alignment: .leading, spacing: AppSpacing.large) {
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
        .padding(.vertical, AppSpacing.large)
        .contentShape(Rectangle())
    }
}

private struct BalanceListRowHeaderSection: View {
    let presentation: BalanceListRowPresentation
    let palette: ChatPalette
    let statusColor: Color
    let amountColor: Color

    var body: some View {
        HStack(alignment: .top, spacing: AppSpacing.medium) {
            Image(systemName: presentation.directionIconName)
                .font(.headline.bold())
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.control, height: AppIconSize.control)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(presentation.primaryTitle)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if let subtitle = presentation.subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: AppSpacing.small) {
                    Text(presentation.directionText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)

                    if let statusLabel = presentation.statusLabel {
                        AppStatusPill(statusLabel, tint: statusColor)
                    }
                }
            }
            .layoutPriority(1)

            Spacer(minLength: AppSpacing.xSmall)

            VStack(alignment: .trailing, spacing: AppSpacing.xSmall) {
                Text(presentation.amountText)
                    .font(.title3.bold())
                    .monospacedDigit()
                    .foregroundStyle(amountColor)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.64)

                if let createdAtLabel = presentation.createdAtLabel {
                    Text(createdAtLabel)
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(maxWidth: 132, alignment: .trailing)
        }
    }
}

private struct BalanceListRowMetaSection: View {
    let badges: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.xSmall) {
                ForEach(badges, id: \.self) { badge in
                    AppStatusPill(badge, tint: AppColors.textSecondary)
                }
            }
        }
    }
}

private struct BalanceListRowParticipantsSection: View {
    let tags: [BalanceListRowPersonTag]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.xSmall) {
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
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(progress.text)
                .font(.caption)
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
                AppStatusPill(text, tint: statusColor)
                Spacer(minLength: 0)
            }
        }
    }
}

private struct BalancePayNowButton: View {
    let amountText: String
    let onPayNow: () -> Void

    var body: some View {
        HStack {
            Spacer(minLength: 0)

            Button(action: onPayNow) {
                Label("button_pay_now".localized, systemImage: "creditcard.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColors.onPrimary)
                    .padding(.horizontal, AppSpacing.medium)
                    .frame(minHeight: 44)
                    .background(
                        AppColors.primary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\("button_pay_now".localized), \(amountText)")
        }
    }
}

private struct BalancePersonPill: View {
    let tag: BalanceListRowPersonTag

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette {
        ChatPalette(colorScheme: colorScheme)
    }

    var body: some View {
        HStack(spacing: AppSpacing.xSmall) {
            Text(tag.initials)
                .font(.caption2.bold())
                .foregroundStyle(.primary)
                .frame(width: 20, height: 20)
                .background(
                    Circle()
                        .fill(palette.surfaceAlt)
                )

            Text(tag.name)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(.primary.opacity(tag.isCurrentUser ? 0.82 : 0.9))
        }
        .padding(.horizontal, AppSpacing.small)
        .padding(.vertical, AppSpacing.xSmall)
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
