import SwiftUI
import XCTest
@testable import Qarz_Qurs

/// Regression coverage for the 2026-07-23 audit remediation.
final class AuditFixesTests: XCTestCase {

    // MARK: - H2: bundle summary with null totals must not fail the whole decode

    func testBundleSummaryDecodesNullTotalsAsZero() throws {
        let json = Data(#"""
        {"expenses_count": 0, "total_planned_amount": null, "total_paid": null, "currency_code": null}
        """#.utf8)

        let summary = try JSONDecoder().decode(BundleSummary.self, from: json)

        XCTAssertEqual(summary.expensesCount, 0)
        XCTAssertEqual(summary.totalPlannedAmount, 0)
        XCTAssertEqual(summary.totalPaid, 0)
        XCTAssertNil(summary.currencyCode)
    }

    func testBundleSummaryStillDecodesRealTotals() throws {
        let json = Data(#"""
        {"expenses_count": 2, "total_planned_amount": "150.00", "total_paid": "40.00", "currency_code": "UZS"}
        """#.utf8)

        let summary = try JSONDecoder().decode(BundleSummary.self, from: json)

        XCTAssertEqual(summary.expensesCount, 2)
        XCTAssertEqual(summary.totalPlannedAmount, 15000)
        XCTAssertEqual(summary.totalPaid, 4000)
        XCTAssertEqual(summary.currencyCode, "UZS")
    }

    func testExpenseBundleWithNullSummaryTotalsDecodes() throws {
        let json = Data(#"""
        {
          "id": 7, "group_id": 3, "creator_id": 1, "title": "Trip", "note": null,
          "status": 1, "finalized_at": null, "settled_at": null, "created_at": "2026-07-23T00:00:00+00:00",
          "expenses": [],
          "summary": {"expenses_count": 0, "total_planned_amount": null, "total_paid": null, "currency_code": null}
        }
        """#.utf8)

        let bundle = try JSONDecoder().decode(ExpenseBundle.self, from: json)

        XCTAssertEqual(bundle.id, 7)
        XCTAssertEqual(bundle.summary?.totalPlannedAmount, 0)
        XCTAssertEqual(bundle.summary?.totalPaid, 0)
    }

    // MARK: - L11: expense participant acceptance status

    func testExpenseParticipantDecodesStatus() throws {
        let json = Data(#"""
        {"user_id": 5, "full_name": "A", "share_amount": "10.00", "status": 3}
        """#.utf8)

        let participant = try JSONDecoder().decode(ExpenseParticipant.self, from: json)

        XCTAssertEqual(participant.userId, 5)
        XCTAssertEqual(participant.shareAmount, 1000)
        XCTAssertEqual(participant.status, .rejected)
    }

    func testExpenseParticipantStatusAbsentIsNil() throws {
        let json = Data(#"{"user_id": 5}"#.utf8)
        let participant = try JSONDecoder().decode(ExpenseParticipant.self, from: json)
        XCTAssertNil(participant.status)
    }

    func testExpenseParticipantUnknownStatusDegradesToNil() throws {
        // Forward-compat: an unrecognized status value must not fail the participant decode.
        let json = Data(#"{"user_id": 5, "status": 99}"#.utf8)
        let participant = try JSONDecoder().decode(ExpenseParticipant.self, from: json)
        XCTAssertNil(participant.status)
    }

    func testExpenseParticipantStatusEnumIsDistinctFromDebt() {
        // Guards against reusing the debt ParticipantStatus (whose raw values differ).
        XCTAssertEqual(ExpenseParticipantStatus.pending.rawValue, 1)
        XCTAssertEqual(ExpenseParticipantStatus.accepted.rawValue, 2)
        XCTAssertEqual(ExpenseParticipantStatus.rejected.rawValue, 3)
    }

    // MARK: - M7: chat card must not fabricate an even split for custom splits

    private func makeExpense(splitType: Int, participants: [(Int, String?)]?, plannedMajor: String = "1000.00") throws -> Expense {
        var dict: [String: Any] = [
            "id": 1,
            "scope_type": 1,
            "scope_id": 2,
            "creator_id": 10,
            "title": "Dinner",
            "status": 3,
            "split_type": splitType,
            "planned_amount": plannedMajor
        ]
        if let participants {
            dict["participants"] = participants.map { pair -> [String: Any] in
                var p: [String: Any] = ["user_id": pair.0]
                if let name = pair.1 { p["full_name"] = name }
                return p
            }
        }
        let data = try JSONSerialization.data(withJSONObject: dict)
        return try JSONDecoder().decode(Expense.self, from: data)
    }

    func testEqualSplitDerivesEvenShareWhenSharesUnknown() throws {
        let expense = try makeExpense(splitType: 1, participants: [(10, "Me"), (20, "You")])
        let share = MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 100000
        )
        XCTAssertEqual(share, 50000, "Equal split with 2 participants should derive an even half.")
    }

    func testCustomSplitDoesNotFabricateEvenShare() throws {
        let expense = try makeExpense(splitType: 2, participants: [(10, "Me"), (20, "You")])
        let share = MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 100000
        )
        XCTAssertNil(share, "Custom split without authoritative shares must not show an even division.")
    }

    func testCustomSplitUsesExplicitShareWhenPresent() throws {
        // If the payload does include per-user share_amount, it is authoritative even for custom splits.
        let dict: [String: Any] = [
            "id": 1, "scope_type": 1, "scope_id": 2, "creator_id": 10, "title": "Dinner",
            "status": 3, "split_type": 2, "planned_amount": "1000.00",
            "participants": [
                ["user_id": 10, "share_amount": "100.00"],
                ["user_id": 20, "share_amount": "900.00"]
            ]
        ]
        let data = try JSONSerialization.data(withJSONObject: dict)
        let expense = try JSONDecoder().decode(Expense.self, from: data)
        let share = MoneyChatPaymentSupport.pairExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 100000
        )
        XCTAssertEqual(share, 90000, "Explicit per-user share must win over any derived split.")
    }

    func testCustomGroupSplitDoesNotFabricateEvenShare() throws {
        let expense = try makeExpense(splitType: 2, participants: [(10, "Me"), (20, "You"), (30, "Third")])
        let share = MoneyChatPaymentSupport.groupExpenseShareAmount(
            expense: expense, userId: 20, displayAmount: 90000, participantUserIds: [10, 20, 30]
        )
        XCTAssertNil(share, "Custom group split without authoritative shares must not show an even division.")
    }

    // MARK: - I2: MyID completion flat identification_status is reconstructed

    func testOTPVerificationDecodesPhoneFirstSession() throws {
        let json = Data(#"""
        {
          "token": "phone-session-token",
          "user": {
            "id": 7,
            "phone": "998901234567",
            "identification_status": 1,
            "requires_identification": true
          }
        }
        """#.utf8)

        let response = try JSONDecoder().decode(OTPVerificationPayload.self, from: json)

        XCTAssertEqual(response.token, "phone-session-token")
        XCTAssertEqual(response.user.id, 7)
        XCTAssertTrue(response.user.requiresIdentityVerification)
    }

    func testUserDecodesFlatIdentificationStatus() throws {
        let json = Data(#"""
        {"id": 1, "phone": "998", "identification_status": 2, "requires_identification": false}
        """#.utf8)

        let user = try JSONDecoder().decode(User.self, from: json)

        XCTAssertEqual(user.identification?.status, 2)
        XCTAssertEqual(user.identification?.requiresIdentification, false)
        XCTAssertFalse(user.isMyIDVerified, "A flat auth status has no MyID proof and must fail closed.")
        XCTAssertEqual(user.identityAccessState, .verified)
        XCTAssertFalse(user.requiresIdentityVerification)
    }

    func testRequiresFalseWithoutStatusDoesNotGrantBackendAccess() throws {
        let user = try JSONDecoder().decode(
            User.self,
            from: Data(
                #"{"id":1,"identification":{"requires_identification":false}}"#.utf8
            )
        )

        XCTAssertEqual(user.identityAccessState, .unknown)
        XCTAssertFalse(user.isMyIDVerified)
    }

    func testUserPrefersNestedIdentificationObject() throws {
        let json = Data(#"""
        {"id": 1, "identification": {"status": 3, "provider": "myid"}, "identification_status": 1}
        """#.utf8)

        let user = try JSONDecoder().decode(User.self, from: json)

        XCTAssertEqual(user.identification?.status, 3, "Nested identification object must take precedence.")
        XCTAssertEqual(user.identification?.provider, "myid")
    }

    func testUserRequiresCompleteMyIDProof() throws {
        let explicitlyRequired = try JSONDecoder().decode(
            User.self,
            from: Data(#"""
            {
              "id": 1,
              "identification": {
                "status": 2,
                "provider": "myid",
                "pinfl": "30101800000000",
                "identified_at": "2026-07-28T10:00:00Z",
                "requires_identification": true
              }
            }
            """#.utf8)
        )
        let statusOnly = try JSONDecoder().decode(
            User.self,
            from: Data(#"{"id":2,"identification":{"status":2}}"#.utf8)
        )
        let noPINFL = try JSONDecoder().decode(
            User.self,
            from: Data(#"""
            {
              "id": 3,
              "identification": {
                "status": 2,
                "provider": "myid",
                "identified_at": "2026-07-28T10:00:00Z",
                "requires_identification": false
              }
            }
            """#.utf8)
        )
        let verified = try JSONDecoder().decode(
            User.self,
            from: Data(#"""
            {
              "id": 4,
              "identification": {
                "status": 2,
                "provider": "myid",
                "pinfl": "30101800000000",
                "identified_at": "2026-07-28T10:00:00Z",
                "requires_identification": false
              }
            }
            """#.utf8)
        )

        XCTAssertFalse(explicitlyRequired.isMyIDVerified)
        XCTAssertFalse(statusOnly.isMyIDVerified)
        XCTAssertFalse(noPINFL.isMyIDVerified, "Provider and completion time without a PINFL are not proof.")
        XCTAssertTrue(verified.isMyIDVerified)

        XCTAssertEqual(explicitlyRequired.identityAccessState, .required)
        XCTAssertEqual(statusOnly.identityAccessState, .verified)
        XCTAssertEqual(noPINFL.identityAccessState, .verified)
        XCTAssertEqual(verified.identityAccessState, .verified)
        XCTAssertTrue(explicitlyRequired.requiresIdentityVerification)
        XCTAssertFalse(statusOnly.requiresIdentityVerification)
        XCTAssertFalse(noPINFL.requiresIdentityVerification)
        XCTAssertFalse(verified.requiresIdentityVerification)
    }

    func testUserDecodesAllCurrentLegalDocuments() throws {
        let user = try JSONDecoder().decode(
            User.self,
            from: Data(#"""
            {
              "id": 1,
              "legal": {
                "acceptance_required": true,
                "required_documents": [
                  {"code":"terms","version":"2","title":"Terms","content_hash":"missing"}
                ],
                "current_required_documents": [
                  {"code":"terms","version":"2","title":"Terms","content_hash":"missing"},
                  {"code":"privacy","version":"3","title":"Privacy","content_hash":"accepted"}
                ]
              }
            }
            """#.utf8)
        )

        XCTAssertEqual(user.legal?.requiredDocuments?.map(\.code), ["terms"])
        XCTAssertEqual(
            user.legal?.currentRequiredDocuments?.map(\.code),
            ["terms", "privacy"]
        )
    }

    /// F-API-05. A 422's `errors` VALUES are English server prose and must never be
    /// shown, but its KEYS say which field was rejected — and that was thrown away,
    /// so a bad participant and a bad amount both read "check the details".
    func testValidationErrorsNameTheRejectedFields() {
        let payload = APIErrorPayload(
            status: 422,
            fieldErrors: [
                "amount": ["The amount field is required."],
                "participants.3.share_amount": ["Invalid."],
                "participants.0.share_amount": ["Invalid."]
            ]
        )

        // Indexed keys collapse to one field name rather than repeating it.
        XCTAssertEqual(payload.localizedInvalidFieldNames.count, 2)
        XCTAssertTrue(payload.localizedInvalidFieldNames.contains("label_amount".localized))
        XCTAssertTrue(payload.localizedInvalidFieldNames.contains("label_share".localized))

        let message = ErrorMessageResolver.readableMessage(for: payload)
        XCTAssertTrue(message.contains("label_amount".localized), message)
        XCTAssertNotEqual(message, "error_status_invalid".localized)

        // Backend diction the app has no label for is dropped, never echoed —
        // "paid_by_user_id" is not UI copy in any language.
        let unmapped = APIErrorPayload(status: 422, fieldErrors: ["some_internal_key": ["Nope."]])
        XCTAssertTrue(unmapped.localizedInvalidFieldNames.isEmpty)
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(for: unmapped),
            "error_status_invalid".localized
        )
    }

    /// The field list's conjunction must follow the in-app language switch, not
    /// the device locale: `ListFormatter.localizedString(byJoining:)` joins in
    /// the DEVICE language, so the app set to Russian on an English phone read
    /// "Сумма and Доля" inside an otherwise Russian sentence.
    func testInvalidFieldListConjunctionFollowsInAppLanguage() {
        let localization = LocalizationManager.shared
        let original = localization.language
        defer { localization.language = original }

        localization.language = .russian
        let payload = APIErrorPayload(
            status: 422,
            fieldErrors: [
                "amount": ["The amount field is required."],
                "participants.0.share_amount": ["Invalid."]
            ]
        )

        // The joined PAIR is the assertion — the Russian sentence template
        // already contains a bare " и " of its own, so the conjunction alone
        // proves nothing.
        let message = ErrorMessageResolver.readableMessage(for: payload)
        XCTAssertTrue(message.contains("Сумма и Доля"), message)
        XCTAssertFalse(message.contains("Сумма and Доля"), message)
    }

    /// F-API-02. The execute idempotency key used to live in `PayViewModel`, which
    /// is recreated on every `.sheet` presentation — so a settlement that timed out
    /// in transit lost its key exactly when idempotency was the point, and
    /// reopening the sheet sent the identical request under a new uuid. The server
    /// then opened a duplicate pending handover that could never be confirmed.
    func testExecuteIdempotencyKeySurvivesTheSheetAndIsFingerprintScoped() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: #function))
        defaults.removePersistentDomain(forName: #function)
        let store = ExecuteIdempotencyStore(defaults: defaults)

        // The fingerprint is the SELECTION now, not the form state (§0.0.10): a
        // key is looked up per payer globally, so it names a request outright.
        let fingerprint = ExecuteRequestFingerprint(
            filters: PaySelectionFilters(scope: .pair(7), counterpartyUserId: nil, target: nil),
            amount: 50_000,
            payCurrencyCode: "UZS",
            sourceCurrencyCode: "UZS",
            paymentChannel: .cashOffline
        )

        let first = store.resolve(for: fingerprint)

        // A brand new store over the same defaults is what a relaunch — or a
        // reopened sheet — actually looks like.
        let afterRelaunch = ExecuteIdempotencyStore(defaults: defaults)
        XCTAssertEqual(
            afterRelaunch.resolve(for: fingerprint),
            first,
            "The same request must replay the same key, or the server mints a duplicate handover"
        )

        // A different amount is a different payment and must not replay.
        var changed = fingerprint
        changed = ExecuteRequestFingerprint(
            filters: fingerprint.filters,
            amount: 60_000,
            payCurrencyCode: fingerprint.payCurrencyCode,
            sourceCurrencyCode: fingerprint.sourceCurrencyCode,
            paymentChannel: fingerprint.paymentChannel
        )
        XCTAssertNotEqual(afterRelaunch.resolve(for: changed), first)

        // A terminal answer releases the key, so the next payment of the same
        // shape is genuinely new rather than a replay of a settled one.
        afterRelaunch.clear(for: fingerprint)
        XCTAssertNotEqual(
            ExecuteIdempotencyStore(defaults: defaults).resolve(for: fingerprint),
            first
        )

        // Session teardown wipes everything — this is what stands in for
        // per-user namespacing.
        let store2 = ExecuteIdempotencyStore(defaults: defaults)
        let beforeLogout = store2.resolve(for: fingerprint)
        store2.clearAll()
        XCTAssertNotEqual(
            ExecuteIdempotencyStore(defaults: defaults).resolve(for: fingerprint),
            beforeLogout
        )

        defaults.removePersistentDomain(forName: #function)
    }

    /// PAY-8. UZS obligations really do carry tiyin — the server splits raw minor
    /// units with no rounding — and the app floors UZS to whole soʻm. That is
    /// right for a balance row and wrong for a figure someone is asked to swear
    /// to: a 34-tiyin shortfall rendered "0 soʻm", a warning that denied itself.
    func testAttestedAmountsStateTheirSubUnitRemainder() {
        // A whole amount is unchanged — no mixed precision in ordinary cases.
        XCTAssertEqual(
            MoneyCodec.exactCurrencyString(fromMinorUnits: 273_300, code: "UZS"),
            MoneyCodec.currencyString(fromMinorUnits: 273_300, code: "UZS")
        )

        // A remainder-bearing one is stated in full rather than floored away.
        let withRemainder = MoneyCodec.exactCurrencyString(fromMinorUnits: 273_334, code: "UZS")
        XCTAssertNotEqual(
            withRemainder,
            MoneyCodec.currencyString(fromMinorUnits: 273_334, code: "UZS")
        )
        XCTAssertTrue(withRemainder.contains("34"), withRemainder)

        // The case that made the bug visible: a shortfall smaller than one soʻm
        // must never render as zero.
        let subUnit = MoneyCodec.exactCurrencyString(fromMinorUnits: 34, code: "UZS")
        XCTAssertFalse(
            subUnit.hasPrefix("0 ") && !subUnit.contains("34"),
            "A 34-tiyin shortfall rendered as \(subUnit)"
        )

        // A two-decimal currency is untouched by any of this.
        XCTAssertEqual(
            MoneyCodec.exactCurrencyString(fromMinorUnits: 1234, code: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 1234, code: "USD")
        )
    }

    /// NET-2. A conversation where you owe 100 USD *and* are owed 100 USD nets to
    /// zero arithmetically, but both obligations are open and unpaid. It used to
    /// drop out of the Chats badge entirely (and print "Settled" — uz
    /// "Toʻlangan" = *Paid*). Only both gross sides being empty is settled.
    func testOffsettingCurrencyBalanceStaysUnsettled() throws {
        let offsetting = try JSONDecoder().decode(
            Pair.self,
            from: Data(#"""
            {
              "id": 12,
              "current_user_owes_by_currency": {"USD": 10000},
              "current_user_takes_by_currency": {"USD": 10000}
            }
            """#.utf8)
        )
        let genuinelySettled = try JSONDecoder().decode(
            Pair.self,
            from: Data(#"""
            {
              "id": 13,
              "current_user_owes_by_currency": {"USD": 0},
              "current_user_takes_by_currency": {}
            }
            """#.utf8)
        )

        XCTAssertEqual(
            ChatsListSupport.unsettledChatCount(
                pairs: [offsetting],
                groups: [],
                pairBalances: [:],
                groupBalances: [:]
            ),
            1,
            "Two open obligations that cancel arithmetically are still two open obligations"
        )
        XCTAssertEqual(
            ChatsListSupport.unsettledChatCount(
                pairs: [genuinelySettled],
                groups: [],
                pairBalances: [:],
                groupBalances: [:]
            ),
            0
        )
    }

    /// CON-03. The real `GET /contacts` emits no `is_verified` key at all
    /// (wepay dev 7d7e9f7, `ListContactsController:19-24` maps only id, names and
    /// phone). Defaulting the absent key to `false` disabled every Friends row
    /// and made a 1:1 money chat unreachable app-wide. Absent must mean eligible;
    /// only an explicit `false` may gate a row.
    func testContactWithoutVerificationFlagStaysTappable() throws {
        // The payload the production backend actually returns, verbatim shape.
        let realBackendShape = try JSONDecoder().decode(
            Contact.self,
            from: Data(#"""
            {
              "id": 8,
              "first_name": "Dilnoza",
              "last_name": "Karimova",
              "phone": "998911234567"
            }
            """#.utf8)
        )
        let explicitlyUnverified = try JSONDecoder().decode(
            Contact.self,
            from: Data(#"{"id":9,"phone":"998921234567","is_verified":false}"#.utf8)
        )
        let explicitlyVerified = try JSONDecoder().decode(
            Contact.self,
            from: Data(#"""
            {
              "id": 7,
              "first_name": "Legal",
              "last_name": "Name",
              "display_name": "Chosen name",
              "phone": "998901234567",
              "is_verified": true
            }
            """#.utf8)
        )

        // The row's `.disabled` and `openPairChat`'s guard both read exactly this.
        XCTAssertTrue(
            realBackendShape.isVerified,
            "A contacts payload without is_verified must still yield a tappable row"
        )
        XCTAssertFalse(explicitlyUnverified.isVerified)
        XCTAssertTrue(explicitlyVerified.isVerified)
        XCTAssertEqual(ContactPresentation(contact: explicitlyVerified).displayName, "Chosen name")
    }

    func testMyIDSessionDoesNotEncodeRemovedPhoneConfirmationFields() throws {
        let request = MyIDSessionRequest(
            acceptedLegalDocuments: [],
            birthDate: "1994-05-17",
            passData: "AD1234567"
        )
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )

        XCTAssertNil(object["phone_number"])
        XCTAssertNil(object["phone_confirmation_token"])
    }

    // MARK: - Contract sync: share_amount / planned_amount are the same column

    func testExpenseParticipantDecodesPlannedAmountAliasForShareAmount() throws {
        // The live create validators and GET show name this column `share_amount`;
        // the integration handoff documents `planned_amount` for the same number.
        // Losing it corrupts a custom split rather than degrading it.
        let aliased = try JSONDecoder().decode(
            ExpenseParticipant.self,
            from: Data(#"{"user_id":3,"planned_amount":"10.00"}"#.utf8)
        )
        XCTAssertEqual(aliased.shareAmount, 1000)

        let both = try JSONDecoder().decode(
            ExpenseParticipant.self,
            from: Data(#"{"user_id":3,"share_amount":"10.00","planned_amount":"99.00"}"#.utf8)
        )
        XCTAssertEqual(both.shareAmount, 1000, "share_amount is the column the server writes back.")
    }

    // MARK: - §6: the two bundle 409s are separate states with separate remedies

    func testExpenseBundleConflictClassifiesBothConflictCodes() {
        XCTAssertEqual(
            ExpenseBundleConflict(
                error: APIError.serverError(
                    APIErrorPayload(
                        status: 409,
                        code: "expense_bundle.expense_already_bundled",
                        message: "Expense 5 already belongs to another bundle."
                    )
                )
            ),
            .expenseAlreadyBundled
        )
        XCTAssertEqual(
            ExpenseBundleConflict(
                error: APIError.serverError(
                    APIErrorPayload(
                        status: 409,
                        code: "expense_bundle.expense_obligations_already_paid",
                        message: "The expense's obligations already have payments."
                    )
                )
            ),
            .expenseObligationsAlreadyPaid
        )
        XCTAssertNil(
            ExpenseBundleConflict(
                error: APIError.serverError(APIErrorPayload(status: 409, code: "pair.not_member"))
            )
        )
        XCTAssertNil(ExpenseBundleConflict(error: URLError(.timedOut)))

        // They must not collapse into one "some expenses can't be attached" line.
        XCTAssertFalse(ExpenseBundleConflict.expenseAlreadyBundled.message.isEmpty)
        XCTAssertFalse(ExpenseBundleConflict.expenseObligationsAlreadyPaid.message.isEmpty)
        XCTAssertNotEqual(
            ExpenseBundleConflict.expenseAlreadyBundled.message,
            ExpenseBundleConflict.expenseObligationsAlreadyPaid.message
        )
    }

    // MARK: - §2.5: the completion response is the whole point of the call

    func testMyIDCompletionDecodesWithAMalformedVerificationBlock() throws {
        let response = try JSONDecoder().decode(
            MyIDCompletionResponse.self,
            from: Data(#"{"token":"t","user":{"id":1},"verification":{"status":"unexpected-string"}}"#.utf8)
        )

        XCTAssertEqual(response.token, "t")
        XCTAssertEqual(response.user.id, 1)
        // Both inputs that produced this response are already spent by the time it
        // is parsed, so a block nothing displays must not cost the whole run.
        XCTAssertNil(response.verification)

        XCTAssertThrowsError(
            try JSONDecoder().decode(
                MyIDCompletionResponse.self,
                from: Data(#"{"user":{"id":1}}"#.utf8)
            )
        )
        XCTAssertThrowsError(
            try JSONDecoder().decode(
                MyIDCompletionResponse.self,
                from: Data(#"{"token":"t"}"#.utf8)
            )
        )
    }

    // MARK: - §3: display_name is what contacts see; the legal name is immutable

    func testUserResolvesDisplayNameOverLegalName() throws {
        let chosen = try JSONDecoder().decode(
            User.self,
            from: Data(
                #"{"id":1,"first_name":"TEST","last_name":"USER0640","display_name":"  Aziza Karimova  "}"#.utf8
            )
        )
        XCTAssertEqual(chosen.resolvedDisplayName, "Aziza Karimova")

        let nullName = try JSONDecoder().decode(
            User.self,
            from: Data(#"{"id":1,"first_name":"TEST","last_name":"USER0640","display_name":null}"#.utf8)
        )
        XCTAssertEqual(nullName.resolvedDisplayName, "TEST USER0640")

        let blankName = try JSONDecoder().decode(
            User.self,
            from: Data(#"{"id":1,"first_name":"TEST","last_name":"USER0640","display_name":"   "}"#.utf8)
        )
        XCTAssertEqual(blankName.resolvedDisplayName, "TEST USER0640")

        // The hero label and the monogram must read the SAME name.
        let presentation = ProfileAccountPresentation(user: chosen)
        XCTAssertEqual(presentation.displayName, "Aziza Karimova")
        XCTAssertEqual(presentation.initials, AppAvatar.initials(from: "Aziza Karimova"))
    }

    // MARK: - Activity CSV is assembled on device (§10: no export endpoint)

    func testExportCSVQuotesSeparatorsAndNeutralisesFormulaCells() {
        XCTAssertEqual(ActivityCSVExportSupport.escaped("Ali, Vali"), "\"Ali, Vali\"")
        XCTAssertEqual(ActivityCSVExportSupport.escaped("say \"hi\""), "\"say \"\"hi\"\"\"")
        // Leading apostrophe first; no comma left, so no quoting is needed.
        XCTAssertEqual(
            ActivityCSVExportSupport.escaped("=cmd|'/c calc'!A1"),
            "'=cmd|'/c calc'!A1"
        )
        XCTAssertEqual(ActivityCSVExportSupport.escaped("-5"), "'-5")
        XCTAssertEqual(ActivityCSVExportSupport.escaped("plain"), "plain")
    }

    func testExportCSVCarriesBOMHeaderAndWireFormatAmounts() throws {
        let obligation = try JSONDecoder().decode(
            Obligation.self,
            from: Data(
                #"{"id":91,"source_type":2,"source_id":41,"scope_id":7,"amount":"50000.00","currency_code":"UZS","status":1,"created_at":"2026-07-26T10:00:00Z"}"#.utf8
            )
        )
        let item = try JSONDecoder().decode(
            MeBalanceItem.self,
            from: Data(
                #"{"type":"pay","source":{"type":2,"id":41,"title":"Dinner","currency_code":"UZS"},"scope":{"type":"pair","id":7},"obligation_id":91,"amounts":{"total":"50000.00","paid":"10000.00","remaining":"40000.00","currency_code":"UZS"}}"#.utf8
            )
        )

        let csv = ActivityCSVExportSupport.makeCSV(
            obligations: [obligation],
            itemByObligationID: [91: item]
        )

        // Excel reads a BOM-less UTF-8 CSV as the legacy codepage, which turns
        // Cyrillic counterparty names into mojibake.
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}"))
        // RFC 4180 CRLF: a lone LF is the one ending Excel folds into a single row.
        XCTAssertTrue(csv.contains("\r\n"))

        let rows = csv
            .replacingOccurrences(of: "\u{FEFF}", with: "")
            .components(separatedBy: "\r\n")
            .filter { !$0.isEmpty }
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].components(separatedBy: ",").count, 12)

        // Major units with two decimals, matching Money::fromMinor on the wire —
        // not the grouped-and-symbolled display form.
        let dataRow = rows[1]
        XCTAssertTrue(dataRow.contains("50000.00"), dataRow)
        XCTAssertTrue(dataRow.contains("10000.00"), dataRow)
        XCTAssertTrue(dataRow.contains("40000.00"), dataRow)
        XCTAssertTrue(dataRow.contains("UZS"), dataRow)
    }

    // MARK: - UGC 1.2: a block hides words, never money — on /me/balances and in the file

    /// One group-scoped row: expense titled by a blocked member, counterparty NOT
    /// blocked. `content_hidden` is a ROW flag (handoff §13.8) and the server's own
    /// comment says the author "in a group is not necessarily the counterparty"
    /// (`ListCurrentUserBalanceItemsAction.php:201-206`), so feeding it into the
    /// name would tell the viewer they owe "Blocked user" for somebody else's
    /// words, on the app's most-read screen.
    private static func groupBalanceRow(
        contentHidden: Bool = false,
        counterpartyName: String = "Aziza Karimova",
        scopeTitle: String = "Studio Board",
        sourceTitle: String = "Dinner"
    ) throws -> MeBalanceItem {
        let json = """
        {"type":"pay","obligation_id":91,"content_hidden":\(contentHidden),
         "source":{"type":2,"id":41,"title":"\(sourceTitle)","currency_code":"UZS"},
         "scope":{"type":"group","id":12,"title":"\(scopeTitle)"},
         "counterparty":{"user_id":44,"full_name":"\(counterpartyName)"},
         "amounts":{"total":"50000.00","paid":"10000.00","remaining":"40000.00","currency_code":"UZS"}}
        """
        return try JSONDecoder().decode(MeBalanceItem.self, from: Data(json.utf8))
    }

    func testRowLevelContentHiddenDoesNotBlankTheCounterpartyName() throws {
        BlockedContentMasking.Registry.replace(with: [])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        let item = try Self.groupBalanceRow(contentHidden: true)

        XCTAssertTrue(item.contentHidden)
        // The person on this row is not blocked. The flag is about somebody else's
        // text, and it must not cost the viewer the answer to "whom do I owe?".
        XCTAssertEqual(item.counterpartyFullName, "Aziza Karimova")
        XCTAssertNotEqual(item.counterpartyFullName, BlockedContentMasking.blockedPersonPlaceholder)
        // And it must not blank the group either, or the title.
        XCTAssertEqual(item.scopeTitle, "Studio Board")
        XCTAssertEqual(item.sourceTitle, "Dinner")
        // A block hides words, never money.
        XCTAssertEqual(item.totalAmount.map(MoneyCodec.decimalString(fromMinorUnits:)), "50000.00")
        XCTAssertEqual(item.remainingAmount.map(MoneyCodec.decimalString(fromMinorUnits:)), "40000.00")
    }

    /// Dropping the row flag costs nothing, because the per-field signal is already
    /// on the wire: the server substitutes the sentinel into `counterparty.full_name`
    /// whenever it considers that person hidden (`:207-209`).
    func testTheSentinelStillMasksTheCounterpartyNameWithoutTheRowFlag() throws {
        BlockedContentMasking.Registry.replace(with: [])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        let item = try Self.groupBalanceRow(counterpartyName: BlockedContentMasking.sentinel)

        XCTAssertEqual(item.counterpartyFullName, BlockedContentMasking.blockedPersonPlaceholder)
    }

    /// Contract rule 13 on the one field of this row that had no guard at all.
    /// `scope.title` is `group_title` verbatim server-side (`:219-222`), so if the
    /// server ever starts masking it the literal must not reach a label — and the
    /// replacement is the numbered form the Groups tab already uses
    /// (`Models/Group.swift:104`), not the generic one, so both screens name the
    /// same hidden group the same way.
    func testASentineledGroupScopeTitleBecomesTheNumberedGroupPlaceholder() throws {
        BlockedContentMasking.Registry.replace(with: [])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        let item = try Self.groupBalanceRow(scopeTitle: BlockedContentMasking.sentinel)

        XCTAssertNotEqual(item.scopeTitle, BlockedContentMasking.sentinel)
        XCTAssertEqual(item.scopeTitle, BlockedContentMasking.blockedGroupTitle(id: 12))
    }

    /// Blocking one member must not blank a group the two of you share with eight
    /// other people, and must not blank a title the VIEWER may have typed: the row
    /// carries no author id, so the counterparty's is the wrong one to mask against.
    func testBlockingTheCounterpartyLeavesTheGroupAndTheTitleAlone() throws {
        BlockedContentMasking.Registry.replace(with: [44])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        let item = try Self.groupBalanceRow()

        XCTAssertEqual(item.counterpartyFullName, BlockedContentMasking.blockedPersonPlaceholder)
        XCTAssertEqual(item.scopeTitle, "Studio Board")
        XCTAssertEqual(item.sourceTitle, "Dinner")
    }

    /// The export is the serious half: the ledger in memory was decoded when its
    /// page was fetched, nothing refetches `/me/balances` on a block, and a CSV
    /// leaves the app for a share sheet and a spreadsheet months later. So the file
    /// re-asks the live blocked set, and takes the group's redacted title from the
    /// app's own group cache.
    func testExportCSVReMasksAfterABlockTakenSinceTheLedgerWasFetched() throws {
        BlockedContentMasking.Registry.replace(with: [])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        // Decoded BEFORE the block, exactly like a page already on screen.
        let item = try Self.groupBalanceRow()
        XCTAssertEqual(item.counterpartyFullName, "Aziza Karimova")

        let obligation = try JSONDecoder().decode(
            Obligation.self,
            from: Data(
                #"{"id":91,"source_type":2,"source_id":41,"scope_id":12,"amount":"50000.00","currency_code":"UZS","status":1,"created_at":"2026-07-26T10:00:00Z"}"#.utf8
            )
        )

        BlockedContentMasking.Registry.replace(with: [44])

        let csv = ActivityCSVExportSupport.makeCSV(
            obligations: [obligation],
            itemByObligationID: [91: item],
            // What `AppGroup` resolved this group to once its owner was blocked
            // (`Models/Group.swift:97-104`), carried in from `GroupTitleCache`.
            groupTitlesByScopeId: [12: BlockedContentMasking.blockedGroupTitle(id: 12)]
        )

        XCTAssertFalse(csv.contains("Aziza Karimova"), csv)
        XCTAssertFalse(csv.contains("Studio Board"), csv)
        XCTAssertTrue(
            csv.contains(ActivityCSVExportSupport.escaped(BlockedContentMasking.blockedPersonPlaceholder)),
            csv
        )
        XCTAssertTrue(
            csv.contains(ActivityCSVExportSupport.escaped(BlockedContentMasking.blockedGroupTitle(id: 12))),
            csv
        )
        // The title column is deliberately NOT re-checked against the counterparty:
        // the row has no author id, and the viewer's own words are not a block's to
        // take. And no amount moved.
        XCTAssertTrue(csv.contains("Dinner"), csv)
        XCTAssertTrue(csv.contains("50000.00"), csv)
        XCTAssertTrue(csv.contains("10000.00"), csv)
        XCTAssertTrue(csv.contains("40000.00"), csv)
    }

    /// A cold group cache must fall back to the row's own title, never to a blank
    /// or to a placeholder: an unblocked group that exports as "" tells the reader
    /// less than one that names itself.
    func testExportCSVKeepsTheGroupTitleWhenNothingHasRedactedIt() throws {
        BlockedContentMasking.Registry.replace(with: [])
        defer { BlockedContentMasking.Registry.replace(with: []) }

        let item = try Self.groupBalanceRow()
        let obligation = try JSONDecoder().decode(
            Obligation.self,
            from: Data(
                #"{"id":91,"source_type":2,"source_id":41,"scope_id":12,"amount":"50000.00","currency_code":"UZS","status":1,"created_at":"2026-07-26T10:00:00Z"}"#.utf8
            )
        )

        let csv = ActivityCSVExportSupport.makeCSV(
            obligations: [obligation],
            itemByObligationID: [91: item]
        )

        XCTAssertTrue(csv.contains("Studio Board"), csv)
        XCTAssertTrue(csv.contains("Aziza Karimova"), csv)
    }

    // MARK: - decodeFlexibleIntIfPresent must reach its string/double branches

    /// The tolerant branches used to be unreachable: a plain `try` on the Int
    /// branch threw the very typeMismatch that `"2"` and `2.0` produce, so the
    /// decoder failed on exactly the off-contract shapes it exists to absorb —
    /// and took the whole row (a borrow request, a cash handover) down with it.
    func testFlexibleIntDecodesTheStringAndDoubleWireShapes() throws {
        let quoted = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(#"{"id": 1, "status": "2", "initiation_type": " 1 "}"#.utf8)
        )
        XCTAssertEqual(quoted.status, 2)
        XCTAssertEqual(quoted.initiationType, 1)

        let double = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(#"{"id": 1, "status": 2.0}"#.utf8)
        )
        XCTAssertEqual(double.status, 2)
    }

    /// The shapes that always worked keep their meaning: a plain int decodes
    /// as-is, and absent or null answers nil (status 0 through the call-site
    /// `?? 0`).
    func testFlexibleIntStillDecodesPlainIntAndAbsentOrNullAsNil() throws {
        let plain = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(#"{"id": 1, "status": 2}"#.utf8)
        )
        XCTAssertEqual(plain.status, 2)
        XCTAssertNil(plain.initiationType)

        let null = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(#"{"id": 1, "status": null, "initiation_type": null}"#.utf8)
        )
        XCTAssertEqual(null.status, 0)
        XCTAssertNil(null.initiationType)
    }

    /// Garbage degrades to nil rather than failing the decode: `"abc"` parses
    /// to no int, and a fractional `2.7` would have to invent a status to
    /// become one.
    func testFlexibleIntGarbageCostsTheFieldNotTheRow() throws {
        let request = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(#"{"id": 1, "status": "abc", "initiation_type": 2.7}"#.utf8)
        )
        XCTAssertEqual(request.status, 0)
        XCTAssertNil(request.initiationType)
    }

    // MARK: - Every mapped code must have real copy in all three languages

    func testEveryMappedLocalizationKeyExistsInAllThreeLanguages() throws {
        let bundle = Bundle(for: QarzQursAppDelegate.self)
        let suiteName = "ErrorCopyParityTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let managers = LocalizationManager.Language.allCases.map { language -> (LocalizationManager.Language, LocalizationManager) in
            let manager = LocalizationManager(defaults: defaults, bundle: bundle)
            manager.language = language
            return (language, manager)
        }

        for (code, key) in Self.mappedServerCodes {
            // A code the resolver claims to map must not land on the generic line.
            XCTAssertNotEqual(
                ErrorMessageResolver.readableMessage(forServerCode: code),
                ErrorMessageResolver.fallbackMessage,
                code
            )

            var byLanguage: [LocalizationManager.Language: String] = [:]
            for (language, manager) in managers {
                let value = manager.localized(key)
                XCTAssertNotEqual(value, key, "\(key) is missing from \(language.rawValue).lproj")
                XCTAssertFalse(value.isEmpty, "\(key) is empty in \(language.rawValue).lproj")
                byLanguage[language] = value
            }

            // A missing ru/uz entry silently falls back to English, so identical
            // copy is exactly the symptom a newStrings entry that never landed has.
            XCTAssertNotEqual(
                byLanguage[.russian],
                byLanguage[.english],
                "\(key) has no Russian translation"
            )
            XCTAssertNotEqual(
                byLanguage[.uzbek],
                byLanguage[.english],
                "\(key) has no Uzbek translation"
            )
        }
    }

    /// One representative code per key `ErrorMessageResolver` maps, harvested from
    /// the resolver's own table. Aliases that share a key are covered by the first
    /// spelling — what is under test is the KEY's presence in all three catalogs.
    private static let mappedServerCodes: [(String, String)] = [
        ("auth.rate_limited", "auth_otp_rate_limited"),
        ("auth.otp_resend_cooldown", "auth_otp_cooldown"),
        ("auth.otp_attempts_exceeded", "auth_otp_attempts_exhausted"),
        ("auth.otp_invalid", "error_code_otp_invalid"),
        ("auth.phone_invalid", "error_code_phone_invalid"),
        ("auth.phone_confirmation_required", "error_code_phone_confirmation_required"),
        ("auth.user_inactive", "error_code_user_inactive"),
        ("identity.verification_required", "error_code_identity_verification_required"),
        ("identity.disabled", "auth_identity_unavailable"),
        ("identity.myid.request_failed", "auth_myid_session_failed"),
        ("identity.verification.already_completed", "auth_myid_verification_expired"),
        ("identity.profile.pinfl_conflict", "error_code_identity_pinfl_conflict"),
        ("identity.profile.pinfl_already_linked", "error_code_identity_pinfl_already_linked"),
        ("identity.profile.pinfl_required", "error_code_identity_pinfl_required"),
        ("identity.name_locked", "error_code_identity_name_locked"),
        ("legal.acceptance_required", "error_code_legal_acceptance_required"),
        ("legal.document_version_stale", "error_code_legal_terms_outdated"),
        ("pair.not_member", "error_code_no_access"),
        ("debt.participant_not_found", "error_code_not_participant"),
        ("debt.only_creator_allowed", "error_code_only_creator_allowed"),
        ("group.only_owner_allowed", "error_code_group_owner_only"),
        ("cash_loan.handover_forbidden", "error_code_lender_only"),
        ("cash_loan.receipt_forbidden", "error_code_borrower_only"),
        ("cash_payment.cancel.forbidden", "error_code_payer_only"),
        ("cash_payment.confirm.forbidden", "error_code_receiver_only"),
        ("obligation_consolidation.only_reviewer_can_decide", "error_code_reviewer_only"),
        ("group.member_not_found", "error_code_group_member_not_found"),
        ("group.member_not_active", "error_code_group_member_not_active"),
        ("group.owner_cannot_leave", "error_code_group_owner_cannot_leave"),
        ("group.already_archived", "error_code_group_already_archived"),
        ("group.leave_has_open_obligations", "error_code_group_leave_open_obligations"),
        ("group.leave_has_pending_financial_approvals", "error_code_group_leave_pending_approvals"),
        ("group.title_required", "error_code_group_title_required"),
        ("group.user_not_found", "error_code_group_user_not_found"),
        ("group.member_already_exists", "error_code_group_member_already_exists"),
        ("contact.user_already_registered", "error_code_contact_already_registered"),
        ("invites.token_invalid", "error_code_invite_invalid"),
        ("user.delete_has_open_obligations", "account_delete_open_obligations"),
        ("user.delete_has_unresolved_borrow_activity", "account_delete_unresolved_borrow_activity"),
        ("user.delete_has_pending_financial_approvals", "error_code_delete_pending_approvals"),
        ("resource_not_found", "error_code_resource_gone"),
        // `debt.not_draft` / `expense.not_draft` are deliberately absent: §0.0.3
        // retired both when DELETE stopped being gated on draft status and
        // started being gated on whether an obligation exists. The surviving
        // 409 is `delete_has_obligations`, which is mapped below.
        ("debt.delete_has_obligations", "error_code_delete_has_obligations"),
        ("debt.invalid_state", "error_code_already_finalized"),
        ("debt.not_finalized", "error_code_not_finalized"),
        ("debt.participant_decision_closed", "error_code_decision_closed"),
        ("debt.obligations_locked_by_payments", "error_code_obligations_locked_by_payments"),
        ("expense.not_settled", "error_code_expense_not_settled"),
        // §0.0.12 close, §0.0.6 forgive, §0.0.13 agreements, §0.0.2b review,
        // §0.0.4's split of `_locked` off `_closed`, and §0.0.14's split of
        // `document_already_accepted` off the hash refusals.
        ("debt.not_settled", "error_code_debt_not_settled"),
        ("debt.participant_decision_locked", "error_code_decision_locked"),
        ("expense.participant_decision_locked", "error_code_decision_locked"),
        ("obligation.only_creditor_allowed", "error_code_only_creditor_allowed"),
        ("obligation.not_open", "error_code_obligation_not_open"),
        ("obligation.forgive_not_supported", "error_code_forgive_not_supported"),
        ("agreement.not_a_party", "error_code_agreement_not_a_party"),
        ("agreement.not_found", "error_code_agreement_not_found"),
        ("agreement.participant_required", "error_code_agreement_participant_required"),
        ("expense.review_expired", "error_code_expense_review_stale"),
        ("obligation_acceptance.document_already_accepted", "error_code_document_already_accepted"),
        ("debt.participants_required", "error_code_participants_required"),
        ("expense.participants_invalid", "error_code_participants_invalid"),
        ("debt.participants_duplicate", "error_code_participants_duplicate"),
        ("debt.creditor_in_participants", "error_code_creditor_in_participants"),
        ("expense.custom_shares_sum_mismatch", "error_custom_shares_total"),
        ("expense.custom_shares_incomplete", "error_code_custom_shares_incomplete"),
        ("debt.finalized_amount_required", "error_invalid_amount"),
        ("amount.exceeds_max", "error_code_amount_exceeds_max"),
        ("amount.sub_unit_not_allowed", "error_code_amount_sub_unit_not_allowed"),
        ("expense_bundle.not_editable", "error_code_bundle_not_editable"),
        ("expense_bundle.expense_already_bundled", "error_code_bundle_expense_already_bundled"),
        ("expense_bundle.expense_missing_payment_data", "error_code_bundle_expense_incomplete"),
        ("expense_bundle.no_expenses", "error_code_bundle_empty"),
        ("expense_bundle.expenses_not_found", "error_code_bundle_expenses_not_found"),
        ("expense_bundle.scope_not_supported", "error_code_bundle_group_only"),
        ("obligation.already_settled", "payment_already_paid_subtitle"),
        ("obligation.not_payable", "error_code_obligation_not_payable"),
        ("obligation.payment_exceeds_remaining", "error_code_payment_exceeds_remaining"),
        ("payment.nothing_to_pay", "error_code_nothing_to_pay"),
        ("payment.currency_not_supported", "error_code_payment_currency_unsupported"),
        ("payment.multi_currency_not_supported", "error_code_payment_multi_currency_pick_debts"),
        ("payment.amount_too_small_after_conversion", "error_code_payment_amount_too_small"),
        ("payment.method_required", "error_code_payment_method_unsupported"),
        ("payments.direct.disabled", "error_code_payments_disabled"),
        ("obligation.idempotency_key_reused", "error_code_duplicate_request"),
        ("currency.rate_not_available", "error_code_fx_rate_unavailable"),
        ("cash_payment.cancel.invalid_state", "error_code_cash_payment_state"),
        ("cash_loan.invalid_state", "error_code_cash_loan_state"),
        ("cash_loan.document_hash_mismatch", "error_code_cash_loan_document_stale"),
        ("cash_loan.review_expired", "error_code_cash_loan_review_expired"),
        ("cash_loan.borrower_ineligible", "error_code_cash_loan_party_ineligible"),
        ("cash_loan.currency_unsupported", "error_code_cash_loan_uzs_only"),
        ("cash_loan.cross_currency_payment_not_allowed", "error_code_cash_loan_original_currency"),
        ("cash_loan.idempotency_key_reused", "error_code_duplicate_request"),
        ("obligation_acceptance.document_hash_mismatch", "error_code_acceptance_document_outdated"),
        ("obligation_consolidation.disabled", "error_code_consolidation_disabled"),
        ("obligation_consolidation.not_pending", "error_code_consolidation_not_pending"),
        ("obligation_consolidation.source_changed", "error_code_consolidation_source_changed"),
        ("obligation_consolidation.pending_exists", "error_code_consolidation_pending_exists"),
        ("obligation_consolidation.pending_cash_payment_exists", "error_code_consolidation_pending_cash"),
        ("obligation_consolidation.no_open_obligations", "error_code_consolidation_no_obligations"),
        ("obligation_consolidation.repay_exact_not_supported", "error_code_consolidation_repay_exact")
    ]
}

/// A bundled expense can never carry its own payment: attaching one refuses with
/// 409 `expense_bundle.expense_obligations_already_paid` when a payment exists and
/// deletes the per-expense obligations otherwise, and the materializer skips any
/// expense with a `bundle_id`. So `summary.total_paid` is STRUCTURALLY zero, and
/// rendering it told a fully settled bundle that nothing had ever been paid.
final class BundlePaidAmountContractTests: XCTestCase {
    func testBundleDetailWithholdsPaidFigureWhenObligationsCannotStateIt() throws {
        // The live `ListExpenseBundleObligationsController` shape: no `amount_paid`
        // and no `remaining_amount`, so an OPEN row may be untouched or part-paid
        // and the two must not be reported as the same number.
        let bundle = try Self.finalizedBundle(totalPaid: #""0.00""#)
        let obligations = try Self.obligations(
            #"[{"id":91,"from_user_id":20,"to_user_id":10,"currency_code":"UZS","amount":"540000.00","status":1,"settled_at":null},{"id":92,"from_user_id":30,"to_user_id":10,"currency_code":"UZS","amount":"280000.00","status":1,"settled_at":null}]"#
        )

        let snapshot = BundleDetailSnapshot.make(
            bundle: bundle,
            obligations: obligations,
            currentUserId: 20
        )

        // A hidden stat is recoverable; a wrong money fact is not.
        XCTAssertEqual(bundle.summary?.totalPaid, 0)
        XCTAssertNil(snapshot.paidAmountText)
    }

    func testBundleDetailReportsFullPaidAmountWhenEveryObligationIsSettled() throws {
        let bundle = try Self.finalizedBundle(totalPaid: #""0.00""#)
        // SETTLED(2) is the one state that is unambiguous without the paid columns.
        let obligations = try Self.obligations(
            #"[{"id":91,"from_user_id":20,"to_user_id":10,"currency_code":"UZS","amount":"540000.00","status":2,"settled_at":"2026-07-22T10:00:00Z"},{"id":92,"from_user_id":20,"to_user_id":10,"currency_code":"UZS","amount":"280000.00","status":2,"settled_at":"2026-07-22T10:00:00Z"}]"#
        )

        let snapshot = BundleDetailSnapshot.make(
            bundle: bundle,
            obligations: obligations,
            currentUserId: 20
        )

        XCTAssertEqual(
            snapshot.paidAmountText,
            MoneyCodec.currencyString(fromMinorUnits: 82_000_000, code: "UZS")
        )
        // A settled obligation owes nothing — without the status guard the missing
        // `remaining_amount` re-asked for the FULL amount and kept Pay alive.
        XCTAssertNil(snapshot.suggestedPayAmount)
        XCTAssertNil(snapshot.yourShareText)
    }

    private static func finalizedBundle(totalPaid: String) throws -> ExpenseBundle {
        try JSONDecoder().decode(
            ExpenseBundle.self,
            from: Data(
                #"{"id":4,"group_id":7,"creator_id":10,"title":"Trip","note":null,"status":2,"finalized_at":"2026-07-21T10:00:00Z","settled_at":null,"created_at":"2026-07-20T10:00:00Z","expenses":[{"id":1,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"UZS","planned_amount":"820000.00","split_type":1,"status":2,"total_paid":"0.00"}],"summary":{"expenses_count":1,"total_planned_amount":"820000.00","total_paid":\#(totalPaid),"totals_by_currency":[{"currency_code":"UZS","total_planned_amount":"820000.00","total_paid":\#(totalPaid)}]}}"#.utf8
            )
        )
    }

    private static func obligations(_ json: String) throws -> [ObligationSnapshot] {
        try JSONDecoder().decode([ObligationSnapshot].self, from: Data(json.utf8))
    }
}

/// §13.2 again, on the one screen where the English sentence was still being read:
/// the bundle-items endpoint refuses with a machine `code`, and one rewording (or a
/// deployment answering in the user's own language) used to collapse every conflict
/// into the generic "some expenses can't be attached" line.
@MainActor
final class BundleAddItemsErrorRoutingTests: XCTestCase {
    func testBundleAddItemsErrorRoutesThroughMachineCodeNotProse() async {
        let mapped = await Self.addItemsErrorMessage(
            body: #"{"message":"The expense's obligations already have payments.","code":"expense_bundle.expense_obligations_already_paid"}"#
        )
        XCTAssertEqual(mapped, "bundle_add_items_payments_recorded_error".localized)
        XCTAssertNotEqual(mapped, "bundle_add_items_already_bundled_error".localized)

        // An English sentence that reads like a bundle conflict but carries a code
        // this build does not map must NOT be pattern-matched back into one.
        let unmapped = await Self.addItemsErrorMessage(
            body: #"{"message":"This expense cannot be added to a bundle right now.","code":"expense_bundle.some_state_this_build_predates"}"#
        )
        // 409 has no context-free sentence, so an unmapped code there resolves to
        // the generic line. The rule under test is unchanged: prose never picks
        // the copy.
        XCTAssertEqual(unmapped, ErrorMessageResolver.fallbackMessage)
        XCTAssertNotEqual(unmapped, "bundle_add_items_ineligible_error".localized)
    }

    private static func addItemsErrorMessage(body: String) async -> String? {
        let client = APIClient(tokenStore: BundleErrorTokenStore(token: "token")) { request in
            guard let url = request.url,
                  let response = HTTPURLResponse(
                      url: url,
                      statusCode: 409,
                      httpVersion: nil,
                      headerFields: ["Content-Type": "application/json"]
                  ) else {
                throw URLError(.badServerResponse)
            }
            return (Data(body.utf8), response)
        }
        let viewModel = BundlesViewModel(groupId: 7, apiClient: client)

        let added = await viewModel.addBundleItems(bundleId: 4, expenseIds: [1])
        XCTAssertFalse(added)
        return viewModel.errorMessage
    }
}

private final class BundleErrorTokenStore: SessionTokenStore {
    private let lock = NSLock()
    private var token: String?

    var isLoggedIn: Bool { getToken() != nil }

    init(token: String?) {
        self.token = token
    }

    func saveToken(_ token: String) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        self.token = token
        return true
    }

    func getToken() -> String? {
        lock.lock()
        defer { lock.unlock() }
        return token
    }

    func clearToken() {
        lock.lock()
        defer { lock.unlock() }
        token = nil
    }
}

/// The Activity tab's `.task` re-fires on every re-entry. It used to gate its
/// auto-fetch on `obligations.isEmpty` — which is equally true of an account that
/// HAS loaded and simply has no activity — so an empty ledger re-fetched on every
/// single visit, replaying the loading skeleton and flashing the summary chips from
/// "—" to "0" each time. "Never loaded" and "loaded, and there is nothing" are
/// different facts; `hasCompletedInitialLoad` is the one the auto-fetch must read.
@MainActor
final class ActivityTabReentryTests: XCTestCase {
    func testAnEmptyLedgerStillCountsAsResolved() async {
        let viewModel = Self.makeViewModel(statusCode: 200)

        XCTAssertFalse(viewModel.hasCompletedInitialLoad, "nothing has been loaded yet")

        await viewModel.fetchObligations()

        XCTAssertTrue(viewModel.obligations.isEmpty)
        XCTAssertNil(viewModel.errorMessage)
        // The regression: empty, yet resolved. ActivityView.fetchIfNeeded() reads
        // this rather than `obligations.isEmpty`, so re-entering the tab is silent.
        XCTAssertTrue(viewModel.hasCompletedInitialLoad)
        // ActivityView derives the summary chips' "unknown" state as
        // `obligations.isEmpty && (isLoading || hasMorePages)`. With the skeleton no
        // longer replaying on re-entry, `hasMorePages` is the only thing left that
        // could pin the chips to "—" forever instead of a settled "0".
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertFalse(viewModel.hasMorePages)
    }

    func testAFailedLoadStaysRetryableOnReEntry() async {
        let viewModel = Self.makeViewModel(statusCode: 500)

        await viewModel.fetchObligations()

        // A failure must not latch, or the reader is frozen on a stale error until
        // they think to pull-to-refresh.
        XCTAssertFalse(viewModel.hasCompletedInitialLoad)
    }

    private static func makeViewModel(statusCode: Int) -> ActivityViewModel {
        let client = APIClient(tokenStore: BundleErrorTokenStore(token: "token")) { request in
            guard let url = request.url,
                  let response = HTTPURLResponse(
                      url: url,
                      statusCode: statusCode,
                      httpVersion: nil,
                      headerFields: ["Content-Type": "application/json"]
                  ) else {
                throw URLError(.badServerResponse)
            }
            guard statusCode == 200 else {
                return (Data(#"{"message":"boom","code":"server.exploded"}"#.utf8), response)
            }
            // Echo back whichever balance side was asked for; an empty page with no
            // pagination node is the real shape a brand-new account receives.
            let type = (url.query ?? "").contains("type=receive") ? "receive" : "pay"
            let body = #"{"data":{"type":"\#(type)","items":[]}}"#
            return (Data(body.utf8), response)
        }
        return ActivityViewModel(
            apiClient: client,
            balancesRepository: MeBalancesRepository(
                apiClient: client,
                tokenStore: BundleErrorTokenStore(token: "token")
            )
        )
    }
}

/// `/me/balances` sends no `created_at` — its items are obligation_id/type/title/
/// amount/currency_code/due_date/overdue/scope/source/counterparty/amounts and
/// nothing else. The projection used to substitute the moment of the fetch, so Home
/// date-stamped every row "Today" (including a three-month-old debt) and Activity's
/// day headers agreed with it. It then SORTED on that constant, which compares equal
/// for every pair, so "Recent activity" carried no recency at all.
final class ObligationProjectionDateTests: XCTestCase {
    func testProjectionNeverInventsATimestamp() throws {
        let result = ObligationProjectionSupport.makeObligations(
            payItems: [try Self.item(obligationId: 10)],
            receiveItems: [try Self.item(obligationId: 20)]
        )

        XCTAssertEqual(result.obligations.count, 2)
        for obligation in result.obligations {
            XCTAssertNil(
                DateParser.shortDateLabel(from: obligation.createdAt),
                "a row the server gave no timestamp must not resolve to a date label"
            )
        }
    }

    func testRecentActivityInterleavesBothDirectionsByServerRecency() throws {
        // The server returns each direction newest-first, so the merged feed must
        // interleave. Sorting on the PROJECTED id cannot do this: asObligation adds
        // 500_000_000 to every receive row, so that key blocks all receivables above
        // all payables — the same defect as sorting on a constant, just inverted.
        let result = ObligationProjectionSupport.makeObligations(
            payItems: [try Self.item(obligationId: 8), try Self.item(obligationId: 2)],
            receiveItems: [try Self.item(obligationId: 9), try Self.item(obligationId: 5)]
        )

        let payables = Set([8, 2].map { $0 })
        let order = result.obligations.map { obligation -> String in
            // Receive rows carry the +500_000_000 offset; recover the server id.
            let serverId = obligation.id > 500_000_000 ? obligation.id - 500_000_000 : obligation.id
            return payables.contains(serverId) ? "pay" : "receive"
        }

        XCTAssertEqual(order, ["receive", "pay", "receive", "pay"],
                       "ids 9,8,5,2 must interleave by recency, not group by direction")
    }

    private static func item(obligationId: Int) throws -> MeBalanceItem {
        try JSONDecoder().decode(
            MeBalanceItem.self,
            from: Data(#"{"obligation_id": \#(obligationId), "amount": 1000, "currency_code": "UZS"}"#.utf8)
        )
    }
}

/// The pay flow used to decide "there is nothing left to pay" by substring-matching
/// English inside `errorMessage` — which is already localized by the time it gets
/// there. The match fired in English and never in Russian or Uzbek, so one backend
/// state produced two entirely different screens; and the English one was the worse,
/// because suppressing the banner on a FAILED preview left the details stage silent.
final class PayFlowNothingToPayTests: XCTestCase {
    func testRefusalIsRecognisedByCodeNeverByProse() {
        XCTAssertTrue(PayFlowFeedbackSupport.isNothingToPayRefusal(errorCode: "payment.nothing_to_pay"))
        XCTAssertTrue(PayFlowFeedbackSupport.isNothingToPayRefusal(errorCode: "payment.no_open_obligations"))

        // The localized sentence is what `errorMessage` holds for this very refusal.
        // Feeding it in must decide nothing — that is the whole regression.
        XCTAssertFalse(
            PayFlowFeedbackSupport.isNothingToPayRefusal(errorCode: "error_code_nothing_to_pay".localized)
        )
        XCTAssertFalse(PayFlowFeedbackSupport.isNothingToPayRefusal(errorCode: nil))
        XCTAssertFalse(PayFlowFeedbackSupport.isNothingToPayRefusal(errorCode: "payment.amount_invalid"))
    }

    func testAFailedPreviewIsNotTheCalmSettledState() {
        // A failed preview carries no PayPreviewResult. It must not read as the calm
        // "already settled" state: that state suppresses the error banner, and only
        // the review stage can render the explanatory card — so on a failure the two
        // together showed the payer nothing at all.
        XCTAssertFalse(PayFlowFeedbackSupport.isNothingToPay(preview: nil))
    }
}

/// The create forms' own defaults are what a debt is actually recorded on, and the
/// view model used to contradict them: `createDebt` defaulted to
/// REPAY_EXACT/CUSTOM and `createPairDebt` to REPAY_EXACT, so a call site that
/// omitted the argument silently opened the reversing mode. Those defaults are gone
/// — both parameters are required now — and these pin the values the forms ship
/// with, which is the thing the removed defaults were supposed to agree with.
final class DebtFormDefaultsTests: XCTestCase {
    func testGroupDebtFormOpensOnCollectOnlyAndEqualSplit() {
        let draft = CreateGroupDebtDraft()
        XCTAssertEqual(draft.mode, .collectOnly)
        XCTAssertEqual(draft.splitType, .equal)
        // No creditor chosen means "the author", the historical behaviour — the
        // picker only exists to let it be something else.
        XCTAssertNil(draft.creditorId)
    }

    func testPairDebtFormOpensOnCollectOnlyAndTheyOweMe() {
        let draft = CreatePairDebtDraft()
        XCTAssertEqual(draft.mode, .collectOnly)
        XCTAssertEqual(draft.direction, .theyOweMe)
    }

    /// Naming a creditor must also drop them from the participant list: a debt
    /// where the two overlap is refused server-side (`debt.creditor_in_participants`),
    /// and `validateGroupInput` filters them out and then rejects the empty
    /// remainder.
    func testChoosingACreditorRemovesThemFromTheParticipants() {
        var draft = CreateGroupDebtDraft()
        draft.selectedMemberIds = [7, 9]
        draft.customAmountInputs = [7: "1000", 9: "2000"]

        draft.setCreditor(7)

        XCTAssertEqual(draft.creditorId, 7)
        XCTAssertEqual(draft.selectedMemberIds, [9])
        XCTAssertNil(draft.customAmountInputs[7])
        XCTAssertEqual(draft.customAmountInputs[9], "2000")
    }
}

/// An equal split is only recordable when the total divides into identical legal
/// shares — `ExpenseCreationSupport.validateInput` refuses anything else. The form
/// used to let the tap through and answer with a red banner; the draft now answers
/// before the tap and names the nearest totals that would work.
final class EqualSplitCorrectionTests: XCTestCase {
    private func draft(amount: String, others: Set<Int>) -> CreateGroupExpenseDraft {
        var draft = CreateGroupExpenseDraft()
        draft.title = "Dinner"
        draft.amount = amount
        draft.currencyCode = "UZS"
        draft.selectedMemberIds = others
        return draft
    }

    func testIndivisibleSomTotalIsRefusedBeforeTheTap() {
        // 100 000 soʻm across three people: the classic case, two thirds of all
        // 3-way splits.
        let subject = draft(amount: "100000", others: [2, 3])
        let correction = subject.equalSplitCorrection(currentUserId: 1)

        XCTAssertNotNil(correction)
        XCTAssertFalse(subject.isFormValid(currentUserId: 1))
        // Whole soʻm either side, never tiyin.
        XCTAssertEqual(correction?.lowerMinor, 9_999_900)
        XCTAssertEqual(correction?.upperMinor, 10_000_200)
        XCTAssertEqual(correction?.nearestMinor(to: 10_000_000), 9_999_900)
    }

    func testADivisibleTotalHasNoCorrectionAndPassesTheForm() {
        let subject = draft(amount: "99999", others: [2, 3])
        XCTAssertNil(subject.equalSplitCorrection(currentUserId: 1))
        XCTAssertTrue(subject.isFormValid(currentUserId: 1))
    }

    /// The currency's step is the rule, not the head count: $33 333.33 across
    /// three is exactly $11 111.11 each, while the same figure in soʻm carries
    /// 33 tiyin nobody can pay.
    func testTwoDecimalCurrencySplitsAtTheCent() {
        var subject = draft(amount: "33333.33", others: [2, 3])
        subject.currencyCode = "USD"
        XCTAssertNil(subject.equalSplitCorrection(currentUserId: 1))

        subject.currencyCode = "UZS"
        XCTAssertNotNil(subject.equalSplitCorrection(currentUserId: 1))
    }
}

// MARK: - A 401 from an upstream service must not sign the user out

/// The bug: MyID answers 401 to every credential problem OUR SERVER has with it
/// (wrong `MYID_CLIENT_ID`/`SECRET`, a stale cached provider token), `MyIdGateway`
/// re-emits any sub-500 status verbatim, and `APIClient` read the bare 401 as
/// "this user's bearer is dead" — wiping the Keychain and resetting onboarding to
/// the phone screen. The user was signed out because a foreign service rejected
/// credentials they do not own, and the failing step said nothing at all.
final class UpstreamUnauthorizedTests: XCTestCase {

    private func client(
        status: Int,
        body: String,
        tokenStore: UpstreamAuthTokenStore
    ) -> APIClient {
        APIClient(tokenStore: tokenStore) { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body.utf8), response)
        }
    }

    /// The regression under test: an upstream 401 keeps the session and surfaces
    /// the server's own code, so the MyID step can say what happened.
    func testAnUpstreamMyIDFailureKeepsTheSessionAndReportsTheCode() async {
        let store = UpstreamAuthTokenStore(token: "live-token")
        let expired = expectation(forNotification: .apiSessionExpired, object: nil)
        expired.isInverted = true

        let subject = client(
            status: 401,
            body: #"{"message":"Incorrect client_id or client_secret","code":"identity.myid.request_failed"}"#,
            tokenStore: store
        )

        do {
            let _: APIResponse<MyIDSessionPayload> = try await subject.request(.myIDSession, method: "POST")
            XCTFail("expected the upstream failure to surface")
        } catch {
            guard case APIError.serverError(let payload) = error else {
                return XCTFail("expected a serverError, got \(error)")
            }
            XCTAssertEqual(payload.code, "identity.myid.request_failed")
        }

        await fulfillment(of: [expired], timeout: 0.2)
        XCTAssertEqual(store.getToken(), "live-token", "a provider's 401 must not clear the bearer")
    }

    /// The half that must NOT change: our own authenticator's 401 still ends the
    /// session. Laravel renders it as exactly this shape.
    func testOurOwnUnauthenticatedStillEndsTheSession() async {
        let store = UpstreamAuthTokenStore(token: "dead-token")
        let expired = expectation(forNotification: .apiSessionExpired, object: nil)

        let subject = client(
            status: 401,
            body: #"{"message":"Unauthenticated.","code":"unauthenticated"}"#,
            tokenStore: store
        )

        do {
            let _: APIResponse<MyIDSessionPayload> = try await subject.request(.myIDSession, method: "POST")
            XCTFail("expected unauthorized")
        } catch {
            guard case APIError.unauthorized = error else {
                return XCTFail("expected unauthorized, got \(error)")
            }
        }

        await fulfillment(of: [expired], timeout: 1)
        XCTAssertNil(store.getToken(), "a real session expiry must still clear the bearer")
    }

    /// A 401 with no code at all — a proxy or an error page — keeps the old
    /// conservative behaviour: assume the session died.
    func testACodelessUnauthorizedStillEndsTheSession() async {
        let store = UpstreamAuthTokenStore(token: "dead-token")

        let subject = client(status: 401, body: "<html>401</html>", tokenStore: store)

        do {
            let _: APIResponse<MyIDSessionPayload> = try await subject.request(.myIDSession, method: "POST")
            XCTFail("expected unauthorized")
        } catch {
            guard case APIError.unauthorized = error else {
                return XCTFail("expected unauthorized, got \(error)")
            }
        }

        XCTAssertNil(store.getToken())
    }
}

private final class UpstreamAuthTokenStore: SessionTokenStore {
    private let lock = NSLock()
    private var token: String?

    var isLoggedIn: Bool { getToken() != nil }

    init(token: String?) { self.token = token }

    func saveToken(_ token: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        self.token = token
        return true
    }

    func getToken() -> String? {
        lock.lock(); defer { lock.unlock() }
        return token
    }

    func clearToken() {
        lock.lock(); defer { lock.unlock() }
        token = nil
    }
}

/// §0.0.2c — a participant who was still PENDING when a bundle was finalized, and
/// accepts afterwards, now gets their own obligation against the BUNDLE rather
/// than a silently absorbed share. "A bundle can hold more than one obligation
/// between the same two people," and `/me/balances` rows are per obligation, so
/// two of them can share one `source_type`/`source_id`.
final class PayTargetAggregationTests: XCTestCase {
    private func balanceItems(_ json: String) throws -> [MeBalanceItem] {
        try JSONDecoder().decode([MeBalanceItem].self, from: Data(json.utf8))
    }

    func testTwoObligationsOnOneSourceAreSummedNotMaxed() throws {
        // Same bundle, same creditor, same currency — the §0.0.2c shape.
        let items = try balanceItems(#"""
        [
          {"obligation_id":91,"type":"pay","title":"Trip","amount":"40000.00","currency_code":"UZS",
           "scope":{"type":1,"id":7},"source":{"type":3,"id":12,"title":"Trip"},
           "counterparty":{"user_id":45,"full_name":"Bekzod"},
           "amounts":{"total":"40000.00","paid":"0.00","remaining":"40000.00"},
           "created_at":"2026-08-01T10:00:00+00:00"},
          {"obligation_id":92,"type":"pay","title":"Trip","amount":"10000.00","currency_code":"UZS",
           "scope":{"type":1,"id":7},"source":{"type":3,"id":12,"title":"Trip"},
           "counterparty":{"user_id":45,"full_name":"Bekzod"},
           "amounts":{"total":"10000.00","paid":"0.00","remaining":"10000.00"},
           "created_at":"2026-08-11T10:00:00+00:00"}
        ]
        """#)

        let options = PayTargetOptionsSupport.build(from: items, selection: .scope(.group(7)))
        XCTAssertEqual(options.count, 1, "one source is one thing to pay")
        let option = try XCTUnwrap(options.first)

        // `POST /pay {source_type: 3, source_id: 12}` settles BOTH, so the figure
        // beside the row has to be their total. Keeping the larger row named
        // 40 000 while the tap requested 50 000.
        XCTAssertEqual(option.remainingAmount, 5_000_000)
        XCTAssertEqual(option.obligationCount, 2)
        XCTAssertEqual(option.counterpartyName, "Bekzod", "both rows agree on the creditor")
    }

    /// Two currencies on one source are two different things to pay — the amount
    /// field is interpreted in one currency at a time — so they must not fold.
    func testTwoCurrenciesOnOneSourceStayApart() throws {
        let items = try balanceItems(#"""
        [
          {"obligation_id":91,"type":"pay","title":"Trip","amount":"40000.00","currency_code":"UZS",
           "scope":{"type":1,"id":7},"source":{"type":3,"id":12,"title":"Trip"},
           "amounts":{"total":"40000.00","paid":"0.00","remaining":"40000.00"}},
          {"obligation_id":92,"type":"pay","title":"Trip","amount":"10.00","currency_code":"USD",
           "scope":{"type":1,"id":7},"source":{"type":3,"id":12,"title":"Trip"},
           "amounts":{"total":"10.00","paid":"0.00","remaining":"10.00"}}
        ]
        """#)

        let options = PayTargetOptionsSupport.build(from: items, selection: .scope(.group(7)))
        XCTAssertEqual(options.count, 2)
        XCTAssertEqual(Set(options.map(\.currencyCode)), ["UZS", "USD"])
        XCTAssertEqual(Set(options.map(\.id)).count, 2, "ids must stay unique for the picker")
    }

    /// When the two rows name different creditors, the total covers both and no
    /// single name is honest beside it.
    func testACreditorNameIsDroppedOnceTheRowsDisagree() throws {
        let items = try balanceItems(#"""
        [
          {"obligation_id":91,"type":"pay","title":"Trip","amount":"40000.00","currency_code":"UZS",
           "scope":{"type":1,"id":7},"source":{"type":3,"id":12,"title":"Trip"},
           "counterparty":{"user_id":45,"full_name":"Bekzod"},
           "amounts":{"total":"40000.00","paid":"0.00","remaining":"40000.00"}},
          {"obligation_id":92,"type":"pay","title":"Trip","amount":"10000.00","currency_code":"UZS",
           "scope":{"type":1,"id":7},"source":{"type":3,"id":12,"title":"Trip"},
           "counterparty":{"user_id":46,"full_name":"Aziza"},
           "amounts":{"total":"10000.00","paid":"0.00","remaining":"10000.00"}}
        ]
        """#)

        let option = try XCTUnwrap(PayTargetOptionsSupport.build(from: items, selection: .scope(.group(7))).first)
        XCTAssertEqual(option.remainingAmount, 5_000_000)
        XCTAssertNil(option.counterpartyName)
    }

    // MARK: - The sign-out purge must not take the notebook migration's key

    /// `POST /me/ledger-entries` has no server-side `client_ref` dedupe, so the
    /// persisted idempotency key is the only thing standing between a lost 201
    /// and a second copy of the row. The migrate intent already names the user
    /// and the server scopes idempotency per (user_id, key), so keeping it can
    /// never replay into the next account — while dropping it duplicates a
    /// notebook row for anyone who signs out between the lost 201 and the retry.
    func testSignOutPurgeKeepsTheUserScopedMigrationKeyOnly() throws {
        let suiteName = "CashLoanIdempotencyKeepPrefix.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = CashLoanIdempotencyStore(defaults: defaults)

        let migrateIntent = "ledger-migrate|v1|7|row--1"
        let handoverIntent = "cash-handover|confirm|55"
        let migrateKey = store.key(for: migrateIntent)
        let handoverKey = store.key(for: handoverIntent)

        store.clearAll(keepingPrefix: "ledger-migrate|")

        XCTAssertEqual(
            store.key(for: migrateIntent),
            migrateKey,
            "the retry after a lost 201 must present the same key"
        )
        XCTAssertNotEqual(
            store.key(for: handoverIntent),
            handoverKey,
            "everything not namespaced by user must still go with the session"
        )
    }

    /// The no-argument form is unchanged for every other caller.
    func testClearAllWithoutAPrefixStillDropsEveryKey() throws {
        let suiteName = "CashLoanIdempotencyClearAll.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = CashLoanIdempotencyStore(defaults: defaults)

        let migrateIntent = "ledger-migrate|v1|7|row--1"
        let migrateKey = store.key(for: migrateIntent)

        store.clearAll()

        XCTAssertNotEqual(store.key(for: migrateIntent), migrateKey)
    }

    /// Only the kept prefix survives — a purge that matched nothing must leave
    /// nothing behind either.
    func testKeepingAPrefixNothingMatchesClearsTheStoreCompletely() throws {
        let suiteName = "CashLoanIdempotencyKeepNothing.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let store = CashLoanIdempotencyStore(defaults: defaults)

        let handoverIntent = "cash-handover|confirm|55"
        let handoverKey = store.key(for: handoverIntent)

        store.clearAll(keepingPrefix: "ledger-migrate|")

        XCTAssertNotEqual(store.key(for: handoverIntent), handoverKey)
    }

    // MARK: - Account deletion with no id must still remove the notebook

    /// `deleteAccount` reads the id before its round trip precisely because a
    /// concurrent 401 can null the session out — but when it comes back nil
    /// anyway, the purge used to return silently and leave a file of
    /// counterparty names, phone numbers and amounts on a device whose owner
    /// was told it was deleted. The notebook is per-install, so with no id to
    /// name, the whole tree goes.
    func testPurgingWithNoUserIdRemovesTheWholeNotebookTree() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("NotebookPurge.\(UUID().uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: root) }
        let notebook = LocalLedgerNotebook(rootDirectory: root)

        _ = try await notebook.create(
            userId: 7,
            counterpartyName: "Karim",
            counterpartyPhone: nil,
            direction: .theyOweMe,
            amountMinor: 200_000,
            currency: "UZS",
            dueDate: nil,
            note: nil
        )
        let beforePurge = await notebook.entries(userId: 7)
        XCTAssertEqual(beforePurge.count, 1)

        await notebook.purge(userId: nil)

        let afterPurge = await notebook.entries(userId: 7)
        XCTAssertTrue(afterPurge.isEmpty)
        XCTAssertFalse(fileManager.fileExists(atPath: root.path))
    }

    /// …and a named id still removes only that account's directory.
    func testPurgingANamedUserLeavesOtherNotebooksAlone() async throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory
            .appendingPathComponent("NotebookPurgeScoped.\(UUID().uuidString)", isDirectory: true)
        defer { try? fileManager.removeItem(at: root) }
        let notebook = LocalLedgerNotebook(rootDirectory: root)

        for userId in [7, 8] {
            _ = try await notebook.create(
                userId: userId,
                counterpartyName: "Karim",
                counterpartyPhone: nil,
                direction: .theyOweMe,
                amountMinor: 200_000,
                currency: "UZS",
                dueDate: nil,
                note: nil
            )
        }

        await notebook.purge(userId: 7)

        let purged = await notebook.entries(userId: 7)
        let kept = await notebook.entries(userId: 8)
        XCTAssertTrue(purged.isEmpty)
        XCTAssertEqual(kept.count, 1)
    }
}

/// The session scope — the user id every per-user store on this device is keyed
/// by — and the onboarding steps that live behind MyID.
///
/// The private notebook (§4) and the offline snapshots (§7) are both refused
/// without an id, and the only id the app had was `/me`'s: a value a cold launch
/// does not hold yet and an offline launch never receives, so a user's own rows
/// read as empty for the whole session.
final class SessionScopeAuditFixesTests: XCTestCase {

    private static let sessionUserIdKey = "session_user_id"
    private static let onboardingCompleteKey = "onboarding_completed"

    /// `/me` for an account that has just passed MyID — every field
    /// `User.hasStrongMyIDProof` demands, exactly as `MeController` emits them for
    /// an identity-verified token.
    private static let verifiedMeBody = #"""
    {"id":9,"phone":"998901234567","identification":{"status":2,"provider":"myid","pinfl":"12345678901234","identified_at":"2026-08-13T10:00:00+00:00","requires_identification":false}}
    """#

    @MainActor
    private func makeAppState(
        defaults: UserDefaults,
        token: String?,
        respond: @escaping (String) throws -> (Int, String)
    ) -> AppState {
        let tokenStore = SessionScopeTokenStore(token: token)
        let client = APIClient(tokenStore: tokenStore) { request in
            let (status, body) = try respond(request.url?.path ?? "")
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: status,
                httpVersion: nil,
                headerFields: nil
            )!
            return (Data(body.utf8), response)
        }
        return AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: SessionScopePushController(),
            realtimeService: SessionScopeRealtimeController(),
            defaults: defaults
        )
    }

    private func makeDefaults(_ name: String) throws -> (UserDefaults, String) {
        let suiteName = "\(name).\(UUID().uuidString)"
        return (try XCTUnwrap(UserDefaults(suiteName: suiteName)), suiteName)
    }

    /// Offline, on a launch whose `/me` cannot answer: `currentUser` stays nil for
    /// the whole process, and the notebook must still know whose rows to read.
    @MainActor
    func testTheScopeIdSurvivesALaunchWhoseMeNeverAnswers() throws {
        let (defaults, suiteName) = try makeDefaults("SessionScopeOffline")
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(true, forKey: Self.onboardingCompleteKey)
        defaults.set(42, forKey: Self.sessionUserIdKey)

        let appState = makeAppState(defaults: defaults, token: "live-token") { _ in
            throw URLError(.notConnectedToInternet)
        }

        XCTAssertNil(appState.currentUser, "a token alone names no user")
        XCTAssertEqual(appState.lastKnownUserId, 42)
        XCTAssertEqual(appState.sessionUserId, 42, "the notebook and the snapshots are scoped by this")
    }

    /// …and the signed-out launch must not inherit it, whatever is on disk.
    @MainActor
    func testASignedOutLaunchClaimsNoScopeId() throws {
        let (defaults, suiteName) = try makeDefaults("SessionScopeSignedOut")
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(77, forKey: Self.sessionUserIdKey)

        let appState = makeAppState(defaults: defaults, token: nil) { _ in (200, "{}") }

        XCTAssertNil(appState.sessionUserId)
        XCTAssertNil(appState.lastKnownUserId)
    }

    @MainActor
    func testSigningInRemembersTheScopeIdForTheNextLaunch() throws {
        let (defaults, suiteName) = try makeDefaults("SessionScopeLogin")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let appState = makeAppState(defaults: defaults, token: nil) { _ in (200, "{}") }
        let user = User(id: 7, phone: "998901234567", firstName: nil, lastName: nil, role: nil, status: nil)

        XCTAssertTrue(appState.login(token: "token", user: user))

        XCTAssertEqual(defaults.object(forKey: Self.sessionUserIdKey) as? Int, 7)
        XCTAssertEqual(appState.sessionUserId, 7)
    }

    /// One account's id must never be readable from the next session — it is the
    /// key the next session's notebook would be restored under.
    @MainActor
    func testSigningOutTakesTheScopeIdWithIt() async throws {
        let (defaults, suiteName) = try makeDefaults("SessionScopeLogout")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let appState = makeAppState(defaults: defaults, token: nil) { _ in (200, "{}") }
        let user = User(id: 7, phone: "998901234567", firstName: nil, lastName: nil, role: nil, status: nil)
        XCTAssertTrue(appState.login(token: "token", user: user))
        XCTAssertEqual(appState.sessionUserId, 7)

        await appState.logout()

        XCTAssertNil(defaults.object(forKey: Self.sessionUserIdKey))
        XCTAssertNil(appState.sessionUserId)
    }

    /// `completeMyID` resumes onboarding at step 5 and then refreshes `/me`. That
    /// `/me` carries full MyID proof by definition, and the promotion it used to
    /// trigger swapped the signup for the main tabs mid-flow — so the display-name
    /// step and the contacts-sync step never rendered for any real MyID signup.
    @MainActor
    func testAPostMyIDOnboardingResumeIsNotPromotedByItsOwnProof() async throws {
        let (defaults, suiteName) = try makeDefaults("SessionScopePostMyID")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let appState = makeAppState(defaults: defaults, token: nil) { path in
            path.hasSuffix("/me") ? (200, Self.verifiedMeBody) : (200, "{}")
        }
        let user = User(id: 9, phone: "998901234567", firstName: nil, lastName: nil, role: nil, status: nil)
        XCTAssertTrue(
            appState.beginOnboardingSession(token: "rotated-token", user: user, resumeStep: 5)
        )

        let refreshed = await appState.refreshCurrentUser()

        XCTAssertEqual(
            refreshed?.hasStrongMyIDProof,
            true,
            "the fixture has to be the proof the real backend sends, or this proves nothing"
        )
        XCTAssertFalse(appState.isOnboardingComplete, "steps 5 and 6 are still ahead")
        XCTAssertEqual(appState.onboardingResumeStep, 5)
    }

    /// The promotion this guard must keep: `verifyOTP` resumes at step 3, and a
    /// returning already-verified user has to land in the app rather than be sent
    /// back through a signup they finished long ago.
    @MainActor
    func testAPreMyIDOnboardingResumeIsStillPromotedByAVerifiedMe() async throws {
        let (defaults, suiteName) = try makeDefaults("SessionScopePreMyID")
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let appState = makeAppState(defaults: defaults, token: nil) { path in
            path.hasSuffix("/me") ? (200, Self.verifiedMeBody) : (200, "{}")
        }
        let user = User(id: 9, phone: "998901234567", firstName: nil, lastName: nil, role: nil, status: nil)
        XCTAssertTrue(
            appState.beginOnboardingSession(token: "phone-token", user: user, resumeStep: 3)
        )

        await appState.refreshCurrentUser()

        XCTAssertTrue(appState.isOnboardingComplete)
        XCTAssertNil(appState.onboardingResumeStep)
    }
}

/// The overlay window shows one protection at a time and keeps the live view only
/// while the content it is asked for does not change. So the order of the two tests
/// is the whole contract: a locked app that backgrounds must stay on `.lock`, or the
/// `AppLockView` is torn down and rebuilt on every round trip through the switcher.
@MainActor
final class AppScreenProtectionOrderTests: XCTestCase {

    func testAnActiveLockOutranksTheBackgroundShield() {
        XCTAssertEqual(
            AppScreenProtection.resolve(
                phase: .background,
                shouldProtectAuthenticatedContent: true,
                isLaunchOverlayVisible: false
            ),
            .lock
        )
    }

    func testALockedAppKeepsTheSameContentAcrossAWholeBackgroundRoundTrip() {
        let phases: [ScenePhase] = [.active, .inactive, .background, .inactive, .active]
        let contents = phases.map {
            AppScreenProtection.resolve(
                phase: $0,
                shouldProtectAuthenticatedContent: true,
                isLaunchOverlayVisible: false
            )
        }

        for (phase, content) in zip(phases, contents) {
            XCTAssertEqual(content, .lock, "\(phase) must not swap out the live lock view")
        }
    }

    func testBackgroundStillRaisesTheShieldWhenNoLockIsDue() {
        XCTAssertEqual(
            AppScreenProtection.resolve(
                phase: .background,
                shouldProtectAuthenticatedContent: false,
                isLaunchOverlayVisible: false
            ),
            .shield
        )
    }

    /// The lock is not shown over the launch overlay, so a cold launch that
    /// backgrounds mid-animation must still be covered by the shield.
    func testTheLaunchOverlayDefersToTheShieldNotToTheLock() {
        XCTAssertEqual(
            AppScreenProtection.resolve(
                phase: .background,
                shouldProtectAuthenticatedContent: true,
                isLaunchOverlayVisible: true
            ),
            .shield
        )
        XCTAssertNil(
            AppScreenProtection.resolve(
                phase: .active,
                shouldProtectAuthenticatedContent: true,
                isLaunchOverlayVisible: true
            )
        )
    }

    func testAnUnlockedForegroundAppIsCoveredByNothing() {
        for phase in [ScenePhase.active, .inactive] {
            XCTAssertNil(
                AppScreenProtection.resolve(
                    phase: phase,
                    shouldProtectAuthenticatedContent: false,
                    isLaunchOverlayVisible: false
                )
            )
        }
    }

    /// The manager is what feeds `shouldProtectAuthenticatedContent`, and it locks on
    /// the same `.background` that used to hand the window to the shield — so the two
    /// halves are checked together, not just the pure resolver in isolation.
    func testBackgroundingAFaceIDSessionResolvesToTheLockNotTheShield() {
        let manager = AppLockManager()
        manager.prepareAtLaunch(isLoggedIn: true, isFaceIDEnabled: true)
        manager.handleScenePhaseChange(.active, isLoggedIn: true, isFaceIDEnabled: true)

        manager.handleScenePhaseChange(.background, isLoggedIn: true, isFaceIDEnabled: true)

        XCTAssertEqual(
            AppScreenProtection.resolve(
                phase: .background,
                shouldProtectAuthenticatedContent: manager.shouldProtectAuthenticatedContent(
                    isLoggedIn: true,
                    isFaceIDEnabled: true
                ),
                isLaunchOverlayVisible: false
            ),
            .lock
        )
    }
}

private final class SessionScopeTokenStore: SessionTokenStore {
    private let lock = NSLock()
    private var token: String?

    var isLoggedIn: Bool { getToken() != nil }

    init(token: String?) { self.token = token }

    func saveToken(_ token: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        self.token = token
        return true
    }

    func getToken() -> String? {
        lock.lock(); defer { lock.unlock() }
        return token
    }

    func clearToken() {
        lock.lock(); defer { lock.unlock() }
        token = nil
    }
}

private final class SessionScopePushController: PushNotificationControlling {
    private(set) var currentUserId: Int?

    func handleSessionActivated() {}

    func handleSessionWillEnd(unregisterFromBackend: Bool) async {}

    func syncCurrentUserId(_ userId: Int?) {
        currentUserId = userId
    }

    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void) {}
}

private final class SessionScopeRealtimeController: RealtimeControlling {
    @MainActor
    func start(userId: Int, token: String) {}

    @MainActor
    func stop() {}
}
