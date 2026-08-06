import SwiftUI

/// The cancel prompt, wherever the Cancel pill lives (pay result card, activity
/// inbox, pair chat).
///
/// An alert rather than the `confirmationDialog` cancel used to share with
/// confirm, for the same reason `CashDisputeReasonAlert` is one: the counterparty
/// has been told cash is coming, and cancelling is the end of that — the row goes
/// to CANCELLED and there is no re-open. `CancelCashPaymentRequestController.php:21-24`
/// accepts one field, `reason` (`nullable|string|max:255`), and
/// `CancelCashPaymentRequestAction.php:48` writes it to the row's
/// `failure_reason`. That string is the whole of what the other person is ever
/// told: the app has no message routes, so a body-less cancel left them looking
/// at a withdrawn handover with a blank reason.
///
/// Optional by design: cancelling without a word still cancels, and the row then
/// simply carries no reason rather than a canned one — the dispute endpoint has a
/// server-side fallback sentence, this one does not.
/// Was an `alert`; now a sheet, for the reason `CashRequestReasonSheet` gives —
/// §13.8.1 names this exact field as the only free text the server does not
/// screen, and §13.8.2 requires the client's own check to be a live advisory
/// rather than a gate. The modifier's signature is unchanged.
struct CashCancelReasonAlert: ViewModifier {
    @Binding var isPresented: Bool
    /// The money at stake, restated so a terminal action is never taken against a
    /// request the reader cannot identify.
    let message: String
    let onCancelRequest: (String) -> Void

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented) {
                CashRequestReasonSheet(
                    title: "cash_request_cancel_title".localized,
                    message: message,
                    hint: "cash_request_cancel_reason_hint".localized,
                    placeholder: "cash_request_cancel_reason_placeholder".localized,
                    // Never plain "Cancel": the sheet's own dismiss button is
                    // already "Cancel", and two identical verbs with opposite
                    // meanings is how live handovers get killed by accident.
                    confirmTitle: "cash_request_cancel_action".localized,
                    onConfirm: { submitted in
                        isPresented = false
                        onCancelRequest(submitted)
                    },
                    onCancel: { isPresented = false }
                )
            }
    }
}

extension View {
    func cashCancelReasonAlert(
        isPresented: Binding<Bool>,
        message: String,
        onCancelRequest: @escaping (String) -> Void
    ) -> some View {
        modifier(
            CashCancelReasonAlert(
                isPresented: isPresented,
                message: message,
                onCancelRequest: onCancelRequest
            )
        )
    }
}
