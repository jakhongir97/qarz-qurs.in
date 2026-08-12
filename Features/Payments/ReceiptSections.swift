import SwiftUI

/// The §5 receipts surface on the Activity tab: the payer's confirm/dispute
/// inbox first (the action the whole feature exists for), then this user's own
/// recorded-and-waiting receipts, then recent terminal ones — each state worn
/// as a monochrome pill (hue only for error, per the palette rule).
///
/// Renders NOTHING when the store is unavailable (pre-deploy server) or empty.
struct ActivityReceiptsSection: View {
    @ObservedObject var store: CashReceiptsStore
    let currentUserId: Int?
    /// Confirm/dispute are writes (identityVerified tier): the caller wraps
    /// them in the write gate.
    let onConfirm: (CashReceipt) -> Void
    let onDispute: (CashReceipt) -> Void

    private var actionable: [CashReceipt] {
        store.pendingReceipts(payerId: currentUserId)
    }

    /// My own recordings still waiting on the payer, newest first.
    ///
    /// `viewer_role` decides this when the server sends it (§0.0.19), so the
    /// section survives a cold start where `currentUserId` is still nil — which
    /// used to empty both this list and the actionable one and leave the tab
    /// showing terminal rows only.
    private var awaitingOthers: [CashReceipt] {
        store.receipts.filter { $0.isAwaitingPayer && $0.isViewerReceiver(currentUserId: currentUserId) }
    }

    private var recentTerminal: [CashReceipt] {
        Array(store.receipts.filter(\.isTerminal).prefix(3))
    }

    var body: some View {
        if store.isAvailable, !(actionable.isEmpty && awaitingOthers.isEmpty && recentTerminal.isEmpty) {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                AppSectionHeader(
                    title: "receipts_section_title".localized,
                    count: actionable.count
                )

                if let error = store.errorMessage {
                    AppErrorBanner(message: error)
                }

                ForEach(actionable) { receipt in
                    ReceiptActionCard(
                        receipt: receipt,
                        onConfirm: { onConfirm(receipt) },
                        onDispute: { onDispute(receipt) }
                    )
                }

                ForEach(awaitingOthers) { receipt in
                    ReceiptStatusRow(receipt: receipt, currentUserId: currentUserId)
                }

                ForEach(recentTerminal) { receipt in
                    ReceiptStatusRow(receipt: receipt, currentUserId: currentUserId)
                }
            }
        }
    }
}

/// The payer's card: "X says you handed over N in cash — did you?"
/// Confirm writes the ledger; Dispute rolls the allocation back. Both verbs
/// stay separate, full-width and unambiguous — this is real money.
struct ReceiptActionCard: View {
    let receipt: CashReceipt
    let onConfirm: () -> Void
    let onDispute: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var amountText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: receipt.amountMinor ?? 0,
            code: receipt.currency ?? "UZS"
        )
    }

    /// The one flow in this app where silence is an answer: §0.0.19 behaviour 2
    /// finalizes a receipt after 72 hours and the allocation stands — the exact
    /// inverse of payer-initiated `/pay`, where silence never finalizes. A card
    /// offering Confirm and Dispute has to say that doing neither is also a
    /// choice, and say when it is taken.
    ///
    /// `AppDateFormat.receipt` rather than `.day` because the hour decides:
    /// this is the same treatment `loan_receipt_deadline` gets on the cash-loan
    /// card. An unparseable `expires_at` costs the line, never the card — the
    /// model's tolerant-decode rule applied to display.
    private var deadlineText: String? {
        guard let date = DateParser.parse(receipt.expiresAt) else { return nil }
        return String(format: "receipt_auto_confirm_deadline".localized, AppDateFormat.receipt(date))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // Through the app's money row rather than a bare HStack: the visible
            // grouping separator is an ASCII space (`Core/Extensions.swift`
            // keeps it that way on purpose), so an unconstrained figure is free
            // to break "1 200 000 soʻm" across lines the moment the reader is at
            // an accessibility size and the name beside it stops yielding width.
            AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(receipt.receiverName ?? "user_default_name".localized)
                        .font(.subheadline.weight(.semibold))
                    Text("receipt_card_question".localized)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } trailing: { _ in
                Text(amountText)
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .accessibilityLabel(MoneyCodec.voiceOverAmountString(
                        fromMinorUnits: receipt.amountMinor ?? 0,
                        code: receipt.currency ?? "UZS"
                    ))
            }

            if let deadlineText {
                Label(deadlineText, systemImage: "clock")
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: AppSpacing.small) {
                Button(action: onConfirm) {
                    Label("receipt_confirm_button".localized, systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
                        // `.borderedProminent` paints its label white whatever
                        // the tint, and `AppColors.primary` IS near-white in
                        // dark mode — Confirm went blank beside a Dispute that
                        // stayed legible. The prominent style itself stays: it
                        // is what separates the two verbs.
                        .foregroundStyle(AppColors.onPrimary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(.borderedProminent)
                .tint(AppColors.primary)

                Button(action: onDispute) {
                    Label("receipt_dispute_button".localized, systemImage: "xmark.circle")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .contain)
    }
}

/// One receipt as information, not an ask: who, how much, which state. The SF
/// Symbol carries the state per the monochrome rule — hue only for the dispute.
struct ReceiptStatusRow: View {
    let receipt: CashReceipt
    let currentUserId: Int?
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    /// Whether the reader recorded this receipt. Off `viewer_role` when the
    /// server sent it; the id comparison behind it no longer answers true for
    /// `nil == nil`, which is what used to name the wrong party on this row for
    /// every receipt loaded before `/me` returned.
    private var isMine: Bool {
        receipt.isViewerReceiver(currentUserId: currentUserId)
    }

    private var counterpartyName: String {
        let name = isMine ? receipt.payerName : receipt.receiverName
        return name ?? "user_default_name".localized
    }

    /// The same 72-hour clock the payer's card carries (§0.0.19 behaviour 2),
    /// as one compact line — the recorder needs to know when their own pending
    /// receipt stops being pending. Formatted with `day`, matching the created
    /// date directly above it, so the row states two dates in one vocabulary.
    private var pendingDeadlineText: String? {
        guard receipt.status == .pending,
              let date = DateParser.parse(receipt.expiresAt) else { return nil }
        return String(format: "receipt_expires_at_format".localized, AppDateFormat.day(date))
    }

    /// The payer's own words for the disagreement (§0.0.19 behaviour 3 / the
    /// §0.0.22 rename to `note`). A dispute is not a deletion — it is the thing
    /// the two of them now have to talk about — so the reason has to be legible
    /// to BOTH sides, not just typed by one.
    private var disputeReasonText: String? {
        guard receipt.status == .disputed,
              let note = receipt.note?.trimmingCharacters(in: .whitespacesAndNewlines),
              !note.isEmpty else { return nil }
        return String(format: "receipt_dispute_reason_format".localized, note)
    }

    private var statePill: (title: String, symbol: String, tint: Color) {
        switch receipt.status {
        case .pending, .none:
            return ("receipt_state_pending".localized, "hourglass", AppColors.textSecondary)
        case .confirmed:
            return ("receipt_state_confirmed".localized, "checkmark.seal", AppColors.textSecondary)
        case .disputed:
            return ("receipt_state_disputed".localized, "exclamationmark.triangle", AppColors.error)
        case .autoFinalized:
            return ("receipt_state_finalized".localized, "checkmark.circle", AppColors.textSecondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(counterpartyName)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(1)
                    if let date = DateParser.parse(receipt.createdAt) {
                        Text(AppDateFormat.day(date))
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                    }
                    if let pendingDeadlineText {
                        Text(pendingDeadlineText)
                            .font(.caption)
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(1)
                    }
                }

                Spacer()

                Text(MoneyCodec.currencyString(
                    fromMinorUnits: receipt.amountMinor ?? 0,
                    code: receipt.currency ?? "UZS"
                ))
                .font(.footnote.weight(.semibold))
                .monospacedDigit()

                AppStatusPill(
                    statePill.title,
                    systemImage: statePill.symbol,
                    tint: statePill.tint
                )
            }

            if let disputeReasonText {
                Text(disputeReasonText)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none)
        .accessibilityElement(children: .combine)
    }
}
