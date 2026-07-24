import SwiftUI

struct BalanceOverviewCard: View {
    let title: String
    let subtitle: String
    let amount: String
    let itemCountText: String
    let icon: String
    /// While the first load is in flight (or failed with nothing to show) the card must
    /// not assert "0 UZS · 0 items"; the numbers render as monochrome placeholders.
    var isPlaceholder: Bool = false
    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize: CGFloat = 46

    private var placeholderRedaction: RedactionReasons {
        isPlaceholder ? .placeholder : []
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

            Text(amount)
                .font(.system(size: amount.contains("+") ? amountFontSize * 0.74 : amountFontSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.62)
                .redacted(reason: placeholderRedaction)
                .accessibilityLabel(isPlaceholder ? "loading".localized : amount)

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
            .monospacedDigit()
            .foregroundStyle(AppColors.primary)
            .padding(.horizontal, AppSpacing.medium)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.onPrimary, in: Capsule())
            .redacted(reason: placeholderRedaction)
    }
}
