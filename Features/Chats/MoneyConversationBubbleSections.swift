import SwiftUI

struct MoneyChatBubbleColors {
    let colorScheme: ColorScheme
    let palette: ChatPalette
    let style: MoneyChatBubbleResolvedStyle

    var bubbleFill: Color {
        style.cardStatus == .closed ? palette.surfaceAlt : palette.surface
    }

    var bubbleBorder: Color {
        palette.border
    }

    var contentPrimary: Color {
        colorScheme == .dark ? Color.white.opacity(0.95) : .primary
    }

    var contentSecondary: Color {
        colorScheme == .dark ? Color.white.opacity(0.84) : Color.primary.opacity(0.72)
    }

    var contentTertiary: Color {
        colorScheme == .dark ? Color.white.opacity(0.72) : .secondary
    }

    var amount: Color {
        contentPrimary
    }

    var chipText: Color {
        colorScheme == .dark ? Color.white.opacity(0.95) : .primary
    }

    func accent(for tone: MoneyChatBubbleTone) -> Color {
        switch tone {
        case .expense:
            return AppColors.warning
        case .debt:
            return AppColors.primary
        case .bundle:
            return AppColors.success
        case .draft:
            return AppColors.warning
        case .settled:
            return AppColors.success
        case .closed:
            return AppColors.muted
        case .cancelled:
            return AppColors.error
        case .neutral:
            return AppColors.muted
        }
    }
}

struct MoneyChatBubbleAvatar: View {
    let avatarText: String?
    let senderLabel: String?
    let isOutgoing: Bool
    let colors: MoneyChatBubbleColors

    var body: some View {
        Text(MoneyChatBubbleSupport.avatarLabel(
            avatarText: avatarText,
            senderLabel: senderLabel,
            isOutgoing: isOutgoing
        ))
        .font(.system(size: 10, weight: .bold))
        .foregroundStyle(colors.contentPrimary)
        .frame(width: 28, height: 28)
        .background(
            Circle()
                .fill(colors.palette.surfaceAlt)
                .overlay(
                    Circle()
                        .stroke(colors.palette.border, lineWidth: 1)
                )
        )
    }
}

struct MoneyChatBubbleCard: View {
    let senderLabel: String?
    let title: String
    let amount: String
    let detail: MoneyChatDetail?
    let meta: String?
    let status: String?
    let badge: String?
    let participantLayout: MoneyChatBubbleParticipantLayout
    let compactParticipantLayout: MoneyChatBubbleParticipantLayout
    let timestamp: String?
    let isOutgoing: Bool
    let colors: MoneyChatBubbleColors

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            if badge != nil || status != nil {
                MoneyChatBubbleChipRow(
                    badge: badge,
                    status: status,
                    colors: colors
                )
            }

            Text(title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(colors.contentPrimary)

            Text(amount)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(colors.amount)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            if let detail {
                Text(detail.text)
                    .font(.body.weight(.medium))
                    .foregroundStyle(colors.contentSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let meta {
                Text(meta)
                    .font(.subheadline)
                    .foregroundStyle(colors.contentSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !participantLayout.visibleTags.isEmpty {
                MoneyChatBubbleParticipantTagsRow(
                    layout: participantLayout,
                    colors: colors
                )
            }

            if !compactParticipantLayout.visibleTags.isEmpty {
                MoneyChatBubbleCompactParticipantsRow(
                    layout: compactParticipantLayout,
                    colors: colors
                )
            }

            if senderLabel != nil || timestamp != nil {
                HStack(spacing: AppSpacing.small) {
                    if let senderLabel {
                        Text(senderLabel)
                    }
                    if senderLabel != nil && timestamp != nil {
                        Text("•")
                    }
                    if let timestamp {
                        Text(timestamp)
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(colors.contentTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.large,
            shadow: .subtle,
            fill: colors.bubbleFill,
            border: colors.bubbleBorder
        )
    }
}

private struct MoneyChatBubbleChipRow: View {
    let badge: String?
    let status: String?
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: 8) {
            if let badge {
                MoneyChatBubbleChip(title: badge, colors: colors)
            }

            Spacer(minLength: 8)

            if let status {
                MoneyChatBubbleChip(title: status, colors: colors)
            }
        }
    }
}

private struct MoneyChatBubbleChip: View {
    let title: String
    let colors: MoneyChatBubbleColors

    var body: some View {
        Text(displayTitle)
            .font(.caption.weight(.semibold))
            .foregroundStyle(colors.contentSecondary)
    }

    private var displayTitle: String {
        title.localizedCapitalized
    }
}

private struct MoneyChatBubbleParticipantTagsRow: View {
    let layout: MoneyChatBubbleParticipantLayout
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: 6) {
            ForEach(layout.visibleTags) { participant in
                MoneyChatBubbleParticipantChip(
                    participant: participant,
                    colors: colors
                )
            }

            if layout.hiddenCount > 0 {
                Text("+\(layout.hiddenCount)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(colors.contentSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MoneyChatBubbleParticipantChip: View {
    let participant: MoneyChatParticipantTag
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: 5) {
            Text(MoneyChatBubbleSupport.initials(from: participant.name))
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(colors.contentPrimary)
                .frame(width: 15, height: 15)
                .background(
                    Circle()
                        .fill(colors.palette.surfaceAlt)
                )

            Text(MoneyChatBubbleSupport.participantLabel(participant))
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .foregroundStyle(colors.contentPrimary.opacity(0.88))
        }
    }
}

private struct MoneyChatBubbleCompactParticipantsRow: View {
    let layout: MoneyChatBubbleParticipantLayout
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(layout.visibleTags.enumerated()), id: \.element.id) { index, participant in
                MoneyChatBubbleCompactParticipantCircle(
                    participant: participant,
                    colors: colors
                )
                .offset(x: CGFloat(-index * 8))
                .zIndex(Double(layout.visibleTags.count - index))
            }

            if layout.hiddenCount > 0 {
                Text("+\(layout.hiddenCount)")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(colors.contentPrimary.opacity(0.86))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(colors.palette.surfaceAlt)
                    )
                    .overlay(
                        Capsule()
                            .stroke(colors.palette.border, lineWidth: 1)
                    )
                    .offset(x: CGFloat(-layout.visibleTags.count * 8))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }
}

private struct MoneyChatBubbleCompactParticipantCircle: View {
    let participant: MoneyChatParticipantTag
    let colors: MoneyChatBubbleColors

    var body: some View {
        Text(MoneyChatBubbleSupport.initials(from: participant.name))
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(colors.contentPrimary)
            .frame(width: 24, height: 24)
            .background(
                Circle()
                    .fill(colors.palette.surfaceAlt)
            )
            .overlay(
                Circle()
                    .stroke(
                        participant.isCurrentUser ? AppColors.primary : colors.palette.border,
                        lineWidth: participant.isCurrentUser ? 1.4 : 1
                    )
            )
    }
}
