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

            // Directly under the money, above the badges: on a screen whose whole
            // job is "which of these do I settle first?", how late an item is
            // outranks what kind of item it is.
            if presentation.overdue != nil || presentation.dueDateLabel != nil {
                BalanceListRowDueSection(
                    dueDateLabel: presentation.dueDateLabel,
                    overdue: presentation.overdue,
                    palette: palette
                )
            }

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
        // Long-press for the per-obligation verbs: settle in place, copy or share
        // the amount — the same vocabulary as the Home and Activity ledger rows.
        .appMoneyContextMenu(
            onPay: onPayNow,
            payTitle: onPayNow == nil ? nil : "button_record_payment".localized,
            copyAmount: presentation.amountText,
            shareText: "\(presentation.directionAccessibilityTitle) · \(presentation.amountText)"
        )
        // The card is one VoiceOver container instead of a loose pile of
        // fragments; the header inside it merges into a single announcement
        // (below), while Pay Now stays its own actionable element.
        .accessibilityElement(children: .contain)
    }
}

private struct BalanceListRowHeaderSection: View {
    let presentation: BalanceListRowPresentation
    let palette: ChatPalette
    let statusColor: Color
    let amountColor: Color

    var body: some View {
        // At accessibility sizes the amount drops below the title as a full-width
        // line: a truncated financial figure ("1 500 0…") can be misread by orders
        // of magnitude, and the user asked for bigger text, not smaller money. The
        // shared row owns that switch — and the width priority the money needs while
        // the two columns are still side by side — so this row, the Home ledger row
        // and the Activity ledger row change shape on the same Dynamic Type step and
        // re-lay out in place instead of being rebuilt across it.
        AppAdaptiveMoneyRow {
            HStack(alignment: .top, spacing: AppSpacing.medium) {
                directionGlyph
                textColumn
            }
        } trailing: { alignment in
            amountColumn(alignment: alignment)
        }
        // Title, counterparty, direction, amount and date read as one sentence
        // rather than six swipes that leave the figure detached from its owner.
        .accessibilityElement(children: .combine)
    }

    private var directionGlyph: some View {
        Image(systemName: presentation.directionIconName)
            .font(.headline.bold())
            .foregroundStyle(AppColors.onPrimary)
            .frame(width: AppIconSize.control, height: AppIconSize.control)
            .background(AppColors.primary)
            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
            .accessibilityHidden(true)
    }

    private var textColumn: some View {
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
                    // Both this caption and the status pill are text in one HStack: a
                    // long localized status ("Tasdiqlash kutilmoqda") once crushed the
                    // caption to near-zero width and char-stacked it vertically. Cap
                    // each at one line so the caption truncates before it wraps.
                    .lineLimit(1)

                if let statusLabel = presentation.statusLabel {
                    AppStatusPill(statusLabel, tint: statusColor)
                        .lineLimit(1)
                        // The payment status outranks the direction caption for width:
                        // the caption gives up room first.
                        .layoutPriority(1)
                }
            }
        }
    }

    private func amountColumn(alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: AppSpacing.xSmall) {
            Text(presentation.amountText)
                .font(.title3.bold())
                .foregroundStyle(amountColor)
                .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .numericMoney(presentation.amountText)
                // The bare figure told VoiceOver nothing about who owes whom.
                .accessibilityLabel(
                    "\(presentation.directionAccessibilityTitle), \(presentation.amountText)"
                )

            if let createdAtLabel = presentation.createdAtLabel {
                Text(createdAtLabel)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
            }
        }
    }
}

/// The lateness line: the shared overdue pill, then the agreed date.
///
/// The pill and its day count come from `ObligationOverdueBanner`, the same
/// component the debt and expense detail screens draw, so a bucket never reads
/// two ways on two screens. Only the date line below it is local: a detail screen
/// prints the due date in its own terms block and has no reason to repeat it
/// under the pill, while a scannable list row has nowhere else to put it.
private struct BalanceListRowDueSection: View {
    let dueDateLabel: String?
    let overdue: ObligationOverduePresentation?
    let palette: ChatPalette

    var body: some View {
        // Stacked rather than side by side on purpose: the longest band
        // ("Просрочено больше трёх месяцев") plus a date does not share a phone
        // row, and truncating either would cost the row the one signal it is here
        // to give.
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            if let overdue {
                ObligationOverdueBanner(presentation: overdue)
            }

            if let dueDateLabel {
                Text(dueDateLabel)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct BalanceListRowMetaSection: View {
    let badges: [String]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: AppSpacing.xSmall) {
                ForEach(badges, id: \.self) { badge in
                    AppStatusPill(badge, tint: AppColors.textSecondary)
                }
            }
        }
        .appBoundedScroll()
    }
}

private struct BalanceListRowParticipantsSection: View {
    let tags: [BalanceListRowPersonTag]

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: AppSpacing.xSmall) {
                ForEach(tags) { tag in
                    BalancePersonPill(tag: tag)
                }
            }
        }
        .appBoundedScroll()
    }
}

private struct BalanceListRowProgressSection: View {
    let progress: BalanceListRowProgress
    let accentColor: Color
    let palette: ChatPalette

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            // The paid/total caption rolls its digits in lockstep with the bar so a
            // partial payment eases the remaining figure down instead of hard-cutting.
            Text(progress.text)
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .numericMoney(progress.text)

            ProgressView(value: Double(progress.paid), total: Double(progress.total))
                .tint(accentColor)
                .animation(reduceMotion ? nil : AppMotion.standard, value: progress.paid)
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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack {
            // Collapses to nothing once the button below claims the full width, so the
            // action hugs the trailing edge at normal sizes and becomes a full-width
            // block at accessibility ones without a second layout branch here.
            Spacer(minLength: 0)

            Button(action: onPayNow) {
                Label("button_record_payment".localized, systemImage: "creditcard.fill")
                    .font(.subheadline.bold())
                    .foregroundStyle(AppColors.onPrimary)
                    // A long localized label ("To'lovni qayd etish") must stay on one
                    // line and shrink rather than wrap its glyph off onto a second row.
                    // At accessibility sizes one line cannot hold it at any scale, so
                    // the button takes the card's width and the label wraps inside it
                    // instead of truncating to "To'lovni…".
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.8)
                    .padding(.horizontal, AppSpacing.medium)
                    .frame(
                        maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : nil,
                        minHeight: 44
                    )
                    .background(
                        AppColors.primary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\("button_record_payment".localized), \(amountText)")
        }
    }
}

private struct BalancePersonPill: View {
    let tag: BalanceListRowPersonTag

    @Environment(\.colorScheme) private var colorScheme

    // The initials use a scaling text style, so the well has to scale with them;
    // a frozen 20pt disc pushed two characters onto the name beside it at the
    // first Dynamic Type step. Same treatment as the chat participant chip.
    @ScaledMetric(relativeTo: .caption2) private var diameter: CGFloat = 20

    private var palette: ChatPalette {
        ChatPalette(colorScheme: colorScheme)
    }

    var body: some View {
        HStack(spacing: AppSpacing.xSmall) {
            Text(tag.initials)
                .font(.caption2.bold())
                .foregroundStyle(.primary)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .frame(width: diameter, height: diameter)
                .background(
                    // Not `surfaceAlt`: that is the capsule's own fill, so the disc
                    // was drawn in the colour it sits on and the avatar simply was
                    // not there. `avatarFill` exists for exactly this — a real step
                    // off both `surface` and `surfaceHighlight` in either scheme.
                    Circle()
                        .fill(AppColors.avatarFill)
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
                .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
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
