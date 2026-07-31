import XCTest
@testable import Qarz_Qurs

final class BackendContractHardeningTests: XCTestCase {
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
