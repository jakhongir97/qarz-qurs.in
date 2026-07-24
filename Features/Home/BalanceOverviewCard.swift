import SwiftUI

struct BalanceOverviewCard: View {
    let title: String
    let subtitle: String
    /// One line per currency. Multi-currency totals stack as full-size lines
    /// instead of being joined with " + " and then shrunk for containing a "+".
    let amounts: [String]
    let itemCountText: String
    let icon: String
    /// While the first load is in flight (or failed with nothing to show) the card must
    /// not assert "0 UZS · 0 items"; the numbers render as monochrome placeholders.
    var isPlaceholder: Bool = false
    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize: CGFloat = 46

    private var placeholderRedaction: RedactionReasons {
        isPlaceholder ? .placeholder : []
    }

    /// The hero always shows a figure; an empty list of totals renders as "—"
    /// rather than as a blank card.
    private var displayAmounts: [String] {
        amounts.isEmpty ? ["—"] : amounts
    }

    private var accessibilityAmount: String {
        displayAmounts.joined(separator: ", ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: AppSpacing.medium) {
                    directionBadge
                    Spacer(minLength: AppSpacing.small)
                    countBadge
                }

                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    directionBadge
                    countBadge
                }
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                ForEach(Array(displayAmounts.enumerated()), id: \.offset) { _, amount in
                    Text(amount)
                        .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                        .foregroundStyle(AppColors.onPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.62)
                        .numericMoney(amount)
                }
            }
            .redacted(reason: placeholderRedaction)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(isPlaceholder ? "loading".localized : accessibilityAmount)

            Text(subtitle)
                .font(.body)
                .foregroundStyle(AppColors.onPrimary.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.xLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
        .accessibilityElement(children: .combine)
    }

    private var directionBadge: some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(AppColors.primary)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.onPrimary, in: ContainerRelativeShape())
            .fixedSize(horizontal: false, vertical: true)
    }

    private var countBadge: some View {
        Text(itemCountText)
            .font(.caption.bold())
            .foregroundStyle(AppColors.primary)
            .numericMoney(itemCountText)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.onPrimary, in: Capsule())
            .redacted(reason: placeholderRedaction)
    }
}
