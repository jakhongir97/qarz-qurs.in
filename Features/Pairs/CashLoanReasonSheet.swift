import SwiftUI

/// Collects the `reason_code` that dispute and withdraw both require.
///
/// The two commands take different, non-overlapping code lists
/// (`DisputeCashHandoverController.php:27-39`, three codes;
/// `WithdrawCashHandoverController.php:27-45`, five), so this is parameterised
/// by the list rather than shared as one enum — sending a withdraw code to
/// dispute is a 422. Free text is required, and only required, when the chosen
/// code is `other`; the server enforces the same rule and answers
/// `cash_loan.dispute_reason_required`.
struct CashLoanReasonSheet<Reason: CashLoanReasonCode>: View {
    let title: String
    let explanation: String
    let confirmTitle: String
    let isDestructive: Bool
    let onConfirm: (Reason, String?) -> Void
    let onCancel: () -> Void

    @State private var selection: Reason?
    @State private var detail: String = ""
    @FocusState private var detailFocused: Bool

    /// `max:1000` (`DisputeCashHandoverController.php:38`,
    /// `WithdrawCashHandoverController.php:44`), from the one limits namespace so
    /// this sheet cannot drift away from the value the view model truncates to.
    private static var detailLimit: Int { CreateDebtFieldLimits.reason }

    /// The reason is screened server-side (`new NotObjectionable` on both
    /// controllers), so the composer warns before the round trip.
    ///
    /// Advisory only, and advisory only here in a stronger sense than elsewhere:
    /// this sheet has no view model and hands its text back through `onConfirm`,
    /// so the server's own refusal surfaces on the chat screen behind it rather
    /// than under this field. Blocking submit on the client guess would therefore
    /// be the only gate there is — exactly what handoff §13.8.2 forbids.
    private var contentNotice: ComposerContentNotice? {
        ObjectionableTextScreening.isObjectionable(detail) ? .advisory : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(explanation)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Section {
                    ForEach(Reason.allCases, id: \.rawValue) { reason in
                        Button {
                            selection = reason
                            detailFocused = reason.requiresDetail
                        } label: {
                            HStack {
                                Text(reason.title)
                                    .foregroundStyle(AppColors.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: AppSpacing.small)
                                if selection == reason {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(AppColors.primary)
                                }
                            }
                            .appControlLabelGeometry(minHeight: 44, horizontalPadding: 0)
                        }
                        .accessibilityIdentifier("loan_reason_\(reason.rawValue)")
                    }
                }

                if selection?.requiresDetail == true {
                    Section {
                        TextField("loan_reason_detail_placeholder".localized, text: $detail, axis: .vertical)
                            .lineLimit(3...6)
                            .focused($detailFocused)
                            .accessibilityIdentifier("loan_reason_detail")
                            // The server caps `reason` at 1000 characters, so the
                            // field stops there rather than letting a long
                            // explanation come back as a validation error. The
                            // cut counts code points, which is what Laravel's
                            // `max:` counts.
                            .onChange(of: detail) { newValue in
                                let clamped = ComposerTextClamp.clamped(
                                    newValue,
                                    to: Self.detailLimit
                                )
                                if clamped != newValue { detail = clamped }
                            }

                        if let contentNotice {
                            ComposerContentNoticeLabel(notice: contentNotice)
                        }
                    } footer: {
                        Text("loan_reason_detail_required".localized)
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
                    Button(confirmTitle, role: isDestructive ? .destructive : nil) {
                        guard let selection else { return }
                        onConfirm(selection, trimmedDetail)
                    }
                    .disabled(!isValid)
                    .accessibilityIdentifier("loan_reason_confirm")
                }
            }
        }
    }

    private var trimmedDetail: String? {
        let trimmed = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Mirrors the server's `required_if:reason_code,other` exactly, so the CTA
    /// is disabled rather than the submission refused.
    private var isValid: Bool {
        guard let selection else { return false }
        return !selection.requiresDetail || trimmedDetail != nil
    }
}

protocol CashLoanReasonCode: CaseIterable, Hashable, RawRepresentable
where RawValue == String, AllCases: RandomAccessCollection {
    var title: String { get }
    var requiresDetail: Bool { get }
}

extension CashHandoverDisputeReason: CashLoanReasonCode {}
extension CashHandoverWithdrawReason: CashLoanReasonCode {}

// MARK: - Sheet contexts

/// A cash-loan action paired with the record it belongs to, so the sheet that
/// collects the missing input can issue the command against the server's own
/// href rather than reconstructing a route.
struct CashLoanCommandContext: Identifiable {
    let request: BorrowRequest
    let action: CashLoanAvailableAction

    var id: String { "\(request.id)-\(action.code)" }
}

/// The same, plus the document whose `content_hash` will be signed. Carrying the
/// document rather than re-reading it from the request at submit time is what
/// guarantees the hash posted is the hash of the text the sheet displayed, even
/// if a refresh lands underneath.
struct CashLoanAcceptanceContext: Identifiable {
    let request: BorrowRequest
    let action: CashLoanAvailableAction
    let code: CashLoanActionCode
    let document: CashLoanAcceptanceDocument

    var id: String { "\(request.id)-\(action.code)-\(document.contentHash)" }
}
