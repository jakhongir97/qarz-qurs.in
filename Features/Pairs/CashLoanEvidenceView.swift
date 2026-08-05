import SwiftUI

/// What each party actually signed on one cash loan, read-only.
///
/// `GET /loan-requests/{id}/agreements` (`routes/api.php:139-141`) is the only
/// cash-loan route deliberately placed behind the narrower `identity.session`
/// gate: `EnsureIdentityVerifiedSession.php:24-37` asks only for a token minted by
/// a successful MyID completion, and `IdentitySessionAccess.php:32-34` accepts a
/// SUSPENDED account and ignores both KYC status and passport expiry. The comment
/// on that middleware says why — this is immutable legal evidence a participant
/// must keep reading after a later KYC reset.
///
/// So nothing on the way in here may be wrapped in
/// `appState.performAfterIdentityVerification` or gated on
/// `identityAccessState == .verified`, and nothing is. A client-side gate would
/// re-close the door the server widened, for exactly the suspended or
/// re-verifying participants it was widened for — the ones most likely to need
/// proof of what they signed.
struct CashLoanEvidenceView: View {
    let borrowRequestId: Int
    /// Injected so a test can serve the payload without a network. Nothing here
    /// goes through `PairDetailViewModel`: the entry points are cards nested deep
    /// inside the pair thread, which is handed presentation data rather than the
    /// view model.
    var apiClient: APIClient = .shared

    @Environment(\.dismiss) private var dismiss
    @State private var agreements: [CashLoanAgreement] = []
    /// What became of a one-sided declaration. Nil on a bilateral record, where
    /// the two signatures are the whole story.
    @State private var evidenceCase: CashLoanEvidenceCase?
    @State private var errorMessage: String?
    @State private var errorPayload: APIErrorPayload?
    @State private var isLoading = false
    @State private var hasLoaded = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    content
                }
                .padding(AppSpacing.cardInset)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(AppColors.background)
            .navigationTitle("loan_evidence_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                }
            }
            .task { await loadIfNeeded() }
        }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading && agreements.isEmpty {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.xLarge)
        } else if let errorMessage {
            AppErrorBanner(
                message: errorMessage,
                onRetry: retryAction,
                serverError: errorPayload
            )
        } else if agreements.isEmpty {
            // A 200 with nothing in it. The server normally refuses this state
            // outright (409 `cash_loan.agreements_not_available`), so this is the
            // honest neutral sentence rather than an error.
            Text("error_code_cash_loan_agreements_unavailable".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            ForEach(agreements) { agreement in
                CashLoanEvidenceAgreementCard(agreement: agreement)
            }

            // Only the lender's declaration exists until the borrower confirms
            // receipt: `GetCashLoanAgreementEvidenceAction.php:49-63,112` returns
            // the borrower's snapshot only in FUNDED and SETTLED, and in the four
            // handover states it returns the lender declaration alone. That is a
            // true state of the record, not a truncated response, so it is said
            // plainly instead of being reported as a failure.
            if isLenderOnly {
                Label("loan_evidence_lender_only_yet".localized, systemImage: "info.circle.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let evidenceCase {
                CashLoanEvidenceCaseCard(evidenceCase: evidenceCase)
            }
        }
    }

    private var isLenderOnly: Bool {
        agreements.count == 1 && agreements.allSatisfy(\.isLender)
    }

    /// `cash_loan.agreements_integrity_failed` is the one refusal here that a
    /// retry cannot mend: `GetCashLoanAgreementEvidenceAction.php:299-306` raises
    /// it after re-hashing the stored snapshots and finding they no longer match
    /// the finalized request. That is a data-integrity escalation, not a transient
    /// state — but it arrives as a 409, which the contract's recovery grammar
    /// classifies `.refetch`, so the banner would otherwise offer a Retry that
    /// re-runs the same failing check forever. The correlation ID the banner
    /// prints is what support needs quoted instead.
    private var retryAction: (() -> Void)? {
        guard errorPayload?.code != "cash_loan.agreements_integrity_failed" else {
            return nil
        }
        return { Task { await load() } }
    }

    private func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    private func load() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        errorPayload = nil
        do {
            let response: CashLoanAgreementsResponse = try await apiClient.request(
                .loanAgreements(borrowRequestId: borrowRequestId)
            )
            agreements = response.data.agreements
            evidenceCase = response.data.unresolvedCase
            hasLoaded = true
        } catch {
            // A cancelled load is not a failure and must not replace the
            // evidence already on screen with an error.
            if let message = ErrorMessageResolver.visibleMessage(for: error) {
                errorMessage = message
                errorPayload = APIErrorPayload.from(error)
            }
        }
        isLoading = false
    }
}

/// The way into the evidence from a loan card.
///
/// A text link rather than a capsule: the card's capsules are the moves that
/// change the record, and reading what was signed must not compete with them for
/// the eye. `.contentShape` is not decoration — without it the tap target
/// collapses to the glyph and label rects and the gaps between them go dead.
struct CashLoanEvidenceLink: View {
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            Label("loan_evidence_open".localized, systemImage: "doc.text.magnifyingglass")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(AppColors.primary)
                .frame(minHeight: 44)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("loan_evidence_open")
    }
}

/// One party's statement, exactly as it was stored.
///
/// The prose block is rendered verbatim and carries no `.localized` — the same
/// rule `CashLoanAcceptanceSheet` follows and for the same reason, one step
/// further on: `localizedDocument` (`BuildCashLoanAcceptanceDocumentAction.php:409-431`)
/// hashed these exact sentences in one language and the signature is on them. App
/// copy in their place would show a text nobody signed. Only the labels around
/// the document are localized.
private struct CashLoanEvidenceAgreementCard: View {
    let agreement: CashLoanAgreement

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            header
            documentBlock
            termsBlock
            footer
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.cardInset)
        .appSurface(cornerRadius: AppRadius.small, shadow: .none)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(roleTitle)
                .font(.caption.weight(.bold))
                .foregroundStyle(AppColors.primary)
                .padding(.horizontal, AppSpacing.small)
                .padding(.vertical, AppSpacing.xSmall)
                .background(AppColors.primary.opacity(0.12), in: Capsule())

            // The MyID legal name off the document itself, not a display name
            // resolved from the pair — this is what the signature is against.
            if let signerName {
                Text(signerName)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let signedAtText {
                Text(signedAtText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var documentBlock: some View {
        if let document = agreement.documentPayload {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                if let title = document.title, !title.isEmpty {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let acceptanceText = document.acceptanceText, !acceptanceText.isEmpty {
                    Text(acceptanceText)
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let legalNote = document.legalNote, !legalNote.isEmpty {
                    Text(legalNote)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    /// The figure and the promise the statement was made about. Without them the
    /// screen shows a signature with nothing attached to it.
    @ViewBuilder
    private var termsBlock: some View {
        if let terms = agreement.documentPayload?.loanTerms {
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
                if let repayment = terms.repayment {
                    row("loan_label_repayment".localized, repaymentText(repayment))
                }
                if let handoverOn = agreement.documentPayload?.cashHandover?.declaredHandoverOn,
                   let date = DateParser.parse(handoverOn) {
                    row("loan_label_handed_over_on".localized, AppDateFormat.receipt(date))
                }
            }
            .padding(AppSpacing.medium)
            .background(
                AppColors.secondaryBackground,
                in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
            )
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            // Which of the two server-rendered languages this party actually
            // read. `normalizeLocale` (`BuildCashLoanAcceptanceDocumentAction.php:466-471`)
            // folds anything that is not `uz` or `en` to `uz`, and the hash is
            // taken over that one variant — so the two parties can genuinely have
            // signed different-language texts of the same agreement, and each card
            // has to say which one it is showing.
            if let localeName {
                Text(String(format: "loan_evidence_locale".localized, localeName))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if let version = agreement.version, !version.isEmpty {
                Text(String(format: "loan_evidence_version".localized, version))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            // Selectable because the only reason to show a digest is so it can be
            // quoted back — the server re-verifies it on every read
            // (`GetCashLoanAgreementEvidenceAction.php:203-259`), so a copy of it
            // is the reader's own handle on the same check.
            if let hash = agreement.documentHash, !hash.isEmpty {
                Text(String(format: "loan_evidence_hash".localized, hash))
                    .font(.caption2.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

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

    /// The server sends `role` as a bare string; a value this build cannot name
    /// falls back to the raw role rather than mislabelling one party as the other.
    private var roleTitle: String {
        switch agreement.role {
        case "lender": return "loan_evidence_role_lender".localized
        case "borrower": return "loan_evidence_role_borrower".localized
        default: return agreement.role
        }
    }

    private var signerName: String? {
        let terms = agreement.documentPayload?.loanTerms
        let name = agreement.isLender ? terms?.lender?.verifiedName : terms?.borrower?.verifiedName
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }

    private var signedAtText: String? {
        guard let date = DateParser.parse(agreement.acceptedAt) else { return nil }
        return String(format: "loan_evidence_accepted_at".localized, AppDateFormat.receipt(date))
    }

    /// Prefers the document's own `display_locale` over the snapshot column: the
    /// document is what is on screen, and it is the variant the content hash was
    /// taken over.
    private var localeName: String? {
        let raw = agreement.documentPayload?.displayLocale ?? agreement.locale
        guard let code = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !code.isEmpty else {
            return nil
        }
        if let language = LocalizationManager.Language(rawValue: String(code.prefix(2))) {
            return language.displayName
        }
        return code.uppercased()
    }
}


/// What happened to a declaration only one party signed.
///
/// The signatures above say what was agreed; this says how it ended — who acted,
/// when, and in their own words where the server has them. For an expiry nobody
/// acted at all, and the server's `reason` there is its own English timeout
/// sentence, so the card states the fact in the reader's language instead of
/// quoting prose contract §1 forbids showing.
private struct CashLoanEvidenceCaseCard: View {
    let evidenceCase: CashLoanEvidenceCase
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("loan_evidence_case_title".localized)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.primary)

            Text((evidenceCase.caseState ?? .unknown).title)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if let handedOverOn = DateParser.parse(evidenceCase.declaredHandoverOn) {
                row("loan_label_handed_over_on".localized, AppDateFormat.receipt(handedOverOn))
            }

            if let deadline = DateParser.parse(evidenceCase.receiptConfirmationExpiresAt) {
                row("loan_evidence_case_deadline".localized, AppDateFormat.receipt(deadline))
            }

            if let resolution = evidenceCase.resolution {
                if let at = DateParser.parse(resolution.at) {
                    row("loan_evidence_case_resolved_at".localized, AppDateFormat.receipt(at))
                }

                if let code = resolution.localizedReasonCode {
                    row("loan_evidence_case_reason".localized, code)
                }

                // Only ever the actor's own typed words — see `displayableReason`.
                if let detail = resolution.displayableReason {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(AppSpacing.cardInset)
        .appSurface(
            cornerRadius: AppRadius.small,
            shadow: .subtle,
            fill: palette.surface,
            border: palette.border
        )
        .accessibilityElement(children: .combine)
    }

    private func row(_ label: String, _ value: String) -> some View {
        AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(.secondary)
        } trailing: { _ in
            Text(value)
                .font(.footnote.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
