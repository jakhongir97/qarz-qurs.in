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
        style.usesAccentAmount ? accent(for: style.dominantTone) : contentPrimary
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
        VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 5) {
            if let senderLabel, !isOutgoing {
                Text(senderLabel)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(colors.palette.textSecondary)
                    .padding(.horizontal, 6)
            }

            VStack(alignment: .leading, spacing: 9) {
                if badge != nil || status != nil {
                    MoneyChatBubbleChipRow(
                        badge: badge,
                        status: status,
                        colors: colors
                    )
                }

                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(colors.contentPrimary)

                Text(amount)
                    .font(.system(size: 20, weight: .black))
                    .monospacedDigit()
                    .foregroundStyle(colors.amount)

                if let detail {
                    Text(detail.text)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(colors.contentSecondary)
                }

                if let meta {
                    Text(meta)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(colors.contentSecondary)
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

                if let timestamp {
                    Text(timestamp)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(colors.contentTertiary)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(colors.bubbleFill)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(colors.bubbleBorder, lineWidth: 1)
            )
            .shadow(
                color: Color.black.opacity(colors.colorScheme == .dark ? 0.24 : 0.05),
                radius: colors.colorScheme == .dark ? 12 : 8,
                x: 0,
                y: 4
            )
        }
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
        Text(title)
            .font(.system(size: 9, weight: .bold))
            .tracking(1.1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(colors.chipText)
            .background(colors.palette.surfaceAlt)
            .overlay(
                Capsule()
                    .stroke(colors.palette.border, lineWidth: 0.8)
            )
            .clipShape(Capsule())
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
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(colors.contentPrimary.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(colors.palette.surfaceAlt)
                    )
                    .overlay(
                        Capsule()
                            .stroke(colors.palette.border, lineWidth: 0.9)
                    )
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
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(colors.contentPrimary.opacity(0.88))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(colors.palette.surfaceAlt)
        )
        .overlay(
            Capsule()
                .stroke(colors.palette.border, lineWidth: 0.9)
        )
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
