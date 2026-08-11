import XCTest
@testable import Qarz_Qurs

/// The agreement document card (§0.0.13), pinned where getting it wrong would
/// make the app assert something about a debt that is not true.
///
/// This is the one screen a person holds up as evidence, so the tests here are
/// mostly about what it must REFUSE to claim: authenticity it has not been told
/// about, an "agreed" figure nobody agreed to, and a paid total summed across
/// people or across both legs of a REPAY_EXACT debt.
final class AgreementDocumentTests: XCTestCase {

    // MARK: - The authenticity claim

    /// The green seal is earned by `signed`, never assumed.
    func testSignedAgreementClaimsAuthenticity() throws {
        let presentation = try Self.presentation(signed: true)
        XCTAssertEqual(presentation.authenticity, .signed)
        XCTAssertNil(presentation.authenticity.detail)
    }

    /// A record nobody has signed downloads too, and must say plainly that it is
    /// a proposal. A seal here would present one side's terms as a mutual
    /// agreement.
    func testUnsignedAgreementRefusesTheAuthenticityClaim() throws {
        let presentation = try Self.presentation(signed: false)
        XCTAssertEqual(presentation.authenticity, .unsigned)
        XCTAssertNotNil(presentation.authenticity.detail)
    }

    /// `revoked` outranks `signed`: a stale copy of a genuinely signed agreement
    /// is still stale paper, and it is the only signal that says so.
    func testRevokedOutranksSigned() throws {
        let presentation = try Self.presentation(signed: true, revoked: true)
        XCTAssertEqual(presentation.authenticity, .revoked)
        XCTAssertNotNil(presentation.authenticity.detail)
        // The glyph, not the hue, is what has to separate the three states: the
        // palette is monochrome by design and a colourblind reader — or a
        // black-and-white printout of this document — has only the symbol to go
        // on. (Asserting the `Color` itself proves nothing either way; two
        // dynamic colours built from the same token never compare equal.)
        XCTAssertEqual(presentation.authenticity.systemImage, "xmark.seal.fill")
        XCTAssertNotEqual(
            AgreementDocumentPresentation.Authenticity.revoked.systemImage,
            AgreementDocumentPresentation.Authenticity.signed.systemImage
        )
        XCTAssertNotEqual(
            AgreementDocumentPresentation.Authenticity.unsigned.systemImage,
            AgreementDocumentPresentation.Authenticity.signed.systemImage
        )
    }

    /// The figure and its date are captioned by whether anybody actually signed.
    /// "Agreed amount" under a "Not signed yet" headline is the card
    /// contradicting itself on the two lines a reader looks at first.
    func testUnsignedDocumentNeverCallsTheFigureAgreed() throws {
        let signed = try Self.presentation(signed: true)
        let unsigned = try Self.presentation(signed: false)

        XCTAssertEqual(signed.amountCaption, "agreement_amount_caption".localized)
        XCTAssertEqual(unsigned.amountCaption, "agreement_amount_caption_proposed".localized)
        XCTAssertNotEqual(signed.amountCaption, unsigned.amountCaption)

        XCTAssertEqual(signed.rows.first { $0.id == "agreed_at" }?.label, "agreement_agreed_at".localized)
        XCTAssertEqual(unsigned.rows.first { $0.id == "agreed_at" }?.label, "agreement_proposed_at".localized)
    }

    // MARK: - The figures

    /// The attested amount is exact. `currencyString` prints a zero-decimal
    /// currency in whole units, which is right for a balance row and wrong for a
    /// sum somebody signed — a UZS obligation really can carry tiyin.
    func testAttestedAmountKeepsItsRemainder() throws {
        let presentation = try Self.presentation(signed: true, amountMinor: 18_000_034)
        let amountText = try XCTUnwrap(presentation.amountText)
        XCTAssertEqual(
            amountText,
            MoneyCodec.exactCurrencyString(fromMinorUnits: 18_000_034, code: "UZS")
        )
        XCTAssertNotEqual(
            amountText,
            MoneyCodec.currencyString(fromMinorUnits: 18_000_034, code: "UZS")
        )
    }

    /// A whole amount is unchanged, so the document reads the same as every other
    /// figure in the app for the overwhelming majority of records.
    func testWholeAmountFormatsLikeTheRestOfTheApp() throws {
        let presentation = try Self.presentation(signed: true, amountMinor: 18_000_000)
        XCTAssertEqual(
            presentation.amountText,
            MoneyCodec.currencyString(fromMinorUnits: 18_000_000, code: "UZS")
        )
    }

    /// The paid row is absent — not zero — when the caller could not resolve it.
    /// A blank "0 soʻm" is a different claim from "this document does not say".
    func testPaidRowIsAbsentWhenTheCallerKnowsNothing() throws {
        let presentation = try Self.presentation(signed: true)
        XCTAssertNil(presentation.rows.first { $0.id == "paid" })
    }

    func testPaidRowUsesTheFigureForThisAgreementsDebtor() throws {
        let presentation = try Self.presentation(
            signed: true,
            facts: AgreementDocumentFacts(
                paidMinorUnitsByDebtorId: [502: 4_500_000, 999: 9_900_000],
                currencyCode: "UZS"
            )
        )
        let paid = try XCTUnwrap(presentation.rows.first { $0.id == "paid" })
        XCTAssertEqual(paid.value, MoneyCodec.exactCurrencyString(fromMinorUnits: 4_500_000, code: "UZS"))
    }

    // MARK: - Paid-to-date, read off the record

    /// A REPAY_EXACT debt is two obligations under one `source_id`: the collect
    /// leg, and the reverse leg opened once it settles. Counting both reports a
    /// debt of twice its size, half paid — so only the legs whose creditor is the
    /// record's creditor are summed.
    func testReverseLegIsNeverCountedTowardsThePaidTotal() throws {
        let obligations = try Self.obligations([
            (creditorId: 501, debtorId: 502, amountPaid: "45000.00"),
            (creditorId: 502, debtorId: 501, amountPaid: "180000.00"),
        ])
        let facts = AgreementDocumentFacts.make(
            obligations: obligations,
            creditorId: 501,
            currencyCode: "UZS"
        )
        XCTAssertEqual(facts.paidMinorUnitsByDebtorId, [502: 4_500_000])
        XCTAssertNil(facts.paidText(forDebtorId: 501))
    }

    /// A group debt's obligations must never be summed across people: the
    /// agreement is between exactly two.
    func testEachDebtorKeepsTheirOwnTotal() throws {
        let obligations = try Self.obligations([
            (creditorId: 501, debtorId: 502, amountPaid: "45000.00"),
            (creditorId: 501, debtorId: 503, amountPaid: "12000.00"),
        ])
        let facts = AgreementDocumentFacts.make(
            obligations: obligations,
            creditorId: 501,
            currencyCode: "UZS"
        )
        XCTAssertEqual(facts.paidMinorUnitsByDebtorId, [502: 4_500_000, 503: 1_200_000])
    }

    /// The record's own code leads; the obligations' code is the fallback, the
    /// same order every detail screen resolves it in.
    func testCurrencyFallsBackToTheObligations() throws {
        let obligations = try Self.obligations([
            (creditorId: 501, debtorId: 502, amountPaid: "45000.00"),
        ], currencyCode: "USD")
        let facts = AgreementDocumentFacts.make(
            obligations: obligations,
            creditorId: 501,
            currencyCode: nil
        )
        XCTAssertEqual(facts.currencyCode, "USD")
    }

    // MARK: - The checksum

    /// Printed in full. This is the value that ties the terms to the signatures,
    /// and a document showing half of it invites being checked against something
    /// it does not state.
    func testChecksumIsGroupedButNeverTruncated() throws {
        let presentation = try Self.presentation(signed: true)
        let groups = try XCTUnwrap(presentation.checksumGroups)
        XCTAssertEqual(groups.joined(), Self.hash)
        XCTAssertEqual(groups.count, 8)
        XCTAssertEqual(presentation.checksumRows.count, 2)
        XCTAssertEqual(
            presentation.checksumRows.joined(separator: " ").replacingOccurrences(of: " ", with: ""),
            Self.hash
        )
    }

    // MARK: - The parties

    /// The two legal names are always stated. An agreement that will not say who
    /// it is between is not evidence (contract rule 14).
    func testBothPartiesAreNamed() throws {
        let presentation = try Self.presentation(signed: true)
        XCTAssertEqual(presentation.debtorName, "Valijon Toshmatov")
        XCTAssertEqual(presentation.creditorName, "Alisher Karimov")
    }

    /// A payload with no signature names still names the parties, because the
    /// document summary carries them too.
    func testPartiesFallBackToTheDocumentSummary() throws {
        let presentation = try Self.presentation(signed: false, includeSignatureNames: false)
        XCTAssertEqual(presentation.debtorName, "Valijon Toshmatov")
        XCTAssertEqual(presentation.creditorName, "Alisher Karimov")
    }

    // MARK: - The decoded summary projection

    /// The keyed values and the composed lines come out of ONE masking pass, so
    /// the row a reader would quote and the line beside it can never disagree.
    func testSummaryValuesMatchTheComposedLines() throws {
        let agreement = try Self.agreement(signed: true)
        let document = try XCTUnwrap(agreement.document)
        let values = try XCTUnwrap(document.summaryValues)
        let lines = try XCTUnwrap(document.summary)

        XCTAssertEqual(values["title"], "Kechki ovqat")
        XCTAssertEqual(values["period"], "Avgust 2026")
        XCTAssertTrue(lines.contains("\("label_title".localized): Kechki ovqat"))
        XCTAssertTrue(lines.contains("\("label_period".localized): Avgust 2026"))
    }

    /// A `summary` that arrived pre-composed carries no keys to project. The
    /// lines are still the signed document's own words, so the card prints them
    /// rather than dropping them.
    func testPreComposedSummaryFallsBackToLines() throws {
        let agreement = try Self.agreement(signed: true, preComposedSummary: true)
        let document = try XCTUnwrap(agreement.document)
        XCTAssertNil(document.summaryValues)

        let presentation = AgreementDocumentPresentation(agreement: agreement)
        XCTAssertFalse(presentation.unkeyedLines.isEmpty)
        XCTAssertNil(presentation.rows.first { $0.id == "title" })
    }

    // MARK: - Fixtures

    private static let hash = "164a625537e3fbd5aee8b6b3492d987d0c1f7a3b58e94d26bb07fe5c93a1d840"

    private static func presentation(
        signed: Bool,
        revoked: Bool = false,
        amountMinor: Int = 18_000_000,
        includeSignatureNames: Bool = true,
        facts: AgreementDocumentFacts = .init()
    ) throws -> AgreementDocumentPresentation {
        AgreementDocumentPresentation(
            agreement: try agreement(
                signed: signed,
                revoked: revoked,
                amountMinor: amountMinor,
                includeSignatureNames: includeSignatureNames
            ),
            facts: facts
        )
    }

    private static func agreement(
        signed: Bool,
        revoked: Bool = false,
        amountMinor: Int = 18_000_000,
        includeSignatureNames: Bool = true,
        preComposedSummary: Bool = false
    ) throws -> Agreement {
        let summary = preComposedSummary
            ? "[\"Sarlavha: Kechki ovqat\", \"Davr: Avgust 2026\"]"
            : """
            {
              "title": "Kechki ovqat",
              "period": "Avgust 2026",
              "creditor_name": "Alisher Karimov",
              "debtor_name": "Valijon Toshmatov"
            }
            """
        let creditorName = includeSignatureNames ? "\"Alisher Karimov\"" : "null"
        let debtorName = includeSignatureNames ? "\"Valijon Toshmatov\"" : "null"
        let debtorAgreedAt = signed ? "\"2026-08-10T10:02:00+05:00\"" : "null"
        let debtorMethod = signed ? "\"accepted_the_document\"" : "null"

        let json = """
        {"data": {
          "source_type": 1,
          "source_type_label": "Debt",
          "source_id": 4821,
          "verification": {"code": "K7M39XQ2B4TF", "url": null, "revoked": \(revoked)},
          "creditor_id": 501,
          "debtor_id": 502,
          "signed": \(signed),
          "record_status": 2,
          "record_status_label": "Active",
          "agreed_at": "2026-08-10T09:14:00+05:00",
          "settled_at": null,
          "content_hash": "\(hash)",
          "document": {
            "document_type": "obligation_acceptance",
            "version": "2026-05-02",
            "title": "Qarz majburiyatini qabul qilish",
            "source_type": 1,
            "source_id": 4821,
            "scope_type": 1,
            "scope_id": 77,
            "participant_user_id": 502,
            "creditor_id": 501,
            "debtor_id": 502,
            "amount": "180000.00",
            "amount_minor": \(amountMinor),
            "currency_code": "UZS",
            "due_date": "2026-09-01",
            "display_locale": "uz",
            "summary": \(summary),
            "acceptance_text": "Men ushbu majburiyatni qabul qilaman.",
            "debt": {"creator_id": 501, "recipient_id": 501, "mode": 1, "split_type": 1},
            "content_hash": "\(hash)"
          },
          "signatures": {
            "creditor": {
              "user_id": 501, "name": \(creditorName),
              "agreed_at": "2026-08-10T09:14:00+05:00",
              "method": "finalized_the_record"
            },
            "debtor": {
              "user_id": 502, "name": \(debtorName),
              "agreed_at": \(debtorAgreedAt), "method": \(debtorMethod)
            }
          }
        }}
        """
        return try JSONDecoder().decode(AgreementResponse.self, from: Data(json.utf8)).data
    }

    private static func obligations(
        _ rows: [(creditorId: Int, debtorId: Int, amountPaid: String)],
        currencyCode: String = "UZS"
    ) throws -> [ObligationSnapshot] {
        let items = rows.enumerated().map { index, row in
            """
            {
              "id": \(index + 1),
              "creditor_id": \(row.creditorId),
              "debtor_id": \(row.debtorId),
              "currency_code": "\(currencyCode)",
              "amount": "180000.00",
              "amount_paid": "\(row.amountPaid)",
              "remaining_amount": "0.00",
              "status": 1
            }
            """
        }
        let json = "[\(items.joined(separator: ","))]"
        return try JSONDecoder().decode([ObligationSnapshot].self, from: Data(json.utf8))
    }
}
