import Foundation
import UIKit
import WebKit

/// Fetches the keepable copy of one agreement, and turns the server's HTML into
/// a PDF the share sheet can hand to Files, Mail or a printer (handoff §0.0.13).
@MainActor
final class AgreementViewModel: ObservableObject {
    @Published private(set) var agreement: Agreement?
    @Published private(set) var isLoading = false
    @Published private(set) var isPreparingFile = false
    @Published var errorMessage: String?
    @Published private(set) var errorPayload: APIErrorPayload?
    /// The prepared PDF, ready for the share sheet. Cleared when the request
    /// changes, so a share can never hand out the previous agreement's file.
    @Published var shareURL: URL?

    /// Set when the server refused because the caller has to say WHICH agreement
    /// they mean, or because the one they named is not theirs. The screen turns
    /// all three into a picker rather than a dead end.
    ///
    /// It stays up after a bad pick on purpose. Destroying it on the first
    /// choice strands a creditor who picked the wrong debtor — the participant
    /// list this screen offers comes off the record's own participants, which on
    /// a group debt can include somebody this agreement is not between — with a
    /// 403 and no way back short of closing the sheet.
    @Published private(set) var needsParticipantChoice = false

    /// The language the document on screen is actually written in, when that is
    /// not the language the app is currently in — otherwise nil.
    ///
    /// The prose block renders `acceptance_text` verbatim, which is right: it is
    /// the wording the signer read and the wording `content_hash` was taken
    /// over. What that leaves is a Russian document sitting inside an English
    /// screen with nothing saying which one is the agreement, so §0.0.21's
    /// instruction — "Read `display_locale`, not the locale you asked for, and
    /// show the mismatch if it matters" — is answered with one line naming the
    /// signed language.
    ///
    /// It matters most to a Cyrillic reader. There is no Cyrillic acceptance
    /// document: §0.0.21 says terms, privacy and acceptance documents come back
    /// in Latin Uzbek with `display_locale: "uz"` even when `uz-Cyrl` was asked
    /// for, and this is how that reader is told the script in front of them was
    /// not a choice the app made silently.
    ///
    /// `display_locale` first because it describes the document itself; the
    /// signature locales are the fallback for a server that predates the field,
    /// debtor before creditor because the debtor is the one who accepted a
    /// document rather than finalizing a record (`finalized_the_record` carries
    /// no locale at all).
    var signedLanguageNotice: String? {
        let raw = agreement?.document?.displayLocale
            ?? agreement?.signatures?.debtor?.locale
            ?? agreement?.signatures?.creditor?.locale
        guard let documentLanguage = Self.language(fromLocaleTag: raw) else { return nil }
        guard documentLanguage != LocalizationManager.storedLanguage else { return nil }
        return String(
            format: "agreement_document_locale_notice".localized,
            documentLanguage.displayName
        )
    }

    /// Resolves a wire locale tag onto an app language.
    ///
    /// Written out rather than taking `prefix(2)`, because collapsing the tag is
    /// exactly the bug §0.0.21 records on the server side: `substr(locale, 0, 2)`
    /// folded `uz-Cyrl` into `uz` "before anything could tell the two scripts
    /// apart", and a client that does the same can never report the one mismatch
    /// a Cyrillic reader needs. `uz_Cyrl`, `uz-cyrl` and `uz-Cyrl-UZ` all resolve
    /// to the same language there, so they do here.
    static func language(fromLocaleTag tag: String?) -> LocalizationManager.Language? {
        guard let normalized = tag?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "_", with: "-")
            .lowercased(),
            !normalized.isEmpty else {
            return nil
        }
        let base = String(normalized.prefix(2))
        if base == LocalizationManager.Language.uzbek.rawValue,
           normalized.contains("cyrl") {
            return .uzbekCyrillic
        }
        return LocalizationManager.Language(rawValue: base)
    }

    private(set) var request: AgreementRequest
    private let apiClient: APIClient

    init(request: AgreementRequest, apiClient: APIClient = .shared) {
        self.request = request
        self.apiClient = apiClient
    }

    /// Re-aims at one specific counterparty after a `participant_required`.
    func selectParticipant(_ userId: Int?) {
        request = AgreementRequest(
            sourceType: request.sourceType,
            sourceId: request.sourceId,
            participantUserId: userId
        )
        agreement = nil
        shareURL = nil
        needsParticipantChoice = false
    }

    func load() async {
        isLoading = true
        errorMessage = nil
        errorPayload = nil

        do {
            let response: AgreementResponse = try await apiClient.request(request.endpoint(format: .json))
            agreement = response.data
            needsParticipantChoice = false
            isLoading = false
        } catch {
            isLoading = false
            let payload = APIErrorPayload.from(error)
            errorPayload = payload
            // `participant_required` is not a failure to report as one — the
            // creditor simply has more than one debtor and has to choose. The
            // other two ARE failures, but they are failures OF a choice, so the
            // picker comes back with the refusal beside it instead of replacing
            // the screen with a dead end.
            let choiceCodes: Set<String> = [
                "agreement.participant_required",
                "agreement.not_a_party",
                "agreement.participant_not_found"
            ]
            let isChoiceRefusal = payload?.code.map(choiceCodes.contains) ?? false
            needsParticipantChoice = isChoiceRefusal
            errorMessage = payload?.code == "agreement.participant_required"
                ? nil
                : ErrorMessageResolver.visibleMessage(for: error)
        }
    }

    /// Downloads the self-contained HTML and prints it to a PDF on disk.
    ///
    /// The HTML is the artifact worth keeping — every style inline, nothing
    /// fetched from anywhere, so it still renders offline years from now — but a
    /// share sheet full of `.html` is not what somebody producing evidence
    /// wants. Rendering it here keeps the server's exact layout and hands out a
    /// PDF.
    ///
    /// `loadHTMLString(_:baseURL: nil)` on purpose: with no base URL a relative
    /// reference cannot resolve, so a page that unexpectedly did reference an
    /// external asset would render without it rather than reaching the network
    /// from inside a document that is supposed to be self-contained.
    func prepareShareFile() async {
        guard !isPreparingFile else { return }
        isPreparingFile = true
        errorMessage = nil
        // Dropped before the attempt, not only on success: the caller opens the
        // share sheet whenever this is non-nil, so a failed refresh that left
        // the previous file in place would hand out a stale agreement — one
        // printed before the counterparty signed — alongside an error banner
        // saying the refresh failed.
        shareURL = nil
        defer { isPreparingFile = false }

        do {
            let data = try await apiClient.requestData(request.endpoint(format: .html))
            guard let html = String(data: data, encoding: .utf8) else {
                errorMessage = "error_code_agreement_not_found".localized
                return
            }
            let pdf = try await AgreementPDFRenderer.render(html: html)
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(request.suggestedFileName)
            try pdf.write(to: url, options: .atomic)
            shareURL = url
        } catch {
            errorPayload = APIErrorPayload.from(error)
            errorMessage = ErrorMessageResolver.visibleMessage(for: error)
        }
    }
}

/// Renders a self-contained HTML page to a **paginated** PDF through an
/// offscreen `WKWebView`.
///
/// Offscreen but sized: a zero-frame web view lays out at zero width and prints
/// a blank page, so the frame is set to A4 at 72dpi before the load.
///
/// The pagination is the load-bearing part and the reason this does not use
/// `WKWebView.pdf(configuration:)`. That call takes a `rect`, and a rect is a
/// *crop*, not a page box: setting it to one A4 page captures the first 842
/// points and silently throws the rest away. An agreement that runs past one
/// page — which is most of them, since the page carries the terms, the
/// acceptance text, the legal note, BOTH signature blocks and the content hash —
/// would then be shared and filed with its signatures missing, and nothing on
/// the resulting file would say so. `UIPrintPageRenderer` over the web view's
/// own print formatter is the paginating path, and it is what the handoff means
/// by "print to PDF for the share sheet".
@MainActor
enum AgreementPDFRenderer {
    /// A4 at 72 points per inch — the paper this document will be printed on in
    /// the market it is for.
    static let pageSize = CGSize(width: 595, height: 842)
    /// A conventional half-inch margin. Without one the text runs to the paper's
    /// edge and a physical printer clips it.
    private static let margin: CGFloat = 36

    static func render(html: String) async throws -> Data {
        let configuration = WKWebViewConfiguration()
        // Nothing on this page runs, and nothing on it should: the document is
        // static evidence, and a print path is not a place to execute whatever
        // arrived over the wire.
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false

        let webView = WKWebView(
            frame: CGRect(origin: .zero, size: pageSize),
            configuration: configuration
        )
        let delegate = LoadDelegate()
        webView.navigationDelegate = delegate

        // `navigationDelegate` is a WEAK reference, so `delegate` must outlive
        // the suspension below — otherwise the optimizer may release it *during*
        // the load, nil the delegate out from under the web view, and leave the
        // continuation to never resume. The share button would then spin for
        // ever with no error to show. `withExtendedLifetime` cannot wrap an
        // async body, so the reference is held explicitly instead.
        defer { withExtendedLifetime(delegate) {} }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            delegate.continuation = continuation
            webView.loadHTMLString(html, baseURL: nil)
        }

        return paginatedPDF(from: webView)
    }

    /// Lays the loaded page out across as many A4 sheets as it needs.
    private static func paginatedPDF(from webView: WKWebView) -> Data {
        let renderer = UIPrintPageRenderer()
        renderer.addPrintFormatter(webView.viewPrintFormatter(), startingAtPageAt: 0)

        let paper = CGRect(origin: .zero, size: pageSize)
        let printable = paper.insetBy(dx: margin, dy: margin)
        renderer.setValue(paper, forKey: "paperRect")
        renderer.setValue(printable, forKey: "printableRect")

        let output = NSMutableData()
        UIGraphicsBeginPDFContextToData(output, paper, nil)
        renderer.prepare(forDrawingPages: NSRange(location: 0, length: renderer.numberOfPages))
        for page in 0..<renderer.numberOfPages {
            UIGraphicsBeginPDFPage()
            renderer.drawPage(at: page, in: UIGraphicsGetPDFContextBounds())
        }
        UIGraphicsEndPDFContext()
        return output as Data
    }

    /// Resumes exactly once. A `WKWebView` can report both a finish and a
    /// failure for one load, and resuming a continuation twice is a crash.
    private final class LoadDelegate: NSObject, WKNavigationDelegate {
        var continuation: CheckedContinuation<Void, Error>?

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            resume(with: .success(()))
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            resume(with: .failure(error))
        }

        func webView(
            _ webView: WKWebView,
            didFailProvisionalNavigation navigation: WKNavigation!,
            withError error: Error
        ) {
            resume(with: .failure(error))
        }

        private func resume(with result: Result<Void, Error>) {
            guard let continuation else { return }
            self.continuation = nil
            continuation.resume(with: result)
        }
    }
}
