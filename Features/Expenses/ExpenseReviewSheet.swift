import SwiftUI

/// The terms an expense is created under, shown before it exists (handoff
/// §0.0.2b).
///
/// Everything in the prose blocks below comes off the wire and is rendered
/// verbatim. The server collapsed the document onto one language and hashed that
/// text, and `content_hash` — the value this sheet hands back — identifies those
/// exact bytes. So there is no `.localized` on `title`, `acceptance_text`,
/// `checkbox_label` or `legal_note`, and that is the point: rewording, reordering
/// or translating any of it would mean showing one document and signing another.
///
/// The split table is the reason this screen earns its round trip. Create
/// appends `paid_by_user_id` to the participants when it was not listed, so
/// "300 000 with two friends" is 100 000 each and not 150 000 — and until this
/// endpoint existed that only became visible after the record was already in the
/// timeline.
struct ExpenseReviewSheet: View {
    let document: ExpenseReviewAcceptanceDocument
    /// The server's own reading of the numbers, used for the split table and the
    /// authored summary when the document does not carry them.
    let terms: ExpenseReviewTerms?
    let reviewExpiresAt: Date?
    let confirmTitle: String
    let isSubmitting: Bool
    /// Receives the document's `content_hash` — never a hash this app computed,
    /// and never one cached from an earlier review.
    let onConfirm: (String) -> Void
    let onCancel: () -> Void

    @State private var hasAccepted = false
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: AppSpacing.large) {
                    header
                    totalsBlock
                    splitTable
                    bundleNotice
                    memoBlock
                    acceptanceBlock
                }
                .padding(AppSpacing.cardInset)
            }
            .appBoundedScroll()
            .background(AppColors.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { onCancel() }
                        .disabled(isSubmitting)
                }
            }
            .safeAreaInset(edge: .bottom) {
                confirmBar
            }
        }
        .appSheetChrome(detents: [.large])
    }

    // MARK: - Sections

    @ViewBuilder
    private var header: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            // The DOCUMENT title ("Xarajatni tasdiqlash"), not the expense title
            // the user typed — that one is `summary.title` and appears in the
            // memo block below. The two sit on the same screen, which is exactly
            // why they are not rendered by the same code path.
            if let title = document.title, !title.isEmpty {
                Text(title)
                    .font(.system(.title3, design: .rounded, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let reviewExpiresAt {
                ReviewTokenCountdown(
                    expiresAt: reviewExpiresAt,
                    accessibilityID: "expense_review_countdown"
                )
            }
        }
    }

    private var currencyCode: String {
        document.currencyCode ?? terms?.currencyCode ?? "UZS"
    }

    private var plannedAmountMinor: Int {
        document.plannedAmountMinor > 0
            ? document.plannedAmountMinor
            : (terms?.plannedAmountMinor ?? 0)
    }

    @ViewBuilder
    private var totalsBlock: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            row(
                "label_amount".localized,
                MoneyCodec.currencyString(fromMinorUnits: plannedAmountMinor, code: currencyCode)
            )

            if let payerName = payerDisplayName {
                row("expense_paid_by".localized, payerName)
            }

            if let splitType = document.splitType ?? terms?.splitType {
                row("split_type".localized, splitType.title)
            }

            if let dueDate = document.dueDate ?? terms?.dueDate,
               let parsed = DateParser.parse(dueDate) {
                row("label_due_date".localized, AppDateFormat.receipt(parsed))
            }
        }
        .padding(AppSpacing.cardInset)
        .background(
            AppColors.secondaryBackground,
            in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
        )
    }

    private var participantRows: [ExpenseReviewParticipant] {
        document.participantRows(fallback: terms?.participants ?? [])
    }

    /// Who fronted the money, by name.
    ///
    /// Read off the participant rows rather than `summary.payer_name`: the rows
    /// carry a `user_id`, so a name withheld by the viewer's own block set is
    /// already withheld here, whereas `summary.payer_name` is a bare string with
    /// nobody attached to it.
    private var payerDisplayName: String? {
        guard let payer = participantRows.first(where: \.isPayer) else {
            return document.summary?.payerName
        }
        return payer.displayName(fallbackFormat: "user_number_fallback".localized)
    }

    /// The split, exactly as the server computed it.
    ///
    /// Shown even for a two-person equal split: the whole reason this sheet is
    /// worth a round trip is that the payer's own share is in here, and a table
    /// that hid itself when the arithmetic looked obvious would hide it in the
    /// commonest case.
    @ViewBuilder
    private var splitTable: some View {
        if !participantRows.isEmpty {
            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text("expense_review_split_heading".localized)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)

                ForEach(participantRows) { participant in
                    AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline, spacing: AppSpacing.small) {
                        HStack(spacing: AppSpacing.xSmall) {
                            Text(participant.displayName(fallbackFormat: "user_number_fallback".localized))
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            if participant.isPayer {
                                Text("expense_review_payer_badge".localized)
                                    .font(.caption2.weight(.bold))
                                    .padding(.horizontal, AppSpacing.xSmall)
                                    .padding(.vertical, 2)
                                    .background(
                                        AppColors.primary.opacity(0.15),
                                        in: Capsule()
                                    )
                                    .foregroundStyle(AppColors.primary)
                            }
                        }
                    } trailing: { _ in
                        Text(
                            MoneyCodec.currencyString(
                                fromMinorUnits: participant.shareAmountMinor,
                                code: currencyCode
                            )
                        )
                        .font(.subheadline.weight(.semibold))
                        .monospacedDigit()
                    }
                }
            }
            .padding(AppSpacing.cardInset)
            .background(
                AppColors.secondaryBackground,
                in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
            )
            .accessibilityIdentifier("expense_review_split")
        }
    }

    /// `bundle_id` is signed along with the rest, because a bundled expense
    /// settles through the bundle's netted obligations instead of its own — and
    /// the server prose does not mention bundling at all, so this line is the
    /// client's to write.
    @ViewBuilder
    private var bundleNotice: some View {
        if document.bundleId != nil {
            Label("expense_review_bundled_note".localized, systemImage: "tray.full.fill")
                .font(.footnote)
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("expense_review_bundle_note")
        }
    }

    /// The creator's own free text, labelled as the context it is rather than
    /// mixed in beside the amounts.
    ///
    /// Rendered from `normalized_terms` where it exists and from the document's
    /// `summary` only as a fallback — §13.8.1's standing rule is that the
    /// document blob is something you hash and return, not a display source.
    /// Here both are the viewer's own words (only a creator can mint a review
    /// token, and the server refuses a self-block), so nothing is withheld
    /// either way; the preference costs nothing and keeps one rule.
    @ViewBuilder
    private var memoBlock: some View {
        let title = terms?.title ?? document.summary?.title
        let note = terms?.note ?? document.summary?.note
        let period = terms?.period ?? document.summary?.period

        if [title, note, period].contains(where: { $0?.isEmpty == false }) {
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                if let title, !title.isEmpty {
                    Text(title)
                        .font(.subheadline.weight(.semibold))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let period, !period.isEmpty {
                    Text(period)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let note, !note.isEmpty {
                    Text(note)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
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
            .disabled(isSubmitting)
            .accessibilityIdentifier("expense_review_checkbox")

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
            HStack(spacing: AppSpacing.small) {
                if isSubmitting {
                    ProgressView()
                }
                Text(isSubmitting ? "status_creating".localized : confirmTitle)
                    .font(.headline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .buttonStyle(.appPrimary(isLoading: isSubmitting))
        .disabled(!hasAccepted || isSubmitting)
        .accessibilityIdentifier("expense_review_confirm")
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
}

/// A minted review held across the terms sheet, and across a failed create.
///
/// It survives a failure on purpose: the token is good until it is redeemed or
/// expires, and re-minting after, say, a dropped connection would put a second
/// unredeemed review behind the same 20/minute throttle for no gain. Only the
/// refusals that mean the token is *dead* discard it — see
/// `ExpenseReviewRecovery`.
struct PendingExpenseReview: Equatable {
    let token: String
    let expiresAt: Date?
    let document: ExpenseReviewAcceptanceDocument
    let terms: ExpenseReviewTerms?

    init?(response: ExpenseReviewResponse) {
        // No document means nothing signable, and posting a hash of app-rendered
        // copy is the one thing this flow must never do.
        guard let document = response.data.acceptanceDocument else { return nil }
        self.token = response.data.reviewToken
        self.expiresAt = response.expiresAt
        self.document = document
        self.terms = response.data.normalizedTerms
    }

    /// A nil `review_expires_at` reads as still-live rather than dead: the server
    /// is the authority on the TTL and answers `expense.review_expired` if it
    /// disagrees, whereas guessing "expired" here would strand the user on a
    /// token that is perfectly good.
    func isExpired(now: Date = Date()) -> Bool {
        guard let expiresAt else { return false }
        return expiresAt <= now
    }

    /// What the create call quotes back.
    ///
    /// - Parameter acceptedDocumentHash: the hash off the document the sheet
    ///   rendered. Always this review's own `content_hash` today, and taken as
    ///   an argument anyway: sending a hash from anywhere other than the
    ///   response that was displayed is the one mistake this whole mechanism
    ///   exists to prevent.
    func commitment(acceptedDocumentHash: String) -> ExpenseReviewCommitment {
        ExpenseReviewCommitment(
            reviewToken: token,
            acceptedDocumentHash: acceptedDocumentHash,
            // The document's own language, not the app's current one: the two
            // differ if the user switched languages after reading, and the
            // evidence row must name the words that were actually read.
            locale: document.displayLocale
        )
    }
}
