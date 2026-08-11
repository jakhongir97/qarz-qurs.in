import SwiftUI

/// The keepable copy of what two people agreed over one debt or one expense
/// share (handoff §0.0.13).
///
/// Laid out natively from `format=json` rather than shown as the server's HTML:
/// this is a screen somebody reads, and the HTML exists to be *kept* — so it is
/// fetched only when they ask to share, and printed to PDF then.
///
/// The document text itself is rendered from the acceptance snapshot verbatim.
/// It is the document that was signed, not a fresh one.
struct AgreementView: View {
    /// Candidates for the "which agreement?" picker, when the caller is a
    /// creditor with more than one debtor. Empty everywhere else.
    var participantOptions: [AgreementParticipantOption] = []

    @StateObject private var viewModel: AgreementViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var isSharing = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    init(request: AgreementRequest, participantOptions: [AgreementParticipantOption] = []) {
        self.participantOptions = participantOptions
        _viewModel = StateObject(wrappedValue: AgreementViewModel(request: request))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.large) {
                        if let message = viewModel.errorMessage {
                            AppErrorBanner(
                                message: message,
                                onRetry: { Task { await viewModel.load() } },
                                serverError: viewModel.errorPayload
                            )
                        }

                        if viewModel.needsParticipantChoice {
                            participantPicker
                        } else if let agreement = viewModel.agreement {
                            unsignedBanner(agreement)
                            partiesBlock(agreement)
                            documentBlock(agreement)
                            signaturesBlock(agreement)
                            verificationBlock(agreement)
                            hashBlock(agreement)
                        } else if viewModel.isLoading {
                            ProgressView()
                                .frame(maxWidth: .infinity)
                                .padding(.top, AppSpacing.xxLarge)
                        }
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
            }
            .navigationTitle("agreement_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    shareButton
                }
            }
            .task { await viewModel.load() }
            .sheet(isPresented: $isSharing) {
                if let url = viewModel.shareURL {
                    ActivityShareSheet(items: [url])
                }
            }
        }
        .appSheetChrome(detents: [.large])
    }

    // MARK: - Share

    @ViewBuilder
    private var shareButton: some View {
        Button {
            Task {
                await viewModel.prepareShareFile()
                if viewModel.shareURL != nil { isSharing = true }
            }
        } label: {
            if viewModel.isPreparingFile {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "square.and.arrow.up")
            }
        }
        .disabled(viewModel.agreement == nil || viewModel.isPreparingFile)
        .accessibilityLabel("agreement_share".localized)
        .accessibilityIdentifier("agreement_share")
    }

    // MARK: - Sections

    /// An unsigned record is downloadable too, and says so. It must never be
    /// presented as an agreement.
    @ViewBuilder
    private func unsignedBanner(_ agreement: Agreement) -> some View {
        if !agreement.signed {
            Label("agreement_unsigned_notice".localized, systemImage: "exclamationmark.triangle.fill")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppColors.warning)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("agreement_unsigned_notice")
        }
    }

    @ViewBuilder
    private func partiesBlock(_ agreement: Agreement) -> some View {
        card {
            if let type = agreement.sourceType, let id = agreement.sourceId {
                row("agreement_record".localized, "\(type.title) #\(id)")
            }
            // Localized off the machine value; `record_status_label` is the
            // server's English and is never printed (contract rule 2).
            if let statusTitle = agreement.statusTitle {
                row("label_status".localized, statusTitle)
            }
            if let agreedAt = DateParser.parse(agreement.agreedAt) {
                row("agreement_agreed_at".localized, AppDateFormat.receipt(agreedAt))
            }
            if let settledAt = DateParser.parse(agreement.settledAt) {
                row("agreement_settled_at".localized, AppDateFormat.receipt(settledAt))
            }
        }
    }

    /// The signed prose, verbatim.
    ///
    /// No `.localized` anywhere in here: the whole page follows the signed
    /// document's language — a Russian signer never gets a Russian agreement
    /// inside an English form — and the words are the ones the signer read.
    @ViewBuilder
    private func documentBlock(_ agreement: Agreement) -> some View {
        if let document = agreement.document {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                if let title = document.title, !title.isEmpty {
                    Text(title)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let summary = document.summary, !summary.isEmpty {
                    ForEach(Array(summary.enumerated()), id: \.offset) { _, line in
                        Text(line)
                            .font(.subheadline)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let acceptanceText = document.acceptanceText, !acceptanceText.isEmpty {
                    Text(acceptanceText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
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

    @ViewBuilder
    private func signaturesBlock(_ agreement: Agreement) -> some View {
        if let signatures = agreement.signatures {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("agreement_signatures".localized)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                if let creditor = signatures.creditor {
                    signatureRow(
                        roleTitle: "label_creditor".localized,
                        signature: creditor
                    )
                }
                if let debtor = signatures.debtor {
                    signatureRow(
                        roleTitle: "label_debtor".localized,
                        signature: debtor
                    )
                }
            }
            .padding(AppSpacing.cardInset)
            .appSurface(cornerRadius: AppRadius.small, shadow: .subtle)
            .accessibilityIdentifier("agreement_signatures")
        }
    }

    private func signatureRow(roleTitle: String, signature: AgreementSignature) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            HStack(spacing: AppSpacing.xSmall) {
                Text(roleTitle)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(resolvedName(for: signature))
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Read the method; never assume it. `finalized_the_record` is
            // consent by finalizing and has no document behind it, while
            // `signed_the_terms` is a real signature on a hashed document made
            // BEFORE the expense existed (§0.0.2b) — and rendering the second as
            // if it were the first would understate the evidence.
            Text(methodCaption(for: signature))
                .font(.caption)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let agreedAt = DateParser.parse(signature.agreedAt) {
                Text(AppDateFormat.receipt(agreedAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if !signature.signedADocument, signature.agreedAt == nil {
                // An empty signature block is what an unsigned record looks
                // like; saying so beats an unexplained gap.
                Text("agreement_not_signed_yet".localized)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func resolvedName(for signature: AgreementSignature) -> String {
        let trimmed = signature.name?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty { return trimmed }
        guard let userId = signature.userId else { return "—" }
        return String(format: "user_number_fallback".localized, userId)
    }

    private func methodCaption(for signature: AgreementSignature) -> String {
        switch signature.method {
        case .finalizedTheRecord:
            return "agreement_method_finalized".localized
        case .signedTheTerms:
            return "agreement_method_signed_terms".localized
        case .acceptedTheDocument:
            return "agreement_method_accepted".localized
        case .none:
            // A method this build does not know still gets a caption, chosen by
            // whether a document hash rode with it.
            return signature.signedADocument
                ? "agreement_method_accepted".localized
                : "agreement_method_finalized".localized
        }
    }

    /// The public handle for this agreement.
    ///
    /// Printed as **text, not as a QR**. The code is real and stable, but the
    /// `/v/{code}` page it resolves to is not live yet and answers 404 today, so
    /// a scannable code would be worse evidence than none. The alphabet leaves
    /// out I, L, O, U, 0 and 1 precisely so it can be read aloud and typed,
    /// which is what this renders it for.
    @ViewBuilder
    private func verificationBlock(_ agreement: Agreement) -> some View {
        if let verification = agreement.verification {
            if verification.revoked {
                Label("agreement_verification_revoked".localized, systemImage: "xmark.seal.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(AppColors.error)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("agreement_verification_revoked")
            } else if verification.isPresentable, let code = verification.code {
                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text("agreement_verification_code".localized)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                    Text(code)
                        .font(.system(.title3, design: .monospaced, weight: .semibold))
                        .textSelection(.enabled)
                        .accessibilityIdentifier("agreement_verification_code")
                    Text("agreement_verification_hint".localized)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(AppSpacing.cardInset)
                .appSurface(cornerRadius: AppRadius.small, shadow: .subtle)
            }
        }
    }

    /// The hash that ties the terms to the signatures. Monospaced and
    /// selectable, because its only use is being compared or quoted.
    @ViewBuilder
    private func hashBlock(_ agreement: Agreement) -> some View {
        if let hash = agreement.contentHash, !hash.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text("agreement_content_hash".localized)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                Text(hash)
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(palette.textSecondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("agreement_content_hash")
            }
        }
    }

    /// A creditor with more than one debtor has to say which agreement they
    /// mean. The server's refusal names the rule; this turns it into a choice.
    private var participantPicker: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("agreement_choose_participant".localized)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)

            ForEach(participantOptions) { option in
                Button {
                    Task {
                        viewModel.selectParticipant(option.userId)
                        await viewModel.load()
                    }
                } label: {
                    HStack {
                        Text(option.displayName)
                            .font(.subheadline)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(AppSpacing.cardInset)
                    .appSurface(cornerRadius: AppRadius.small, shadow: .subtle)
                }
                .buttonStyle(.plain)
            }

            if participantOptions.isEmpty {
                // The screen knows the rule but not the people — a detail
                // payload that carried no participant list. Saying so beats an
                // empty panel.
                Text("error_code_agreement_participant_required".localized)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityIdentifier("agreement_participant_picker")
    }

    // MARK: - Helpers

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            content()
        }
        .padding(AppSpacing.cardInset)
        .appSurface(cornerRadius: AppRadius.small, shadow: .subtle)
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
}

/// One candidate for the "which agreement?" picker.
struct AgreementParticipantOption: Identifiable, Hashable {
    let userId: Int
    let name: String?

    var id: Int { userId }

    var displayName: String {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmed, !trimmed.isEmpty { return trimmed }
        return String(format: "user_number_fallback".localized, userId)
    }
}
