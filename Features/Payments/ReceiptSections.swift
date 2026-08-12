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
    private var awaitingOthers: [CashReceipt] {
        guard let currentUserId else { return [] }
        return store.receipts.filter { $0.isAwaitingPayer && $0.receiverId == currentUserId }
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

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(receipt.receiverName ?? "user_default_name".localized)
                        .font(.subheadline.weight(.semibold))
                    Text("receipt_card_question".localized)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Text(amountText)
                    .font(.headline.weight(.bold))
                    .monospacedDigit()
                    .accessibilityLabel(MoneyCodec.voiceOverAmountString(
                        fromMinorUnits: receipt.amountMinor ?? 0,
                        code: receipt.currency ?? "UZS"
                    ))
            }

            HStack(spacing: AppSpacing.small) {
                Button(action: onConfirm) {
                    Label("receipt_confirm_button".localized, systemImage: "checkmark.circle")
                        .font(.subheadline.weight(.semibold))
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

    private var isMine: Bool {
        receipt.receiverId == currentUserId
    }

    private var counterpartyName: String {
        let name = isMine ? receipt.payerName : receipt.receiverName
        return name ?? "user_default_name".localized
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
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .none)
        .accessibilityElement(children: .combine)
    }
}
