import Foundation

// MARK: - The downloadable agreement (handoff §0.0.13)

/// A file either side can keep of what the two of them agreed over one debt or
/// one expense share: the terms, both signatures, and the content hash that ties
/// them together.
///
/// **It is the document that was signed, not a fresh one.** Where a signature
/// exists the text comes back from the acceptance snapshot verbatim — rebuilding
/// the prose would produce a document that stopped matching its own hash the
/// moment anything about the record or the wording changed.
struct AgreementResponse: Decodable {
    let data: Agreement
}

struct Agreement: Decodable, Hashable {
    let sourceType: ObligationSourceType?
    let sourceTypeLabel: String?
    let sourceId: Int?
    let verification: AgreementVerification?
    let creditorId: Int?
    let debtorId: Int?
    /// False on a record nobody has signed yet. Those are downloadable too, and
    /// say so — but they must never be presented as an agreement.
    let signed: Bool
    let recordStatus: Int?
    let recordStatusLabel: String?
    let agreedAt: String?
    let settledAt: String?
    let contentHash: String?
    /// The signed acceptance document, decoded leniently: an unknown document
    /// shape must cost the terms block, never the signatures and the hash, which
    /// are the part somebody producing evidence actually needs.
    let document: ObligationAcceptanceDocument?
    let signatures: AgreementSignatures?

    enum CodingKeys: String, CodingKey {
        case verification, signed, document, signatures
        case sourceType = "source_type"
        case sourceTypeLabel = "source_type_label"
        case sourceId = "source_id"
        case creditorId = "creditor_id"
        case debtorId = "debtor_id"
        case recordStatus = "record_status"
        case recordStatusLabel = "record_status_label"
        case agreedAt = "agreed_at"
        case settledAt = "settled_at"
        case contentHash = "content_hash"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sourceType = try? container.decodeIfPresent(ObligationSourceType.self, forKey: .sourceType)
        // Server diction, never shown: `source_type_label` is English ("Debt"),
        // and contract rule 2 is that copy comes off the machine value. Decoded
        // so a diagnostic can quote it.
        sourceTypeLabel = try container.decodeIfPresent(String.self, forKey: .sourceTypeLabel)
        sourceId = try container.decodeIfPresent(Int.self, forKey: .sourceId)
        verification = try container.decodeIfPresent(AgreementVerification.self, forKey: .verification)
        creditorId = try container.decodeIfPresent(Int.self, forKey: .creditorId)
        debtorId = try container.decodeIfPresent(Int.self, forKey: .debtorId)
        signed = try container.decodeIfPresent(Bool.self, forKey: .signed) ?? false
        recordStatus = try container.decodeFlexibleIntIfPresent(forKey: .recordStatus)
        recordStatusLabel = try container.decodeIfPresent(String.self, forKey: .recordStatusLabel)
        agreedAt = try container.decodeIfPresent(String.self, forKey: .agreedAt)
        settledAt = try container.decodeIfPresent(String.self, forKey: .settledAt)
        contentHash = try container.decodeIfPresent(String.self, forKey: .contentHash)
        document = try? container.decodeIfPresent(ObligationAcceptanceDocument.self, forKey: .document)
        signatures = try container.decodeIfPresent(AgreementSignatures.self, forKey: .signatures)
    }

    /// What to call this record's state, in the vocabulary of the record's own
    /// kind.
    ///
    /// `shared.record_status` is one enum for both since §0.0.11, but the two
    /// halves of this app still name its values differently — `2` is
    /// `ExpenseStatus.finalized` ("Finalized") and `DebtStatus.active`
    /// ("Active"). The contract calls `2` **ACTIVE**, so reading a debt through
    /// the expense enum told the holder of a live, unpaid debt that it was
    /// "Finalized" — on the one screen whose entire job is stating what was
    /// agreed and where it stands.
    ///
    /// Nil for an unknown status or an unknown source type: no row beats a
    /// guessed state (§19.1).
    var statusTitle: String? {
        guard let recordStatus else { return nil }
        switch sourceType {
        case .debt:
            return DebtStatus(rawValue: recordStatus)?.title
        case .expense, .expenseBundle:
            return ExpenseStatus(rawValue: recordStatus)?.title
        default:
            return nil
        }
    }
}

/// The public handle for this agreement: a stable, opaque code and the URL it
/// resolves to.
///
/// It rides on the agreement response rather than a separate endpoint because
/// the app already fetches this to render or print the document, and the QR
/// belongs on the same paper.
struct AgreementVerification: Decodable, Hashable {
    let code: String?
    let url: String?
    /// True when the record was deleted or disputed after a copy was printed —
    /// the paper is stale, and nothing scannable may be produced from it.
    let revoked: Bool

    enum CodingKeys: String, CodingKey {
        case code, url, revoked
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        code = try container.decodeIfPresent(String.self, forKey: .code)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        revoked = try container.decodeIfPresent(Bool.self, forKey: .revoked) ?? false
    }

    /// Whether this app may show the code at all.
    ///
    /// `revoked` means the copy is stale — the record was deleted or disputed
    /// after the paper was printed — so nothing verifiable comes from it and no
    /// QR may be drawn for it.
    ///
    /// The second refusal that used to live here is gone: `/v/{code}` was not
    /// live, and a code resolving to a 404 is worse evidence than no code at
    /// all, so this type exposed no QR and the screen printed the code as text.
    /// §0.0.21 shipped the route, and probing it on 2026-08-13 confirms it —
    /// an unknown token returns a branded `noindex` page ("Bunday hujjat
    /// topilmadi"), plainly distinct from the framework's generic 404. A
    /// scannable QR is therefore shippable, and the code stays printed beside it
    /// because its alphabet omits I, L, O, U, 0 and 1 precisely so it survives
    /// being read aloud when a camera will not focus.
    var isPresentable: Bool {
        guard !revoked else { return false }
        guard let code, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        return true
    }
}

struct AgreementSignatures: Decodable, Hashable {
    let creditor: AgreementSignature?
    let debtor: AgreementSignature?
}

/// One party's signature on the agreement.
struct AgreementSignature: Decodable, Hashable {
    /// How this party consented. **Read it; do not assume it.**
    enum Method: String, Decodable {
        /// The creditor consented by finalizing — the moment the terms stopped
        /// being editable and were put to the other side. There is no document
        /// they signed, so `documentVersion`, `documentHash` and `locale` are all
        /// nil.
        case finalizedTheRecord = "finalized_the_record"
        /// An expense created through the pre-create review (§0.0.2b): the
        /// creditor signed a hashed document, in a language on record, *before*
        /// the expense existed. All three extra fields are populated and
        /// `agreedAt` is when they signed, not when the record was finalized.
        /// This is a real signature and must be rendered as one.
        case signedTheTerms = "signed_the_terms"
        /// The debtor accepted the document put to them.
        case acceptedTheDocument = "accepted_the_document"
    }

    let userId: Int?
    let name: String?
    let agreedAt: String?
    let method: Method?
    /// The raw wire value, kept for a method this build does not know: a future
    /// value must cost the caption, not the signature block.
    let rawMethod: String?
    let documentVersion: String?
    let documentHash: String?
    let locale: String?

    enum CodingKeys: String, CodingKey {
        case name, method, locale
        case userId = "user_id"
        case agreedAt = "agreed_at"
        case documentVersion = "document_version"
        case documentHash = "document_hash"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        userId = try container.decodeIfPresent(Int.self, forKey: .userId)
        // The legal names of the two parties to an agreement. Deliberately NOT
        // masked against the viewer's block set: this screen exists so somebody
        // can produce evidence of a debt, and an agreement that will not say who
        // it is between is not evidence. A block hides words, never money —
        // and never the counterparty to an obligation the viewer still owes or
        // is owed (handoff §13.8, contract rule 14).
        name = try container.decodeIfPresent(String.self, forKey: .name)
        agreedAt = try container.decodeIfPresent(String.self, forKey: .agreedAt)
        rawMethod = try container.decodeIfPresent(String.self, forKey: .method)
        method = rawMethod.flatMap(Method.init(rawValue:))
        documentVersion = try container.decodeIfPresent(String.self, forKey: .documentVersion)
        documentHash = try container.decodeIfPresent(String.self, forKey: .documentHash)
        locale = try container.decodeIfPresent(String.self, forKey: .locale)
    }

    /// Whether this party signed a hashed document rather than consenting by
    /// finalizing. Drives which caption the signature block gets.
    var signedADocument: Bool {
        switch method {
        case .signedTheTerms, .acceptedTheDocument:
            return true
        case .finalizedTheRecord:
            return false
        case .none:
            // An unknown method with a hash on it is still a document signature;
            // an unknown method with nothing on it claims nothing.
            return documentHash?.isEmpty == false
        }
    }
}

/// Which agreement is being asked for.
///
/// A debtor gets their own copy by naming only the record. A creditor with more
/// than one debtor must say which agreement they mean, or the call is
/// `422 agreement.participant_required` — so the screen asks rather than guesses.
struct AgreementRequest: Hashable {
    let sourceType: ObligationSourceType
    let sourceId: Int
    let participantUserId: Int?

    init(sourceType: ObligationSourceType, sourceId: Int, participantUserId: Int? = nil) {
        self.sourceType = sourceType
        self.sourceId = sourceId
        self.participantUserId = participantUserId
    }

    func endpoint(format: AgreementFormat) -> APIEndpoints.Path {
        .agreement(
            sourceType: sourceType,
            sourceId: sourceId,
            participantUserId: participantUserId,
            format: format
        )
    }

    /// A filename a share sheet can present. ASCII and id-based on purpose: the
    /// record's title is user-authored text and has no business in a filename
    /// that travels to Files, Mail and every share extension on the device.
    var suggestedFileName: String {
        let kind = sourceType == .debt ? "debt" : "expense"
        if let participantUserId {
            return "qarz-qurs-agreement-\(kind)-\(sourceId)-\(participantUserId).pdf"
        }
        return "qarz-qurs-agreement-\(kind)-\(sourceId).pdf"
    }
}
