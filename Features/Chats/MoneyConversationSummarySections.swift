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

/// The visible flag: App Store Review guideline 1.2, precaution B3.
///
/// It is a section of its own, and NOT a third button inside
/// `ChatItemSummaryActionsSection`, because that section's only host wraps it in
/// `ChatItemSummarySupport.shouldShowActions` (`MoneyConversationSummarySupport`
/// `:82-88`) — `canFinalize || canPay`. A settled, rejected, cancelled or
/// creditor-side item satisfies neither, so a Report button placed there would be
/// invisible on exactly the items an abuse report is about, and a reviewer
/// filming a settled thread would find nothing. This one is unconditional and
/// belongs in the sheet's scrolled body.
///
/// The long-press menu carries the same verb (`appMoneyContextMenu(onReport:)`),
/// but a context menu is discoverable to the developer who wrote it and invisible
/// to a reviewer following a script. This is the control they will film.
struct ChatItemSummaryReportSection: View {
    let summary: ChatSummaryItem
    /// An explicit override for a host that is not inside a money-chat thread.
    ///
    /// Left nil — which is every call site today — the context comes from the
    /// thread through the environment. It used to default to `.pair` outright,
    /// and since this sheet is shared between the pair and group timelines,
    /// every report raised from a group conversation reached the moderator
    /// tagged as a 1:1. Nothing failed: `pair` is a legal value, so the
    /// provenance was simply wrong and silent.
    var context: ReportContext? = nil
    /// Published by the surrounding thread (`moneyChatCommonSheets`). Sheets
    /// inherit the environment of the view that presents them, and that view is
    /// the same modifier that sets this.
    @Environment(\.moneyChatReportContext) private var threadReportContext
    /// Set by a host that already holds the numeric record id. Left nil, the id
    /// is recovered from `summary.id`, which is minted as `"debt-18"` /
    /// `"expense-18"` / `"bundle-18"` by the three factories in
    /// `MoneyChatPresentationSupport.swift` (`:56`, `:108`, `:151`) — every
    /// `ChatSummaryItem` in the app comes from one of them, so the parse is total
    /// today and the override is here for the day it stops being.
    var target: ReportContentTarget? = nil

    private var resolvedTarget: ReportContentTarget? {
        target ?? ReportContentTarget(
            moneyChatItemID: summary.id,
            context: context ?? threadReportContext,
            subject: summary.title
        )
    }

    @ViewBuilder
    var body: some View {
        if let resolvedTarget {
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                ReportContentButton(target: resolvedTarget)

                Text("report_item_hint".localized)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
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
