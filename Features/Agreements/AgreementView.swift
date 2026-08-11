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
    /// What the screen that opened this document knows about payment. The
    /// agreement payload carries no paid-to-date figure — see
    /// `AgreementDocumentFacts`.
    var facts: AgreementDocumentFacts = .init()

    @StateObject private var viewModel: AgreementViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @State private var isSharing = false

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    init(
        request: AgreementRequest,
        participantOptions: [AgreementParticipantOption] = [],
        facts: AgreementDocumentFacts = .init()
    ) {
        self.participantOptions = participantOptions
        self.facts = facts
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
                            // The document itself, laid out as one card: the
                            // masthead, whether it is signed, the figure, the two
                            // parties, the terms and the checksum. What used to
                            // be five stacked panels a reader had to assemble.
                            AgreementDocumentCard(
                                presentation: AgreementDocumentPresentation(
                                    agreement: agreement,
                                    facts: facts
                                )
                            )
                            // The signed prose, the signatures and the public
                            // handle stay below it. The card condenses what the
                            // document SAYS; these are the evidence behind it,
                            // and folding them in would have cost the verbatim
                            // wording and the per-party method captions.
                            proseBlock(agreement)
                            signaturesBlock(agreement)
                            verificationBlock(agreement)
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

    /// The signed prose, verbatim.
    ///
    /// No `.localized` on any of these strings: the whole document follows the
    /// signed language — a Russian signer never gets a Russian agreement inside
    /// an English form — and the words are the ones the signer read.
    ///
    /// The card above lays out the document's FACTS (the amount, the parties,
    /// the terms as rows, the checksum). These are its SENTENCES, and they stay
    /// whole and unedited: `acceptance_text` is what the signer agreed to and
    /// `content_hash` is taken over it, so it may never be summarised, restyled
    /// into the app's own copy, or dropped because the card is prettier without
    /// it (contract rule 6).
    @ViewBuilder
    private func proseBlock(_ agreement: Agreement) -> some View {
        if let document = agreement.document {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                if let title = document.title, !title.isEmpty {
                    Text(title)
                        .font(.system(.title3, design: .rounded, weight: .bold))
                        .fixedSize(horizontal: false, vertical: true)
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityIdentifier("agreement_prose")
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
