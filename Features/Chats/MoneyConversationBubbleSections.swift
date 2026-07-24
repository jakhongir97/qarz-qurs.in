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

    // Bubble ink rides the app-wide warm ramp. Hand-rolled white-opacity steps
    // made chat type read cool-gray next to every other screen and had to be
    // re-tuned by hand each time the palette moved.
    var contentPrimary: Color {
        AppColors.textPrimary
    }

    var contentSecondary: Color {
        AppColors.textSecondary
    }

    var contentTertiary: Color {
        AppColors.textSecondary.opacity(0.82)
    }

    var amount: Color {
        style.usesQuietAmount ? contentSecondary : contentPrimary
    }

    var amountFont: Font {
        .system(style.usesQuietAmount ? .title3 : .title2, design: .rounded, weight: .semibold)
    }
}

struct MoneyChatBubbleAvatar: View {
    let avatarText: String?
    let senderLabel: String?
    let isOutgoing: Bool
    let colors: MoneyChatBubbleColors

    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = 28

    var body: some View {
        Text(MoneyChatBubbleSupport.avatarLabel(
            avatarText: avatarText,
            senderLabel: senderLabel,
            isOutgoing: isOutgoing
        ))
        .font(.caption2.weight(.bold))
        .foregroundStyle(colors.contentPrimary)
        .minimumScaleFactor(0.7)
        .frame(width: diameter, height: diameter)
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
    /// Set only on cards the user can settle. It is the card's one affordance:
    /// without it nothing said a money card was even tappable.
    var payTitle: String? = nil
    /// When present the affordance settles in place; otherwise it stays a
    /// label and the card as a whole leads to Pay.
    var payAction: (() -> Void)? = nil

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
                .font(colors.amountFont)
                .monospacedDigit()
                .foregroundStyle(colors.amount)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            if let detail {
                // Direction is the pivotal fact in a debt app, and the palette
                // is monochrome, so weight and ink carry it: an obligation the
                // user owes reads at full strength, settled and owed stay quiet.
                Text(detail.text)
                    .font(Font.body.weight(detail.tone == .negative ? .semibold : .regular))
                    .foregroundStyle(
                        detail.tone == .negative ? colors.contentPrimary : colors.contentSecondary
                    )
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let meta {
                Text(meta)
                    .font(.subheadline)
                    .foregroundStyle(colors.contentSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let payTitle {
                MoneyChatBubblePayAffordance(
                    title: payTitle,
                    colors: colors,
                    action: payAction
                )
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
                // Metadata stays regular so weight, not size alone, separates
                // it from the title and the amount above it.
                .font(.caption)
                .foregroundStyle(colors.contentTertiary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.large)
        .appSurface(
            cornerRadius: AppRadius.large,
            shadow: .subtle,
            fill: colors.bubbleFill,
            border: colors.bubbleBorder
        )
    }
}

/// The inline settle affordance. With an action it is the shortest path to Pay
/// in the app — one tap, straight from the thread; without one it degrades to a
/// label saying the card is still owed and that opening it leads to Pay.
private struct MoneyChatBubblePayAffordance: View {
    let title: String
    let colors: MoneyChatBubbleColors
    var action: (() -> Void)? = nil

    @ViewBuilder
    var body: some View {
        if let action {
            Button(action: action) {
                capsule(showsChevron: false)
            }
            .buttonStyle(MoneyChatBubblePayButtonStyle())
            .accessibilityLabel(title)
        } else {
            capsule(showsChevron: true)
                .accessibilityElement(children: .combine)
        }
    }

    private func capsule(showsChevron: Bool) -> some View {
        HStack(spacing: AppSpacing.xSmall) {
            Image(systemName: "arrow.up.right")
                .font(.caption.weight(.bold))
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
            }
        }
        .foregroundStyle(colors.contentPrimary)
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.small)
        .frame(minHeight: AppIconSize.medium)
        .contentShape(Capsule())
        .background(colors.palette.surfaceInset, in: Capsule())
    }
}

/// Quiet press feedback on the one control that sits inside a tappable card:
/// without it the tap has no acknowledgement until the sheet arrives.
private struct MoneyChatBubblePayButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(AppMotion.quick, value: configuration.isPressed)
    }
}

private struct MoneyChatBubbleChipRow: View {
    let badge: String?
    let status: String?
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            if let badge {
                MoneyChatBubbleChip(title: badge, colors: colors)
            }

            Spacer(minLength: AppSpacing.small)

            if let status {
                MoneyChatBubbleStatusPill(title: status, colors: colors)
            }
        }
    }
}

/// The type caption: plain text, no container. Status is deliberately NOT
/// rendered this way so the two corners never read as the same kind of label.
private struct MoneyChatBubbleChip: View {
    let title: String
    let colors: MoneyChatBubbleColors

    var body: some View {
        // Localized statuses arrive correctly cased; title-casing them turns
        // "Частично принято" into "Частично Принято".
        Text(title)
            .font(.caption)
            .foregroundStyle(colors.contentSecondary)
    }
}

/// Status gets a hairline monochrome pill plus a state glyph, so a settled or
/// draft card is identifiable by shape before the amount is even read.
private struct MoneyChatBubbleStatusPill: View {
    let title: String
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: 4) {
            if let symbolName = colors.style.statusSymbolName {
                Image(systemName: symbolName)
                    .font(.caption2.weight(.bold))
            }

            Text(title)
                .font(.caption)
                .lineLimit(1)
        }
        .foregroundStyle(colors.contentSecondary)
        .padding(.horizontal, AppSpacing.small)
        .padding(.vertical, 4)
        .overlay(
            Capsule()
                .stroke(colors.palette.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }
}

private struct MoneyChatBubbleParticipantTagsRow: View {
    let layout: MoneyChatBubbleParticipantLayout
    let colors: MoneyChatBubbleColors

    var body: some View {
        HStack(spacing: AppSpacing.xSmall) {
            ForEach(layout.visibleTags) { participant in
                MoneyChatBubbleParticipantChip(
                    participant: participant,
                    colors: colors
                )
            }

            if layout.hiddenCount > 0 {
                Text("+\(layout.hiddenCount)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(colors.contentSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MoneyChatBubbleParticipantChip: View {
    let participant: MoneyChatParticipantTag
    let colors: MoneyChatBubbleColors

    // The initials use a scaling text style, so the circle has to scale with
    // them; a frozen 15pt well clipped two characters at the first step.
    @ScaledMetric(relativeTo: .caption2) private var diameter: CGFloat = 20

    var body: some View {
        HStack(spacing: AppSpacing.xSmall) {
            Text(MoneyChatBubbleSupport.initials(from: participant.name))
                .font(.caption2.weight(.bold))
                .foregroundStyle(colors.contentPrimary)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .frame(width: diameter, height: diameter)
                .background(
                    Circle()
                        .fill(colors.palette.surfaceAlt)
                )

            Text(MoneyChatBubbleSupport.participantLabel(participant))
                .font(.caption)
                .lineLimit(1)
                .foregroundStyle(colors.contentPrimary)
        }
    }
}

private struct MoneyChatBubbleCompactParticipantsRow: View {
    let layout: MoneyChatBubbleParticipantLayout
    let colors: MoneyChatBubbleColors

    // The overlap has to track the circle, otherwise a scaled-up stack either
    // separates or swallows its neighbours.
    @ScaledMetric(relativeTo: .caption2) private var overlap: CGFloat = 8

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(layout.visibleTags.enumerated()), id: \.element.id) { index, participant in
                MoneyChatBubbleCompactParticipantCircle(
                    participant: participant,
                    colors: colors
                )
                .offset(x: -CGFloat(index) * overlap)
                .zIndex(Double(layout.visibleTags.count - index))
            }

            if layout.hiddenCount > 0 {
                Text("+\(layout.hiddenCount)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(colors.contentPrimary)
                    .padding(.horizontal, AppSpacing.xSmall)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(colors.palette.surfaceAlt)
                    )
                    .overlay(
                        Capsule()
                            .stroke(colors.palette.border, lineWidth: 1)
                    )
                    .offset(x: -CGFloat(layout.visibleTags.count) * overlap)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }
}

private struct MoneyChatBubbleCompactParticipantCircle: View {
    let participant: MoneyChatParticipantTag
    let colors: MoneyChatBubbleColors

    @ScaledMetric(relativeTo: .caption2) private var diameter: CGFloat = 26

    var body: some View {
        Text(MoneyChatBubbleSupport.initials(from: participant.name))
            .font(.caption2.weight(.bold))
            .foregroundStyle(colors.contentPrimary)
            .minimumScaleFactor(0.7)
            .lineLimit(1)
            .frame(width: diameter, height: diameter)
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
