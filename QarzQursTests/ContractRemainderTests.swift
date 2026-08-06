import XCTest
@testable import Qarz_Qurs

/// The behaviours the 2026-08-05 contract remainder changed, pinned at the point
/// where getting them wrong costs the user money, an MyID attempt, or a dead end.
final class ContractRemainderTests: XCTestCase {

    // MARK: - M3, a suspended account must not be told to verify

    /// A SUSPENDED account signs in and can even complete MyID and be handed an
    /// identity-verified token, but `IdentitySessionAccess.php:16-29` requires
    /// ACTIVE — so `/me` keeps reporting `requires_identification: true`. Reading
    /// only that flag is what made the loop: every gated call 403s, each 403
    /// reopens MyID, MyID succeeds, nothing changes.
    func testSuspendedAccountResolvesToRestrictedNotRequired() throws {
        let suspended = try Self.user(status: 3, requiresIdentification: true)
        XCTAssertEqual(suspended.accountRestriction, .suspended)
        XCTAssertEqual(suspended.identityAccessState, .accountRestricted)
        XCTAssertNotEqual(suspended.identityAccessState, .required)

        // The same payload on an ACTIVE account is an ordinary "go and verify".
        let active = try Self.user(status: 1, requiresIdentification: true)
        XCTAssertNil(active.accountRestriction)
        XCTAssertEqual(active.identityAccessState, .required)
    }

    /// Blocked and deleted are refusals too, and a verified identification must
    /// not talk any of them past the gate.
    func testEveryNonActiveStatusIsRestrictedEvenWhenVerified() throws {
        for status in [2, 3, 4] {
            let user = try Self.user(status: status, requiresIdentification: false)
            XCTAssertEqual(
                user.identityAccessState,
                .accountRestricted,
                "status \(status)"
            )
        }
    }

    // MARK: - L12, legal pages follow the app language

    /// `routes/web.php:15-18` serves `/{page}/{locale?}` and both controllers
    /// `abort_unless(in_array($locale, ['en','ru','uz']))`, so only those three
    /// may ever be appended. English is the bare path the route already defaults
    /// to.
    func testLegalPageURLsFollowTheSelectedLanguage() {
        XCTAssertEqual(
            ProfileLegalSupport.pageURL(path: "privacy", language: .english).absoluteString,
            "https://qarz-qurs.uz/privacy"
        )
        XCTAssertEqual(
            ProfileLegalSupport.pageURL(path: "privacy", language: .russian).absoluteString,
            "https://qarz-qurs.uz/privacy/ru"
        )
        XCTAssertEqual(
            ProfileLegalSupport.pageURL(path: "support", language: .uzbek).absoluteString,
            "https://qarz-qurs.uz/support/uz"
        )
    }

    // MARK: - Cash-loan commit outcome

    /// A bare success flag cannot separate "the write may have landed, hold the
    /// token so a retry replays it" from "the server is done with this token".
    /// Choosing wrong either records the same cash twice or strands the sheet on
    /// a document that will never be accepted.
    func testReviewTokenLifecycleCodesEndTheReview() {
        let spent = [
            "cash_loan.review_not_found",
            "cash_loan.review_expired",
            "cash_loan.review_already_used",
            "cash_loan.reviewed_document_missing",
            "cash_loan.agreement_terms_changed"
        ]
        for code in spent {
            XCTAssertEqual(
                PairDetailViewModel.commitOutcome(forFailureCode: code),
                .reviewSpent,
                code
            )
        }

        // A timeout, a 429 or a 5xx says nothing about the token, and the same
        // token is the only thing that reproduces the same `Idempotency-Key`.
        for code in ["cash_loan.invalid_state", "server_error", nil] as [String?] {
            XCTAssertEqual(
                PairDetailViewModel.commitOutcome(forFailureCode: code),
                .retryable,
                code ?? "nil"
            )
        }
    }

    // MARK: - Error copy that used to be missing

    /// Each of these was reachable and rendered as a generic sentence, which on
    /// an identity or cash-loan wall is advice that is affirmatively wrong.
    func testPreviouslyGenericCodesNowResolveToTheirOwnCopy() {
        let mappings: [(String, String)] = [
            ("auth.sms_not_configured", "error_code_otp_delivery_failed"),
            ("auth.sms_driver_unsafe", "error_code_otp_delivery_failed"),
            ("identity.verification.session_mismatch", "auth_myid_start_over"),
            // Split off `session_mismatch` deliberately. Of the three server
            // throw sites for this code, two are unreachable defensive guards
            // and the reachable one is in the MyID gateway, firing on a
            // malformed upstream response (handoff §0.0 ask 8) — so the session
            // is not spent and "start over" cost a MyID attempt for nothing.
            ("identity.verification.session_binding_missing", "auth_myid_upstream_retry"),
            ("identity.verification.session_not_closed", "auth_myid_session_not_closed"),
            ("identity.verification.subject_mismatch", "auth_myid_details_mismatch"),
            ("identity.profile.existing_pinfl_missing", "error_code_identity_pinfl_missing")
        ]
        for (code, key) in mappings {
            XCTAssertEqual(
                ErrorMessageResolver.readableMessage(forServerCode: code),
                key.localized,
                code
            )
            XCTAssertNotEqual(
                ErrorMessageResolver.readableMessage(forServerCode: code),
                "unknown_error_message".localized,
                code
            )
        }
    }

    /// The 502 family stays generic on purpose: MyID itself misbehaved, and no
    /// instruction the app can give changes that.
    func testUpstreamMyIDFailuresAreNotGivenActionableCopy() {
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(forServerCode: "identity.myid.connection_failed"),
            "auth_myid_session_failed".localized
        )
    }

    // MARK: - MyID session lifecycle

    /// An upstream MyID failure arrives after the SDK has already completed a scan
    /// and spent its one-time code, so the session cannot be relaunched — the
    /// vendor refuses it immediately with error 103. Only `session_not_closed`
    /// keeps its session, because there the instruction is to wait rather than to
    /// start over.
    func testUpstreamMyIDFailuresRetireTheSDKSession() {
        for code in [
            "identity.myid.request_failed",
            "identity.myid.connection_failed",
            "identity.myid.inconsistent_profile",
            "identity.myid.invalid_pinfl"
        ] {
            XCTAssertTrue(
                AuthViewModel.completionFailureRetiresSession(rawCode: code),
                code
            )
        }

        XCTAssertFalse(
            AuthViewModel.completionFailureRetiresSession(
                rawCode: "identity.verification.session_not_closed"
            )
        )
    }

    // MARK: - Helpers

    private static func user(status: Int, requiresIdentification: Bool) throws -> User {
        let json = """
        {"id":7,"phone":"998901234567","role":"user","status":\(status),
         "identification":{"status":\(requiresIdentification ? 1 : 2),
           "requires_identification":\(requiresIdentification)}}
        """
        return try JSONDecoder().decode(User.self, from: Data(json.utf8))
    }
}
