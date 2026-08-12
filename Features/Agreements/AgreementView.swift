import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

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
                            //
                            // The notice comes first because it is about the
                            // block underneath: the prose is in the language it
                            // was signed in, which is not always the one this
                            // screen is drawn in.
                            signedLanguageNotice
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
    /// Names the language the document was signed in, when the screen around it
    /// is in another one. Absent whenever they agree, which is the normal case.
    @ViewBuilder
    private var signedLanguageNotice: some View {
        if let notice = viewModel.signedLanguageNotice {
            Label(notice, systemImage: "character.book.closed")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("agreement_document_locale_notice")
        }
    }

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

    /// The public handle for this agreement: the scannable code and the same
    /// value in letters.
    ///
    /// Both, not either. The QR is what somebody holding the printed copy points
    /// a camera at; the text underneath is what they read down a phone line when
    /// the camera will not focus, which is why the alphabet leaves out I, L, O,
    /// U, 0 and 1 (handoff §0.0.13).
    ///
    /// The QR shipped once `GET /v/{token}` did (§0.0.21, verified serving on
    /// 2026-08-13). It was deliberately withheld while that route 404'd, because
    /// "a verification code that does not verify tells the person holding the
    /// paper that the document is fake" — and `revoked` is that same rule for
    /// one copy rather than for the route, so a stale paper still gets the
    /// warning and nothing scannable.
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

                    HStack(alignment: .top, spacing: AppSpacing.medium) {
                        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                            Text(code)
                                .font(.system(.title3, design: .monospaced, weight: .semibold))
                                .textSelection(.enabled)
                                .accessibilityIdentifier("agreement_verification_code")
                            Text("agreement_verification_hint".localized)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let url = verification.url,
                           !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Spacer(minLength: 0)
                            AgreementQRCodeView(urlString: url)
                        }
                    }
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

/// The scannable half of an agreement's public handle (handoff §0.0.13,
/// §0.0.21).
///
/// The QR is rendered here rather than downloaded: the response carries the URL
/// and nothing else, and §0.0.13 says so outright — "Render the QR yourself from
/// `verification.url`". Nothing about the code is invented on this side; the
/// string encoded is exactly what the server sent, and the letters printed
/// beside it are `verification.code` untouched.
///
/// This became shippable on 2026-08-12. Until then `GET /v/{token}` answered
/// 404, and §0.0.21 explains why a QR was withheld for it: "a verification code
/// that does not verify tells the person holding the paper that the document is
/// fake". The route now serves a real page, so the code resolves.
@MainActor
enum AgreementQRCode {
    /// One context for the whole app. `CIContext` is expensive to build and
    /// cheap to reuse, and building one per render would cost more than the
    /// encode itself.
    private static let context = CIContext()

    /// Keyed by the URL, which handoff §0.0.13 guarantees is stable across
    /// re-fetches — so re-rendering after a refresh reuses the bitmap instead of
    /// re-encoding. A cache of a pure function of its key, never a store of the
    /// handle itself: the value always comes off the response.
    private static var cache: [String: UIImage] = [:]

    /// Each QR module drawn this many pixels wide, so the bitmap is an exact
    /// integer multiple of the symbol and `.interpolation(.none)` can scale it
    /// without smearing module edges into grey — which is what a camera fails to
    /// decode.
    private static let modulePixels: CGFloat = 12

    static func image(for urlString: String) -> UIImage? {
        // Only a real web link is worth encoding. A scan that lands on nothing
        // is the exact failure §0.0.21 describes, so a malformed or non-http
        // value produces no QR at all rather than a scannable dead end.
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            return nil
        }

        if let cached = cache[urlString] { return cached }

        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(urlString.utf8)
        // Medium recovery (~15%). This code is printed, folded, handed over and
        // photographed off paper; the extra redundancy over "L" costs a slightly
        // denser symbol and buys back a scan through a crease or a thumb.
        filter.correctionLevel = "M"

        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(
            by: CGAffineTransform(scaleX: modulePixels, y: modulePixels)
        )
        guard let cgImage = context.createCGImage(scaled, from: scaled.extent) else { return nil }

        let image = UIImage(cgImage: cgImage)
        cache[urlString] = image
        return image
    }
}

/// Draws the verification QR, or nothing at all when the URL cannot be encoded.
///
/// The white plate and the inset around the symbol are not decoration. A QR
/// needs a light quiet zone to be found by a scanner, and this app's surfaces go
/// dark — black modules on a dark card is an unscannable code that looks
/// perfectly fine on screen. The plate therefore stays white in both
/// appearances.
struct AgreementQRCodeView: View {
    let urlString: String
    var side: CGFloat = 104

    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    // Nearest-neighbour: the bitmap is one pixel block per
                    // module, and smoothing it is what breaks a scan.
                    .interpolation(.none)
                    .scaledToFit()
                    .frame(width: side, height: side)
                    .padding(AppSpacing.xSmall)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: AppRadius.small))
                    .accessibilityLabel("agreement_verification_qr_accessibility".localized)
                    .accessibilityIdentifier("agreement_verification_qr")
            }
        }
        // Encoded off `body` so a layout pass never runs CoreImage, and re-run
        // only when the URL itself changes.
        .task(id: urlString) {
            image = AgreementQRCode.image(for: urlString)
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
