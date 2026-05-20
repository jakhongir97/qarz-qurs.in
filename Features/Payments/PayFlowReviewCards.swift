import SwiftUI

struct PayFlowPreviewCard: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let allocationLabel: (PayAllocation) -> String

    private var presentation: PayFlowPreviewPresentation {
        PayFlowComponentSupport.previewPresentation(preview: preview)
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("title_preview".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            VStack(spacing: AppSpacing.small) {
                ForEach(preview.allocations) { allocation in
                    HStack {
                        Text(allocationLabel(allocation))
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.primary)

                        Spacer()

                        Text(
                            MoneyCodec.currencyString(
                                fromMinorUnits: allocation.allocateAmount,
                                code: presentation.displayCurrencyCode
                            )
                        )
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)
                    }
                    .padding(AppSpacing.medium)
                    .appSurface(cornerRadius: AppRadius.small, shadow: .none, fill: palette.surfaceAlt)
                }
            }

            ForEach(presentation.summaryRows) { row in
                PayFlowSummaryRowView(row: row, palette: palette)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

struct PayFlowReviewSummaryCard: View {
    let colorScheme: ColorScheme
    let modeTitle: String
    let targetTitle: String?
    let executionChannelTitle: String
    let settlementStrategyTitle: String
    let payCurrencyCode: String?
    let sourceCurrencyCode: String?

    private var summaryRows: [PayFlowLabelValueRow] {
        PayFlowComponentSupport.reviewSummaryRows(
            modeTitle: modeTitle,
            targetTitle: targetTitle,
            executionChannelTitle: executionChannelTitle,
            settlementStrategyTitle: settlementStrategyTitle,
            payCurrencyCode: payCurrencyCode,
            sourceCurrencyCode: sourceCurrencyCode
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text("title_review".localized)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)

            ForEach(summaryRows) { row in
                PayFlowSummaryRowView(
                    row: row,
                    palette: palette,
                    alignTop: true
                )
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

struct PayFlowSummaryRowView: View {
    let row: PayFlowLabelValueRow
    let palette: ChatPalette
    var alignTop = false

    var body: some View {
        HStack(alignment: alignTop ? .top : .center, spacing: 12) {
            Text(row.title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
            Spacer(minLength: 8)
            Text(row.value)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
        }
    }
}
