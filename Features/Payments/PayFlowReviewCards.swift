import SwiftUI

struct PayFlowPreviewCard: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let reviewTitle: String?
    let allocationLabel: (PayAllocation) -> String

    init(
        colorScheme: ColorScheme,
        preview: PayPreviewResult,
        reviewTitle: String? = nil,
        allocationLabel: @escaping (PayAllocation) -> String
    ) {
        self.colorScheme = colorScheme
        self.preview = preview
        self.reviewTitle = reviewTitle
        self.allocationLabel = allocationLabel
    }

    private var presentation: PayFlowPreviewPresentation {
        PayFlowComponentSupport.previewPresentation(preview: preview)
    }

    private var totalText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: preview.totalAllocated,
            code: presentation.displayCurrencyCode
        )
    }

    private var detailRows: [PayFlowLabelValueRow] {
        presentation.summaryRows.filter { row in
            switch row.id {
            case "left":
                return preview.amountLeft != 0
            case "pay_equivalent", "fx_rate":
                return true
            default:
                return false
            }
        }
    }

    // The financial hero keeps its dominance in both modes by flipping to
    // the inverse surface (black-on-warm-white in light, white card in dark),
    // matching the Home and Bundle Detail hero mapping.
    private var heroFill: Color { AppColors.primary }

    private var heroForeground: Color { AppColors.onPrimary }

    private var heroSecondary: Color { AppColors.onPrimary.opacity(0.62) }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        reviewEyebrow
                        Spacer(minLength: AppSpacing.small)
                        cashBadge
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        reviewEyebrow
                        cashBadge
                    }
                }

                if let reviewTitle,
                   !reviewTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(reviewTitle)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(heroForeground)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(totalText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(heroForeground)
                    .minimumScaleFactor(0.72)
                    .lineLimit(1)
                    .accessibilityLabel("label_allocated".localized)
                    .accessibilityValue(totalText)
            }

            Divider()
                .overlay(heroForeground.opacity(0.18))

            VStack(alignment: .leading, spacing: 0) {
                Text("title_preview".localized)
                    .font(.headline)
                    .foregroundStyle(heroForeground)
                    .padding(.bottom, AppSpacing.small)

                ForEach(preview.allocations) { allocation in
                    allocationRow(allocation)

                    if allocation.id != preview.allocations.last?.id {
                        Divider()
                            .overlay(heroForeground.opacity(0.14))
                    }
                }
            }

            if !detailRows.isEmpty {
                Divider()
                    .overlay(heroForeground.opacity(0.18))

                VStack(spacing: AppSpacing.medium) {
                    ForEach(detailRows) { row in
                        PayFlowSummaryRowView(
                            row: row,
                            palette: palette,
                            primaryColor: heroForeground,
                            secondaryColor: heroSecondary
                        )
                    }
                }
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: heroFill,
            border: heroFill
        )
    }

    private var reviewEyebrow: some View {
        Text("title_review".localized.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(heroSecondary)
            .tracking(0.8)
    }

    private var cashBadge: some View {
        Text("pay_channel_cash_offline".localized)
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppColors.primary)
            .fixedSize(horizontal: true, vertical: true)
            .padding(.horizontal, AppSpacing.small)
            .padding(.vertical, AppSpacing.xSmall)
            .background(AppColors.onPrimary)
            .clipShape(Capsule())
    }

    private func allocationRow(_ allocation: PayAllocation) -> some View {
        let amount = MoneyCodec.currencyString(
            fromMinorUnits: allocation.allocateAmount,
            code: presentation.displayCurrencyCode
        )

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
                Text(allocationLabel(allocation))
                    .font(.body.weight(.medium))
                    .foregroundStyle(heroForeground)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: AppSpacing.small)

                Text(amount)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(heroForeground)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(allocationLabel(allocation))
                    .font(.body.weight(.medium))
                    .foregroundStyle(heroForeground)

                Text(amount)
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(heroSecondary)
            }
        }
        .padding(.vertical, AppSpacing.medium)
    }
}

struct PayFlowReviewSummaryCard: View {
    let colorScheme: ColorScheme
    let modeTitle: String
    let targetTitle: String?
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    init(
        colorScheme: ColorScheme,
        modeTitle: String,
        targetTitle: String?,
        payCurrencyCode: String?,
        sourceCurrencyCode: String?
    ) {
        self.colorScheme = colorScheme
        self.modeTitle = modeTitle
        self.targetTitle = targetTitle
        self.payCurrencyCode = payCurrencyCode
        self.sourceCurrencyCode = sourceCurrencyCode
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        reviewContext(palette: palette)
        .padding(.horizontal, AppSpacing.xSmall)
    }

    @ViewBuilder
    private func reviewContext(palette: ChatPalette) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("label_target".localized)
                .font(.caption.weight(.medium))
                .foregroundStyle(palette.textSecondary)

            Text(targetTitle ?? modeTitle)
                .font(.headline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

}

struct PayFlowSummaryRowView: View {
    let row: PayFlowLabelValueRow
    let palette: ChatPalette
    var alignTop = false
    var primaryColor: Color? = nil
    var secondaryColor: Color? = nil

    var body: some View {
        let resolvedPrimaryColor = primaryColor ?? Color.primary
        let resolvedSecondaryColor = secondaryColor ?? palette.textSecondary

        HStack(alignment: alignTop ? .top : .firstTextBaseline, spacing: AppSpacing.medium) {
            Text(row.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(resolvedSecondaryColor)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: AppSpacing.small)
            Text(row.value)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(resolvedPrimaryColor)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
