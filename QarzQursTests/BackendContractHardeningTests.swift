import XCTest
@testable import Qarz_Qurs

final class BackendContractHardeningTests: XCTestCase {
    func testEveryEndpointHasTheBackendIdentityClassification() {
        let availableWithoutVerifiedIdentity: [APIEndpoints.Path] = [
            .requestOTP,
            .verifyOTP,
            .legalRequired(context: "auth"),
            .legalAcceptances,
            .myIDSession,
            .myIDComplete(verificationId: "verification"),
            .enums,
            .logout,
            .me,
            .meBalances(type: .receive),
            .updateName,
            .deleteAccount,
            .contacts,
            .syncContacts,
            .inviteContact,
            .registerDevice,
            .unregisterDevice,
            .acceptInvite
        ]

        let requiresVerifiedIdentity: [APIEndpoints.Path] = [
            .users(search: "998"),
            .groups(),
            .group(id: 1),
            .groupMembers(groupId: 1),
            .addGroupMembers(groupId: 1),
            .leaveGroup(groupId: 1),
            .archiveGroup(groupId: 1),
            .listExpenses(groupId: 1),
            .createExpense(groupId: 1),
            .expense(groupId: 1, expenseId: 2),
            .groupExpensePayments(groupId: 1, expenseId: 2),
            .finalizeExpense(groupId: 1, expenseId: 2),
            .expenseParticipantDecision(groupId: 1, expenseId: 2),
            .closeExpense(groupId: 1, expenseId: 2),
            .listDebts(groupId: 1),
            .createDebt(groupId: 1),
            .debtDetails(groupId: 1, debtId: 2),
            .finalizeDebt(groupId: 1, debtId: 2),
            .debtParticipantDecision(groupId: 1, debtId: 2),
            .cancelDebt(groupId: 1, debtId: 2),
            .listBundles(groupId: 1),
            .createBundle(groupId: 1),
            .bundle(groupId: 1, bundleId: 2),
            .finalizeBundle(groupId: 1, bundleId: 2),
            .bundleItems(groupId: 1, bundleId: 2),
            .bundleObligations(groupId: 1, bundleId: 2),
            .groupPayPreview(groupId: 1),
            .groupPayExecute(groupId: 1),
            .pairs(),
            .pair(id: 1),
            .pairWith(userId: 2),
            .pairDue(pairId: 1),
            .pairHistory(pairId: 1),
            .listPairExpenses(pairId: 1),
            .createPairExpense(pairId: 1),
            .pairExpense(pairId: 1, expenseId: 2),
            .pairExpensePayments(pairId: 1, expenseId: 2),
            .finalizePairExpense(pairId: 1, expenseId: 2),
            .pairExpenseParticipantDecision(pairId: 1, expenseId: 2),
            .closePairExpense(pairId: 1, expenseId: 2),
            .listPairDebts(pairId: 1),
            .createPairDebt(pairId: 1),
            .pairDebt(pairId: 1, debtId: 2),
            .finalizePairDebt(pairId: 1, debtId: 2),
            .pairDebtParticipantDecision(pairId: 1, debtId: 2),
            .cancelPairDebt(pairId: 1, debtId: 2),
            .listBorrowRequests(pairId: 1),
            .createBorrowRequest(pairId: 1),
            .borrowRequest(pairId: 1, borrowRequestId: 2),
            .borrowRequestDecision(pairId: 1, borrowRequestId: 2),
            .borrowRequestDisbursements(pairId: 1, borrowRequestId: 2),
            .cancelBorrowRequestDisbursement(pairId: 1, borrowRequestId: 2),
            .borrowRequestCashHandover(pairId: 1, borrowRequestId: 2),
            .borrowRequestCashReceipt(pairId: 1, borrowRequestId: 2),
            .borrowRequestCashDispute(pairId: 1, borrowRequestId: 2),
            .pairConsolidationPreview(pairId: 1),
            .pairConsolidations(pairId: 1),
            .pairConsolidation(pairId: 1, proposalId: 2),
            .pairConsolidationDecision(pairId: 1, proposalId: 2),
            .pairPayPreview(pairId: 1),
            .pairPayExecute(pairId: 1),
            .unifiedPayPreview,
            .unifiedPayExecute,
            .confirmCashPaymentRequest(id: 1),
            .cancelCashPaymentRequest(id: 1),
            .disputeCashPaymentRequest(id: 1)
        ]

        XCTAssertEqual(availableWithoutVerifiedIdentity.count, 18)
        XCTAssertEqual(requiresVerifiedIdentity.count, 66)
        availableWithoutVerifiedIdentity.forEach {
            XCTAssertFalse($0.requiresVerifiedIdentity, "\($0.string) must remain available before MyID")
        }
        requiresVerifiedIdentity.forEach {
            XCTAssertTrue($0.requiresVerifiedIdentity, "\($0.string) must require verified MyID")
        }
    }

    func testPreviouslyMissingBackendCodesResolveLocalizedCopy() {
        let mappings: [(code: String, key: String)] = [
            ("auth.otp_delivery_failed", "error_code_otp_delivery_failed"),
            ("auth.otp_delivery_unconfigured", "error_code_otp_delivery_failed"),
            ("borrow_request.decision.invalid", "error_code_decision_invalid"),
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

        XCTAssertEqual(mappings.count, 23)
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
}
