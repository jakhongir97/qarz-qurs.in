import SwiftUI

/// One-tap settle, published to the thread beneath.
///
/// Paying used to cost four steps — tap the card, read the review sheet, find
/// Pay, wait for one sheet to leave before the next arrived. The card's own Pay
/// control has to raise PayFlow directly, and the only place that owns the
/// active pay request is the modifier that presents it, so it hands the action
/// down through the environment instead of every thread re-plumbing a binding.
struct MoneyChatInlinePayAction {
    fileprivate let handler: (MoneyChatTargetedPayRequest) -> Void

    func callAsFunction(_ request: MoneyChatTargetedPayRequest) {
        handler(request)
    }
}

private struct MoneyChatInlinePayActionKey: EnvironmentKey {
    static let defaultValue: MoneyChatInlinePayAction? = nil
}

extension EnvironmentValues {
    var moneyChatInlinePay: MoneyChatInlinePayAction? {
        get { self[MoneyChatInlinePayActionKey.self] }
        set { self[MoneyChatInlinePayActionKey.self] = newValue }
    }
}

private struct MoneyChatCommonSheetsModifier: ViewModifier {
    let scopeContext: ScopeContext
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void

    private var inlinePayAction: MoneyChatInlinePayAction? {
        let activeRequest = $targetedPayRequest
        return MoneyChatInlinePayAction { request in
            // Never stack PayFlow on PayFlow: a second tap while the sheet is
            // rising must be swallowed, not queued.
            guard activeRequest.wrappedValue == nil else { return }
            activeRequest.wrappedValue = request
        }
    }

    func body(content: Content) -> some View {
        content
            .environment(\.moneyChatInlinePay, inlinePayAction)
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
