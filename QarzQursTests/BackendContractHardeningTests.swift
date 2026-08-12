import XCTest
@testable import Qarz_Qurs

final class BackendContractHardeningTests: XCTestCase {
    func testPreviouslyMissingBackendCodesResolveLocalizedCopy() {
        let mappings: [(code: String, key: String)] = [
            ("auth.otp_delivery_failed", "error_code_otp_delivery_failed"),
            ("auth.otp_delivery_unconfigured", "error_code_otp_delivery_failed"),
            ("debt.participant_decision_invalid", "error_code_decision_invalid"),
            ("debt.split_type_invalid", "error_code_split_type_invalid"),
            ("expense.invalid_scope_type", "error_code_scope_invalid"),
            ("expense.participant_decision_invalid", "error_code_decision_invalid"),
            ("expense.participants_invalid_format", "error_code_participants_invalid"),
            ("forbidden", "error_status_forbidden"),
            ("group.owner_required", "error_code_group_owner_required"),
            ("http_error", "error_code_request_failed"),
            ("legal.active_terms_required", "error_code_legal_unavailable"),
            ("legal.context_invalid", "error_code_legal_unavailable"),
            ("legal.current_version_required", "error_code_legal_unavailable"),
            ("legal.document_config_invalid", "error_code_legal_unavailable"),
            ("legal.document_hash_failed", "error_code_legal_unavailable"),
            ("legal.document_version_content_changed", "error_code_legal_unavailable"),
            ("obligation_consolidation.decision_invalid", "error_code_decision_invalid"),
            ("owns_active_group", "error_code_delete_owned_groups"),
            ("pair.expense.custom_participants_invalid", "error_code_participants_invalid"),
            ("server_error", "error_status_server"),
            ("unauthenticated", "session_expired"),
            ("validation_error", "error_status_invalid")
        ]

        XCTAssertEqual(mappings.count, 22)
        for mapping in mappings {
            XCTAssertEqual(
                ErrorMessageResolver.readableMessage(forServerCode: mapping.code),
                mapping.key.localized,
                mapping.code
            )
        }
    }

    func testNewBackendErrorCopyExistsInEveryLanguage() throws {
        let keys = [
            "error_code_request_failed",
            "error_code_otp_delivery_failed",
            "error_code_legal_unavailable",
            "error_code_group_owner_required",
            "error_code_delete_owned_groups",
            "error_code_decision_invalid",
            "error_code_split_type_invalid",
            "error_code_scope_invalid"
        ]
        let bundle = Bundle(for: QarzQursAppDelegate.self)
        let suiteName = "BackendContractHardeningTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for key in keys {
            var localizedCopy: [LocalizationManager.Language: String] = [:]
            for language in LocalizationManager.Language.allCases {
                let manager = LocalizationManager(defaults: defaults, bundle: bundle)
                manager.language = language
                let value = manager.localized(key)
                XCTAssertNotEqual(value, key, "\(key) is missing from \(language.rawValue).lproj")
                XCTAssertFalse(value.isEmpty, "\(key) is empty in \(language.rawValue).lproj")
                localizedCopy[language] = value
            }
            XCTAssertNotEqual(localizedCopy[.russian], localizedCopy[.english], "\(key) fell back to English in ru")
            XCTAssertNotEqual(localizedCopy[.uzbek], localizedCopy[.english], "\(key) fell back to English in uz")
        }
    }

    /// The content filter's refusal must survive the `code` lookup.
    ///
    /// It never arrives as a top-level code — the envelope is always
    /// `422 validation_error` with `errors.<field>[0] ==
    /// "moderation.objectionable_content"` — and `validation_error` maps to the
    /// generic "check the details", so reading `code` first swallowed the one
    /// fact that lets the writer act: their words were refused, not their
    /// connection. Every surface without per-field highlighting (the pair
    /// thread, group rename, the ledger) showed the generic sentence and the
    /// person retried the same text forever.
    func testObjectionableContentOutranksTheGenericValidationCode() {
        for field in ["body", "note", "title", "name"] {
            let payload = APIErrorPayload(
                status: 422,
                code: "validation_error",
                fieldErrors: [field: ["moderation.objectionable_content"]]
            )
            XCTAssertEqual(
                ErrorMessageResolver.readableMessage(for: payload),
                "moderation_field_refused".localized,
                field
            )
            XCTAssertNotEqual(
                ErrorMessageResolver.readableMessage(for: payload),
                "error_status_invalid".localized,
                field
            )
        }

        // A mixed 422 still leads with the refusal: rewording is the only move
        // that can clear it, and the field highlighting on the forms that have
        // it is unchanged (they read `objectionableFields(in:)` directly).
        let mixed = APIErrorPayload(
            status: 422,
            code: "validation_error",
            fieldErrors: [
                "note": ["moderation.objectionable_content"],
                "amount": ["The amount field is required."]
            ]
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(for: mixed),
            "moderation_field_refused".localized
        )
        XCTAssertEqual(ErrorMessageResolver.objectionableFields(in: APIError.serverError(mixed)), ["note"])

        // An ordinary 422 is untouched — every mistyped amount must not tell the
        // user their words were objectionable.
        let ordinary = APIErrorPayload(
            status: 422,
            code: "validation_error",
            fieldErrors: ["amount": ["The amount field is required."]]
        )
        XCTAssertNotEqual(
            ErrorMessageResolver.readableMessage(for: ordinary),
            "moderation_field_refused".localized
        )
        XCTAssertTrue(
            ErrorMessageResolver.readableMessage(for: ordinary).contains("label_amount".localized)
        )

        // And a refusal carrying no field map at all keeps its own copy.
        let blocked = APIErrorPayload(status: 403, code: "moderation.user_blocked")
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(for: blocked),
            "error_code_moderation_user_blocked".localized
        )
    }

    /// Non-moderation 422s on the free-text and name fields used to name nothing:
    /// `body`, `note`, `description`, `name` and `display_name` were all unmapped,
    /// so an over-long group description and an empty message body both read
    /// "check the details" on a form whose only input is that field.
    func testFreeTextAndNameFieldsAreNamedOnOrdinaryValidationErrors() {
        let cases: [(field: String, key: String)] = [
            ("body", "label_note"),
            ("note", "label_note"),
            ("description", "label_note"),
            ("name", "label_group_name"),
            ("display_name", "placeholder_display_name")
        ]

        for testCase in cases {
            let payload = APIErrorPayload(
                status: 422,
                code: "validation_error",
                fieldErrors: [testCase.field: ["The field is required."]]
            )
            XCTAssertEqual(
                payload.localizedInvalidFieldNames,
                [testCase.key.localized],
                testCase.field
            )
            let message = ErrorMessageResolver.readableMessage(for: payload)
            XCTAssertTrue(message.contains(testCase.key.localized), "\(testCase.field): \(message)")
            XCTAssertNotEqual(message, "error_status_invalid".localized, testCase.field)
        }

        // The three free-text keys share one label, so a refusal naming several
        // says "Note" once rather than three times.
        let manyBlobs = APIErrorPayload(
            status: 422,
            fieldErrors: [
                "body": ["Too long."],
                "note": ["Too long."],
                "description": ["Too long."]
            ]
        )
        XCTAssertEqual(manyBlobs.localizedInvalidFieldNames, ["label_note".localized])

        // Pickers stay unmapped rather than borrowing the free-text label:
        // `reason` is the chosen enum on `POST /reports`, so calling it "Note"
        // would name a field the report sheet does not have.
        for picked in ["reason", "reason_code", "some_internal_key"] {
            let picker = APIErrorPayload(status: 422, fieldErrors: [picked: ["Invalid."]])
            XCTAssertTrue(picker.localizedInvalidFieldNames.isEmpty, picked)
            XCTAssertEqual(
                ErrorMessageResolver.readableMessage(for: picker),
                "error_status_invalid".localized,
                picked
            )
        }
    }
}

/// Handoff §19.1: the backend owns every enum value set, and §18 already
/// announces a DISPUTED participant state this build does not know. An unknown
/// wire value must cost the FIELD (nil), never the row or the screen — and it
/// must never masquerade as a known state, because these are money states.
final class WireEnumHardeningTests: XCTestCase {
    // MARK: - Debt (strict detail context: DebtResponse used to die whole)

    func testDebtDetailSurvivesUnknownIntStatusAndMode() throws {
        let response = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":5,"title":"Lunch","status":99,"mode":99,"split_type":99,"scope_type":99}}"#.utf8)
        )

        XCTAssertEqual(response.data.id, 5)
        // Unknown must be nil — never `.draft`, `.collectOnly` or any state
        // the server did not claim.
        XCTAssertNil(response.data.status)
        XCTAssertNil(response.data.mode)
        XCTAssertNil(response.data.splitType)
        XCTAssertNil(response.data.scopeType)
    }

    func testDebtDetailSurvivesUnknownStringStatus() throws {
        let response = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":6,"title":"Lunch","status":"DISPUTED","mode":"DISPUTED"}}"#.utf8)
        )

        XCTAssertEqual(response.data.id, 6)
        XCTAssertNil(response.data.status)
        XCTAssertNil(response.data.mode)
    }

    func testDebtKnownAndAbsentValuesDecodeExactlyAsBefore() throws {
        let known = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":7,"title":"Lunch","status":2,"mode":2,"split_type":1}}"#.utf8)
        )
        XCTAssertEqual(known.data.status, .active)
        XCTAssertEqual(known.data.mode, .repayExact)
        XCTAssertEqual(known.data.splitType, .equal)

        // An ABSENT key keeps its historical default: only a present-but-unknown
        // value costs the field.
        let absent = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":8,"title":"Lunch"}}"#.utf8)
        )
        XCTAssertEqual(absent.data.status, .draft)
        XCTAssertEqual(absent.data.mode, .collectOnly)
    }

    // MARK: - DebtParticipant (was fully strict: one DISPUTED participant
    // killed the debt detail, acceptance flow included)

    func testDebtParticipantSurvivesUnknownStatus() throws {
        let fromInt = try JSONDecoder().decode(
            DebtParticipant.self,
            from: Data(#"{"user_id":11,"full_name":"A","planned_amount":"10.00","status":99}"#.utf8)
        )
        XCTAssertEqual(fromInt.userId, 11)
        XCTAssertNil(fromInt.status)

        let fromString = try JSONDecoder().decode(
            DebtParticipant.self,
            from: Data(#"{"user_id":12,"status":"DISPUTED"}"#.utf8)
        )
        XCTAssertEqual(fromString.userId, 12)
        XCTAssertNil(fromString.status)
    }

    /// Also pins the §0.0.11 renumbering, which is the single most dangerous
    /// change in that release: a debt participant used to be
    /// `1 PENDING / 2 FULFILLED / 3 ACCEPTED / 4 REJECTED` while an expense
    /// participant was `1 PENDING / 2 ACCEPTED / 3 REJECTED`. So `3` meant
    /// *accepted* on a debt and *rejected* on an expense — the two opposite
    /// answers to the question that decides whether anybody owes anything — and a
    /// client sharing one decoder across both read a refusal as a consent. There
    /// is one enum now, on the expense numbering.
    func testDebtParticipantStatusUsesTheSharedNumberingAndSurvivesUnknownValues() throws {
        let response = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":9,"title":"Lunch","status":2,"participants":[{"user_id":1,"status":2},{"user_id":2,"status":"DISPUTED"},{"user_id":3,"status":3}]}}"#.utf8)
        )

        let participants = try XCTUnwrap(response.data.participants)
        XCTAssertEqual(participants.count, 3)
        XCTAssertEqual(participants[0].status, .accepted, "2 is ACCEPTED on both records now")
        XCTAssertNil(participants[1].status)
        XCTAssertEqual(participants[2].status, .rejected, "3 was ACCEPTED on a debt before §0.0.11")
        XCTAssertEqual(ExpenseParticipantStatus.accepted, ParticipantStatus.accepted, "one decoder, per contract rule 15")
    }

    // MARK: - Expense (strict detail context: ExpenseResponse)

    func testExpenseDetailSurvivesUnknownStatusAndSplitType() throws {
        let fromInt = try JSONDecoder().decode(
            ExpenseResponse.self,
            from: Data(#"{"data":{"id":21,"title":"Taxi","status":99,"split_type":99}}"#.utf8)
        )
        XCTAssertEqual(fromInt.data.id, 21)
        XCTAssertNil(fromInt.data.status)
        XCTAssertNil(fromInt.data.splitType)

        let fromString = try JSONDecoder().decode(
            ExpenseResponse.self,
            from: Data(#"{"data":{"id":22,"title":"Taxi","status":"DISPUTED"}}"#.utf8)
        )
        XCTAssertNil(fromString.data.status)
    }

    func testExpenseKnownAndAbsentValuesDecodeExactlyAsBefore() throws {
        let known = try JSONDecoder().decode(
            ExpenseResponse.self,
            from: Data(#"{"data":{"id":23,"title":"Taxi","status":2,"split_type":2}}"#.utf8)
        )
        XCTAssertEqual(known.data.status, .finalized)
        XCTAssertEqual(known.data.splitType, .custom)

        let absent = try JSONDecoder().decode(
            ExpenseResponse.self,
            from: Data(#"{"data":{"id":24,"title":"Taxi"}}"#.utf8)
        )
        XCTAssertEqual(absent.data.status, .draft)
        XCTAssertEqual(absent.data.splitType, .equal)
    }

    // MARK: - Obligation rows (lenient list context: the row used to vanish)

    func testObligationRowSurvivesUnknownSourceTypeAndStatus() throws {
        let response = try JSONDecoder().decode(
            ObligationListResponse.self,
            from: Data(#"{"data":[{"id":31,"source_type":99,"source_id":4,"amount":"50.00","status":99,"created_at":"2026-08-01"},{"id":32,"source_type":1,"source_id":5,"amount":"9.00","status":1,"created_at":"2026-08-01"}],"total":2}"#.utf8)
        )

        XCTAssertEqual(response.data.count, 2, "the unknown-typed row must survive, not vanish")
        XCTAssertNil(response.data[0].sourceType)
        XCTAssertNil(response.data[0].status)
        XCTAssertEqual(response.data[0].amount, "50.00")
        XCTAssertEqual(response.data[1].sourceType, .debt)
        XCTAssertEqual(response.data[1].status, .open)
    }

    func testObligationSnapshotSurvivesUnknownStatus() throws {
        let response = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":33,"title":"Lunch","status":2,"obligations":[{"id":41,"amount":"25.00","status":"DISPUTED"},{"id":42,"amount":"25.00","status":2}]}}"#.utf8)
        )

        let obligations = try XCTUnwrap(response.data.obligations)
        XCTAssertNil(obligations[0].status)
        XCTAssertEqual(obligations[1].status, .settled)
        // Absent keeps the historical `.open` default.
        let absent = try JSONDecoder().decode(
            DebtResponse.self,
            from: Data(#"{"data":{"id":34,"title":"Lunch","obligations":[{"id":43,"amount":"1.00"}]}}"#.utf8)
        )
        XCTAssertEqual(try XCTUnwrap(absent.data.obligations).first?.status, .open)
    }

    // MARK: - The remaining wire enums keep the same rule

    func testUserSurvivesUnknownAccountStatus() throws {
        let user = try JSONDecoder().decode(
            User.self,
            from: Data(#"{"id":51,"status":99}"#.utf8)
        )
        XCTAssertEqual(user.id, 51)
        XCTAssertNil(user.status)
    }

    func testGroupAndMemberSurviveUnknownStatuses() throws {
        let group = try JSONDecoder().decode(
            AppGroup.self,
            from: Data(#"{"id":61,"title":"Trip","status":99,"members":[{"user_id":1,"role":99,"status":99},{"user_id":2,"role":1,"status":2}]}"#.utf8)
        )

        XCTAssertNil(group.status)
        let members = try XCTUnwrap(group.members)
        // Role keeps its least-privilege floor; status must not claim one.
        XCTAssertEqual(members[0].role, .member)
        XCTAssertNil(members[0].status)
        XCTAssertEqual(members[1].role, .owner)
        XCTAssertEqual(members[1].status, .active)

        // Absent keys keep their historical defaults.
        let absent = try JSONDecoder().decode(
            AppGroup.self,
            from: Data(#"{"id":62,"title":"Trip","members":[{"user_id":3}]}"#.utf8)
        )
        XCTAssertEqual(absent.status, .active)
        XCTAssertEqual(try XCTUnwrap(absent.members).first?.status, .active)
    }

    func testPayAllocationSurvivesUnknownSourceType() throws {
        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(#"{"allocations":[{"obligation_id":71,"source_type":99,"source_id":8,"creditor_id":2,"remaining_before":"10.00","allocate_amount":"10.00","remaining_after":"0.00"}],"total_allocated":"10.00","amount_left":"0.00"}"#.utf8)
        )

        let allocation = try XCTUnwrap(preview.allocations.first)
        XCTAssertNil(allocation.sourceType)
        // The money the payer is confirming decodes untouched ("10.00" in
        // storage minor units, ×100).
        XCTAssertEqual(allocation.allocateAmount, 1_000)
    }
}
