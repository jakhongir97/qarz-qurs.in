import SwiftUI

/// The sheet's hero: what the item is, what it is worth, and where it stands.
/// It replaces four generic key-value rows ("Result", "Info", "User", "When")
/// that read like placeholder output and gave the amount no hierarchy at all.
struct ChatItemSummaryOverviewSection: View {
    let summary: ChatSummaryItem
    let statusText: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text(summary.type)
                .font(.caption)
                .foregroundStyle(AppColors.textSecondary)

            Text(summary.title)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            Text(summary.amount)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                // The review hero rolls when it reflects a just-made payment,
                // matching the thread and Home hero amounts.
                .numericMoney(summary.amount)

            if !statusText.isEmpty {
                AppStatusPill(statusText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A supporting line. Only lines the bubble did not already carry survive, and
/// they read as sentences rather than as `label → value` rows.
struct ChatItemSummaryValueSection: View {
    let sectionTitle: String
    let value: String
    var isProminent: Bool = false

    private var valueFont: Font {
        isProminent ? Font.body.weight(.medium) : Font.subheadline
    }

    private var valueColor: Color {
        isProminent ? Color.primary : AppColors.textSecondary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(sectionTitle)
                .font(.caption)
                .foregroundStyle(AppColors.textSecondary)

            Text(value)
                .font(valueFont)
                .foregroundStyle(valueColor)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Pay and Finalize are the reason the sheet exists, so they are full-width
/// primary buttons pinned above the safe area — not plain text rows buried at
/// the bottom of a settings form.
struct ChatItemSummaryActionsSection: View {
    let summary: ChatSummaryItem
    let state: ChatItemSummaryState
    let pay: (@escaping () -> Void) -> Void
    let finalize: (@escaping () async -> Bool) -> Void

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            if state.canPay,
               let payTitle = summary.payTitle,
               let onPay = summary.onPay {
                Button(payTitle) {
                    pay(onPay)
                }
                .font(.headline)
                .buttonStyle(.appPrimary())
                .disabled(state.isSubmitting)
            }

            if state.canFinalize,
               let finalizeTitle = summary.finalizeTitle,
               let onFinalize = summary.onFinalize {
                Button {
                    finalize(onFinalize)
                } label: {
                    if state.isSubmitting {
                        HStack(spacing: AppSpacing.small) {
                            ProgressView()
                            Text("status_finalizing".localized)
                        }
                    } else {
                        Text(finalizeTitle)
                    }
                }
                .font(.headline)
                .buttonStyle(.appPrimary(isLoading: state.isSubmitting))
                .disabled(state.isSubmitting)
            }
        }
    }
}
