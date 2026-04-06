import SwiftUI

private struct MoneyChatCommonSheetsModifier: ViewModifier {
    let scopeContext: ScopeContext
    let currentUserId: Int?
    let members: [GroupMember]
    @Binding var selectedSummary: ChatSummaryItem?
    @Binding var targetedPayRequest: MoneyChatTargetedPayRequest?
    @Binding var showIntentSheet: Bool
    @Binding var pendingIntent: ChatIntent?
    @Binding var isSubmittingIntent: Bool
    let presentPendingTargetedPayIfNeeded: () -> Void
    let scheduleRefresh: () -> Void
    let submitIntent: () -> Void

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
            .sheet(isPresented: $showIntentSheet) {
                if pendingIntent != nil {
                    ChatIntentSheet(
                        intent: MoneyChatCommonPresentationSupport.intentBinding($pendingIntent),
                        members: members,
                        currentUserId: currentUserId,
                        isSubmitting: isSubmittingIntent,
                        onConfirm: submitIntent,
                        onCancel: { showIntentSheet = false }
                    )
                }
            }
    }
}

private struct MoneyChatIntentErrorAlertModifier: ViewModifier {
    let alertTitle: String
    let dismissButtonTitle: String
    @Binding var intentError: String?

    func body(content: Content) -> some View {
        content.alert(
            alertTitle,
            isPresented: MoneyChatCommonPresentationSupport.errorAlertBinding($intentError)
        ) {
            Button(dismissButtonTitle, role: .cancel) {}
        } message: {
            Text(intentError ?? "")
        }
    }
}

extension View {
    func moneyChatCommonSheets(
        scopeContext: ScopeContext,
        currentUserId: Int?,
        members: [GroupMember],
        selectedSummary: Binding<ChatSummaryItem?>,
        targetedPayRequest: Binding<MoneyChatTargetedPayRequest?>,
        showIntentSheet: Binding<Bool>,
        pendingIntent: Binding<ChatIntent?>,
        isSubmittingIntent: Binding<Bool>,
        presentPendingTargetedPayIfNeeded: @escaping () -> Void,
        scheduleRefresh: @escaping () -> Void,
        submitIntent: @escaping () -> Void
    ) -> some View {
        modifier(
            MoneyChatCommonSheetsModifier(
                scopeContext: scopeContext,
                currentUserId: currentUserId,
                members: members,
                selectedSummary: selectedSummary,
                targetedPayRequest: targetedPayRequest,
                showIntentSheet: showIntentSheet,
                pendingIntent: pendingIntent,
                isSubmittingIntent: isSubmittingIntent,
                presentPendingTargetedPayIfNeeded: presentPendingTargetedPayIfNeeded,
                scheduleRefresh: scheduleRefresh,
                submitIntent: submitIntent
            )
        )
    }

    func moneyChatIntentErrorAlert(
        title: String,
        dismissButtonTitle: String,
        intentError: Binding<String?>
    ) -> some View {
        modifier(
            MoneyChatIntentErrorAlertModifier(
                alertTitle: title,
                dismissButtonTitle: dismissButtonTitle,
                intentError: intentError
            )
        )
    }
}
