import SwiftUI

private struct MoneyChatCommonSheetsModifier: ViewModifier {
    let scopeContext: ScopeContext
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void

    func body(content: Content) -> some View {
        content
            .sheet(item: $selectedSummary, onDismiss: presentPendingTargetedPayIfNeeded) { summary in
                ChatItemSummarySheet(summary: summary)
            }
            .sheet(item: $targetedPayRequest, onDismiss: scheduleRefresh) { request in
                PayFlowView(
                    scope: scopeContext,
                    allowTargetSelection: false,
                    defaultAmount: request.defaultAmount,
                    defaultMode: .target,
                    fixedTarget: request.target,
                    defaultPayCurrencyCode: request.defaultPayCurrencyCode,
                    defaultSourceCurrencyCode: request.defaultSourceCurrencyCode
                )
            }
    }
}

extension View {
    func moneyChatCommonSheets(
        scopeContext: ScopeContext,
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void
    ) -> some View {
        modifier(
            MoneyChatCommonSheetsModifier(
                scopeContext: scopeContext,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh
            )
        )
    }
}
