import SwiftUI
import UIKit

struct PayFlowPreviewCard: View {
    let colorScheme: ColorScheme
    let preview: PayPreviewResult
    let reviewTitle: String?
    /// Overrides the "REVIEW" eyebrow once the payment has actually landed.
    let eyebrowTitle: String?
    /// The flow lifts the reference rows into their own card below the hero;
    /// standalone presentations (the UI-state catalog) keep them inline.
    let showsDetailRows: Bool
    let allocationLabel: (PayAllocation) -> String

    init(
        colorScheme: ColorScheme,
        preview: PayPreviewResult,
        reviewTitle: String? = nil,
        eyebrowTitle: String? = nil,
        showsDetailRows: Bool = true,
        allocationLabel: @escaping (PayAllocation) -> String
    ) {
        self.colorScheme = colorScheme
        self.preview = preview
        self.reviewTitle = reviewTitle
        self.eyebrowTitle = eyebrowTitle
        self.showsDetailRows = showsDetailRows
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
        guard showsDetailRows else { return [] }
        return PayFlowComponentSupport.reviewDetailRows(preview: preview)
    }

    /// The cash actually leaving the payer's hand is the one figure they act
    /// on, so it sits under the total rather than in the fine print below.
    private var payEquivalentText: String? {
        presentation.summaryRows.first { $0.id == "pay_equivalent" }?.value
    }

    /// A single allocation whose name and amount already match the hero adds
    /// nothing — it just says the same sentence twice inside one card.
    private var showsAllocationBreakdown: Bool {
        guard preview.allocations.count == 1, let only = preview.allocations.first else {
            return !preview.allocations.isEmpty
        }

        let heroTitle = (reviewTitle ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let label = allocationLabel(only).trimmingCharacters(in: .whitespacesAndNewlines)
        let amount = MoneyCodec.currencyString(
            fromMinorUnits: only.allocateAmount,
            code: presentation.displayCurrencyCode
        )
        let repeatsHero = !heroTitle.isEmpty
            && label.caseInsensitiveCompare(heroTitle) == .orderedSame
            && amount == totalText
        return !repeatsHero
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
                    .foregroundStyle(heroForeground)
                    .minimumScaleFactor(0.72)
                    .lineLimit(1)
                    .numericMoney(totalText)
                    .accessibilityLabel("label_allocated".localized)
                    .accessibilityValue(totalText)
                    // Non-destructive Copy only; the commit action stays the
                    // pinned bar button, never a hidden long-press.
                    .contextMenu {
                        Button {
                            UIPasteboard.general.string = totalText
                        } label: {
                            Label("copy_amount".localized, systemImage: "doc.on.doc")
                        }
                    }

                if let payEquivalent = payEquivalentText {
                    Text(String(format: "pay_hand_over_format".localized, payEquivalent))
                        .font(.headline)
                        .foregroundStyle(heroForeground)
                        .fixedSize(horizontal: false, vertical: true)
                        .numericMoney(payEquivalent)
                }
            }

            if showsAllocationBreakdown {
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
        Text((eyebrowTitle ?? "title_review".localized).uppercased())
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
                    .foregroundStyle(heroForeground)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .layoutPriority(1)
                    .numericMoney(amount)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(allocationLabel(allocation))
                    .font(.body.weight(.medium))
                    .foregroundStyle(heroForeground)

                Text(amount)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(heroSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .numericMoney(amount)
            }
        }
        .padding(.vertical, AppSpacing.medium)
    }
}

/// Rate and remainder, one step below the hero. They are reference figures,
/// not the decision, so they sit on a quiet surface where they cannot compete
/// with the total — and they give the eye somewhere to land on the way to the
/// pinned action instead of a half-screen of empty background.
struct PayFlowReviewDetailsCard: View {
    let colorScheme: ColorScheme
    let rows: [PayFlowLabelValueRow]

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 0) {
            ForEach(rows) { row in
                PayFlowSummaryRowView(row: row, palette: palette)
                    .padding(.vertical, AppSpacing.medium)

                if row.id != rows.last?.id {
                    AppRowSeparator(leadingInset: 0)
                }
            }
        }
        .padding(.horizontal, AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

/// A cash handover is a promise, not a transfer. Spelling the sequence out
/// before the payer commits keeps the "Cash" badge from reading as a surprise
/// at the moment of the tap — and it gives the eye a step between the hero and
/// the pinned action instead of a half-screen of empty background, in the
/// common single-currency review where there are no reference rows at all.
struct PayFlowCashHandoverNote: View {
    let colorScheme: ColorScheme
    /// Named when the flow knows who receives the cash: "You hand Aziza the
    /// cash" is a plan, "the receiver confirms" is a policy.
    var counterpartyName: String? = nil

    private var steps: [String] {
        let name = counterpartyName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let handover: String
        if let name, !name.isEmpty {
            handover = String(format: "pay_next_step_handover_named".localized, name)
        } else {
            handover = "pay_next_step_handover".localized
        }

        return [
            handover,
            "pay_next_step_confirm".localized,
            "pay_next_step_settled".localized
        ]
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(spacing: AppSpacing.small) {
                Image(systemName: "banknote")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)
                    .accessibilityHidden(true)

                Text("pay_next_steps_title".localized)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                    HStack(alignment: .top, spacing: AppSpacing.small) {
                        Text("\(index + 1)")
                            .font(.caption.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(palette.textSecondary)
                            .frame(minWidth: 14, alignment: .leading)
                            // The order is carried by the sentences; read out
                            // loud the digits are just noise.
                            .accessibilityHidden(true)

                        Text(step)
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 0)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none, fill: palette.surfaceAlt)
        .accessibilityElement(children: .combine)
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

        // Label beside figure is the entire row, so there is nothing to give the
        // label back once the value has taken the width it needs — and the value
        // here is a rate ("1 USD = 12 850 UZS"), not a short figure. Side by side
        // at an accessibility size that left "Kurs" reading as "Kur / s".
        AppAdaptiveMoneyRow(
            verticalAlignment: alignTop ? .top : .firstTextBaseline,
            spacing: AppSpacing.medium
        ) {
            Text(row.title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(resolvedSecondaryColor)
                .fixedSize(horizontal: false, vertical: true)
        } trailing: { alignment in
            Text(row.value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(resolvedPrimaryColor)
                // Stacked, the value owns the full width, so its wrapped lines
                // have to start at the same edge as the label above them; a
                // hard-coded .trailing would leave them adrift across the card.
                .multilineTextAlignment(alignment == .leading ? .leading : .trailing)
                .fixedSize(horizontal: false, vertical: true)
                .numericMoney(row.value)
        }
    }
}
