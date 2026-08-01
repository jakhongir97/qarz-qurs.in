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

    // The byline ("who recorded this, and when") is the attribution on a
    // financial record, so it has to stay readable rather than merely quiet.
    // Diluting textSecondary by a further 18% composited to ≈#7C7B78 on the
    // white bubble — ≈4.2:1, under the 4.5:1 AA floor for 11pt text, and ≈3.9:1
    // on a settled card's surfaceAlt fill. It also flattened the token's
    // Increase-Contrast variant, so the accessibility setting stopped helping.
    // Undiluted it measures ≈6.5:1 on surface and ≈6.0:1 on surfaceAlt; the
    // hierarchy on that row is already carried by .caption against the
    // .subheadline title and .title2 amount above it.
    var contentTertiary: Color {
        AppColors.textSecondary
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
                        .stroke(
                            colors.palette.border,
                            lineWidth: AppHairline.width(for: colors.colorScheme)
                        )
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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            // One quiet metadata strip opens the card — category and sender on the
            // left, time and status on the right. The card used to open with a
            // second title-weight line and close with a third metadata line; folding
            // both into one caption row lets the amount be the only bold datum.
            // Only two items share the top strip — the type on the left, the status
            // pill on the right — so a long localized status ("Tasdiqlash
            // kutilmoqda") can never crush the type word into a vertical
            // character-stack. The type is one line (truncates if it must); the
            // pill keeps priority so a short status ("Settled") never truncates.
            if badge != nil || status != nil {
                HStack(spacing: AppSpacing.small) {
                    if let badge {
                        Text(badge)
                            .foregroundStyle(colors.contentSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: AppSpacing.small)
                    if let status {
                        MoneyChatBubbleStatusPill(title: status, colors: colors)
                            .layoutPriority(1)
                    }
                }
                .font(.caption)
            }

            // The one dominant datum in the card. Everything else steps down from it.
            Text(amount)
                .font(colors.amountFont)
                .foregroundStyle(colors.amount)
                // At accessibility sizes the figure wraps instead of truncating:
                // a cut money string ("1 500 0…") can be misread by orders of
                // magnitude, and the user asked for bigger text, not smaller
                // money. Same treatment as the Home balance row.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.72)
                .fixedSize(horizontal: false, vertical: true)
                .numericMoney(amount)
                // The visible ASCII-space grouping is read as several separate
                // numbers; the locale-grouped form is one spoken value.
                .accessibilityLabel(MoneyCodec.voiceOverAmountString(fromDisplayString: amount))

            // What the amount is for — demoted below the hero to a quiet secondary
            // line instead of competing with it at title weight above it.
            if !title.isEmpty {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(colors.contentPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let detail {
                // Direction is the pivotal fact in a debt app, and the palette
                // is monochrome, so weight and ink carry it: an obligation the
                // user owes reads at full strength, settled and owed stay quiet.
                Text(detail.text)
                    .font(detail.tone == .negative ? .subheadline : .footnote)
                    .foregroundStyle(
                        detail.tone == .negative ? colors.contentPrimary : colors.contentSecondary
                    )
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let meta {
                Text(meta)
                    .font(.footnote)
                    .foregroundStyle(colors.contentSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let payTitle {
                MoneyChatBubblePayAffordance(
                    title: payTitle,
                    colors: colors,
                    action: payAction
                )
                .padding(.top, AppSpacing.xSmall)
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

            // Sender and time close the card as one quiet caption, each on a single
            // line so a long localized name or date can never wrap into the body.
            if senderLabel != nil || timestamp != nil {
                HStack(spacing: AppSpacing.xSmall) {
                    if let senderLabel {
                        Text(senderLabel)
                            .lineLimit(1)
                    }
                    if senderLabel != nil && timestamp != nil {
                        Text("•")
                    }
                    if let timestamp {
                        Text(timestamp)
                            .monospacedDigit()
                            .lineLimit(1)
                    }
                }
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
                // Was lineLimit(1) with no minimumScaleFactor, so the app's
                // primary settle verb truncated to "Ushbu qarzni toʻl…" — a money
                // action with its object cut off. It wraps instead; the capsule
                // below already pads vertically, so a second line has room.
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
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
        PressLabel(isPressed: configuration.isPressed) {
            configuration.label
        }
    }

    /// Reads Reduce Motion so the press fade is gated like every other press
    /// feedback in the app — a ButtonStyle can't hold @Environment directly.
    private struct PressLabel<Label: View>: View {
        let isPressed: Bool
        @ViewBuilder let label: Label
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            label
                .opacity(isPressed ? 0.6 : 1)
                .animation(reduceMotion ? nil : AppMotion.quick, value: isPressed)
        }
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
                    // The state glyph morphs when a card moves draft → finalized →
                    // settled, and a freshly settled card gives its checkmark one
                    // bounce — the thread's quiet "done" moment.
                    .modifier(ChatStatusGlyphTransition(status: colors.style.cardStatus))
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
                .stroke(
                    colors.palette.border,
                    lineWidth: AppHairline.width(for: colors.colorScheme)
                )
        )
        .accessibilityElement(children: .combine)
    }
}

/// Reduce-Motion-gated symbol motion for the bubble status glyph: a replace
/// transition when the state icon changes, plus a single bounce on reaching a
/// settled state. iOS 16 keeps the plain glyph.
private struct ChatStatusGlyphTransition: ViewModifier {
    let status: MoneyChatCardStatus
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if #available(iOS 17, *), !reduceMotion {
            content
                .contentTransition(.symbolEffect(.replace))
                .symbolEffect(.bounce, value: status == .settled)
        } else {
            content
        }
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
                            .stroke(
                                colors.palette.border,
                                lineWidth: AppHairline.width(for: colors.colorScheme)
                            )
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
