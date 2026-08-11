import SwiftUI

/// The agreement laid out as a document somebody can hold up — a masthead, one
/// figure, the two parties, the terms as rows, and the checksum that ties them
/// together.
///
/// Same payload as the stacked blocks it replaced (`GET /agreements`,
/// §0.0.13); what changed is that it reads as a record rather than as a settings
/// screen. Somebody producing evidence of a debt shows this to a person, and a
/// list of label/value pairs makes the reader hunt for the amount, the parties
/// and the date — the three things they opened it for.
///
/// **Nothing here is a new claim.** Every value is a field the server sent, and
/// the one figure the agreement payload does not carry — how much has been paid
/// since — is supplied by the screen that opened the document and labelled as
/// record state, not as part of what was signed. See `AgreementDocumentFacts`.
struct AgreementDocumentCard: View {
    let presentation: AgreementDocumentPresentation

    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    var body: some View {
        VStack(spacing: AppSpacing.large) {
            masthead
            authenticity
            statusPill
            amount
            parties
            terms
            checksum
            footer
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, AppSpacing.xLarge)
        .padding(.vertical, AppSpacing.xxLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityIdentifier("agreement_document_card")
    }

    // MARK: - Masthead

    private var masthead: some View {
        HStack(spacing: AppSpacing.small) {
            // The wordmark animates itself on appear everywhere else in the app.
            // A document does not perform: it is the one surface a person may be
            // photographing or holding out to somebody, and a masthead that
            // assembles itself while they do reads as a page still loading.
            QarzQursLogo(size: 26, variant: .icon, animateWordmark: false)
            Text(verbatim: "Qarz-Qurs")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(AppColors.textPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "Qarz-Qurs"))
    }

    // MARK: - Authenticity

    /// The headline claim, and the one line on this card that must never be
    /// generous. A green-tick "this is genuine" over an unsigned or superseded
    /// record is the single way a document screen can actively mislead, so the
    /// three states are drawn from the payload and never defaulted — see
    /// `AgreementDocumentPresentation.Authenticity`.
    private var authenticity: some View {
        VStack(spacing: AppSpacing.small) {
            ZStack {
                Circle()
                    .fill(presentation.authenticity.badgeBackground)
                    .frame(width: AppIconSize.small, height: AppIconSize.small)
                Image(systemName: presentation.authenticity.systemImage)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(presentation.authenticity.tint)
            }
            .accessibilityHidden(true)

            Text(presentation.authenticity.headline)
                .font(.system(.title2, design: .rounded, weight: .bold))
                .foregroundStyle(presentation.authenticity.tint)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            // An unsigned or revoked document says WHY in full, rather than
            // leaving the reader to infer it from a changed icon.
            if let detail = presentation.authenticity.detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("agreement_authenticity")
    }

    @ViewBuilder
    private var statusPill: some View {
        if let statusTitle = presentation.statusTitle {
            AppStatusPill(statusTitle, tint: AppColors.textSecondary)
                .accessibilityIdentifier("agreement_record_status")
        }
    }

    // MARK: - Amount

    @ViewBuilder
    private var amount: some View {
        if let amountText = presentation.amountText {
            VStack(spacing: AppSpacing.xSmall) {
                Text(amountText)
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .foregroundStyle(AppColors.textPrimary)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                    .accessibilityIdentifier("agreement_amount")

                Text(presentation.amountCaption)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: - Parties

    /// Who owes whom, in the wording the printed copy uses
    /// (`AgreementHtmlRenderer::LABELS`) so the screen and the file a person
    /// keeps do not describe the same two people differently.
    private var parties: some View {
        HStack(alignment: .top, spacing: AppSpacing.small) {
            partyColumn(
                role: "agreement_owed_by".localized,
                name: presentation.debtorName
            )

            Image(systemName: "arrow.right")
                .font(.footnote.weight(.bold))
                .foregroundStyle(palette.textSecondary)
                .accessibilityHidden(true)

            partyColumn(
                role: "agreement_owed_to".localized,
                name: presentation.creditorName
            )
        }
        .padding(.vertical, AppSpacing.medium)
        .padding(.horizontal, AppSpacing.medium)
        .frame(maxWidth: .infinity)
        .background(AppColors.secondaryBackground, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("agreement_parties")
    }

    private func partyColumn(role: String, name: String) -> some View {
        VStack(spacing: AppSpacing.xSmall) {
            Text(role)
                .font(.caption2.weight(.bold))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(name)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Terms

    @ViewBuilder
    private var terms: some View {
        if !presentation.rows.isEmpty || !presentation.unkeyedLines.isEmpty {
            VStack(spacing: AppSpacing.medium) {
                ForEach(presentation.rows) { row in
                    AppAdaptiveMoneyRow(
                        verticalAlignment: .firstTextBaseline,
                        spacing: AppSpacing.small
                    ) {
                        Text(row.label)
                            .font(.subheadline)
                            .foregroundStyle(palette.textSecondary)
                    } trailing: { _ in
                        Text(row.value)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(row.isEmphasized ? AppColors.error : AppColors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                // A `summary` that arrived pre-composed carries no keys to lay
                // out as rows (see `ObligationAcceptanceDocument.summaryValues`).
                // The lines are still the signed document's own words, so they
                // are printed rather than dropped.
                ForEach(Array(presentation.unkeyedLines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityIdentifier("agreement_terms")
        }
    }

    // MARK: - Checksum

    /// The hash, in full.
    ///
    /// Grouped into eight-character blocks because its only use is being read
    /// aloud or compared character by character, and a 64-character run of hex
    /// defeats both. Deliberately NOT shortened to a fingerprint: this is the
    /// value that ties the terms to the signatures, and a document that prints
    /// half of it is asking to be checked against something it does not state.
    @ViewBuilder
    private var checksum: some View {
        if let groups = presentation.checksumGroups, !groups.isEmpty {
            VStack(spacing: AppSpacing.small) {
                Text("agreement_content_hash".localized)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
                    .textCase(.uppercase)

                // Four groups per line, wrapped by us rather than by the layout.
                // Left to wrap on width it broke 5 + 3, which reads as two
                // unequal halves of one value and makes comparing two printouts
                // character by character harder than it needs to be.
                Text(presentation.checksumRows.joined(separator: "\n"))
                    .font(.system(.caption2, design: .monospaced))
                    .foregroundStyle(palette.textSecondary)
                    .multilineTextAlignment(.center)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("agreement_content_hash")
            }
            .frame(maxWidth: .infinity)
            .padding(.top, AppSpacing.small)
        }
    }

    // MARK: - Footer

    /// The issuer line and the disclaimer, word for word from the printed copy
    /// (`AgreementHtmlRenderer::LABELS[*]['disclaimer']`).
    ///
    /// It is the load-bearing sentence on the whole card: everything above it
    /// looks like an instrument, and this is what stops a reader concluding that
    /// Qarz-Qurs guaranteed, escrowed or transferred the money. The identity
    /// line is the same `Qarz-Qurs · qarz-qurs.uz` the file carries — no company
    /// form is stated here, because none is stated there.
    private var footer: some View {
        VStack(spacing: AppSpacing.xSmall) {
            // Full width: the default inset is sized for a row that starts after
            // a leading glyph, and this rule closes a centred document.
            AppRowSeparator(leadingInset: 0)
                .padding(.bottom, AppSpacing.small)

            Text(verbatim: "Qarz-Qurs · qarz-qurs.uz")
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.textPrimary)

            Text("agreement_disclaimer".localized)
                .font(.caption2)
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityIdentifier("agreement_disclaimer")
    }
}

// MARK: - Presentation

/// What the document card prints, resolved once from the payload.
///
/// Separated from the view so the rules that matter — which authenticity state
/// is claimed, which values are masked, what happens when a field is missing —
/// are plain value logic rather than something buried in a `body`.
struct AgreementDocumentPresentation {
    /// What this copy may claim about itself.
    ///
    /// Three states, read from the payload, never defaulted to the flattering
    /// one. `revoked` outranks `signed`: a superseded copy of a genuinely signed
    /// agreement is still stale paper, and `AgreementVerification.revoked` is the
    /// only thing that says so.
    enum Authenticity {
        case signed
        case unsigned
        case revoked

        var systemImage: String {
            switch self {
            case .signed: return "checkmark.seal.fill"
            case .unsigned: return "exclamationmark.triangle.fill"
            case .revoked: return "xmark.seal.fill"
            }
        }

        /// Ink for the two ordinary states, colour only for the one that is
        /// genuinely wrong. The palette reserves hue for real trouble
        /// (`AppColors` — "Color is reserved for genuine validation errors"), and
        /// the icon rather than the hue is what distinguishes signed from
        /// unsigned, which is also what keeps the distinction legible to a
        /// colourblind reader and in a black-and-white printout.
        var tint: Color {
            switch self {
            case .signed, .unsigned: return AppColors.textPrimary
            case .revoked: return AppColors.error
            }
        }

        var badgeBackground: Color {
            switch self {
            case .signed: return AppColors.successSoft
            case .unsigned: return AppColors.warningSoft
            case .revoked: return AppColors.errorSoft
            }
        }

        var headline: String {
            switch self {
            case .signed: return "agreement_authentic".localized
            case .unsigned: return "agreement_not_signed_yet".localized
            case .revoked: return "agreement_verification_revoked_title".localized
            }
        }

        /// The full explanation, for the two states that need one. `signed`
        /// answers with the signatures block below the card, so it adds nothing
        /// here.
        var detail: String? {
            switch self {
            case .signed: return nil
            case .unsigned: return "agreement_unsigned_notice".localized
            case .revoked: return "agreement_verification_revoked".localized
            }
        }
    }

    struct Row: Identifiable {
        let id: String
        let label: String
        let value: String
        /// Only an overdue date earns emphasis, and only while the record is
        /// unsettled — see `overdueDueDate`.
        var isEmphasized: Bool = false
    }

    let authenticity: Authenticity
    let statusTitle: String?
    let amountText: String?
    /// What to call the figure. Nothing on an unsigned record was *agreed* — the
    /// creditor put terms to somebody who has not answered — and "Agreed amount"
    /// printed under a "Not signed yet" headline is the card contradicting
    /// itself on the two lines a reader looks at first.
    let amountCaption: String
    let debtorName: String
    let creditorName: String
    let rows: [Row]
    /// Signed prose that arrived without keys to lay out — printed as-is rather
    /// than dropped. Normally empty.
    let unkeyedLines: [String]
    let checksumGroups: [String]?

    /// The checksum groups gathered four to a line. A 64-character SHA-256 makes
    /// exactly two even rows of four eight-character blocks.
    var checksumRows: [String] {
        guard let checksumGroups else { return [] }
        return stride(from: 0, to: checksumGroups.count, by: 4).map {
            checksumGroups[$0..<min($0 + 4, checksumGroups.count)].joined(separator: " ")
        }
    }

    /// - Parameter facts: what the screen that opened this document knows about
    ///   payment. The agreement payload carries no paid-to-date figure, so this
    ///   is the only source for that row — and it is record state, not signed
    ///   text, which is why it is passed in rather than read off the document.
    init(agreement: Agreement, facts: AgreementDocumentFacts = .init()) {
        let document = agreement.document
        let values = document?.summaryValues ?? [:]

        // `revoked` first: a revoked copy of a signed agreement is still stale.
        if agreement.verification?.revoked == true {
            authenticity = .revoked
        } else if agreement.signed {
            authenticity = .signed
        } else {
            authenticity = .unsigned
        }

        // Localized off the machine value; `record_status_label` is the server's
        // English and is never printed (contract rule 2).
        statusTitle = agreement.statusTitle

        amountText = Self.amountText(for: document)
        amountCaption = agreement.signed
            ? "agreement_amount_caption".localized
            : "agreement_amount_caption_proposed".localized

        debtorName = Self.name(
            agreement.signatures?.debtor,
            summaryValue: values["debtor_name"],
            fallbackId: agreement.debtorId
        )
        creditorName = Self.name(
            agreement.signatures?.creditor,
            summaryValue: values["creditor_name"],
            fallbackId: agreement.creditorId
        )

        let settledAt = DateParser.parse(agreement.settledAt)
        let dueDate = DateParser.parse(document?.dueDate)
        // The agreed date the DEBTOR's signature carries is the moment this
        // became binding on them. `agreement.agreedAt` is when the creditor
        // finalized the terms, which on an unsigned record is the only date
        // there is — so it is the fallback rather than the first choice.
        let agreedAt = DateParser.parse(agreement.signatures?.debtor?.agreedAt)
            ?? DateParser.parse(agreement.agreedAt)

        var rows: [Row] = []

        // The subject and the period are the two authored strings, already
        // masked by the decoder against whoever typed them.
        if let subject = Self.presentable(values["title"]) {
            rows.append(Row(id: "title", label: "label_title".localized, value: subject))
        }
        if let note = Self.presentable(values["note"]) {
            rows.append(Row(id: "note", label: "label_note".localized, value: note))
        }
        if let period = Self.presentable(values["period"]) {
            rows.append(Row(id: "period", label: "label_period".localized, value: period))
        }
        if let dueDate {
            rows.append(
                Row(
                    id: "due_date",
                    label: "label_due_date".localized,
                    value: AppDateFormat.date(dueDate),
                    isEmphasized: Self.isOverdue(dueDate: dueDate, settledAt: settledAt)
                )
            )
        }
        if let agreedAt {
            // Same rule as the amount caption: on an unsigned record this date is
            // when the creditor finalized the terms and put them to the other
            // side, which is when they were PROPOSED, not when they were agreed.
            rows.append(
                Row(
                    id: "agreed_at",
                    label: agreement.signed
                        ? "agreement_agreed_at".localized
                        : "agreement_proposed_at".localized,
                    value: AppDateFormat.receipt(agreedAt)
                )
            )
        }
        if let settledAt {
            rows.append(
                Row(
                    id: "settled_at",
                    label: "agreement_settled_at".localized,
                    value: AppDateFormat.receipt(settledAt)
                )
            )
        }
        // Record state, not signed text — and only when the caller could resolve
        // it for THIS agreement's debtor. A blank row would read as "nothing has
        // been paid", which is a different claim from "this document does not
        // say".
        if let paidText = facts.paidText(forDebtorId: agreement.debtorId) {
            rows.append(Row(id: "paid", label: "label_paid".localized, value: paidText))
        }
        // Which record this is. The checksum identifies the document and the
        // verification code identifies the agreement, but neither is what the
        // two parties call it between themselves when they open the app.
        if let type = agreement.sourceType, let sourceId = agreement.sourceId {
            rows.append(
                Row(
                    id: "record",
                    label: "agreement_record".localized,
                    value: "\(type.title) #\(sourceId)"
                )
            )
        }
        self.rows = rows

        unkeyedLines = document?.summaryValues == nil ? (document?.summary ?? []) : []

        checksumGroups = Self.checksumGroups(agreement.contentHash)
    }

    // MARK: - Field resolution

    private static func amountText(for document: ObligationAcceptanceDocument?) -> String? {
        guard let document else { return nil }
        let code = MoneyCodec.normalizedCurrencyCode(document.currencyCode) ?? "UZS"
        // `exactCurrencyString`, not `currencyString`: this is the figure the
        // document attests to, and the plain formatter prints a zero-decimal
        // currency in whole units — right for a balance row, wrong for a sum
        // somebody signed. A UZS obligation really can carry tiyin, and a
        // document that rounds them away states an amount that is not the one
        // agreed. Whole amounts format identically, so nothing changes for the
        // overwhelming majority.
        if let minor = document.amountMinor {
            return MoneyCodec.exactCurrencyString(fromMinorUnits: minor, code: code)
        }
        // A payload that sent only the major-unit string still has a figure worth
        // printing; re-deriving minor units keeps the grouping and the "soʻm"
        // suffix identical to every other amount in the app.
        if let amount = document.amount,
           let minor = MoneyCodec.minorUnits(fromMajorString: amount) {
            return MoneyCodec.exactCurrencyString(fromMinorUnits: minor, code: code)
        }
        return nil
    }

    /// The party's legal name.
    ///
    /// The signature block is the first source because it is what the printed
    /// copy signs; the document summary is the same name by another route, and
    /// the numbered fallback is what every other screen shows for a person whose
    /// name did not come down. Deliberately not masked against the viewer's
    /// block set — an agreement that will not say who it is between is not
    /// evidence (`AgreementSignature.name`, contract rule 14).
    private static func name(
        _ signature: AgreementSignature?,
        summaryValue: String?,
        fallbackId: Int?
    ) -> String {
        if let trimmed = presentable(signature?.name) { return trimmed }
        if let trimmed = presentable(summaryValue) { return trimmed }
        if let fallbackId { return String(format: "user_number_fallback".localized, fallbackId) }
        return "—"
    }

    private static func presentable(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty else { return nil }
        return trimmed
    }

    /// Past its due date and not settled. `settledAt` is checked rather than the
    /// record status so a paid-off record never carries an alarm.
    private static func isOverdue(dueDate: Date, settledAt: Date?) -> Bool {
        guard settledAt == nil else { return false }
        return Calendar.current.startOfDay(for: dueDate) < Calendar.current.startOfDay(for: Date())
    }

    /// Eight-character blocks, in full. See `AgreementDocumentCard.checksum`.
    private static func checksumGroups(_ hash: String?) -> [String]? {
        guard let hash = presentable(hash) else { return nil }
        var groups: [String] = []
        var index = hash.startIndex
        while index < hash.endIndex {
            let end = hash.index(index, offsetBy: 8, limitedBy: hash.endIndex) ?? hash.endIndex
            groups.append(String(hash[index..<end]))
            index = end
        }
        return groups
    }
}

/// What the screen that opened the agreement knows about payment.
///
/// The agreement is the document that was signed; how much has been paid against
/// it since is ledger state that lives on the debt or expense the reader came
/// from. Keyed by debtor id rather than passed as one figure because a creditor
/// with several debtors picks which agreement they mean *after* this is built,
/// and because a record's obligations must never be summed across people.
struct AgreementDocumentFacts {
    let paidMinorUnitsByDebtorId: [Int: Int]
    let currencyCode: String

    init(paidMinorUnitsByDebtorId: [Int: Int] = [:], currencyCode: String = "UZS") {
        self.paidMinorUnitsByDebtorId = paidMinorUnitsByDebtorId
        self.currencyCode = currencyCode
    }

    func paidText(forDebtorId debtorId: Int?) -> String? {
        guard let debtorId, let minor = paidMinorUnitsByDebtorId[debtorId] else { return nil }
        // Exact for the same reason the attested amount is: a document that
        // rounds a part-payment away understates what the debtor has already
        // handed over.
        return MoneyCodec.exactCurrencyString(fromMinorUnits: minor, code: currencyCode)
    }

    /// The paid-to-date figure per debtor, read off the record's own obligation
    /// rows.
    ///
    /// Only the legs whose creditor is the record's creditor are counted. A
    /// REPAY_EXACT debt is two obligations under one `source_id` — the collect
    /// leg, and the reverse leg opened once it settles — and summing both
    /// reports a debt of twice its size, half paid
    /// (`DebtDetailProgressSnapshot.Stage`).
    /// - Parameter currencyCode: the record's own code; the obligations' code is
    ///   the fallback, matching how every other figure on the detail screens
    ///   resolves it.
    static func make(
        obligations: [ObligationSnapshot]?,
        creditorId: Int?,
        currencyCode: String?
    ) -> AgreementDocumentFacts {
        let resolvedCurrency = MoneyCodec.normalizedCurrencyCode(currencyCode)
            ?? obligations?.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) }.first
            ?? "UZS"

        guard let obligations, let creditorId else {
            return AgreementDocumentFacts(currencyCode: resolvedCurrency)
        }
        var paid: [Int: Int] = [:]
        for obligation in obligations where obligation.creditorId == creditorId {
            guard let debtorId = obligation.debtorId else { continue }
            paid[debtorId, default: 0] += obligation.amountPaid ?? 0
        }
        return AgreementDocumentFacts(
            paidMinorUnitsByDebtorId: paid,
            currencyCode: resolvedCurrency
        )
    }
}
