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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Direction is carried by emphasis, not hue: a balance the user owes
    /// inverts the icon chip, so "you owe" and "you are owed" differ by shape
    /// as well as by wording. Previously `tone` was accepted and never read.
    private var emphasizesObligation: Bool {
        if case .caution = tone { return true }
        return false
    }

    private var iconChipFill: Color {
        emphasizesObligation ? AppColors.onPrimary : AppColors.onPrimary.opacity(0.16)
    }

    private var iconGlyphColor: Color {
        emphasizesObligation ? AppColors.primary : AppColors.onPrimary
    }

    var body: some View {
        // The context card is the ONE dominant financial hero surface of the
        // thread: inverse fill, onPrimary content. Timeline bubbles stay on
        // quiet surfaces with stepped-down amounts.
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            HStack(spacing: AppSpacing.medium) {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(iconChipFill)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .overlay {
                        Image(systemName: icon)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(iconGlyphColor)
                    }

                Text(title)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)

                Spacer(minLength: AppSpacing.small)
            }

            Text(value)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(AppColors.onPrimary)
                // The hero figure wraps rather than truncating at accessibility
                // sizes: a cut balance ("1 500 0…") is wrong by orders of
                // magnitude, and the setting asked for bigger, not smaller, money.
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .minimumScaleFactor(0.72)
                .fixedSize(horizontal: false, vertical: true)
                // The thread's one hero number rolls when a payment settles, the way
                // the Home total already does, instead of hard-swapping.
                .numericMoney(value)
                // Spoken with the locale's grouping separator: the visible ASCII
                // space splits the hero balance into several spoken numbers.
                .accessibilityLabel(
                    "\(title), \(MoneyCodec.voiceOverAmountString(fromDisplayString: value))"
                )

            if !subtitle.isEmpty {
                // No line cap: on a multi-currency thread this is the only place
                // the per-currency split is stated, and a two-line box cut the
                // third currency off mid-word — worse at large Dynamic Type,
                // where even two currencies overflow.
                Text(subtitle)
                    .font(.body)
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
    }
}
