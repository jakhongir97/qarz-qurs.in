import SwiftUI

/// The screen where a cash loan is signed.
///
/// Everything the user reads here comes off the wire and is rendered verbatim.
/// The server builds this document in one language and hashes the localized
/// text (`BuildCashLoanAcceptanceDocumentAction.php:409-431`), then checks on
/// submission that the hash it is given is the hash of a document it rendered in
/// that same language (`:440-464`). So substituting app copy — which the
/// obligation-acceptance card deliberately does, because that document's prose
/// is English-only — would mean showing one text and signing another. There is
/// no `.localized` anywhere in the document body below, and that is the point.
struct CashLoanAcceptanceSheet: View {
    let document: CashLoanAcceptanceDocument
    /// The countdown for the lender's review token, when this is the second step
    /// of the record-a-loan flow. Nil elsewhere.
    var reviewExpiresAt: Date?
    let confirmTitle: String
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @State private var hasAccepted = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    header
                    termsBlock
                    memoBlock
                    activationBlock
                    acceptanceBlock
                }
                .padding(AppSpacing.cardInset)
            }
            .background(AppColors.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { onCancel() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                confirmBar
            }
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            if let title = document.title, !title.isEmpty {
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // The document has exactly two language variants server-side, and a
            // Russian reader is served one of them rather than their own. Saying
            // so is the minimum owed to someone being asked to sign it.
            if APIClientHeaders.documentLanguageDiffersFromApp() {
                Label("loan_document_language_note".localized, systemImage: "info.circle.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let expiresAt = reviewExpiresAt {
                CashLoanReviewCountdown(expiresAt: expiresAt)
            }
        }
    }

    @ViewBuilder
    private var termsBlock: some View {
        if let terms = document.loanTerms {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                if let principal = terms.principal {
                    row(
                        "label_amount".localized,
                        PairConsolidationPresentationSupport.amountText(
                            principal.amount,
                            currencyCode: principal.currencyCode
                        )
                    )
                }
                if let lender = terms.lender?.verifiedName, !lender.isEmpty {
                    row("label_lender".localized, lender)
                }
                if let borrower = terms.borrower?.verifiedName, !borrower.isEmpty {
                    row("label_borrower".localized, borrower)
                }
                if let repayment = terms.repayment {
                    row("loan_label_repayment".localized, repaymentText(repayment))
                }
                if let handoverOn = document.cashHandover?.declaredHandoverOn,
                   let date = DateParser.parse(handoverOn) {
                    row("loan_label_handed_over_on".localized, AppDateFormat.receipt(date))
                }
            }
            .padding(AppSpacing.cardInset)
            .background(AppColors.secondaryBackground, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        }
    }

    /// `memo.binding == false` is the document saying, on its own face, that this
    /// text is not a term. It is shown apart from the terms block and labelled,
    /// never mixed in beside the amount.
    @ViewBuilder
    private var memoBlock: some View {
        if let memo = document.memo,
           (memo.title?.isEmpty == false || memo.note?.isEmpty == false) {
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text("loan_memo_non_binding".localized)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                if let title = memo.title, !title.isEmpty {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let note = memo.note, !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private var activationBlock: some View {
        if let rule = document.activationRule, !rule.isEmpty {
            Text(rule)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var acceptanceBlock: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            if let acceptanceText = document.acceptanceText, !acceptanceText.isEmpty {
                Text(acceptanceText)
                    .font(.subheadline)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Toggle(isOn: $hasAccepted) {
                Text(document.checkboxLabel ?? "")
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(.switch)
            .accessibilityIdentifier("loan_acceptance_checkbox")

            if let legalNote = document.legalNote, !legalNote.isEmpty {
                Text(legalNote)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var confirmBar: some View {
        Button {
            onConfirm(document.contentHash)
        } label: {
            Text(confirmTitle)
                .font(.headline)
                .foregroundStyle(AppColors.onPrimary)
                .appControlLabelGeometry(minHeight: 50, horizontalPadding: AppSpacing.large)
                .frame(maxWidth: .infinity)
                .background(hasAccepted ? AppColors.primary : AppColors.primary.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!hasAccepted)
        .accessibilityIdentifier("loan_acceptance_confirm")
        .padding(AppSpacing.cardInset)
        .background(.bar)
    }

    // MARK: - Helpers

    private func row(_ label: String, _ value: String) -> some View {
        AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        } trailing: { _ in
            Text(value)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func repaymentText(_ repayment: CashLoanRepaymentTerms) -> String {
        guard let type = CashLoanRepaymentType(rawValue: repayment.type) else {
            return repayment.type
        }
        switch type {
        case .onDemand:
            return "loan_repayment_on_demand".localized
        case .fixedDate:
            guard let date = DateParser.parse(repayment.dueDate) else {
                return "loan_repayment_fixed_date".localized
            }
            return String(format: "loan_repayment_due_on".localized, AppDateFormat.receipt(date))
        }
    }
}

/// The lender's review token lives 15 minutes
/// (`CreatePairCashLoanReviewAction.php:23`). After that the commit is refused
/// with `cash_loan.review_expired` and the terms have to be reviewed again — so
/// the remaining time is shown rather than discovered by tapping.
struct CashLoanReviewCountdown: View {
    let expiresAt: Date

    @State private var now = Date()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        let remaining = max(Int(expiresAt.timeIntervalSince(now)), 0)
        Label(
            remaining > 0
                ? String(format: "loan_review_expires_in".localized, formatted(remaining))
                : "loan_review_expired_redo".localized,
            systemImage: remaining > 0 ? "clock.fill" : "exclamationmark.triangle.fill"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(remaining > 0 ? AppColors.warning : AppColors.error)
        .onReceive(tick) { now = $0 }
        .accessibilityIdentifier("loan_review_countdown")
    }

    private func formatted(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
