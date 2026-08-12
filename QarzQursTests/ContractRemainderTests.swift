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
    /// vendor refuses it immediately with error 103. Only `session_binding_missing`
    /// keeps its session: it describes a malformed answer from MyID rather than
    /// anything spent on this device (handoff §0.0 ask 8).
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
                rawCode: "identity.verification.session_binding_missing"
            )
        )
    }

    /// The two codes the 2026-08-06 handoff retired (§0.0, §2.5).
    ///
    /// Completion used to call MyID's `GET /api/v1/sdk/sessions/{id}` — documented
    /// as session *recovery*, not as a step in the flow — before exchanging the
    /// code, and that call was the sole producer of both strings. It also made every
    /// dev completion fail with `identity.myid.request_failed`. Completion now goes
    /// straight to `GET /api/v1/sdk/data?code=`, so neither string can arrive.
    ///
    /// Pinned as a NEGATIVE test rather than deleted outright: the failure this
    /// guards against is somebody re-adding a bespoke branch for a code the backend
    /// cannot send, and thereby holding a spent session open forever.
    func testRetiredMyIDCodesNoLongerCarryBespokeHandling() {
        for code in [
            "identity.verification.session_not_closed",
            "identity.myid.session_job_missing"
        ] {
            XCTAssertTrue(
                AuthViewModel.completionFailureRetiresSession(rawCode: code),
                "\(code) must not be retained — it can no longer arrive"
            )
        }

        // And neither keeps bespoke copy: with the resolver cases gone, both fall to
        // the generic sentence, which is what every code this build has no copy for
        // already does.
        for code in [
            "identity.verification.session_not_closed",
            "identity.myid.session_job_missing"
        ] {
            XCTAssertEqual(
                ErrorMessageResolver.readableMessage(forServerCode: code),
                "unknown_error_message".localized,
                code
            )
        }
    }

    // MARK: - "Skip for now" must not outrun the legal acceptance

    /// The consent tick — on the welcome gate or on step 3 — is client-side state
    /// until a server row exists. Two calls can write one: `POST /auth/myid/session`
    /// carries it in `accepted_legal_documents`
    /// (`CreateMyIdSessionController.php:28-31,52-59,71-79`), and the standalone
    /// `POST /legal/acceptances` — plain `auth:sanctum` since wepay `94a45d0`, which
    /// is what `skipMyIDBeforeSession` posts from step 3.
    ///
    /// The invariant under test: the *plain* `skipMyIDForNow` still refuses while
    /// the tick exists only on the device. A session minted before any row exists
    /// greets the user with `LegalReacceptanceView` as its first screen — no longer
    /// a permanent 403 wall, but still the wrong front door; the step-3 path must
    /// go through `skipMyIDBeforeSession`, which writes the row first.
    @MainActor
    func testSkipIsRefusedWhileTheAcceptanceExistsOnlyOnTheDevice() throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        // Exactly the state step 3 reaches after a successful `/legal/required` and a
        // ticked toggle: everything `canStartMyIDSession` wants, and no 201 yet.
        viewModel.requiredLegalDocuments = [try Self.legalDocument()]
        viewModel.acceptedLegalTerms = true
        viewModel.myIDBirthDate = "1990-01-01"
        viewModel.myIDPassData = "AA1234567"
        viewModel.currentStep = 3

        XCTAssertTrue(viewModel.canStartMyIDSession)
        XCTAssertFalse(viewModel.canSkipMyIDForNow)

        viewModel.skipMyIDForNow(appState: context.appState)

        XCTAssertFalse(context.appState.isOnboardingComplete)
        XCTAssertEqual(context.appState.onboardingResumeStep, 3)
    }

    /// The 201 is the thing that changes, so it is the thing that opens the door.
    /// Also pins the step this leaves the user on: step 4 is the only step reached
    /// through here, which is why it is the only step that offers the skip.
    @MainActor
    func testTheMyIDSessionResponseIsWhatUnlocksTheSkip() async throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = [try Self.legalDocument()]
        viewModel.acceptedLegalTerms = true
        viewModel.myIDBirthDate = "1990-01-01"
        viewModel.myIDPassData = "AA1234567"
        viewModel.currentStep = 3

        await viewModel.startMyIDSession()

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.currentStep, 4)
        XCTAssertTrue(viewModel.hasServerRecordedLegalAcceptance)
        XCTAssertTrue(viewModel.canSkipMyIDForNow)

        viewModel.skipMyIDForNow(appState: context.appState)

        XCTAssertTrue(context.appState.isOnboardingComplete)
        XCTAssertNil(context.appState.onboardingResumeStep)
    }

    /// Restarting is how the user says "different number", so the next OTP may
    /// authenticate somebody else — for whom no row exists. The claim has to be
    /// re-earned rather than inherited.
    @MainActor
    func testRestartingFromThePhoneStepWithdrawsTheSkip() async throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = [try Self.legalDocument()]
        viewModel.acceptedLegalTerms = true
        viewModel.myIDBirthDate = "1990-01-01"
        viewModel.myIDPassData = "AA1234567"
        viewModel.currentStep = 3

        await viewModel.startMyIDSession()
        XCTAssertTrue(viewModel.canSkipMyIDForNow)

        viewModel.restartVerificationFromPhone()

        XCTAssertFalse(viewModel.hasServerRecordedLegalAcceptance)
        XCTAssertFalse(viewModel.canSkipMyIDForNow)
    }

    /// The second arm, and the reason the rule is not simply "after the 201": a
    /// deployment that publishes no agreement at all. `loadRequiredLegalDocuments`
    /// only ticks `acceptedLegalTerms` against an empty list when the server answered
    /// `acceptance_required: false`, and `/me` computes its own answer from the same
    /// `ListRequiredLegalDocumentsAction` — so there is no row to be missing and no
    /// gate that can be raised. Refusing here would delete the feature on staging.
    @MainActor
    func testSkipSurvivesADeploymentThatPublishesNoAgreement() throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = []
        viewModel.acceptedLegalTerms = true

        XCTAssertFalse(viewModel.hasServerRecordedLegalAcceptance)
        XCTAssertTrue(viewModel.canSkipMyIDForNow)

        viewModel.skipMyIDForNow(appState: context.appState)

        XCTAssertTrue(context.appState.isOnboardingComplete)
    }

    /// An empty list with the terms NOT accepted is the failed-fetch state, not the
    /// no-agreement state (`AuthMyIDDetailsView.LegalConsentState.unavailable`), and it
    /// must not read as "nothing to accept".
    @MainActor
    func testAFailedDocumentFetchDoesNotLookLikeNothingToAccept() throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = []
        viewModel.acceptedLegalTerms = false

        XCTAssertFalse(viewModel.canSkipMyIDForNow)

        viewModel.skipMyIDForNow(appState: context.appState)

        XCTAssertFalse(context.appState.isOnboardingComplete)
    }

    // MARK: - Step-3 skip: the acceptance row is written first

    /// The pre-session path in full: with documents on screen and the tick on —
    /// and the passport fields EMPTY, because skipping never requires them — Skip
    /// posts the server-fetched document triple on the phone-only token, marks the
    /// row recorded, and completes onboarding.
    @MainActor
    func testStepThreeSkipPostsTheAcceptanceThenSignsIn() async throws {
        let context = try SkipGateContext(legalAcceptancesStatus: 201)
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = [try Self.legalDocument()]
        viewModel.acceptedLegalTerms = true
        viewModel.currentStep = 3

        XCTAssertFalse(viewModel.canSkipMyIDForNow)
        XCTAssertTrue(viewModel.canSkipMyIDBeforeSession)

        await viewModel.skipMyIDBeforeSession(appState: context.appState)

        XCTAssertNil(viewModel.errorMessage)
        XCTAssertTrue(viewModel.hasServerRecordedLegalAcceptance)
        XCTAssertTrue(context.appState.isOnboardingComplete)

        let bodies = context.requestLog.bodies(forPathSuffix: "/legal/acceptances")
        XCTAssertEqual(bodies.count, 1)
        let json = try XCTUnwrap(
            JSONSerialization.jsonObject(with: XCTUnwrap(bodies.first)) as? [String: Any]
        )
        let documents = try XCTUnwrap(json["accepted_legal_documents"] as? [[String: Any]])
        XCTAssertEqual(documents.count, 1)
        XCTAssertEqual(documents.first?["code"] as? String, "terms_of_service")
        XCTAssertEqual(documents.first?["version"] as? String, "2026-08-01")
        XCTAssertEqual((documents.first?["content_hash"] as? String)?.count, 64)
    }

    /// A refused POST goes nowhere: the error renders inline on step 3, the
    /// documents and tick survive for a retry, and no session is minted — the
    /// old ONB-4 dead end (skip first, gate forever after) must stay impossible.
    @MainActor
    func testStepThreeSkipFailureStaysOnStepThree() async throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = [try Self.legalDocument()]
        viewModel.acceptedLegalTerms = true
        viewModel.currentStep = 3

        await viewModel.skipMyIDBeforeSession(appState: context.appState)

        XCTAssertNotNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.hasServerRecordedLegalAcceptance)
        XCTAssertFalse(context.appState.isOnboardingComplete)
        XCTAssertEqual(context.appState.onboardingResumeStep, 3)
        XCTAssertFalse(viewModel.requiredLegalDocuments.isEmpty)
        XCTAssertTrue(viewModel.acceptedLegalTerms)
    }

    /// The preserved second arm: a deployment that publishes no agreement posts
    /// nothing — there is no row the session could be missing — and skips clean.
    @MainActor
    func testStepThreeSkipWithNoAgreementPostsNothing() async throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = []
        viewModel.acceptedLegalTerms = true
        viewModel.currentStep = 3

        await viewModel.skipMyIDBeforeSession(appState: context.appState)

        XCTAssertTrue(context.appState.isOnboardingComplete)
        XCTAssertFalse(context.requestLog.paths.contains { $0.hasSuffix("/legal/acceptances") })
    }

    /// The failed-fetch state (empty list, tick off) refuses the pre-session skip
    /// exactly as it refuses the plain one: nothing is postable and nothing vouches
    /// that any agreement was ever shown.
    @MainActor
    func testStepThreeSkipRefusedAfterFailedFetch() async throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }
        let viewModel = AuthViewModel(apiClient: context.client, tokenStore: context.tokenStore)
        viewModel.requiredLegalDocuments = []
        viewModel.acceptedLegalTerms = false
        viewModel.currentStep = 3

        XCTAssertFalse(viewModel.canSkipMyIDBeforeSession)

        await viewModel.skipMyIDBeforeSession(appState: context.appState)

        XCTAssertFalse(context.appState.isOnboardingComplete)
        XCTAssertFalse(context.requestLog.paths.contains { $0.hasSuffix("/legal/acceptances") })
    }

    // MARK: - §2.2 read/write tier

    /// The one derivation 29 gate sites hang off: only `.verified` is `.full`;
    /// a phone-only session — whether `/me` said `requires_identification` or
    /// said nothing at all — is `.readOnly`, which renders content and never a
    /// wall. Restriction is deliberately not a tier; suspended surfaces check
    /// `identityAccessState` directly and keep their wall.
    @MainActor
    func testPhoneOnlySessionIsReadOnlyAndVerifiedIsFull() throws {
        let context = try SkipGateContext()
        defer { context.tearDown() }

        // The snapshot verify-otp leaves behind: no identification block at all.
        XCTAssertEqual(context.appState.identityTier, .readOnly)

        let required = try JSONDecoder().decode(User.self, from: Data("""
        {"id":7,"phone":"998941281166","status":1,
         "identification":{"status":1,"requires_identification":true}}
        """.utf8))
        XCTAssertTrue(context.appState.login(token: "phone-session-token", user: required))
        XCTAssertEqual(context.appState.identityAccessState, .required)
        XCTAssertEqual(context.appState.identityTier, .readOnly)

        let verified = try JSONDecoder().decode(User.self, from: Data("""
        {"id":7,"phone":"998941281166","status":1,
         "identification":{"status":2,"requires_identification":false}}
        """.utf8))
        XCTAssertTrue(context.appState.login(token: "phone-session-token", user: verified))
        XCTAssertEqual(context.appState.identityAccessState, .verified)
        XCTAssertEqual(context.appState.identityTier, .full)
    }

    // MARK: - Helpers

    private static func legalDocument() throws -> LegalDocument {
        let json = """
        {"code":"terms_of_service","version":"2026-08-01","title":"Terms",
         "acceptance_text":"I agree","content_hash":"\(String(repeating: "a", count: 64))"}
        """
        return try JSONDecoder().decode(LegalDocument.self, from: Data(json.utf8))
    }

    private static func user(status: Int, requiresIdentification: Bool) throws -> User {
        let json = """
        {"id":7,"phone":"998901234567","role":"user","status":\(status),
         "identification":{"status":\(requiresIdentification ? 1 : 2),
           "requires_identification":\(requiresIdentification)}}
        """
        return try JSONDecoder().decode(User.self, from: Data(json.utf8))
    }
}

/// A half-built onboarding session for the skip-gate tests: an isolated defaults
/// suite, an in-memory token store, an `AppState` already inside `.onboarding` on a
/// phone-only token, and a transport that answers `POST /auth/myid/session` with the
/// §2.5 201, `POST /legal/acceptances` with the status a test chose (default: the
/// shared refusal), and refuses everything else.
///
/// The refusal is a 500 on purpose. A signed-in `AppState` fires `/me`, `/enums` and
/// a capabilities refresh in the background, and none of them may decide these
/// assertions; 401 would be worse than noise, because it tears the session down.
@MainActor
private final class SkipGateContext {
    let defaults: UserDefaults
    let tokenStore: SkipGateTokenStore
    let client: APIClient
    let appState: AppState
    let requestLog = SkipGateRequestLog()
    private let suiteName: String

    init(legalAcceptancesStatus: Int = 500) throws {
        let suiteName = "SkipLegalGateTests.\(UUID().uuidString)"
        self.suiteName = suiteName
        defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))

        let tokenStore = SkipGateTokenStore(token: nil)
        self.tokenStore = tokenStore
        let requestLog = self.requestLog
        client = APIClient(tokenStore: tokenStore) { request in
            let path = request.url?.path ?? ""
            requestLog.record(path: path, body: request.httpBody)
            let isMyIDSession = path.hasSuffix("/auth/myid/session")
            let statusCode: Int
            if isMyIDSession {
                statusCode = 201
            } else if path.hasSuffix("/legal/acceptances") {
                statusCode = legalAcceptancesStatus
            } else {
                statusCode = 500
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: statusCode,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data((isMyIDSession ? skipGateMyIDSessionJSON : "{}").utf8), response)
        }

        appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: SkipGatePushController(),
            realtimeService: SkipGateRealtimeController(),
            defaults: defaults
        )
        let user = try JSONDecoder().decode(
            User.self,
            from: Data(#"{"id":7,"phone":"998941281166","status":1}"#.utf8)
        )
        // What `verify-otp` leaves behind: a real bearer, no identity, step 3 next.
        appState.beginOnboardingSession(token: "phone-session-token", user: user, resumeStep: 3)
    }

    func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
    }
}

/// `CreateMyIdSessionController::__invoke`'s 201 body, trimmed to the keys the client
/// decodes. `client_hash`, `client_hash_id` and a resolvable `environment` all have to
/// be present or `MyIDSDKSessionPolicy.launchFailure` retires the session before the
/// step advances. File scope rather than a static on the `@MainActor` context, because
/// the transport closure that reads it is not main-actor isolated.
private let skipGateMyIDSessionJSON = """
{"data":{"correlation_id":"corr-1","verification_id":"ver-1","provider":"myid",
  "status":1,"requested_at":"2026-08-06T10:00:00Z",
  "legal":{"accepted_documents":[]},
  "sdk":{"provider":"myid","flow":"mobile_sdk","session_id":"sess-1",
    "client_hash_id":"hash-id","client_hash":"hash","environment":"debug",
    "expires_in_seconds":600}}}
"""

/// Path/body capture for the stub transport. Its own lock-guarded class because
/// the `dataLoader` closure is not main-actor isolated and may be called from
/// background continuations.
private final class SkipGateRequestLog: @unchecked Sendable {
    private let lock = NSLock()
    private var entries: [(path: String, body: Data?)] = []

    func record(path: String, body: Data?) {
        lock.lock()
        defer { lock.unlock() }
        entries.append((path, body))
    }

    var paths: [String] {
        lock.lock()
        defer { lock.unlock() }
        return entries.map(\.path)
    }

    func bodies(forPathSuffix suffix: String) -> [Data] {
        lock.lock()
        defer { lock.unlock() }
        return entries.filter { $0.path.hasSuffix(suffix) }.compactMap(\.body)
    }
}

private final class SkipGateTokenStore: SessionTokenStore {
    private var token: String?
    private let lock = NSLock()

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

private final class SkipGatePushController: PushNotificationControlling {
    func handleSessionActivated() {}
    func handleSessionWillEnd(unregisterFromBackend: Bool) async {}
    func syncCurrentUserId(_ userId: Int?) {}

    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void) {}
}

private final class SkipGateRealtimeController: RealtimeControlling {
    @MainActor
    func start(userId: Int, token: String) {}

    @MainActor
    func stop() {}
}

/// §3 Duplicate: terms copy, dates never do, and money strings survive the
/// round trip into the input fields.
final class DuplicatePrefillTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ iso: String) -> Date {
        DateParser.parse(iso)!
    }

    func testDueDateRebasesAsDistanceFromToday() {
        let rebased = DuplicateDatePolicy.rebasedDueDate(
            sourceDueDate: "2026-08-08",
            sourceCreatedAt: "2026-08-01T10:30:00Z",
            now: date("2026-08-12"),
            calendar: calendar
        )
        XCTAssertEqual(rebased, "2026-08-19")
    }

    func testDueDateDropsWithoutBothSourceDates() {
        XCTAssertEqual(
            DuplicateDatePolicy.rebasedDueDate(sourceDueDate: "2026-08-08", sourceCreatedAt: nil),
            ""
        )
        XCTAssertEqual(
            DuplicateDatePolicy.rebasedDueDate(sourceDueDate: nil, sourceCreatedAt: "2026-08-01"),
            ""
        )
        // A due date BEFORE creation is nonsense the copy must not inherit.
        XCTAssertEqual(
            DuplicateDatePolicy.rebasedDueDate(
                sourceDueDate: "2026-07-01",
                sourceCreatedAt: "2026-08-01",
                now: date("2026-08-12"),
                calendar: calendar
            ),
            ""
        )
    }

    func testPairDebtDuplicateCopiesTermsNeverDates() throws {
        let debt = try JSONDecoder().decode(Debt.self, from: Data("""
        {"id":11,"title":"Rent advance","note":"July","period":"monthly",
         "due_date":"2026-08-08","created_at":"2026-08-01T00:00:00Z",
         "currency_code":"USD","mode":2,"direction":"i_owe_them",
         "planned_amount":"150.50"}
        """.utf8))

        let draft = CreatePairDebtDraft.duplicating(debt)

        XCTAssertEqual(draft.title, "Rent advance")
        XCTAssertEqual(draft.note, "July")
        XCTAssertEqual(draft.period, "monthly")
        XCTAssertEqual(draft.currencyCode, "USD")
        XCTAssertEqual(draft.direction, .iOweThem)
        XCTAssertEqual(draft.mode, .repayExact)
        // The amount survives the major-string → minor → input round trip.
        XCTAssertEqual(draft.amountMinor, MoneyCodec.minorUnits(fromMajorString: "150.50"))
        // Rebased, not copied: the source's own date must not leak through.
        XCTAssertNotEqual(draft.dueDate, "2026-08-08")
        XCTAssertFalse(draft.dueDate.isEmpty)
    }

    func testGroupDebtDuplicateExcludesCreditorFromDebtors() throws {
        let debt = try JSONDecoder().decode(Debt.self, from: Data("""
        {"id":12,"title":"Toy","currency_code":"UZS","mode":1,"split_type":2,
         "planned_amount":"50000.00","creditor_id":9,
         "participants":[
            {"user_id":9,"planned_amount":"0.00"},
            {"user_id":7,"planned_amount":"30000.00"},
            {"user_id":8,"planned_amount":"20000.00"}]}
        """.utf8))

        let draft = CreateGroupDebtDraft.duplicating(debt, currentUserId: 7)

        XCTAssertEqual(draft.creditorId, 9)
        XCTAssertEqual(draft.selectedMemberIds, [7, 8])
        XCTAssertNil(draft.customAmountInputs[9])
        XCTAssertEqual(draft.splitType, .custom)
        XCTAssertEqual(draft.mode, .collectOnly)
        XCTAssertEqual(draft.dueDate, "")

        // The duplicating user AS creditor collapses to the draft's nil=author.
        let mine = CreateGroupDebtDraft.duplicating(debt, currentUserId: 9)
        XCTAssertNil(mine.creditorId)
    }

    func testExpenseDuplicateKeepsSharesAndWhoPaid() throws {
        let expense = try JSONDecoder().decode(Expense.self, from: Data("""
        {"id":21,"scope_id":3,"creator_id":7,"paid_by_user_id":8,
         "title":"Osh","currency_code":"UZS","split_type":2,
         "planned_amount":"400.00",
         "participants":[
            {"user_id":7,"share_amount":"250.00"},
            {"user_id":8,"share_amount":"150.00"}]}
        """.utf8))

        let draft = CreateGroupExpenseDraft.duplicating(expense, currentUserId: 7)

        XCTAssertEqual(draft.title, "Osh")
        XCTAssertEqual(draft.splitType, .custom)
        // The duplicator is the form's implicit +1, never a selected row.
        XCTAssertEqual(draft.selectedMemberIds, [8])
        XCTAssertEqual(draft.paidByUserId, 8)
        XCTAssertFalse(draft.customShareInputs.isEmpty)

        // The payer duplicating their own expense keeps nil = creator.
        let payers = CreateGroupExpenseDraft.duplicating(expense, currentUserId: 8)
        XCTAssertNil(payers.paidByUserId)
    }

    // MARK: - The e-money figures the row prints

    /// `pending_receipt_minor` is the ONE amount in the `amounts` block that is
    /// not built by `Money::fromMinor()` — ListCurrentUserBalanceItemsAction.php
    /// emits `$reservedMinor` raw, the same minor figure it subtracts from
    /// `remaining_minor`. Read through the major-units helper it became 100x the
    /// reserved amount on the home badge, right next to Confirm/Dispute.
    func testPendingReceiptMinorIsReadAsRawMinorUnits() throws {
        let row = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":1,"type":"pay","amounts":{"remaining":"270000.00","pending_receipt_minor":30000000}}"#.utf8
        ))
        XCTAssertEqual(row.pendingReceiptMinor, 30_000_000)
        // Its major-unit siblings in the same block are unaffected.
        XCTAssertEqual(row.remainingAmount, 27_000_000)

        // A string-shaped value stays readable through the helper fallback
        // rather than dropping the badge.
        let stringShaped = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":1,"type":"pay","amounts":{"pending_receipt_minor":"300000.00"}}"#.utf8
        ))
        XCTAssertEqual(stringShaped.pendingReceiptMinor, 30_000_000)

        let absent = try JSONDecoder().decode(MeBalanceItem.self, from: Data(
            #"{"obligation_id":1,"type":"pay","amounts":{}}"#.utf8
        ))
        XCTAssertNil(absent.pendingReceiptMinor)
    }

    /// `.value(nil)` tells the server "settle everything selected"
    /// (wepay PreparePayAmountAction). Only an EMPTY field may mean that: an
    /// entry the parser refuses is still showing a figure the payer typed.
    func testPayAllRefusesAPartialAmountInsteadOfSettlingEverything() {
        for typed in ["12.", ".", "-", "1 2 3 x"] {
            XCTAssertEqual(
                PayFlowAmountSupport.requestAmount(mode: .all, amountText: typed, target: nil),
                .invalid(messageKey: "enter_valid_amount"),
                "\(typed) must not be read as pay-all"
            )
        }

        // An empty field — including one left holding only grouping spaces — is
        // still how pay-all is expressed.
        XCTAssertEqual(
            PayFlowAmountSupport.requestAmount(mode: .all, amountText: "", target: nil),
            .value(nil)
        )
        XCTAssertEqual(
            PayFlowAmountSupport.requestAmount(mode: .all, amountText: "  ", target: nil),
            .value(nil)
        )
        // A parseable entry is untouched.
        XCTAssertEqual(
            PayFlowAmountSupport.requestAmount(mode: .all, amountText: "12.50", target: nil),
            .value(1250)
        )
    }

    /// A receipt for more than the open debts is a clean 200 with a partial
    /// plan: `RecordCashReceiptAction` then stores "what was actually allocated,
    /// not what was asked for". The remainder has to reach the client before it
    /// can be said out loud.
    func testReceiptPreviewDecodesTheUnallocatedRemainder() throws {
        let preview = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"data":{"amount_minor":30000,"total_allocated_minor":30000,"amount_left_minor":20000,"currency":"UZS","allocations":[{"obligation_id":7,"amount_minor":30000}]}}"#.utf8
        ))
        XCTAssertEqual(preview.amountMinor, 30_000)
        XCTAssertEqual(preview.amountLeftMinor, 20_000)

        // The web client's name for the same headline stands in if the
        // contractual key is ever missing.
        let webShaped = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"total_allocated_minor":30000,"amount_left_minor":0,"allocations":[]}"#.utf8
        ))
        XCTAssertEqual(webShaped.amountMinor, 30_000)
        XCTAssertEqual(webShaped.amountLeftMinor, 0)

        // A server predating the key decodes nil, never a fabricated zero.
        let older = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"amount_minor":30000,"allocations":[]}"#.utf8
        ))
        XCTAssertNil(older.amountLeftMinor)
    }

    /// …and the receive sheet only states that remainder when there is one. A
    /// fully allocated receipt (`amount_left_minor: 0`) and a deploy predating
    /// the key must both stay silent: a "Not applied — 0" line under every
    /// ordinary receipt teaches the recorder to skip the row on the one occasion
    /// it means their cash was under-recorded.
    @MainActor
    func testReceiveSheetStatesTheRemainderOnlyWhenThereIsOne() throws {
        let partial = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"amount_minor":30000,"amount_left_minor":20000,"allocations":[{"obligation_id":7,"amount_minor":30000}]}"#.utf8
        ))
        XCTAssertEqual(ReceiveCashSheet.unallocatedMinorUnits(in: partial), 20_000)

        let exact = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"amount_minor":30000,"amount_left_minor":0,"allocations":[{"obligation_id":7,"amount_minor":30000}]}"#.utf8
        ))
        XCTAssertNil(ReceiveCashSheet.unallocatedMinorUnits(in: exact))

        let older = try JSONDecoder().decode(CashReceiptPreview.self, from: Data(
            #"{"amount_minor":30000,"allocations":[]}"#.utf8
        ))
        XCTAssertNil(ReceiveCashSheet.unallocatedMinorUnits(in: older))
    }

    /// Both labels the summary rows are drawn with have to exist in all three
    /// languages: the un-allocated row is the only place the sheet says the
    /// server would record less than the cash that was handed over, and a raw
    /// key (or an English fallback) there is a money sentence nobody can read.
    func testReceiptPreviewSummaryLabelsExistInEveryLanguage() throws {
        let bundle = Bundle(for: QarzQursAppDelegate.self)
        let suiteName = "ContractRemainderTests.receiptSummary.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for key in ["label_allocated", "pay_amount_not_allocated"] {
            var copy: [LocalizationManager.Language: String] = [:]
            for language in LocalizationManager.Language.allCases {
                let manager = LocalizationManager(defaults: defaults, bundle: bundle)
                manager.language = language
                let value = manager.localized(key)
                XCTAssertNotEqual(value, key, "\(key) is missing from \(language.rawValue).lproj")
                XCTAssertFalse(value.isEmpty, "\(key) is empty in \(language.rawValue).lproj")
                copy[language] = value
            }
            XCTAssertNotEqual(copy[.russian], copy[.english], "\(key) fell back to English in ru")
            XCTAssertNotEqual(copy[.uzbek], copy[.english], "\(key) fell back to English in uz")
        }
    }

    /// `idempotent_replay` is absent on plenty of command responses and must
    /// read false, not throw — the downcast that used to sit here did nothing.
    func testCashLoanCommandReplayFlagDefaultsToFalse() throws {
        let replayed = try JSONDecoder().decode(CashLoanCommandResponse.self, from: Data(
            #"{"data":{"id":3},"idempotent_replay":true}"#.utf8
        ))
        XCTAssertTrue(replayed.idempotentReplay)

        let first = try JSONDecoder().decode(CashLoanCommandResponse.self, from: Data(
            #"{"data":{"id":3}}"#.utf8
        ))
        XCTAssertFalse(first.idempotentReplay)
    }
}
