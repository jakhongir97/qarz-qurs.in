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

/// Where a report raised from this thread was raised (handoff §13.7).
///
/// Defaults to `.pair`, matching the server's own default
/// (`StoreContentReportController.php:37`) — and matching what every money-chat
/// surface used to send unconditionally. That was silently wrong in a group:
/// the bubbles, the summary sheet and the bundle card are shared between the two
/// threads, so every debt, expense and bundle reported from a group conversation
/// reached the moderator tagged as having come from a 1:1.
///
/// No 4xx says so, because `pair` is a legal enum value — which is exactly why
/// the fix has to be structural rather than a per-call-site argument the next
/// surface can forget. The thread publishes it once, from the scope it already
/// holds, and everything beneath reads it.
private struct MoneyChatReportContextKey: EnvironmentKey {
    static let defaultValue: ReportContext = .pair
}

extension EnvironmentValues {
    var moneyChatInlinePay: MoneyChatInlinePayAction? {
        get { self[MoneyChatInlinePayActionKey.self] }
        set { self[MoneyChatInlinePayActionKey.self] = newValue }
    }

    var moneyChatReportContext: ReportContext {
        get { self[MoneyChatReportContextKey.self] }
        set { self[MoneyChatReportContextKey.self] = newValue }
    }
}

extension ScopeContext {
    /// The `context` a report raised inside this scope must carry.
    var reportContext: ReportContext {
        switch self {
        case .group: return .group
        case .pair: return .pair
        }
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
            // OUTERMOST, after the sheets, and that ordering is the whole point.
            // Modifiers compose inside-out: a `.environment` written before
            // `.sheet` lands *below* it in the tree, so the presented summary
            // sheet — which is where a report is most often raised — reads the
            // environment from ABOVE the write and falls back to the `.pair`
            // default. Written out here, the sheet modifiers are inside it and
            // the thread's own scope reaches their content.
            .environment(\.moneyChatReportContext, scopeContext.reportContext)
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
