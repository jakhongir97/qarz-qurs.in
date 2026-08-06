import SwiftUI

/// The free-text `reason` on a cash-payment-request dispute or cancel.
///
/// Both commands take one optional field — `nullable|string|max:255`
/// (`DisputeCashPaymentRequestController.php:21-23`,
/// `CancelCashPaymentRequestController.php:21-23`) — and both are terminal: the
/// row goes to DISPUTED or CANCELLED, there is no appeal, no message route and no
/// re-open. That string is the whole of what the other person is ever told.
///
/// **Why this is a sheet and not the alert it replaced.** Handoff §13.8.1 names
/// this field as the one free-text input in the entire app with *no server-side
/// screening*: "neither profanity-screened nor block-masked… Screen it in your
/// composer before submit." §13.8.2 then forbids the obvious way to honour that —
/// "never block submission on the client check alone" — so the check has to be a
/// live advisory the writer can see and overrule. SwiftUI's `alert` takes only
/// controls in `actions` and a static `Text` in `message`, and re-renders neither
/// while presented, so an as-you-type notice is unreachable in that form. The
/// same reason gives the field the character counter it never had: the body
/// clamped silently at 255 and the writer was never told.
struct CashRequestReasonSheet: View {
    let title: String
    /// The money at stake, restated so a terminal action is never taken against a
    /// request the reader cannot identify.
    let message: String
    let hint: String
    let placeholder: String
    let confirmTitle: String
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @State private var reason = ""
    @FocusState private var reasonFocused: Bool

    private static var limit: Int { CreateDebtFieldLimits.cashPaymentRequestReason }

    /// Advisory only, and advisory in the strongest sense in the app: there is no
    /// server check behind this field at all, so a client gate would be the only
    /// gate — precisely what §13.8.2 rules out. It warns; the button stays live.
    private var contentNotice: ComposerContentNotice? {
        ObjectionableTextScreening.isObjectionable(reason) ? .advisory : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    TextField(placeholder, text: $reason, axis: .vertical)
                        .lineLimit(3...6)
                        .textInputAutocapitalization(.sentences)
                        .focused($reasonFocused)
                        .accessibilityIdentifier("cash_request_reason")
                        .onChange(of: reason) { newValue in
                            let clamped = ComposerTextClamp.clamped(newValue, to: Self.limit)
                            if clamped != newValue { reason = clamped }
                        }

                    if let contentNotice {
                        ComposerContentNoticeLabel(notice: contentNotice)
                    }
                } footer: {
                    VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                        Text(hint)
                        if let counter = ComposerTextClamp.counterText(
                            for: reason,
                            limit: Self.limit
                        ) {
                            Text(counter)
                                .monospacedDigit()
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    // Stays enabled on an empty reason: leaving it blank is a
                    // supported outcome on both endpoints, and on dispute the
                    // server writes its own canned sentence.
                    Button(confirmTitle) { onConfirm(reason) }
                        .foregroundStyle(AppColors.error)
                }
            }
            .onAppear { reasonFocused = true }
        }
    }
}
