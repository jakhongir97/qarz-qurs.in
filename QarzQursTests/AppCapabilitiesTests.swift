import XCTest
@testable import Qarz_Qurs

final class AppCapabilitiesTests: XCTestCase {
    func testSupportedLanguagesIncludeRussian() throws {
        XCTAssertEqual(
            LocalizationManager.Language.allCases.map(\.rawValue),
            ["en", "uz", "uz-Cyrl", "ru"]
        )
        // Cyrillic is a CONTENT locale, not a fourth catalogue: it travels on
        // `X-Locale` so pushes and the support page arrive in Cyrillic (§0.0.17,
        // §0.0.21), while the chrome keeps reading from uz.lproj.
        XCTAssertEqual(LocalizationManager.Language.uzbekCyrillic.lprojName, "uz")
        XCTAssertEqual(LocalizationManager.Language.uzbekCyrillic.displayName, "Ўзбекча")
        XCTAssertEqual(LocalizationManager.Language.russian.displayName, "Русский")

        let suiteName = "LocalizationManagerTests.\(#function)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = LocalizationManager(
            defaults: defaults,
            bundle: Bundle(for: QarzQursAppDelegate.self)
        )
        manager.language = .russian

        XCTAssertEqual(manager.localized("profile_title"), "Профиль")
        XCTAssertEqual(defaults.string(forKey: AppPreferenceKey.appLanguage), "ru")
    }

    func testDecodesServerCapabilities() throws {
        let data = Data(
            #"{"features":{"payments":{"direct_enabled":true,"cash_payment_recovery_enabled":true},"obligation_consolidation":{"enabled":true},"activity_export":{"csv_enabled":true,"pdf_enabled":false}}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertEqual(
            response.resolvedCapabilities,
            AppCapabilities(
                paymentsDirectEnabled: true,
                cashPaymentRecoveryEnabled: true,
                obligationConsolidationEnabled: true,
                activityCSVExportEnabled: true
            )
        )
    }

    func testFallsBackToLegacyPaymentFlag() throws {
        let data = Data(#"{"payments":{"features":{"direct_enabled":true}}}"#.utf8)

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertTrue(response.resolvedCapabilities.paymentsDirectEnabled)
        // The branch a server older than `GetEnumsAction.php:108` takes — no live
        // server takes it any more, but a shipped build must survive one. Cash
        // payment recovery is gated NOWHERE on the server — confirm/cancel/dispute
        // carry no feature middleware — so an absent flag means "available". Failing
        // it closed here pinned the Activity badge at zero while the inbox below it
        // listed rows.
        XCTAssertTrue(response.resolvedCapabilities.cashPaymentRecoveryEnabled)
        XCTAssertFalse(response.resolvedCapabilities.obligationConsolidationEnabled)
        XCTAssertFalse(response.resolvedCapabilities.activityCSVExportEnabled)
    }

    func testMissingCapabilitiesFailClosed() throws {
        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: Data("{}".utf8))

        XCTAssertEqual(response.resolvedCapabilities, .unavailable)
    }

    func testFeaturesNodeOutranksDeprecatedPaymentAlias() throws {
        // `GetEnumsAction.php:89-93` and `:108-111` call the same gate, so the two
        // paths cannot disagree in production — but handoff §15.1 names
        // `payments.features.*` a deprecated alias, so if a deploy ever moves them
        // apart the top-level node is the answer.
        let data = Data(
            #"{"payments":{"features":{"direct_enabled":false}},"features":{"payments":{"direct_enabled":true}}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertTrue(response.resolvedCapabilities.paymentsDirectEnabled)
    }

    func testPartialFeaturesNodeStillReadsPaymentsFromDeprecatedAlias() throws {
        // The regression this exists for: a deploy that ships `features` without
        // `features.payments`. Resolving the node as a whole would silently answer
        // `paymentsDirectEnabled == false`, and all nine `PayFlowView` presentation
        // sites would then render `PayFlowUnavailableScreen` — no error, no retry, no
        // log, and nothing on screen that says the server was ever asked.
        let data = Data(
            #"{"payments":{"features":{"direct_enabled":true}},"features":{"obligation_consolidation":{"enabled":true}}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertTrue(response.resolvedCapabilities.paymentsDirectEnabled)
        XCTAssertTrue(response.resolvedCapabilities.obligationConsolidationEnabled)
    }

    func testConsolidationAvailabilityComesFromTheFeaturesNode() throws {
        // The migration itself (handoff §15.1): availability is stated on the wire,
        // not inferred from whether `/pairs/{id}/obligation-consolidations` answered
        // 200 or 404 `obligation_consolidation.disabled`.
        let enabled = try JSONDecoder().decode(
            AppEnumsResponse.self,
            from: Data(#"{"features":{"obligation_consolidation":{"enabled":true}}}"#.utf8)
        )
        XCTAssertTrue(enabled.resolvedCapabilities.obligationConsolidationEnabled)

        // Explicit false and absent both mean off: `config/obligations.php:22`
        // defaults `OBLIGATION_CONSOLIDATION_ENABLED` false, `config/admin.php:89-94`
        // registers the admin flag with `'default' => false`, and
        // `EnsureObligationConsolidationEnabledAction` answers 404 either way.
        let disabled = try JSONDecoder().decode(
            AppEnumsResponse.self,
            from: Data(#"{"features":{"obligation_consolidation":{"enabled":false}}}"#.utf8)
        )
        XCTAssertFalse(disabled.resolvedCapabilities.obligationConsolidationEnabled)
    }

    func testNullFeaturesNodeFallsBackToDeprecatedAlias() throws {
        let data = Data(#"{"features":null,"payments":{"features":{"direct_enabled":true}}}"#.utf8)

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertTrue(response.resolvedCapabilities.paymentsDirectEnabled)
    }

    func testMalformedFeaturesNodeDoesNotTakeDownTheRestOfEnums() throws {
        // `features` decodes inside the same `apiClient.request(.enums)` that carries
        // the currency catalogue, and `AppState.fetchCapabilities` catches per
        // request rather than per node — so a `features` that is not an object at all
        // has to degrade to "no flags stated" instead of throwing and leaving the
        // currency picker on its two-entry fallback.
        // The row shape is `EnumHelpers::toArray`'s: value, key AND label.
        let data = Data(
            #"{"features":3,"shared":{"currency_code":[{"value":"UZS","key":"UZS","label":"Uzbek som"}]},"payments":{"features":{"direct_enabled":true}}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertTrue(response.resolvedCapabilities.paymentsDirectEnabled)
        XCTAssertEqual(response.currencyCodes, ["UZS"])
    }

    /// The envelope's own field names are not data.
    ///
    /// `EnumHelpers::toArray` ships every enum row as
    /// `{"value": …, "key": …, "label": …}`, and the candidate collector treated
    /// each map KEY as a possible currency. `"key"` upper-cases to `KEY`, which
    /// passes the whole of `isCurrencyCode` — three letters — so a phantom `KEY`
    /// was harvested from every enum row in the payload and offered in the
    /// currency picker beside the 76 real codes.
    func testEnumEnvelopeFieldNamesAreNotHarvestedAsCurrencies() throws {
        let data = Data(
            #"{"shared":{"currency_code":[{"value":"UZS","key":"UZS","label":"Uzbek som"},{"value":"USD","key":"USD","label":"US dollar"}],"split_type":[{"value":1,"key":"EQUAL","label":"Equal"}]},"debts":{"mode":[{"value":1,"key":"COLLECT_ONLY","label":"Collect only"}]}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertEqual(response.currencyCodes, ["USD", "UZS"])
        XCTAssertFalse(response.currencyCodes.contains("KEY"))
    }

    func testMistypedFeatureLeafCostsOnlyItsOwnSubNode() throws {
        // One bad leaf must not retire the flags beside it: `features.payments` is
        // discarded and falls through to the deprecated alias, while
        // `features.obligation_consolidation` is still read.
        let data = Data(
            #"{"payments":{"features":{"direct_enabled":true}},"features":{"payments":{"direct_enabled":"true"},"obligation_consolidation":{"enabled":true}}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertTrue(response.resolvedCapabilities.paymentsDirectEnabled)
        XCTAssertTrue(response.resolvedCapabilities.obligationConsolidationEnabled)
    }

    func testUnknownFeatureKeysAreIgnored() throws {
        // A server that grows a third capability must not break a shipped build:
        // handoff §15.1 says every later capability lands under `features`.
        let data = Data(
            #"{"features":{"payments":{"direct_enabled":true},"obligation_consolidation":{"enabled":true},"group_invites":{"enabled":true}}}"#.utf8
        )

        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: data)

        XCTAssertEqual(
            response.resolvedCapabilities,
            AppCapabilities(
                paymentsDirectEnabled: true,
                cashPaymentRecoveryEnabled: true,
                obligationConsolidationEnabled: true,
                activityCSVExportEnabled: false
            )
        )
    }

    func testProductionURLValidationRejectsLocalAndInsecureHosts() {
        XCTAssertNil(
            APIEndpoints.validatedBaseURL(
                "http://qarz-qurs.uz/api",
                allowInsecureNetworking: false,
                allowLoopbackNetworking: false
            )
        )
        XCTAssertNil(
            APIEndpoints.validatedBaseURL(
                "https://localhost:8080/api",
                allowInsecureNetworking: false,
                allowLoopbackNetworking: false
            )
        )
        XCTAssertEqual(
            APIEndpoints.validatedBaseURL(
                "https://qarz-qurs.uz/api/",
                allowInsecureNetworking: false,
                allowLoopbackNetworking: false
            ),
            "https://qarz-qurs.uz/api"
        )
    }

    func testPhoneNormalizationAcceptsCommonUzbekistanFormats() {
        XCTAssertEqual(AuthViewModel.normalizedPhoneDigits(from: "+998 90 123 45 67"), "901234567")
        XCTAssertEqual(AuthViewModel.normalizedPhoneDigits(from: "00998 90 123 45 67"), "901234567")
        XCTAssertEqual(AuthViewModel.normalizedPhoneDigits(from: "90 123 45 67"), "901234567")
        XCTAssertEqual(
            AuthViewModel.formattedPhoneDigits(
                AuthViewModel.normalizedPhoneDigits(from: "+998 94 128 11 66")
            ),
            "94 128 11 66"
        )
    }

    @MainActor
    func testProductionOTPResponseCreatesSessionAndClearsConsumedChallenge() async throws {
        let challengeKeys = [
            "auth.pendingChallenge.phone",
            "auth.pendingChallenge.expiresAt",
            "auth.pendingChallenge.resendAvailableAt",
            "auth.verificationInProgress"
        ]
        let standard = UserDefaults.standard
        challengeKeys.forEach { standard.removeObject(forKey: $0) }
        defer { challengeKeys.forEach { standard.removeObject(forKey: $0) } }
        standard.set("941281166", forKey: challengeKeys[0])
        standard.set("2099-01-01T00:00:00Z", forKey: challengeKeys[1])
        standard.set(Date().addingTimeInterval(30), forKey: challengeKeys[2])
        standard.set(true, forKey: challengeKeys[3])

        let suiteName = "ProductionOTPContractTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let userJSON = #"{"id":7,"phone":"998941281166","identification_status":1,"requires_identification":true}"#
        let client = APIClient(tokenStore: tokenStore) { request in
            let path = request.url?.path ?? ""
            let data: Data
            if path.hasSuffix("/auth/verify-otp") {
                data = Data(
                    #"{"token":"phone-session-token","user":{"id":7,"phone":"998941281166","identification_status":1,"requires_identification":true}}"#.utf8
                )
            } else if path.hasSuffix("/me") {
                XCTAssertEqual(
                    request.value(forHTTPHeaderField: "Authorization"),
                    "Bearer phone-session-token"
                )
                data = Data(userJSON.utf8)
            } else if path.hasSuffix("/enums") {
                data = Data("{}".utf8)
            } else {
                XCTFail("Unexpected request: \(path)")
                data = Data()
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (data, response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        let subject = AuthViewModel(apiClient: client, tokenStore: tokenStore)
        subject.phone = "941281166"
        subject.otpCode = "111111"
        subject.isPhoneOTPSent = true
        subject.currentStep = 2

        await subject.verifyOTP(appState: appState)

        XCTAssertNil(subject.errorMessage)
        XCTAssertEqual(tokenStore.getToken(), "phone-session-token")
        XCTAssertTrue(appState.isLoggedIn)
        XCTAssertEqual(appState.onboardingResumeStep, 3)
        XCTAssertEqual(appState.currentUser?.id, 7)
        XCTAssertEqual(subject.currentStep, 3)
        XCTAssertFalse(subject.isPhoneOTPSent)
        for key in challengeKeys {
            XCTAssertNil(
                standard.object(forKey: key),
                "Must clear \(key) after the server consumes the OTP"
            )
        }
    }

    @MainActor
    func testIdentityRequirementRepairsOnboardingAndUsesInlineMyID() async throws {
        let suiteName = "OnboardingIdentityGateTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let client = APIClient(tokenStore: tokenStore) { request in
            let data = request.url?.path.hasSuffix("/me") == true
                ? Data(#"{"id":7,"phone":"998941281166","identification_status":1,"requires_identification":true}"#.utf8)
                : Data("{}".utf8)
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (data, response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        let user = User(
            id: 7,
            phone: "998941281166",
            firstName: nil,
            lastName: nil,
            role: "user",
            status: nil,
            identification: UserIdentificationSnapshot(
                status: 1,
                provider: nil,
                pinfl: nil,
                dateOfBirth: nil,
                gender: nil,
                identifiedAt: nil,
                requiresIdentification: true
            )
        )
        XCTAssertTrue(
            appState.beginOnboardingSession(token: "phone-session-token", user: user, resumeStep: 5)
        )

        _ = await appState.refreshCurrentUser()

        XCTAssertEqual(appState.onboardingResumeStep, 3)

        appState.markOnboardingStep(5)
        appState.handleServerIdentityVerificationRequired()

        XCTAssertEqual(appState.onboardingResumeStep, 3)
        XCTAssertNil(appState.identityVerificationRequest)
    }

    func testContactSyncNormalizationMatchesBackendContractAndFormatsDisplay() {
        XCTAssertEqual(ContactPhoneNormalization.normalize("+998 (90) 137-15-00"), "998901371500")
        XCTAssertEqual(ContactPhoneNormalization.normalize("90 137 15 00"), "998901371500")
        XCTAssertEqual(ContactPhoneNormalization.normalize("00998 90 137 15 00"), "998901371500")
        // §0.0.21: contact sync, /contacts/invite and ledger counterparty_phone
        // now accept ANY valid E.164 number. The backend used to drop every
        // non-+998 one silently and has fixed it; this client independently
        // implemented the same drop, so the server-side fix changed nothing
        // until this did. Normalized to digits with the country code, no "+".
        XCTAssertEqual(ContactPhoneNormalization.normalize("+44 20 7946 0958"), "442079460958")
        XCTAssertEqual(ContactPhoneNormalization.normalize("00123456789"), "123456789")
        XCTAssertNil(ContactPhoneNormalization.normalize("+٩٩٨ ٩٠ ١٣٧ ١٥ ٠٠"))
        XCTAssertEqual(
            ContactPhoneNormalization.formattedForDisplay("998901371500"),
            "+998 90 137 15 00"
        )

        let oversizedAddressBook = (0...ContactPhoneNormalization.maximumSyncPhoneCount).map {
            String(format: "99890%07d", $0)
        }
        XCTAssertEqual(
            ContactPhoneNormalization.uniqueNormalizedPhones(from: oversizedAddressBook).count,
            ContactPhoneNormalization.maximumSyncPhoneCount
        )
    }

    func testLimitedContactSyncAvoidsBlankSystemPickerAndOffersSettingsRecovery() throws {
        let projectRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let syncSources = [
            "Features/ContactsViewModel.swift",
            "Features/Profile/ContactsView.swift",
            "Features/Auth/Step4ContactsSyncView.swift"
        ]

        for relativePath in syncSources {
            let source = try String(
                contentsOf: projectRoot.appendingPathComponent(relativePath),
                encoding: .utf8
            )
            XCTAssertFalse(
                source.contains("contactAccessPicker("),
                "\(relativePath) must not present the blank iOS 26 limited-contacts picker."
            )
        }

        XCTAssertTrue(ContactSyncFailure.accessDenied.shouldOfferSettings)
        XCTAssertTrue(ContactSyncFailure.limitedAccessHasNoValidPhones.shouldOfferSettings)
        XCTAssertFalse(ContactSyncFailure.noPhoneNumbers.shouldOfferSettings)
    }

    func testMyIDBirthDateDisplaysLocallyAndConfirmsAsStrictISO() throws {
        let referenceDate = try XCTUnwrap(
            ISO8601DateFormatter().date(from: "2026-07-22T12:00:00Z")
        )
        let timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))

        let progressiveFormats = [
            "", "0", "09", "09.0", "09.03", "09.03.1", "09.03.19", "09.03.199", "09.03.1999"
        ]
        for (digitCount, expected) in progressiveFormats.enumerated() {
            XCTAssertEqual(
                AuthViewModel.formattedBirthDateInput(from: String("09031999".prefix(digitCount))),
                expected
            )
        }

        XCTAssertEqual(AuthViewModel.formattedBirthDateInput(from: "17051994"), "17.05.1994")
        XCTAssertEqual(AuthViewModel.birthDateInputDigits(from: "1994-05-17"), "17051994")
        XCTAssertEqual(
            AuthViewModel.confirmedMyIDBirthDate(from: "17.05.1994", relativeTo: referenceDate, timeZone: timeZone),
            "1994-05-17"
        )
        XCTAssertEqual(
            AuthViewModel.confirmedMyIDBirthDate(from: "1994-05-17", relativeTo: referenceDate, timeZone: timeZone),
            "1994-05-17"
        )
        XCTAssertEqual(
            AuthViewModel.confirmedMyIDBirthDate(from: "29.02.2000", relativeTo: referenceDate, timeZone: timeZone),
            "2000-02-29"
        )
        XCTAssertNil(AuthViewModel.confirmedMyIDBirthDate(from: "29.02.2001", relativeTo: referenceDate, timeZone: timeZone))
        XCTAssertNil(AuthViewModel.confirmedMyIDBirthDate(from: "31.02.2000", relativeTo: referenceDate, timeZone: timeZone))
        XCTAssertNil(AuthViewModel.confirmedMyIDBirthDate(from: "00.01.2000", relativeTo: referenceDate, timeZone: timeZone))
        XCTAssertEqual(
            AuthViewModel.confirmedMyIDBirthDate(from: "22.07.2026", relativeTo: referenceDate, timeZone: timeZone),
            "2026-07-22"
        )
        XCTAssertNil(AuthViewModel.confirmedMyIDBirthDate(from: "23.07.2026", relativeTo: referenceDate, timeZone: timeZone))
        XCTAssertNil(AuthViewModel.confirmedMyIDBirthDate(from: "١٧.٠٥.١٩٩٤", relativeTo: referenceDate, timeZone: timeZone))
    }

    func testMyIDSessionEncodesConfirmedBirthDateOnly() throws {
        let request = MyIDSessionRequest(
            acceptedLegalDocuments: [],
            birthDate: "1994-05-17",
            passData: "AD1234567"
        )
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )

        XCTAssertEqual(object["birth_date"] as? String, "1994-05-17")
        XCTAssertEqual(object["pass_data"] as? String, "AD1234567")
    }

    func testMyIDPassportNormalizationIsASCIIGuidedAndPasteSafe() {
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "1"), "")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "a"), "A")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "A1"), "A")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "ad"), "AD")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "AD1B2"), "AD12")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "ad 123-45-67"), "AD1234567")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "AD12345678"), "AD1234567")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "1a2d34567890"), "AD3456789")
        XCTAssertEqual(AuthViewModel.normalizedPassDataInput(from: "Åßad١٢3456789"), "AD3456789")
        XCTAssertTrue(AuthViewModel.isValidMyIDPassData("AD1234567"))
        XCTAssertFalse(AuthViewModel.isValidMyIDPassData("AD١٢٣٤٥٦٧"))
        XCTAssertFalse(AuthViewModel.isValidMyIDPassData("AÅ1234567"))
        XCTAssertFalse(AuthViewModel.isValidMyIDPassData("ß1234567"))
    }

    func testAuthRateLimitCodesResolveToUserFacingCopy() {
        // The live spellings, read off the backend rather than off the doc. The
        // previous table matched auth.otp_rate_limited / auth.otp_cooldown /
        // auth.otp_attempts_exhausted — none of which the server has ever emitted —
        // and the test only passed because it also flattened them into prose.
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 429, code: "auth.rate_limited")
            ),
            "auth_otp_rate_limited".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 429, code: "auth.otp_resend_cooldown")
            ),
            "auth_otp_cooldown".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 429, code: "auth.otp_attempts_exceeded")
            ),
            "auth_otp_attempts_exhausted".localized
        )
    }

    func testIdentityAndAccountLifecycleCodesResolveToUserFacingCopy() {
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 503, code: "identity.myid.not_configured")
            ),
            "auth_identity_unavailable".localized
        )
        // §2.5's real "this session is spent" answer. The old fixture used
        // identity.verification.session_mismatch, which is not a backend spelling.
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 409, code: "identity.verification.code_already_used")
            ),
            "auth_myid_verification_expired".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 409, code: "user.delete_has_open_obligations")
            ),
            "account_delete_open_obligations".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 409, code: "user.delete_has_unresolved_borrow_activity")
            ),
            "account_delete_unresolved_borrow_activity".localized
        )
    }

    @MainActor
    func testSuccessfulAccountDeletionUsesLocalOnlyPushCleanup() async throws {
        let suiteName = "AccountDeletionPushCleanupTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let push = TestPushNotificationController()
        let client = APIClient(tokenStore: tokenStore) { request in
            XCTAssertEqual(request.httpMethod, "DELETE")
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 204,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data(), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: push,
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("account-token"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 1,
                phone: "998901234567",
                firstName: nil,
                lastName: nil,
                role: nil,
                status: nil
            )
        )

        let deleted = await appState.deleteAccount()

        XCTAssertTrue(deleted)
        XCTAssertEqual(push.sessionEndBackendModes, [false])
        XCTAssertNil(tokenStore.getToken())
        XCTAssertFalse(appState.isLoggedIn)
    }

    @MainActor
    func testRefusedAccountDeletionKeepsPushAndSessionActive() async throws {
        let suiteName = "AccountDeletionRefusalTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let push = TestPushNotificationController()
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 409,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (
                Data(#"{"code":"user.delete_has_open_obligations"}"#.utf8),
                response
            )
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: push,
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("account-token"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 1,
                phone: "998901234567",
                firstName: nil,
                lastName: nil,
                role: nil,
                status: nil
            )
        )

        let deleted = await appState.deleteAccount()

        XCTAssertFalse(deleted)
        XCTAssertTrue(push.sessionEndBackendModes.isEmpty)
        XCTAssertEqual(tokenStore.getToken(), "account-token")
        XCTAssertTrue(appState.isLoggedIn)
        XCTAssertEqual(
            appState.accountDeletionErrorMessage,
            "account_delete_open_obligations".localized
        )
    }

    func testResolverNeverLocalizesOffTheEnglishMessage() {
        // Contract §13.2: localize off `code`, never off `message`. The old
        // substring matcher let any sentence that merely CONTAINED a mapped code
        // hijack that code's copy.
        let resolved = ErrorMessageResolver.readableMessage(
            for: APIErrorPayload(
                status: 422,
                code: nil,
                message: "Payment failed because auth.rate_limited was hit"
            )
        )
        XCTAssertNotEqual(resolved, "auth_otp_rate_limited".localized, "prose must never pick the copy")
        // A code-less 422 is the ORDINARY shape of a validation refusal from this
        // backend, not a rare fallback. It used to resolve to the generic sentence,
        // which told the user to check their connection about their own input.
        XCTAssertEqual(resolved, "error_status_invalid".localized)
    }

    func testUnmappedCodeFallsBackToTheStatusSentenceNotTheNetworkOne() {
        // Raw English server prose is never echoed to a ru/uz reader — but the
        // replacement must still be true. A 500 is the server's fault, and saying
        // so beats blaming the reader's connection.
        let resolved = ErrorMessageResolver.readableMessage(
            for: APIErrorPayload(
                status: 500,
                code: "future.unmapped_server_code",
                message: "Future server diagnostic."
            )
        )
        XCTAssertEqual(resolved, "error_status_server".localized)
        XCTAssertFalse(
            resolved.contains("legal"),
            "the server's English sentence must not reach the user"
        )
    }

    func testA404NeverClaimsAnItemWentAwayOnAScreenWithNoItem() {
        // A 404 is not only "the row you were looking at is gone" — a route the
        // deployment does not serve answers 404 too. Mapping it onto the list-copy
        // put "This item is no longer available. Refresh to see the latest." under
        // the phone field on the sign-in screen, where there is no item and no
        // refresh. Status copy must be true on every screen or it must not exist.
        let resolved = ErrorMessageResolver.readableMessage(
            for: APIErrorPayload(status: 404, code: nil, message: "Not Found")
        )
        XCTAssertNotEqual(resolved, "error_code_resource_gone".localized)
        XCTAssertEqual(resolved, ErrorMessageResolver.fallbackMessage)

        // A 404 that DOES name a code still gets that code's copy — the mapping
        // is by code, and only the code-less fallback is context-free.
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: 404, code: "pair.debt_not_found", message: "x")
            ),
            "error_code_resource_gone".localized
        )
    }

    func testNoStatusTierSentenceBlamesTheUsersConnection() {
        // The whole point of the status tier: none of these may send someone to
        // check their Wi-Fi about a permission, validation or server-state refusal.
        // Only the genuine transport errors (error_offline / error_timed_out /
        // error_server_unreachable) are allowed to talk about the network.
        let statuses = [400, 403, 404, 409, 422, 429, 500, 503]
        for status in statuses {
            let resolved = ErrorMessageResolver.readableMessage(
                for: APIErrorPayload(status: status, code: nil, message: "boom")
            )
            XCTAssertFalse(resolved.isEmpty, "status \(status) resolved to nothing")
            XCTAssertNotEqual(
                resolved,
                "error_offline".localized,
                "status \(status) must not be reported as being offline"
            )
        }
    }

    func testBatchRowCodesLocalizeThroughTheSameTable() {
        // Adding group members answers 200 with per-row `failed[].code`, so those
        // rows never become a thrown error and need the same table.
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(forServerCode: "group.member_already_exists"),
            "error_code_group_member_already_exists".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(forServerCode: "nonsense.code"),
            ErrorMessageResolver.fallbackMessage
        )
    }

    func testMyIDSDKResolvesSupportedEnvironmentsInEveryBuildConfiguration() {
        XCTAssertEqual(MyIDSDKEnvironmentPolicy.resolved("debug"), .debug)
        XCTAssertEqual(MyIDSDKEnvironmentPolicy.resolved(" sandbox "), .debug)
        XCTAssertEqual(MyIDSDKEnvironmentPolicy.resolved("production"), .production)
        XCTAssertTrue(MyIDSDKEnvironmentPolicy.isProduction("production"))
        XCTAssertTrue(MyIDSDKEnvironmentPolicy.isProduction(" PROD "))
        XCTAssertFalse(MyIDSDKEnvironmentPolicy.isProduction("debug"))
        XCTAssertNil(MyIDSDKEnvironmentPolicy.resolved("staging"))
        XCTAssertNil(MyIDSDKEnvironmentPolicy.resolved(nil))
    }

    func testMyIDSDKAttemptGateRejectsLateCallbackAfterRetryBegins() {
        let firstID = UUID()
        let retryID = UUID()
        var gate = MyIDSDKAttemptGate()

        XCTAssertTrue(gate.begin(firstID))
        XCTAssertFalse(gate.begin(retryID), "Overlapping launches must be rejected.")
        XCTAssertTrue(gate.finish(firstID))
        XCTAssertTrue(gate.begin(retryID))

        XCTAssertFalse(
            gate.finish(firstID),
            "A late callback from the timed-out attempt must not finish its retry."
        )
        XCTAssertTrue(gate.contains(retryID))
        XCTAssertTrue(gate.finish(retryID))
    }

    func testAuthMetricsCondenseSmallAnd390PointLayouts() {
        let compact = AuthMetrics(
            size: CGSize(width: 375, height: 667),
            safeAreaTop: 20,
            safeAreaBottom: 0
        )
        XCTAssertTrue(compact.isCompactWidth)
        XCTAssertTrue(compact.isCondensed)
        XCTAssertEqual(compact.horizontalPadding, AppSpacing.large)
        XCTAssertEqual(compact.sectionSpacing, AppSpacing.large)
        XCTAssertEqual(compact.cardPaddingVertical, AppSpacing.medium)
        XCTAssertEqual(compact.buttonHeight, 52)

        let exact390PointPhone = AuthMetrics(
            size: CGSize(width: 390, height: 844),
            safeAreaTop: 0,
            safeAreaBottom: 0
        )
        XCTAssertTrue(exact390PointPhone.isCompactWidth)
        XCTAssertTrue(exact390PointPhone.isCondensed)
        XCTAssertEqual(exact390PointPhone.sectionSpacing, AppSpacing.large)
        XCTAssertEqual(exact390PointPhone.contentTopInset, AppSpacing.small)

        let keyboardReducedHeight = AuthMetrics(
            size: CGSize(width: 393, height: 500),
            safeAreaTop: 0,
            safeAreaBottom: 0
        )
        XCTAssertTrue(keyboardReducedHeight.isCompactHeight)
        XCTAssertTrue(keyboardReducedHeight.isCondensed)
        XCTAssertEqual(keyboardReducedHeight.fieldHeight, 56)
    }

    func testMyIDSDKProductionSessionContractDecodesWithCorrelationId() throws {
        let data = Data(
            #"{"correlation_id":"request-correlation","verification_id":"verification-capability","sdk":{"provider":"myid","session_id":"provider-session","client_hash":"client-hash","client_hash_id":"client-hash-id","environment":"production","flow":"mobile_sdk","expires_in_seconds":600}}"#.utf8
        )

        let payload = try JSONDecoder().decode(MyIDSessionPayload.self, from: data)

        XCTAssertEqual(payload.correlationId, "request-correlation")
        XCTAssertNil(MyIDSDKSessionPolicy.launchFailure(for: payload.sdk))
    }

    func testMyIDSDKSessionContractReportsExactPreLaunchFailure() {
        let valid = MyIDSDKSession(
            provider: "myid",
            sessionId: "provider-session",
            clientHash: "client-hash",
            clientHashId: "client-hash-id",
            environment: "production",
            flow: "mobile_sdk",
            expiresInSeconds: 600
        )
        let missingSession = MyIDSDKSession(
            provider: valid.provider,
            sessionId: " ",
            clientHash: valid.clientHash,
            clientHashId: valid.clientHashId,
            environment: valid.environment,
            flow: valid.flow,
            expiresInSeconds: valid.expiresInSeconds
        )
        let missingHash = MyIDSDKSession(
            provider: valid.provider,
            sessionId: valid.sessionId,
            clientHash: nil,
            clientHashId: valid.clientHashId,
            environment: valid.environment,
            flow: valid.flow,
            expiresInSeconds: valid.expiresInSeconds
        )
        let missingHashId = MyIDSDKSession(
            provider: valid.provider,
            sessionId: valid.sessionId,
            clientHash: valid.clientHash,
            clientHashId: "",
            environment: valid.environment,
            flow: valid.flow,
            expiresInSeconds: valid.expiresInSeconds
        )
        let debugSession = MyIDSDKSession(
            provider: valid.provider,
            sessionId: valid.sessionId,
            clientHash: valid.clientHash,
            clientHashId: valid.clientHashId,
            environment: "debug",
            flow: valid.flow,
            expiresInSeconds: valid.expiresInSeconds
        )
        let unsupportedSession = MyIDSDKSession(
            provider: valid.provider,
            sessionId: valid.sessionId,
            clientHash: valid.clientHash,
            clientHashId: valid.clientHashId,
            environment: "staging",
            flow: valid.flow,
            expiresInSeconds: valid.expiresInSeconds
        )

        XCTAssertEqual(MyIDSDKSessionPolicy.launchFailure(for: missingSession), .missingSessionId)
        XCTAssertEqual(MyIDSDKSessionPolicy.launchFailure(for: missingHash), .missingClientHash)
        XCTAssertEqual(MyIDSDKSessionPolicy.launchFailure(for: missingHashId), .missingClientHashId)
        XCTAssertNil(MyIDSDKSessionPolicy.launchFailure(for: debugSession))
        XCTAssertEqual(MyIDSDKSessionPolicy.launchFailure(for: unsupportedSession), .unsupportedEnvironment)
    }

    @MainActor
    func testAuthenticatedMyIDShowsCurrentAgreementInProfileAndOnboarding() async throws {
        let tokenStore = TestSessionTokenStore(token: "authenticated-profile")
        let responseData = Data(
            #"""
            {
              "data": {
                "context": "auth",
                "acceptance_required": false,
                "required_documents": [],
                "current_required_documents": [{
                  "code": "qarz_qurs_terms",
                  "type": "public_offer",
                  "version": "2026-07-22",
                  "title": "Qarz-Qurs Terms",
                  "acceptance_text": "I agree to the terms.",
                  "summary": ["Identity verification consent."],
                  "body_format": "markdown",
                  "body": "The complete agreement.",
                  "content_hash": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
                }]
              }
            }
            """#.utf8
        )
        let client = APIClient(tokenStore: tokenStore) { request in
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer authenticated-profile")
            XCTAssertEqual(request.httpMethod, "GET", "Consent must be collected before creating a MyID session.")
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (responseData, response)
        }
        let viewModel = AuthViewModel(apiClient: client, tokenStore: tokenStore)

        await viewModel.loadRequiredLegalDocuments()

        XCTAssertEqual(viewModel.requiredLegalDocuments.first?.body, "The complete agreement.")
        XCTAssertFalse(viewModel.acceptedLegalTerms)
        XCTAssertFalse(viewModel.canStartMyIDSession)

        viewModel.myIDBirthDate = "1997-03-09"
        viewModel.myIDPassData = "AD2616659"
        viewModel.acceptedLegalTerms = true

        XCTAssertTrue(viewModel.canStartMyIDSession)

        let onboardingViewModel = AuthViewModel(apiClient: client, tokenStore: tokenStore)
        onboardingViewModel.currentStep = 3
        onboardingViewModel.myIDBirthDate = "1997-03-09"
        onboardingViewModel.myIDPassData = "AD2616659"
        // Reproduces the old authenticated-onboarding state: the generic legal
        // status auto-enabled Continue before MyID had its own recorded consent.
        onboardingViewModel.acceptedLegalTerms = true

        await onboardingViewModel.startMyIDSession()

        XCTAssertEqual(onboardingViewModel.requiredLegalDocuments.first?.body, "The complete agreement.")
        XCTAssertFalse(onboardingViewModel.acceptedLegalTerms)
        XCTAssertFalse(onboardingViewModel.canStartMyIDSession)
        XCTAssertEqual(onboardingViewModel.errorMessage, "auth_accept_required_terms".localized)
    }

    /// Step 3 used to make exactly one attempt at the agreement, so a single
    /// transient failure on the way into the step left "No required legal
    /// documents are available" standing until the user found the Try Again link —
    /// with the consent toggle and Continue both inert behind it.
    @MainActor
    func testStepThreeAgreementRecoversFromATransientFailureWithoutAManualRetry() async throws {
        let tokenStore = TestSessionTokenStore(token: "onboarding-bearer")
        let responseData = Data(
            #"""
            {
              "data": {
                "context": "auth",
                "acceptance_required": true,
                "required_documents": [{
                  "code": "qarz_qurs_terms",
                  "type": "public_offer",
                  "version": "2026-07-22",
                  "title": "Qarz-Qurs Terms",
                  "acceptance_text": "I agree to the terms.",
                  "summary": ["Identity verification consent."],
                  "body_format": "markdown",
                  "body": "The complete agreement.",
                  "content_hash": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
                }]
              }
            }
            """#.utf8
        )
        let attempts = TestCounter()
        let client = APIClient(tokenStore: tokenStore) { request in
            let url = try XCTUnwrap(request.url)
            // First attempt dies the way a step transition or a dropped packet
            // kills it; everything after answers normally.
            guard attempts.increment() > 1 else {
                throw URLError(.networkConnectionLost)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            return (responseData, response)
        }
        let viewModel = AuthViewModel(apiClient: client, tokenStore: tokenStore)

        await viewModel.loadRequiredLegalDocuments()

        XCTAssertEqual(attempts.value, 2, "The failed attempt must be retried without the user asking.")
        XCTAssertEqual(viewModel.requiredLegalDocuments.first?.body, "The complete agreement.")
        XCTAssertNil(viewModel.errorMessage, "A failure the retry recovered from is not the user's problem.")
        XCTAssertFalse(viewModel.isLoadingLegalDocuments)
    }

    /// The fetch used to run on the shared `isLoading`, so anything else in the
    /// auth flow being in flight turned it into a silent no-op — including the
    /// Try Again tap, the one control that could rescue the step.
    @MainActor
    func testStepThreeAgreementLoadsWhileAnotherAuthRequestIsInFlight() async throws {
        let tokenStore = TestSessionTokenStore(token: "onboarding-bearer")
        let responseData = Data(
            #"""
            {
              "data": {
                "context": "auth",
                "acceptance_required": true,
                "required_documents": [{
                  "code": "qarz_qurs_terms",
                  "type": "public_offer",
                  "version": "2026-07-22",
                  "title": "Qarz-Qurs Terms",
                  "acceptance_text": "I agree to the terms.",
                  "summary": ["Identity verification consent."],
                  "body_format": "markdown",
                  "body": "The complete agreement.",
                  "content_hash": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
                }]
              }
            }
            """#.utf8
        )
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (responseData, response)
        }
        let viewModel = AuthViewModel(apiClient: client, tokenStore: tokenStore)
        viewModel.isLoading = true

        await viewModel.loadRequiredLegalDocuments()

        XCTAssertEqual(viewModel.requiredLegalDocuments.first?.body, "The complete agreement.")
    }

    func testUnauthorizedResponseClearsTokenAndPublishesSessionExpiry() async throws {
        let tokenStore = TestSessionTokenStore(token: "secret")
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 401,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data(), response)
        }
        let expired = expectation(forNotification: .apiSessionExpired, object: nil)

        do {
            _ = try await client.requestData(.me)
            XCTFail("Expected an unauthorized error")
        } catch APIError.unauthorized {
            // Expected.
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        await fulfillment(of: [expired], timeout: 1)
        XCTAssertNil(tokenStore.getToken())
    }

    func testIdentityRequiredResponsePublishesVerificationRequestForMutationsAndReads() async throws {
        let tokenStore = TestSessionTokenStore(token: "phone-session")
        let responseData = Data(
            #"{"message":"Verify identity first.","code":"identity.verification_required"}"#.utf8
        )
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 403,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (responseData, response)
        }

        let mutationPrompt = expectation(forNotification: .apiIdentityVerificationRequired, object: nil)
        do {
            try await client.requestVoid(.createExpense(groupId: 1))
            XCTFail("Expected the protected mutation to be refused")
        } catch APIError.serverError(let payload) {
            XCTAssertEqual(payload.code, "identity.verification_required")
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        await fulfillment(of: [mutationPrompt], timeout: 1)

        let readPrompt = expectation(forNotification: .apiIdentityVerificationRequired, object: nil)
        do {
            _ = try await client.requestData(.groups())
            XCTFail("Expected the protected read to be refused")
        } catch APIError.serverError {
            // Expected.
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
        await fulfillment(of: [readPrompt], timeout: 1)
    }

    @MainActor
    func testProtectedActionResumesOnceAfterFreshRequiredStateAndSheetDismisses() async throws {
        let suiteName = "IdentityVerificationGateTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let meLoader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            if request.url?.path.hasSuffix("/me") == true {
                return try await meLoader.load(request)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data("{}".utf8), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("phone-session"))
        let unverified = User(
            id: 1,
            phone: "998901234567",
            firstName: nil,
            lastName: nil,
            role: nil,
            status: nil,
            identification: UserIdentificationSnapshot(
                status: 1,
                provider: nil,
                pinfl: nil,
                dateOfBirth: nil,
                gender: nil,
                identifiedAt: nil,
                requiresIdentification: true
            )
        )
        var executionCount = 0

        appState.debugSeedAuthenticatedSession(user: unverified)
        appState.performAfterIdentityVerification {
            executionCount += 1
        }

        XCTAssertNil(appState.identityVerificationRequest)
        await meLoader.waitUntilStarted()
        await meLoader.resume(
            statusCode: 200,
            data: Data(
                #"{"id":1,"identification":{"status":1,"requires_identification":true}}"#.utf8
            )
        )
        for _ in 0..<200 where appState.identityVerificationRequest == nil {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertNotNil(appState.identityVerificationRequest)
        XCTAssertEqual(executionCount, 0)

        appState.recordSuccessfulMyIDCompletion()
        XCTAssertFalse(
            appState.requiresIdentityVerification,
            "A successful completion must prevent another prompt while /me refreshes."
        )
        appState.finishIdentityVerification()

        XCTAssertNil(appState.identityVerificationRequest)
        XCTAssertEqual(executionCount, 0, "The next sheet must wait for MyID to dismiss.")

        appState.identityVerificationSheetDidDismiss()
        appState.identityVerificationSheetDidDismiss()

        XCTAssertEqual(executionCount, 1)
    }

    @MainActor
    func testProfileVerificationRefreshesKnownRequiredStateBeforePresentingSheet() async throws {
        let suiteName = "IdentityKnownRequiredResolutionTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let meLoader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            if request.url?.path.hasSuffix("/me") == true {
                return try await meLoader.load(request)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data("{}".utf8), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("phone-session"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 1,
                phone: "998901234567",
                firstName: nil,
                lastName: nil,
                role: nil,
                status: nil,
                identification: UserIdentificationSnapshot(
                    status: 1,
                    provider: nil,
                    pinfl: nil,
                    dateOfBirth: nil,
                    gender: nil,
                    identifiedAt: nil,
                    requiresIdentification: true
                )
            )
        )

        appState.requestIdentityVerification()

        XCTAssertNil(appState.identityVerificationRequest)
        await meLoader.waitUntilStarted()
        await meLoader.resume(
            statusCode: 200,
            data: Data(
                #"{"id":1,"phone":"998901234567","identification":{"status":2,"provider":"myid","pinfl":"30101800000000","identified_at":"2026-07-28T10:00:00Z","requires_identification":false}}"#.utf8
            )
        )

        for _ in 0..<200 where appState.identityAccessState != .verified {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertEqual(appState.identityAccessState, .verified)
        XCTAssertNil(appState.identityVerificationRequest)
    }

    @MainActor
    func testUnknownIdentityRefreshesMeBeforePresentingVerification() async throws {
        let suiteName = "IdentityUnknownResolutionTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let meLoader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            if request.url?.path.hasSuffix("/me") == true {
                return try await meLoader.load(request)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data("{}".utf8), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("phone-session"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 1,
                phone: "998901234567",
                firstName: nil,
                lastName: nil,
                role: nil,
                status: nil
            )
        )
        var executionCount = 0

        appState.performAfterIdentityVerification {
            executionCount += 1
        }

        XCTAssertEqual(appState.identityAccessState, .unknown)
        XCTAssertNil(appState.identityVerificationRequest)
        await meLoader.waitUntilStarted()
        XCTAssertNil(appState.identityVerificationRequest)
        await meLoader.resume(
            statusCode: 200,
            data: Data(
                #"{"id":1,"identification":{"status":1,"requires_identification":true}}"#.utf8
            )
        )

        for _ in 0..<200 where appState.identityVerificationRequest == nil {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertEqual(appState.identityAccessState, .required)
        XCTAssertNotNil(appState.identityVerificationRequest)
        XCTAssertEqual(executionCount, 0)
    }

    @MainActor
    func testQueuedForcedIdentityRefreshDoesNotUseOlderResponse() async throws {
        let suiteName = "IdentityQueuedRefreshTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let meLoader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            if request.url?.path.hasSuffix("/me") == true {
                return try await meLoader.load(request)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data("{}".utf8), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("phone-session"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 1,
                phone: "998901234567",
                firstName: nil,
                lastName: nil,
                role: nil,
                status: nil,
                identification: UserIdentificationSnapshot(
                    status: 1,
                    provider: nil,
                    pinfl: nil,
                    dateOfBirth: nil,
                    gender: nil,
                    identifiedAt: nil,
                    requiresIdentification: true
                )
            )
        )

        appState.fetchMe(force: true)
        await meLoader.waitUntilStarted()
        appState.requestIdentityVerification()
        await meLoader.resume(
            statusCode: 200,
            data: Data(
                #"{"id":1,"identification":{"status":1,"requires_identification":true}}"#.utf8
            )
        )
        await meLoader.waitUntilStarted()

        XCTAssertNil(
            appState.identityVerificationRequest,
            "The response that started before the tap must not open MyID."
        )

        await meLoader.resume(
            statusCode: 200,
            data: Data(
                #"{"id":1,"phone":"998901234567","identification":{"status":2,"provider":"myid","pinfl":"30101800000000","identified_at":"2026-07-28T10:00:00Z","requires_identification":false}}"#.utf8
            )
        )
        for _ in 0..<200 where appState.identityAccessState != .verified {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertEqual(appState.identityAccessState, .verified)
        XCTAssertNil(appState.identityVerificationRequest)
    }

    @MainActor
    func testFreshVerifiedMePromotesResumedOnboardingSession() async throws {
        let suiteName = "VerifiedOnboardingResumeTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(false, forKey: "onboarding_completed")
        defaults.set(3, forKey: "auth_onboarding_step")
        let tokenStore = TestSessionTokenStore(token: "phone-session")
        let meLoader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            if request.url?.path.hasSuffix("/me") == true {
                return try await meLoader.load(request)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data("{}".utf8), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )

        XCTAssertEqual(appState.onboardingResumeStep, 3)
        XCTAssertFalse(appState.isOnboardingComplete)
        await meLoader.waitUntilStarted()
        await meLoader.resume(
            statusCode: 200,
            data: Data(
                #"{"id":1,"phone":"998901234567","identification":{"status":2,"provider":"myid","pinfl":"30101800000000","identified_at":"2026-07-28T10:00:00Z","requires_identification":false}}"#.utf8
            )
        )
        for _ in 0..<200 where !appState.isOnboardingComplete {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertTrue(appState.isOnboardingComplete)
        XCTAssertTrue(appState.shouldShowMainTabs)
        XCTAssertNil(appState.onboardingResumeStep)
        XCTAssertTrue(defaults.bool(forKey: "onboarding_completed"))
        XCTAssertNil(defaults.object(forKey: "auth_onboarding_step"))
    }

    @MainActor
    func testServerIdentityRefusalInvalidatesTrustedCompletionAndForcesGate() async throws {
        let suiteName = "IdentityServerRefusalTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 500,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data(), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("verified-session"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 1,
                phone: "998901234567",
                firstName: "Verified",
                lastName: "User",
                role: nil,
                status: nil,
                identification: UserIdentificationSnapshot(
                    status: 2,
                    provider: "myid",
                    pinfl: "30101800000000",
                    dateOfBirth: nil,
                    gender: nil,
                    identifiedAt: "2026-07-28T10:00:00Z",
                    requiresIdentification: false
                )
            )
        )
        appState.recordSuccessfulMyIDCompletion()

        // No user action is parked behind this notification: it stands for a
        // background read that came back 403, which every ordinary list load
        // does on a phone-only session against a server that still gates reads.
        NotificationCenter.default.post(name: .apiIdentityVerificationRequired, object: nil)
        for _ in 0..<20 {
            await Task.yield()
        }

        XCTAssertFalse(appState.hasTrustedMyIDCompletion)
        XCTAssertTrue(appState.isIdentityVerificationForcedByServer)
        XCTAssertEqual(appState.identityAccessState, .required)
        // The gate is forced — the read-only banner now carries it — but the
        // passport sheet is NOT raised. This assertion used to be `NotNil`, and
        // that behaviour is what App Review saw: a modal demanding date of birth
        // and passport data, appearing on its own after sign-in with nothing the
        // user had asked for behind it, and returning on every refresh no matter
        // how often it was dismissed. Guideline 5.1.1(v) is written against
        // exactly that. A tap that needs identity still opens the sheet, because
        // that path parks its action first (`performAfterIdentityVerification`).
        XCTAssertNil(appState.identityVerificationRequest)
    }

    @MainActor
    func testPushActivationRetriesWhenSameUsersTokenRotates() throws {
        let suiteName = "PushTokenRotationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let push = TestPushNotificationController()
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 500,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data(), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: push,
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        let user = User(
            id: 9,
            phone: "998901234567",
            firstName: nil,
            lastName: nil,
            role: nil,
            status: nil
        )

        XCTAssertTrue(appState.login(token: "token-one", user: user))
        XCTAssertEqual(push.activationCount, 1)
        XCTAssertTrue(appState.login(token: "token-two", user: user))
        XCTAssertEqual(push.activationCount, 2)
        XCTAssertTrue(appState.login(token: "token-two", user: user))
        XCTAssertEqual(push.activationCount, 2)
    }

    @MainActor
    func testAppStateRetainsFullServerEnumsResponse() async throws {
        let suiteName = "ServerEnumsRetentionTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let enumsLoaded = expectation(description: "enums loaded")
        let client = APIClient(tokenStore: tokenStore) { request in
            let statusCode: Int
            let data: Data
            if request.url?.path.hasSuffix("/enums") == true {
                statusCode = 200
                data = Data(
                    #"{"users":{"status":[{"key":"active","value":1}]},"payments":{"features":{"direct_enabled":true}}}"#.utf8
                )
                enumsLoaded.fulfill()
            } else {
                statusCode = 500
                data = Data()
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: statusCode,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (data, response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        let user = User(
            id: 9,
            phone: "998901234567",
            firstName: nil,
            lastName: nil,
            role: nil,
            status: nil
        )

        XCTAssertTrue(appState.login(token: "token", user: user))
        await fulfillment(of: [enumsLoaded], timeout: 1)
        for _ in 0..<200 where appState.serverEnums == nil {
            try await Task.sleep(nanoseconds: 5_000_000)
        }

        XCTAssertNotNil(appState.serverEnums?.users?["status"])
        XCTAssertTrue(appState.capabilities.paymentsDirectEnabled)
    }

    @MainActor
    func testOnboardingMyIDRotationContinuesAtProfileSetup() async throws {
        let suiteName = "OnboardingMyIDRotationTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let client = APIClient(tokenStore: tokenStore) { request in
            let path = request.url?.path ?? ""
            let statusCode: Int
            let data: Data
            if path.hasSuffix("/complete") {
                XCTAssertEqual(
                    request.value(forHTTPHeaderField: "Authorization"),
                    "Bearer phone-token"
                )
                statusCode = 200
                data = Data(
                    #"{"token":"rotated-token","user":{"id":9,"phone":"998901234567","identification_status":2,"requires_identification":false}}"#.utf8
                )
            } else if path.hasSuffix("/me") {
                XCTAssertEqual(
                    request.value(forHTTPHeaderField: "Authorization"),
                    "Bearer rotated-token"
                )
                statusCode = 200
                // Full MyID proof, the shape a real post-verification `/me`
                // returns. It has to be strong here: `fetchMeNow` only promotes an
                // onboarding session to `.authenticated` when `hasStrongMyIDProof`
                // holds, so a weaker fixture passes this test whether or not that
                // promotion is bounded to a pre-MyID resume step.
                data = Data(
                    #"{"id":9,"phone":"998901234567","identification":{"status":2,"provider":"myid","pinfl":"12345678901234","identified_at":"2026-08-13T10:00:00+00:00","requires_identification":false}}"#.utf8
                )
            } else if path.hasSuffix("/enums") {
                statusCode = 200
                data = Data("{}".utf8)
            } else {
                XCTFail("Unexpected request: \(path)")
                statusCode = 500
                data = Data()
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: statusCode,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (data, response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        let phoneUser = User(
            id: 9,
            phone: "998901234567",
            firstName: nil,
            lastName: nil,
            role: "user",
            status: nil,
            identification: UserIdentificationSnapshot(
                status: 1,
                provider: nil,
                pinfl: nil,
                dateOfBirth: nil,
                gender: nil,
                identifiedAt: nil,
                requiresIdentification: true
            )
        )
        XCTAssertTrue(
            appState.beginOnboardingSession(token: "phone-token", user: phoneUser, resumeStep: 3)
        )
        let viewModel = AuthViewModel(apiClient: client, tokenStore: tokenStore)
        viewModel.currentStep = 4
        viewModel.myIDCode = "one-time-code"
        viewModel.myIDVerificationId = "verification-id"

        let succeeded = await viewModel.completeMyID(appState: appState)

        XCTAssertTrue(succeeded)
        XCTAssertEqual(tokenStore.getToken(), "rotated-token")
        XCTAssertTrue(appState.isLoggedIn)
        XCTAssertFalse(appState.isOnboardingComplete)
        XCTAssertEqual(appState.onboardingResumeStep, 5)
        XCTAssertEqual(viewModel.currentStep, 5)
    }

    @MainActor
    func testDeferredMyIDTokenRotationPreservesFullSameUserProfile() async throws {
        let suiteName = "DeferredMyIDProfileTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let client = APIClient(tokenStore: tokenStore) { request in
            let statusCode: Int
            let data: Data
            if request.url?.path.hasSuffix("/complete") == true {
                statusCode = 200
                data = Data(
                    #"{"token":"rotated-token","user":{"id":9,"identification_status":2,"requires_identification":false}}"#.utf8
                )
            } else if request.url?.path.hasSuffix("/enums") == true {
                statusCode = 200
                data = Data("{}".utf8)
            } else {
                statusCode = 500
                data = Data()
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: statusCode,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (data, response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        XCTAssertTrue(tokenStore.saveToken("phone-token"))
        appState.debugSeedAuthenticatedSession(
            user: User(
                id: 9,
                phone: "998901234567",
                firstName: "Legal",
                lastName: "Name",
                displayName: "Saved display name",
                role: "user",
                status: nil,
                identification: UserIdentificationSnapshot(
                    status: 1,
                    provider: nil,
                    pinfl: nil,
                    dateOfBirth: nil,
                    gender: nil,
                    identifiedAt: nil,
                    requiresIdentification: true
                ),
                currentPay: 12_300
            )
        )
        let viewModel = AuthViewModel(apiClient: client, tokenStore: tokenStore)
        viewModel.myIDCode = "one-time-code"
        viewModel.myIDVerificationId = "verification-id"

        let succeeded = await viewModel.completeMyID(appState: appState)

        XCTAssertTrue(succeeded)
        XCTAssertEqual(tokenStore.getToken(), "rotated-token")
        XCTAssertEqual(appState.currentUser?.displayName, "Saved display name")
        XCTAssertEqual(appState.currentUser?.currentPay, 12_300)
        XCTAssertEqual(appState.identityAccessState, .verified)
    }

    /// Deferred MyID re-enters `login` with the SAME account to swap in the
    /// rotated token. That is a token rotation, not a session change — and the
    /// unconditional `resetSessionScopedCaches()` that used to sit there made
    /// verifying your identity cost you your own archived and muted chats (and
    /// with them the notebook and the offline snapshots). A real account switch
    /// must still clear all of it: these keys are device-wide, not per-user.
    @MainActor
    func testSameAccountReLoginKeepsSessionScopedStateAndAnAccountSwitchClearsIt() throws {
        let suiteName = "SameAccountLoginTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        let tokenStore = TestSessionTokenStore(token: nil)
        let client = APIClient(tokenStore: tokenStore) { request in
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: try XCTUnwrap(request.url),
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            return (Data("{}".utf8), response)
        }
        let appState = AppState(
            apiClient: client,
            tokenStore: tokenStore,
            pushManager: TestPushNotificationController(),
            realtimeService: TestRealtimeController(),
            defaults: defaults
        )
        // The one member of `resetSessionScopedCaches()` that is synchronous and
        // directly readable, so it stands in for the whole purge here.
        let localState = PairChatLocalStateStore.shared
        defer { localState.clearForSessionEnd() }

        func account(_ id: Int) -> User {
            User(
                id: id,
                phone: "9989000000\(id)",
                firstName: nil,
                lastName: nil,
                role: "user",
                status: nil
            )
        }

        XCTAssertTrue(appState.login(token: "phone-token", user: account(9)))
        localState.setArchived(true, for: 424_242)
        localState.setMuted(true, for: 424_242)

        XCTAssertTrue(appState.login(token: "rotated-token", user: account(9)))

        XCTAssertTrue(
            localState.isArchived(424_242),
            "a same-account token rotation must not erase the user's own state"
        )
        XCTAssertTrue(localState.isMuted(424_242))

        XCTAssertTrue(appState.login(token: "other-token", user: account(10)))

        XCTAssertFalse(
            localState.isArchived(424_242),
            "a different account must never inherit the previous one's chat state"
        )
        XCTAssertFalse(localState.isMuted(424_242))
    }

    func testLateUnauthorizedResponseCannotClearANewerSession() async {
        let tokenStore = TestSessionTokenStore(token: "old-session")
        let loader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            try await loader.load(request)
        }
        let expired = expectation(forNotification: .apiSessionExpired, object: nil)
        expired.isInverted = true

        let request = Task { try await client.requestData(.me) }
        await loader.waitUntilStarted()
        let authorizationHeader = await loader.authorizationHeader()
        XCTAssertEqual(authorizationHeader, "Bearer old-session")
        XCTAssertTrue(tokenStore.saveToken("new-session"))
        await loader.resume(statusCode: 401, data: Data())

        do {
            _ = try await request.value
            XCTFail("Expected the old response to be rejected")
        } catch APIError.staleSession {
            // Expected.
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        await fulfillment(of: [expired], timeout: 0.1)
        XCTAssertEqual(tokenStore.getToken(), "new-session")
    }

    func testLateSuccessfulResponseIsRejectedAfterSessionChanges() async {
        let tokenStore = TestSessionTokenStore(token: "old-session")
        let loader = SuspendedDataLoader()
        let client = APIClient(tokenStore: tokenStore) { request in
            try await loader.load(request)
        }

        let request = Task { try await client.requestData(.me) }
        await loader.waitUntilStarted()
        XCTAssertTrue(tokenStore.saveToken("new-session"))
        await loader.resume(statusCode: 200, data: Data(#"{"id":1}"#.utf8))

        do {
            _ = try await request.value
            XCTFail("Expected the old response to be rejected")
        } catch APIError.staleSession {
            // Expected.
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        XCTAssertEqual(tokenStore.getToken(), "new-session")
    }

    func testSessionScopedCacheCannotRelabelOldDataAsANewerSession() {
        let tokenStore = TestSessionTokenStore(token: "old-session")
        let oldSession = tokenStore.captureSessionIdentity()
        var cache = SessionScopedValueCache<String>(ttl: 60)

        XCTAssertTrue(tokenStore.saveToken("new-session"))
        cache.save("old-user-data", session: oldSession)

        XCTAssertNil(cache.valueIfSessionMatches(tokenStore: tokenStore))
    }

#if DEBUG
    func testMyIDCredentialsAndResultsAreSensitiveNetworkLogKeys() {
        [
            "client_hash",
            "client_hash_id",
            "session_id",
            "verification_id",
            "result_code",
            "comparison_value",
            "pass_data",
            "birth_date"
        ].forEach { key in
            XCTAssertTrue(NetworkLogRedaction.isSensitiveKey(key), key)
        }

        let capability = String(repeating: "a", count: 64)
        let path = "/auth/myid/verifications/\(capability)/complete"
        let redactedPath = NetworkLogRedaction.sanitizedEndpointPath(path)
        XCTAssertFalse(redactedPath.contains(capability))
        XCTAssertEqual(redactedPath, "/auth/myid/verifications/<redacted>/complete")

        let url = URL(string: "https://api.example.test\(path)?phone=998900000000")
        let redactedURL = NetworkLogRedaction.sanitizedURLString(for: url)
        XCTAssertFalse(redactedURL.contains(capability))
        XCTAssertFalse(redactedURL.contains("998900000000"))
    }

    /// DEBUG logs now print the body rather than a field count, because a count
    /// cannot tell you which field a server objected to. What must not change is
    /// the guarantee underneath: a one-time capability never reaches the log.
    func testNetworkBodyLogsRedactSensitiveValuesButKeepTheShape() throws {
        let capability = "one-time-invite-capability"
        let data = Data(
            #"{"invite_link":"https://example.test/invite/one-time-invite-capability","title":"Private dinner","amount":"125000.00"}"#.utf8
        )

        let description = try XCTUnwrap(NetworkLogRedaction.sanitizedBodyDescription(data))

        XCTAssertFalse(description.contains(capability), "a one-time capability must never be logged")
        XCTAssertTrue(description.contains("<redacted>"))
        XCTAssertTrue(NetworkLogRedaction.isSensitiveKey("invite_link"))
        // The non-sensitive fields are the reason the log exists.
        XCTAssertTrue(description.contains("Private dinner"))
        XCTAssertTrue(description.contains("125000.00"))
    }

    /// Nested and repeated structures are redacted too — a sensitive key inside
    /// an array of objects is exactly where a recursive walk gets forgotten.
    ///
    /// The fixture used to put its only secret in a nested DICTIONARY and give
    /// the array `[{"code":…, "version":…}]`, asserting nothing but `version`'s
    /// survival. `code` is redacted by the key list on any path, so deleting the
    /// array branch of `redactedValue` outright — `return value` — left all
    /// three assertions passing. A test that cannot fail is worse than no test,
    /// so the secret now lives INSIDE the array element and its absence is what
    /// is asserted.
    func testNetworkBodyRedactionReachesNestedValues() throws {
        let data = Data(
            #"{"sdk":{"client_hash":"secret-hash","environment":"debug"},"documents":[{"client_hash":"array-secret","version":"2026-08-05"}]}"#.utf8
        )

        let description = try XCTUnwrap(NetworkLogRedaction.sanitizedBodyDescription(data))

        XCTAssertFalse(description.contains("secret-hash"), "a secret in a nested object")
        XCTAssertFalse(
            description.contains("array-secret"),
            "a secret inside an ARRAY ELEMENT — the walk must recurse through arrays, not just dictionaries"
        )
        XCTAssertTrue(description.contains("debug"), "a non-sensitive sibling must survive")
        XCTAssertTrue(
            description.contains("2026-08-05"),
            "a non-sensitive sibling INSIDE the array element must survive too"
        )
    }

    /// `display_name`, both acceptance-document party names and the cash-handover
    /// `verified_name` are as much PII as the `first_name`/`last_name` that were
    /// already on the list. They sat one line below them in the same log entry,
    /// which made the output read as complete while it was not: a contacts sync
    /// printed the chosen name of the entire address book.
    func testPersonNamesOnEveryWireKeyAreSensitive() throws {
        [
            "display_name",   // GET /me, /contacts §13.1, /users, /me/blocks, PUT /me/name
            "creditor_name",  // acceptance_document.summary §7.3 — the other party's legal name
            "debtor_name",    // acceptance_document.summary §7.3 — this party's legal name
            "verified_name",  // cash handover counterparty, Models/CashLoan.swift:233
            "name",           // ExpenseParticipant, Models/ExpenseBundle.swift:384
            "first_name",
            "last_name",
            "full_name"
        ].forEach { key in
            XCTAssertTrue(NetworkLogRedaction.isSensitiveKey(key), key)
        }

        // A block hides words, never money — and neither does this log. Amount,
        // currency, date, status and row id all have to survive, or the log stops
        // being able to say which row the server objected to.
        [
            "amount", "amount_minor", "currency_code", "due_date",
            "status", "balance", "id", "title", "version"
        ].forEach { key in
            XCTAssertFalse(NetworkLogRedaction.isSensitiveKey(key), key)
        }

        let body = Data(
            #"{"display_name":"Yulduz","summary":{"creditor_name":"KARIMOV KARIM","debtor_name":"YULDUZ AZIZOVA","period":"August"},"amount":"125000.00","currency_code":"UZS","due_date":"2026-09-01","status":"PENDING"}"#.utf8
        )
        let description = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(body, isResponse: true)
        )

        XCTAssertFalse(description.contains("Yulduz"))
        XCTAssertFalse(description.contains("KARIMOV KARIM"))
        XCTAssertFalse(description.contains("YULDUZ AZIZOVA"))
        XCTAssertTrue(description.contains("125000.00"))
        XCTAssertTrue(description.contains("UZS"))
        XCTAssertTrue(description.contains("2026-09-01"))
        XCTAssertTrue(description.contains("PENDING"))
    }

    /// `sanitizedEndpointPath` strips the verification uuid out of the URL line,
    /// and §2.5's success body then carried the SAME uuid back under a plain
    /// `id` three lines down in the same log entry. Closing that loop must not
    /// cost the row ids — `id` is an integer row number nearly everywhere in
    /// this contract, including `user.id` in this very response.
    func testVerificationCapabilityIDIsRedactedButRowIDsSurvive() throws {
        let verificationID = "3f6c1a54-0000-4000-8000-abcdef012345"
        let body = Data(
            """
            {"token":"new-bearer","user":{"id":43,"role":"user","identification_status":2},\
            "verification":{"id":"\(verificationID)","provider":"myid","status":2,\
            "result_code":"SUCCESS","comparison_value":"0.9950"}}
            """.utf8
        )

        let description = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(body, isResponse: true)
        )

        XCTAssertFalse(
            description.contains(verificationID),
            "the uuid the URL sanitiser removes must not return under `verification.id`"
        )
        XCTAssertTrue(description.contains("43"), "`user.id` is a row number and must survive")
        XCTAssertTrue(description.contains("myid"), "the shape is the point of the log")
        XCTAssertFalse(description.contains("SUCCESS"))
        XCTAssertFalse(description.contains("0.9950"))
    }

    /// The `code` exemption belongs to the error envelope, which §1.4 puts at the
    /// top level. Threaded recursively it also spared every nested `code` —
    /// including `agreements[].document_payload` (§11.10), a server-defined blob
    /// whose keys this client does not control.
    func testErrorCodeExemptionDoesNotReachNestedBlobs() throws {
        let nested = Data(
            #"{"data":{"agreements":[{"document_payload":{"code":"nested-should-not-print"}}]}}"#.utf8
        )
        let description = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(nested, isResponse: true)
        )
        XCTAssertFalse(description.contains("nested-should-not-print"))

        // The envelope itself is untouched by the narrowing — this is the whole
        // reason the exemption exists.
        let envelope = Data(#"{"message":"Nope.","code":"identity.verification_required"}"#.utf8)
        let envelopeDescription = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(envelope, isResponse: true)
        )
        XCTAssertTrue(envelopeDescription.contains("identity.verification_required"))
    }

    /// The non-JSON branch printed 2000 raw characters with no redaction at all.
    /// Two reachable ways a secret landed there: a top-level JSON scalar (the
    /// JSON parse is deliberately without `.fragmentsAllowed`, so a bare quoted
    /// token failed it), and a debug/WAF page echoing the request headers.
    func testNonJSONBodiesAreRedactedAndBounded() throws {
        let scalar = Data("\"3f6c1a54-0000-4000-8000-abcdef012345\"".utf8)
        let scalarDescription = try XCTUnwrap(NetworkLogRedaction.sanitizedBodyDescription(scalar))
        XCTAssertFalse(
            scalarDescription.contains("3f6c1a54"),
            "a top-level JSON scalar has no key to test, so its value must be omitted"
        )

        let gatewayPage = """
        <!DOCTYPE html>
        <html><head><title>504 Gateway Time-out</title></head>
        <body>Denied request: GET /me
        Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.payload.signature
        </body></html>
        """
        let pageDescription = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(Data(gatewayPage.utf8))
        )
        XCTAssertFalse(pageDescription.contains("eyJhbGciOiJIUzI1NiJ9"))
        XCTAssertTrue(
            pageDescription.contains("504 Gateway Time-out"),
            "the gateway's own diagnosis is why anyone reads this line"
        )

        let echoedLine = "Denied: GET /auth/verify?otp=123456&locale=uz Authorization: Bearer eyJhbGciOiJIUzI1NiJ9.a.b"
        let echoDescription = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(Data(echoedLine.utf8))
        )
        XCTAssertFalse(echoDescription.contains("123456"))
        XCTAssertFalse(echoDescription.contains("eyJhbGciOiJIUzI1NiJ9"))
        XCTAssertTrue(echoDescription.contains("locale=uz"), "a harmless parameter must survive")

        let flood = String(repeating: "x", count: 4000)
        let floodDescription = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(Data(flood.utf8))
        )
        XCTAssertLessThan(floodDescription.count, 700, "a one-line 4KB body must not print whole")
    }

    /// `code` is a credential in a REQUEST — the OTP, and the MyID one-time code —
    /// and the machine error code in a RESPONSE. Redacting both meant a 400
    /// printed as `{"code": "<redacted>"}`, hiding the one value the reader
    /// opened the log to find.
    func testErrorCodeSurvivesInResponsesButNotInRequests() throws {
        let request = Data(#"{"code":"111111"}"#.utf8)
        let requestDescription = try XCTUnwrap(NetworkLogRedaction.sanitizedBodyDescription(request))
        XCTAssertFalse(requestDescription.contains("111111"), "an OTP must never be logged")

        let response = Data(
            #"{"message":"Unable to confirm the MyID session.","code":"identity.myid.request_failed"}"#.utf8
        )
        let responseDescription = try XCTUnwrap(
            NetworkLogRedaction.sanitizedBodyDescription(response, isResponse: true)
        )
        XCTAssertTrue(responseDescription.contains("identity.myid.request_failed"))
    }
// The fence ends here, and it covers EVERY test above it in this block — the
// count has grown since it was written and the comment said "the two tests
// above". They all need it: `NetworkLogRedaction` is itself declared inside the
// `#if DEBUG` that opens the debug-logging section of `Core/APIClient.swift`
// (`APIClient.swift:486`; the comment cited `:344`, which has not been that
// fence for several commits), so naming the type at all fails to compile in a
// Release configuration.
//
// The fence stops here rather than running on, because `ProfileLegalSupport` is
// NOT DEBUG-only: fencing its tests meant a Release-configuration run silently
// dropped them and still exited 0.
#endif

    /// The language is passed explicitly rather than read off the host: the URL
    /// is now resolved from `LocalizationManager.storedLanguage` on every read, so
    /// asserting the bare `/privacy` path against whatever locale the test machine
    /// happens to carry would pass on an English simulator and fail on a Russian
    /// one. `routes/web.php:15-18` serves `/{page}/{locale?}` and both controllers
    /// `abort_unless(in_array($locale, ['en','ru','uz']))`, so en is the only
    /// language that may go out without a segment.
    func testPrivacyPolicyUsesPublicHTTPSURLPerLanguage() {
        for language in LocalizationManager.Language.allCases {
            let url = ProfileLegalSupport.pageURL(path: "privacy", language: language)
            XCTAssertEqual(url.scheme, "https")
            XCTAssertEqual(url.host, "qarz-qurs.uz")
            // uz-Cyrl is deliberately NOT asked for on /privacy. Probed
            // 2026-08-13: `/privacy/uz-Cyrl` answers 200 reporting
            // `locale: "uz-Cyrl"` and serves LATIN text, so requesting it would
            // render Latin under a Cyrillic promise. `/support/uz-Cyrl` below is
            // genuinely Cyrillic, which is why the two paths differ here.
            let expectedPrivacy: String
            switch language {
            case .english: expectedPrivacy = "/privacy"
            case .uzbekCyrillic: expectedPrivacy = "/privacy/uz"
            case .uzbek, .russian: expectedPrivacy = "/privacy/\(language.rawValue)"
            }
            XCTAssertEqual(url.path, expectedPrivacy)
        }

        for language in LocalizationManager.Language.allCases {
            let url = ProfileLegalSupport.pageURL(path: "support", language: language)
            XCTAssertEqual(
                url.path,
                language == .english ? "/support" : "/support/\(language.rawValue)"
            )
        }
    }

    func testProfileTermsPreferCurrentDocumentsForAcceptedUsers() throws {
        let payload = try JSONDecoder().decode(
            LegalRequiredPayload.self,
            from: Data(#"""
            {
              "context": "auth",
              "acceptance_required": false,
              "required_documents": [],
              "current_required_documents": [{
                "code": "qarz_qurs_terms",
                "version": "2026-07-28",
                "title": "Current terms",
                "content_hash": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
              }]
            }
            """#.utf8)
        )

        XCTAssertEqual(ProfileLegalSupport.documents(from: payload).map(\.title), ["Current terms"])
    }
}

final class ParticipantDecisionResultTests: XCTestCase {
    func testDecodesCompactDebtDecisionResponse() throws {
        let data = Data(#"{"data":{"debt_id":41}}"#.utf8)

        let response = try JSONDecoder().decode(
            APIResponse<DebtParticipantDecisionResult>.self,
            from: data
        )

        XCTAssertEqual(response.data.debtId, 41)
    }

    func testDecodesCompactExpenseDecisionResponse() throws {
        let data = Data(#"{"data":{"expense_id":73}}"#.utf8)

        let response = try JSONDecoder().decode(
            APIResponse<ExpenseParticipantDecisionResult>.self,
            from: data
        )

        XCTAssertEqual(response.data.expenseId, 73)
    }
}

final class BackendContractAlignmentTests: XCTestCase {
    func testObligationSourceValuesMatchBackendEnums() throws {
        XCTAssertEqual(
            try JSONDecoder().decode(ObligationSourceType.self, from: Data("4".utf8)),
            .borrowRequest
        )
        XCTAssertEqual(
            try JSONDecoder().decode(ObligationSourceType.self, from: Data("5".utf8)),
            .consolidation
        )

        let balance = try JSONDecoder().decode(
            MeBalanceItem.self,
            from: Data(
                #"{"type":"pay","source":{"type":5,"id":91,"title":"Consolidated balance","currency_code":"USD"},"scope":{"type":"pair","id":7},"amounts":{"remaining":"9.00","currency_code":"USD"}}"#.utf8
            )
        )
        XCTAssertEqual(balance.sourceType, .consolidation)
        XCTAssertEqual(balance.quickPayResolvedSourceType, .consolidation)
    }

    func testApprovalStatusesMatchBackendEnums() throws {
        let decoder = JSONDecoder()
        XCTAssertEqual(try decoder.decode(ExpenseStatus.self, from: Data("5".utf8)), .partiallyAccepted)
        XCTAssertEqual(try decoder.decode(ExpenseStatus.self, from: Data("6".utf8)), .approvalPending)
        XCTAssertEqual(try decoder.decode(ExpenseStatus.self, from: Data("7".utf8)), .rejected)
        XCTAssertEqual(try decoder.decode(DebtStatus.self, from: Data("5".utf8)), .partiallyAccepted)
        XCTAssertEqual(try decoder.decode(DebtStatus.self, from: Data("6".utf8)), .approvalPending)
        XCTAssertEqual(try decoder.decode(DebtStatus.self, from: Data("7".utf8)), .rejected)
    }

    func testConsolidationPreviewDecodesBackendPayload() throws {
        let proposal = try JSONDecoder().decode(
            ConsolidationProposal.self,
            from: Data(
                #"{"pair_id":7,"requester_id":10,"reviewer_id":20,"target_currency_code":"USD","target_amount":"123.45","target_amount_minor":12345,"acceptance_document":{"content_hash":"aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa","summary":{"title":"July obligations","source_items_count":2}},"items":[{"obligation_id":81,"source_type":4,"source_id":44,"original_amount":"150.00","original_amount_minor":15000,"remaining_amount":"123.45","remaining_amount_minor":12345,"original_currency_code":"USD","fx_rate":"1.0"}]}"#.utf8
            )
        )

        XCTAssertEqual(proposal.id, 0)
        XCTAssertEqual(proposal.requesterId, 10)
        XCTAssertEqual(proposal.reviewerId, 20)
        XCTAssertEqual(proposal.targetTotal, 12_345)
        XCTAssertEqual(proposal.acceptanceDocument?.summary?.count, 2)
        XCTAssertEqual(proposal.items?.first?.sourceType, .borrowRequest)
        XCTAssertEqual(proposal.items?.first?.originalAmount, 15_000)
        XCTAssertEqual(proposal.items?.first?.remainingAmount, 12_345)
        XCTAssertEqual(proposal.items?.first?.currencyCode, "USD")
    }

    func testQuickPayDoesNotGuessAFinancialRouteFromDisplayText() throws {
        let balance = try JSONDecoder().decode(
            MeBalanceItem.self,
            from: Data(
                #"{"type":"pay","source":{"id":91,"title":"Debt that looks payable"},"scope":{"type":"pair","id":7},"amounts":{"remaining":"9.00","currency_code":"USD"}}"#.utf8
            )
        )

        XCTAssertNil(balance.quickPayResolvedSourceType)
    }

    func testConsolidationCreationRequiresTheExactReviewedTermsAndServerItemIds() throws {
        let proposal = try JSONDecoder().decode(
            ConsolidationProposal.self,
            from: Data(
                #"{"target_currency_code":"USD","items":[{"obligation_id":81},{"obligation_id":82}]}"#.utf8
            )
        )
        let reviewed = ConsolidationPreviewRequest(
            targetCurrencyCode: "USD",
            obligationIds: nil,
            dueDate: "2026-08-01"
        )

        XCTAssertEqual(
            PairConsolidationPresentationSupport.reviewedObligationIds(
                proposal: proposal,
                reviewedInput: reviewed,
                currentInput: reviewed
            ),
            [81, 82]
        )
        XCTAssertNil(
            PairConsolidationPresentationSupport.reviewedObligationIds(
                proposal: proposal,
                reviewedInput: reviewed,
                currentInput: ConsolidationPreviewRequest(
                    targetCurrencyCode: "UZS",
                    obligationIds: nil,
                    dueDate: "2026-08-01"
                )
            )
        )
    }
}

final class PaymentContractTests: XCTestCase {
    func testExecuteRequestEncodesOnlyContractKeys() throws {
        let idempotencyKey = UUID().uuidString
        // §0.0.10: `mode` and nested `target` are 422s now, `scope_type` is the
        // integer, and `source_type`/`source_id` sit at the top level.
        let request = UnifiedPayExecuteRequest(
            filters: PaySelectionFilters(
                scope: .pair(12),
                counterpartyUserId: nil,
                target: PayTarget(sourceType: .expense, sourceId: 41)
            ),
            amount: 900,
            payCurrencyCode: "UZS",
            sourceCurrencyCode: "USD",
            paymentChannel: .cashOffline,
            idempotencyKey: idempotencyKey
        )

        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )

        // Exactly what POST /pay validates (§10.0). `mode` and the nested `target`
        // are REJECTED with a 422 now rather than ignored (§0.0.10) — deliberately,
        // because `mode: "all"` sent alongside a target used to drop the target
        // silently and pay everything owed in the scope.
        XCTAssertEqual(
            Set(object.keys),
            [
                "scope_type",
                "scope_id",
                "amount",
                "source_type",
                "source_id",
                "pay_currency_code",
                "source_currency_code",
                "payment_method",
                "idempotency_key"
            ]
        )
        XCTAssertEqual(object["idempotency_key"] as? String, idempotencyKey)
        XCTAssertEqual(object["payment_method"] as? String, "cash")
        XCTAssertNil(object["review_token"])
        XCTAssertNil(object["mode"], "`mode` is a 422 now, not an ignored key")
        XCTAssertNil(object["target"], "the nested target is a 422 now")
        // The INTEGER, matching ScopeTypeEnum and GET /me/balances. It was the
        // string "pair" / "group" on the old unified endpoint.
        XCTAssertEqual(object["scope_type"] as? Int, 2)
        XCTAssertEqual(object["source_type"] as? Int, 2)
        XCTAssertEqual(object["source_id"] as? Int, 41)
    }

    /// Every filter is optional since §0.0.10 — an empty body settles everything
    /// the payer owes anybody — so a request that names nothing must put nothing
    /// on the wire, not `null`s the validator would read as a half-applied filter.
    func testExecuteRequestOmitsEveryFilterItWasNotGiven() throws {
        let request = UnifiedPayExecuteRequest(
            filters: .none,
            amount: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil,
            paymentChannel: .cashOffline,
            idempotencyKey: UUID().uuidString
        )
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )
        XCTAssertEqual(Set(object.keys), ["payment_method", "idempotency_key"])
    }

    /// `counterparty_user_id` settles up with one person across every scope they
    /// share, which previously took two calls because the only way to say "pay"
    /// was to name a scope in the URL.
    func testCounterpartySettleSendsNoScope() throws {
        let request = UnifiedPayPreviewRequest(
            filters: PaySelectionFilters(scope: nil, counterpartyUserId: 45, target: nil),
            amount: nil,
            payCurrencyCode: nil,
            sourceCurrencyCode: nil
        )
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )
        XCTAssertEqual(Set(object.keys), ["counterparty_user_id"])
        XCTAssertEqual(object["counterparty_user_id"] as? Int, 45)
    }

    /// `data.selection` echoes the filters the server applied, `null` for each one
    /// omitted — the only thing that confirms the call did what the screen said.
    func testPreviewDecodesTheSelectionEcho() throws {
        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(
                #"{"selection":{"scope_type":null,"scope_id":null,"counterparty_user_id":45,"source_type":null,"source_id":null},"allocations":[{"obligation_id":26,"scope_type":2,"scope_id":12,"source_type":1,"source_id":20,"creditor_id":45,"currency_code":"UZS","remaining_before":"500.00","allocate_amount":"500.00","remaining_after":"0.00"}],"total_allocated":"500.00","amount_left":"0.00"}"#.utf8
            )
        )

        let selection = try XCTUnwrap(preview.selection)
        XCTAssertEqual(selection.counterpartyUserId, 45)
        XCTAssertNil(selection.scopeType)
        XCTAssertTrue(
            selection.matches(PaySelectionFilters(scope: nil, counterpartyUserId: 45, target: nil))
        )
        // A cross-scope settle needs to say which pair or group each line came
        // from — `obligation_id` alone stopped being unique.
        XCTAssertEqual(preview.allocations.first?.scopeType, .pair)
        XCTAssertEqual(preview.allocations.first?.scopeId, 12)
    }

    func testPreviewDecodesLiveBodyWithoutReviewToken() throws {
        // The captured §7.1 body. Hard-decoding a review token turned every 200
        // into a keyNotFound and every settle attempt into a generic error.
        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(
                #"{"allocations":[],"total_allocated":"9.00","amount_left":"0.00","source_currency_code":"USD","pay_currency_code":"UZS","fx_rate":"12850.00"}"#.utf8
            )
        )

        XCTAssertEqual(preview.totalAllocated, 900)
        XCTAssertEqual(preview.amountLeft, 0)
        XCTAssertEqual(preview.fxRate, "12850.00")
    }

    func testMakeExecuteRequestTakesNoReviewToken() throws {
        let input = payInput(amount: 900)
        var state = PayReviewState()
        let revision = state.beginPreview(for: input)
        let snapshot = try XCTUnwrap(state.accept(payPreview(), for: revision))
        let request = snapshot.input.makeExecuteRequest(
            paymentChannel: .cashOffline,
            idempotencyKey: UUID().uuidString
        )
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )

        // The snapshot is purely client-side proof that the payer saw these
        // figures; nothing on the wire ties an execute back to a preview.
        XCTAssertEqual(snapshot.input, input)
        XCTAssertNil(object["review_token"])
    }

    func testPayRequestAmountRefusesOverCeilingInsteadOfPayingAll() {
        // `.value(nil)` means "pay every outstanding item". An entry past
        // Money::MAX_MINOR must be refused, not silently promoted to that.
        XCTAssertEqual(
            PayFlowAmountSupport.requestAmount(
                mode: .all,
                amountText: "99999999999999999999",
                target: nil
            ),
            .invalid(messageKey: "error_amount_exceeds_max")
        )
        XCTAssertEqual(
            PayFlowAmountSupport.requestAmount(
                mode: .target,
                amountText: "99999999999999999999",
                target: PayTarget(sourceType: .expense, sourceId: 41)
            ),
            .invalid(messageKey: "error_amount_exceeds_max")
        )
        XCTAssertEqual(
            PayFlowAmountSupport.requestAmount(mode: .all, amountText: "", target: nil),
            .value(nil)
        )
    }

    func testPreviewUsesSourceCurrencyForSourceAllocations() throws {
        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(
                #"{"allocations":[],"total_allocated":"9.00","amount_left":"0.00","total_allocated_pay_amount":"115650.00","amount_left_pay_amount":"0.00","source_currency_code":"USD","pay_currency_code":"UZS","fx_rate":"12850.00"}"#.utf8
            )
        )

        let presentation = PayFlowComponentSupport.previewPresentation(preview: preview)

        XCTAssertEqual(presentation.displayCurrencyCode, "USD")
        XCTAssertNotNil(presentation.summaryRows.first(where: { $0.id == "pay_equivalent" }))
    }

    func testAllocationUsesServerSourceTitleWithoutExposingItsInternalID() throws {
        let allocation = try JSONDecoder().decode(
            PayAllocation.self,
            from: Data(
                #"{"obligation_id":17,"source_type":2,"source_id":2201,"source_title":"Team dinner","creditor_id":9,"remaining_before":"20.00","allocate_amount":"9.00","remaining_after":"11.00"}"#.utf8
            )
        )

        XCTAssertEqual(allocation.sourceTitle, "Team dinner")
        XCTAssertEqual(PayFlowTargetSupport.targetDescription(for: allocation), "Team dinner")
        XCTAssertFalse(PayFlowTargetSupport.targetDescription(for: allocation).contains("2201"))
    }

    func testAllocationFromOlderServerFallsBackToLocalizedTypeWithoutAnInternalID() throws {
        let allocation = try JSONDecoder().decode(
            PayAllocation.self,
            from: Data(
                #"{"obligation_id":17,"source_type":2,"source_id":2201,"creditor_id":9,"remaining_before":"20.00","allocate_amount":"9.00","remaining_after":"11.00"}"#.utf8
            )
        )

        XCTAssertNil(allocation.sourceTitle)
        // `sourceType` is optional since the lenient-enum hardening; the
        // fixture's type 2 is known, so it must still resolve.
        XCTAssertEqual(
            PayFlowTargetSupport.targetDescription(for: allocation),
            try XCTUnwrap(allocation.sourceType).title
        )
        XCTAssertFalse(PayFlowTargetSupport.targetDescription(for: allocation).contains("2201"))
    }

    func testInvalidatedPreviewRevisionRejectsAStaleResponse() throws {
        let input = payInput(amount: 900)
        var state = PayReviewState()
        let request = state.beginPreview(for: input)

        state.invalidate()

        XCTAssertNil(state.accept(try payPreview(), for: request))
        XCTAssertNil(state.reviewedSnapshot)
    }

    func testExecutionRequiresTheExactReviewedInput() throws {
        let reviewedInput = payInput(amount: 900)
        let editedInput = payInput(amount: 1_000)
        var state = PayReviewState()
        let request = state.beginPreview(for: reviewedInput)
        let snapshot = try XCTUnwrap(state.accept(payPreview(), for: request))

        XCTAssertEqual(state.executableSnapshot(matching: reviewedInput), snapshot)
        XCTAssertNil(state.executableSnapshot(matching: editedInput))
    }

    func testTargetOptionPreservesItsNonUZSCurrency() throws {
        let item = try JSONDecoder().decode(
            MeBalanceItem.self,
            from: Data(
                #"{"type":"pay","source":{"type":"debt","id":41,"title":"Loan","currency_code":"USD"},"scope":{"type":"pair","id":7},"amounts":{"remaining":"9.00","currency_code":"USD"}}"#.utf8
            )
        )

        let option = try XCTUnwrap(
            PayTargetOptionsSupport.build(from: [item], selection: .scope(.pair(7))).first
        )

        XCTAssertEqual(option.remainingAmount, 900)
        XCTAssertEqual(option.currencyCode, "USD")
        XCTAssertNotEqual(
            MoneyCodec.currencyString(fromMinorUnits: option.remainingAmount, code: option.currencyCode),
            MoneyCodec.currencyString(fromMinorUnits: option.remainingAmount, code: "UZS")
        )
    }

    func testFixedTargetLocksItsSourceCurrencyAndKeepsItInThePickerOptions() {
        let target = PayTarget(sourceType: .expense, sourceId: 41)
        var form = PayFlowFormState(defaultMode: .all, fixedTarget: target)

        form.applyInitialSelections(
            defaultAmount: 900,
            defaultPayCurrencyCode: "USD",
            defaultSourceCurrencyCode: "USD",
            preferredPayCurrencyCode: "UZS",
            currencyOptions: ["UZS"]
        )

        XCTAssertEqual(form.payCurrencySelection, "USD")
        XCTAssertEqual(form.sourceCurrencySelection, "USD")
        form.sourceCurrencySelection = "UZS"
        XCTAssertEqual(
            form.resolvedSourceCurrencyCode(
                fixedTarget: target,
                defaultSourceCurrencyCode: "USD"
            ),
            "USD"
        )
        XCTAssertEqual(
            PayFlowCurrencySupport.currencyOptions(from: "UZS", including: ["USD"]),
            ["USD", "UZS"]
        )
    }

    private func payInput(amount: Int) -> PayOperationInput {
        PayOperationInput(
            scope: .pair(7),
            amount: amount,
            mode: .target,
            target: PayTarget(sourceType: .expense, sourceId: 41),
            payCurrencyCode: "UZS",
            sourceCurrencyCode: "USD"
        )
    }

    private func payPreview() throws -> PayPreviewResult {
        try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(
                #"{"allocations":[],"total_allocated":"9.00","amount_left":"0.00","source_currency_code":"USD","pay_currency_code":"UZS"}"#.utf8
            )
        )
    }
}

final class MoneyPresentationContractTests: XCTestCase {
    func testExpensePrimaryAmountUsesPlannedAmountAndBackendCurrency() throws {
        let expense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":73,"scope_id":7,"creator_id":10,"title":"Trip","currency_code":"USD","status":1,"split_type":1,"planned_amount":"125.00","total_paid":"0.00"}"#.utf8
            )
        )

        XCTAssertEqual(
            ExpenseAmountPresentationSupport.primaryAmountText(for: expense),
            MoneyCodec.currencyString(fromMinorUnits: 12_500, code: "USD")
        )
        XCTAssertNotEqual(
            ExpenseAmountPresentationSupport.primaryAmountText(for: expense),
            MoneyCodec.currencyString(fromMinorUnits: expense.totalPaid, code: "USD")
        )
    }

    func testDebtDetailCarriesBackendCurrencyThroughHeaderProgressAndParticipants() throws {
        let debt = try JSONDecoder().decode(
            Debt.self,
            from: Data(
                // No `target_amount`: no debt endpoint sends one
                // (`ShowDebtAction.php:90-120`), so the headline figure has to
                // come from the participants' `planned_amount` — which is what
                // `snapshot.amountText` asserts below.
                #"{"id":41,"scope_id":7,"creator_id":10,"borrower_id":20,"title":"Loan","currency_code":"USD","mode":2,"status":2,"participants":[{"user_id":20,"full_name":"Ali","planned_amount":"125.00","status":1}],"obligations":[{"id":91,"debtor_id":20,"currency_code":"USD","amount":"125.00","amount_paid":"25.00","remaining_amount":"100.00","status":1}]}"#.utf8
            )
        )

        let snapshot = DebtDetailSnapshot.make(debt: debt, currentUserId: 20)

        XCTAssertEqual(snapshot.amountText, MoneyCodec.currencyString(fromMinorUnits: 12_500, code: "USD"))
        XCTAssertEqual(snapshot.progress?.paidText, MoneyCodec.currencyString(fromMinorUnits: 2_500, code: "USD"))
        XCTAssertEqual(snapshot.progress?.totalText, MoneyCodec.currencyString(fromMinorUnits: 12_500, code: "USD"))
        XCTAssertEqual(
            snapshot.participants.first?.plannedAmountText,
            MoneyCodec.currencyString(fromMinorUnits: 12_500, code: "USD")
        )
    }

    func testBundleAndGroupSummariesPreserveSuppliedCurrenciesWithoutCombiningThem() throws {
        let bundle = try JSONDecoder().decode(
            ExpenseBundle.self,
            from: Data(
                #"{"id":4,"group_id":7,"creator_id":10,"title":"Trip","status":1,"created_at":"2026-07-21T10:00:00Z","summary":{"expenses_count":2,"total_planned_amount":"125.00","total_paid":"25.00","currency_code":"USD"}}"#.utf8
            )
        )
        let bundleSnapshot = BundleDetailSnapshot.make(bundle: bundle, obligations: [], currentUserId: nil)
        XCTAssertEqual(
            bundleSnapshot.plannedAmountText,
            MoneyCodec.currencyString(fromMinorUnits: 12_500, code: "USD")
        )

        let group = try JSONDecoder().decode(
            AppGroup.self,
            from: Data(
                #"{"id":7,"title":"Trip","status":1,"owner_id":10,"current_user_owes_by_currency":{"USD":"9.00"},"current_user_takes_by_currency":{"UZS":"100000.00"}}"#.utf8
            )
        )
        // `total_paid` now reports money ACTUALLY paid (§0), so it must differ from
        // `planned_amount` here — equal figures make the old "spend = total_paid"
        // reading look correct forever.
        let usdExpense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"USD","status":2,"split_type":1,"planned_amount":"10.00","total_paid":"2.00"}"#.utf8
            )
        )
        let uzsExpense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":2,"scope_id":7,"creator_id":10,"title":"Taxi","currency_code":"UZS","status":2,"split_type":1,"planned_amount":"50000.00","total_paid":"0.00"}"#.utf8
            )
        )
        let groupSnapshot = GroupProfileSnapshot.make(
            group: group,
            members: [],
            expenses: [usdExpense, uzsExpense],
            debts: [],
            bundles: []
        )

        XCTAssertEqual(groupSnapshot.totalSpendByCurrency["USD"], 1_000)
        XCTAssertEqual(groupSnapshot.totalSpendByCurrency["UZS"], 5_000_000)
        XCTAssertEqual(groupSnapshot.netByCurrency["USD"], -900)
        XCTAssertEqual(groupSnapshot.netByCurrency["UZS"], 10_000_000)
        guard case .caution = groupSnapshot.netTone else {
            return XCTFail("A mixed group position with money owed must use the caution tone")
        }
    }

    func testExpenseDisplayAmountPrefersPlannedOverPartialPayment() throws {
        let expense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":1,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":2,"split_type":1,"planned_amount":"500000.00","total_paid":"100000.00"}"#.utf8
            )
        )

        // The bill is what the row is about. `total_paid` is progress against it.
        XCTAssertEqual(MoneyChatPaymentSupport.expenseDisplayAmount(expense), 50_000_000)
        XCTAssertNotEqual(MoneyChatPaymentSupport.expenseDisplayAmount(expense), 10_000_000)
    }

    func testExpenseDisplayAmountFallsBackToTotalPaidWhenPlannedIsZero() throws {
        let expense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":2,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":2,"split_type":1,"total_paid":"100000.00"}"#.utf8
            )
        )

        XCTAssertEqual(MoneyChatPaymentSupport.expenseDisplayAmount(expense), 10_000_000)
    }

    func testGroupTotalSpentUsesPlannedAmountNotLedgerPayments() throws {
        let group = try JSONDecoder().decode(
            AppGroup.self,
            from: Data(#"{"id":7,"title":"Trip","status":1,"owner_id":10}"#.utf8)
        )
        let expense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":1,"scope_id":7,"creator_id":10,"title":"Taxi","currency_code":"UZS","status":2,"split_type":1,"planned_amount":"50000.00","total_paid":"0.00"}"#.utf8
            )
        )

        let snapshot = GroupProfileSnapshot.make(
            group: group,
            members: [],
            expenses: [expense],
            debts: [],
            bundles: []
        )

        // Nothing has been paid yet, but the group has certainly spent.
        XCTAssertEqual(snapshot.totalSpendByCurrency["UZS"], 5_000_000)
        XCTAssertTrue(snapshot.hasActivity)
    }

    func testExpenseNetAmountUsesPaidByUserIdBeforeObligationsExist() throws {
        let expense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":3,"scope_id":7,"creator_id":10,"paid_by_user_id":20,"title":"Dinner","currency_code":"UZS","status":6,"split_type":1,"planned_amount":"500000.00","total_paid":"0.00"}"#.utf8
            )
        )

        // Obligations only exist once every participant accepts, so this branch
        // renders the whole DRAFT -> APPROVAL_PENDING window. The payer is owed;
        // the creator merely typed it in and still owes their own share.
        XCTAssertEqual(
            MoneyChatPaymentSupport.expenseNetAmount(
                expense: expense,
                userId: 20,
                displayAmount: 50_000_000,
                shareAmount: 25_000_000
            ),
            25_000_000
        )
        XCTAssertEqual(
            MoneyChatPaymentSupport.expenseNetAmount(
                expense: expense,
                userId: 10,
                displayAmount: 50_000_000,
                shareAmount: 25_000_000
            ),
            -25_000_000
        )
    }

    func testExpenseNetAmountFallsBackToCreatorWhenPaidByUserIdIsAbsent() throws {
        let expense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":4,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":6,"split_type":1,"planned_amount":"500000.00","total_paid":"0.00"}"#.utf8
            )
        )

        XCTAssertEqual(
            MoneyChatPaymentSupport.expenseNetAmount(
                expense: expense,
                userId: 10,
                displayAmount: 50_000_000,
                shareAmount: 25_000_000
            ),
            25_000_000
        )
    }

    func testCustomSplitRequestEncodesBothShareAmountAndPlannedAmount() throws {
        // The live create validators name the column `share_amount`; the handoff
        // documents `planned_amount`. Sending both keeps a rename on either side
        // from silently dropping the per-person figure of a custom split.
        guard case .success(let input) = ExpenseCreationSupport.validateInput(
            scope: .group(7),
            title: "Dinner",
            amount: "500.00",
            splitType: .custom,
            participants: [10, 20],
            customSharesByUserId: [10: "300.00", 20: "200.00"],
            bundleId: nil,
            currencyCode: "USD"
        ) else {
            return XCTFail("A balanced custom split must validate")
        }

        let request = ExpenseCreationSupport.buildGroupRequest(from: input)
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )
        let participants = try XCTUnwrap(object["participants"] as? [[String: Any]])

        XCTAssertEqual(participants.count, 2)
        for participant in participants {
            let shareAmount = try XCTUnwrap(participant["share_amount"] as? String)
            XCTAssertNotNil(participant["user_id"] as? Int)
            XCTAssertEqual(participant["planned_amount"] as? String, shareAmount)
        }
        XCTAssertEqual(
            Set(participants.compactMap { $0["share_amount"] as? String }),
            ["300.00", "200.00"]
        )
    }
}

/// Money is the one thing the client may not round, wrap or re-scale. Every case
/// below is a value the backend either rejects outright (§0 B1/B4) or reads
/// differently from the way the old client did.
final class MoneyContractTests: XCTestCase {
    func testZeroDecimalCurrencySetMatchesBackendEnum() {
        // §9: UZS, JPY, KRW, VND, ISK. ISK was missing, so an ISK field offered a
        // decimal separator and the amount came back 422 amount.sub_unit_not_allowed.
        for code in ["UZS", "ISK", "JPY", "KRW", "VND"] {
            XCTAssertTrue(MoneyCodec.isZeroDecimal(code), code)
        }
        XCTAssertTrue(MoneyCodec.isZeroDecimal(" isk "))
        XCTAssertTrue(MoneyCodec.isZeroDecimal("uzs"))
        for code in ["USD", "EUR", "RUB", "KZT"] {
            XCTAssertFalse(MoneyCodec.isZeroDecimal(code), code)
        }

        let printed = MoneyCodec.currencyString(fromMinorUnits: 273_333, code: "ISK")
        XCTAssertFalse(printed.contains("."))
        XCTAssertFalse(printed.contains(","))
    }

    func testMinorUnitsRejectsAmountsPastTheBackendCeiling() {
        XCTAssertEqual(
            MoneyCodec.minorUnits(fromMajorString: "9999999999.99"),
            MoneyCodec.maxMinorUnits
        )
        XCTAssertEqual(MoneyCodec.maxMinorUnits, 999_999_999_999)
        XCTAssertNil(MoneyCodec.minorUnits(fromMajorString: "10000000000.00"))
        XCTAssertNil(MoneyCodec.minorUnits(fromMajorString: "99999999999999999999"))
        // This one used to go NEGATIVE, and the split preview rendered it back.
        XCTAssertNil(MoneyCodec.minorUnits(fromMajorString: "999999999999999999999999"))
        XCTAssertEqual(MoneyCodec.minorUnits(fromMajorString: "-9999999999.99"), -999_999_999_999)
        XCTAssertNil(MoneyCodec.minorUnits(fromMajorString: "-10000000000.00"))
    }

    func testMinorUnitsFromMajorDecimalIsBoundedBeforeIntConversion() throws {
        XCTAssertEqual(
            MoneyCodec.minorUnits(fromMajorDecimal: try XCTUnwrap(Decimal(string: "9999999999.99"))),
            999_999_999_999
        )
        XCTAssertNil(MoneyCodec.minorUnits(fromMajorDecimal: try XCTUnwrap(Decimal(string: "1e20"))))
        XCTAssertNil(MoneyCodec.minorUnits(fromMajorDecimal: Decimal.nan))

        // `.intValue` truncates silently, so the bound has to come first: no
        // positive input may ever surface as a negative figure.
        for text in ["1", "9999999999.99", "10000000000.00", "99999999999999999999"] {
            let decimal = try XCTUnwrap(Decimal(string: text))
            if let minor = MoneyCodec.minorUnits(fromMajorDecimal: decimal) {
                XCTAssertGreaterThanOrEqual(minor, 0, text)
            }
        }
    }

    func testAmountParseSeparatesMidKeystrokeFromPastTheCeiling() {
        XCTAssertEqual(MoneyCodec.parse(majorString: "12."), .unparseable)
        XCTAssertEqual(MoneyCodec.parse(majorString: ""), .unparseable)
        XCTAssertEqual(MoneyCodec.parse(majorString: "12.34"), .value(1234))
        XCTAssertEqual(MoneyCodec.parse(majorString: "99999999999999999999"), .exceedsCeiling)
    }

    func testCurrencyCeilingNarrowsForZeroDecimalCurrencies() {
        XCTAssertEqual(MoneyCodec.ceilingMinorUnits(for: "USD"), 999_999_999_999)
        // A zero-decimal currency cannot carry the trailing "99": that would be a
        // 422 amount.sub_unit_not_allowed, not a legal maximum.
        XCTAssertEqual(MoneyCodec.ceilingMinorUnits(for: "UZS"), 999_999_999_900)
        XCTAssertEqual(MoneyCodec.ceilingMinorUnits(for: nil), 999_999_999_900)
    }

    func testClampSnapsAnOverCeilingEntryInsteadOfKeepingIt() {
        // Previously the 20-digit text was returned unchanged and survived into
        // the split preview as a wrapped amount.
        XCTAssertEqual(
            MoneyInput.clamp("99999999999999999999", maxMinor: 999_999_999_900),
            "9999999999"
        )
        XCTAssertEqual(MoneyInput.clamp("12.", maxMinor: 5000), "12.")
        XCTAssertEqual(MoneyInput.clamp("40.00", maxMinor: 5000), "40.00")
        XCTAssertEqual(MoneyInput.clamp("60.00", maxMinor: 5000), "50")
    }

    func testNormalizedForDisplayDropsStaleSubUnitWhenCurrencySwitches() {
        XCTAssertEqual(MoneyInput.normalizedForDisplay("12.34", currencyCode: "USD"), "12.34")
        // The currency-change re-run is the point: the sanitizer only ever saw
        // keystrokes, so a USD "12.34" survived a switch to UZS and was submitted.
        XCTAssertEqual(MoneyInput.normalizedForDisplay("12.34", currencyCode: "UZS"), "12")
        XCTAssertEqual(MoneyInput.normalizedForDisplay("1 234.56", currencyCode: "UZS"), "1 234")
    }

    func testNormalizedForDisplayIsIdempotentAndGroups() {
        let once = MoneyInput.normalizedForDisplay("1234567.8", currencyCode: "USD")
        XCTAssertEqual(once, "1 234 567.8")
        // The field runs this on every keystroke, so unchanged text must not drift.
        XCTAssertEqual(MoneyInput.normalizedForDisplay(once, currencyCode: "USD"), once)
    }

    func testNormalizedForDisplayAppliesCeilingThenCallerCap() {
        XCTAssertEqual(
            MoneyInput.normalizedForDisplay("99999999999999999999", currencyCode: "UZS"),
            "9 999 999 999"
        )
        XCTAssertEqual(
            MoneyInput.normalizedForDisplay(
                "99999999999999999999",
                currencyCode: "UZS",
                capMinor: 820_000
            ),
            "8 200"
        )
        // A cap that is not on the currency's own unit must not reintroduce a tiyin.
        XCTAssertEqual(
            MoneyInput.normalizedForDisplay("999", currencyCode: "UZS", capMinor: 1234),
            "12"
        )
    }

    func testCustomShareCannotExceedTheBill() {
        // A pair/group custom share typed above the total is pulled back to the
        // total rather than only being flagged red after the fact.
        XCTAssertEqual(
            MoneyInput.normalizedForDisplay("900", currencyCode: "UZS", capMinor: 50_000),
            "500"
        )
    }

    func testDecodeMinorUnitsPrefersTheDecimalStringContract() throws {
        XCTAssertEqual(try decodedAmount(#"{"amount":"50000.00"}"#), 5_000_000)
        XCTAssertEqual(try decodedAmount(#"{"amount":"12.55"}"#), 1255)
    }

    func testDecodeMinorUnitsReadsABareIntegerAsMajorUnits() throws {
        // The old code returned the integer as MINOR units — a silent 100x
        // understatement, and one that disagreed with the Double branch below it.
        XCTAssertEqual(try decodedAmount(#"{"amount":50000}"#), 5_000_000)
        XCTAssertEqual(try decodedAmount(#"{"amount":50000.0}"#), 5_000_000)
        XCTAssertThrowsError(try decodedAmount(#"{"amount":99999999999999999999}"#)) { error in
            XCTAssertTrue(error is DecodingError, "\(error)")
        }
    }

    func testDecodeMinorUnitsIfPresentStillHonoursNullAndMissingKeys() throws {
        XCTAssertNil(try decodedOptionalAmount(#"{"amount":null}"#))
        XCTAssertNil(try decodedOptionalAmount("{}"))
        XCTAssertEqual(try decodedOptionalAmount(#"{"amount":"0.00"}"#), 0)
    }

    // MARK: - Fixtures

    private struct RequiredAmountFixture: Decodable {
        let amount: Int

        enum CodingKeys: String, CodingKey {
            case amount
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            amount = try container.decodeMinorUnits(forKey: .amount)
        }
    }

    private struct OptionalAmountFixture: Decodable {
        let amount: Int?

        enum CodingKeys: String, CodingKey {
            case amount
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            amount = try container.decodeMinorUnitsIfPresent(forKey: .amount)
        }
    }

    private func decodedAmount(_ json: String) throws -> Int {
        try JSONDecoder().decode(RequiredAmountFixture.self, from: Data(json.utf8)).amount
    }

    private func decodedOptionalAmount(_ json: String) throws -> Int? {
        try JSONDecoder().decode(OptionalAmountFixture.self, from: Data(json.utf8)).amount
    }
}

/// Contract §13.4: render direction from `direction`, never from `creator_id`.
/// `direction` is viewer-relative, `creditor_id`/`debtor_id` are absolute, and
/// direction is independent of `mode` (§5.1).
final class DebtDirectionContractTests: XCTestCase {
    func testPairDebtCreateRequestCarriesTheChosenDirection() throws {
        for (direction, wireValue) in [
            (DebtDirection.iOweThem, "i_owe_them"),
            (DebtDirection.theyOweMe, "they_owe_me")
        ] {
            guard case .success(let input) = DebtCreationSupport.validatePairInput(
                title: "Doc sample",
                amount: "50000",
                direction: direction,
                mode: .collectOnly,
                currencyCode: "UZS"
            ) else {
                return XCTFail("A valid pair debt must validate for \(wireValue)")
            }

            let request = DebtCreationSupport.buildPairRequest(from: input, note: nil)
            let object = try XCTUnwrap(
                JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
            )

            // The key must be present in BOTH cases: an omitted direction is what
            // the server silently defaults to THEY_OWE_ME.
            XCTAssertEqual(object["direction"] as? String, wireValue)
        }
    }

    func testUntouchedPairDraftDefaultsToTheyOweMeIndependentOfMode() {
        var draft = CreatePairDebtDraft()
        XCTAssertEqual(draft.direction, .theyOweMe)
        // DIR-1: COLLECT_ONLY, not REPAY_EXACT. `mode` is required server-side
        // with no default, so whatever the draft holds is what persists — and
        // REPAY_EXACT opens a reverse obligation against the lender once the
        // debt is repaid. That round trip must be chosen, never inherited.
        XCTAssertEqual(draft.mode, .collectOnly)

        // One control must never write two unrelated contract fields.
        draft.direction = .iOweThem
        XCTAssertEqual(draft.mode, .collectOnly)

        var other = CreatePairDebtDraft()
        other.mode = .repayExact
        XCTAssertEqual(other.direction, .theyOweMe)
    }

    /// DIR-1, group side. Same reasoning as the pair draft above.
    func testUntouchedGroupDraftDefaultsToCollectOnly() {
        XCTAssertEqual(CreateGroupDebtDraft().mode, .collectOnly)
    }

    func testGroupDebtCreateRequestSendsCreditorIdNotBorrowerId() throws {
        for splitType in [SplitType.equal, SplitType.custom] {
            guard case .success(let input) = DebtCreationSupport.validateGroupInput(
                title: "Trip",
                amount: "500.00",
                creditorId: 44,
                lenderIds: [20, 30],
                mode: .repayExact,
                splitType: splitType,
                customAmountsByLenderId: splitType == .custom ? [20: "300.00", 30: "200.00"] : [:],
                currencyCode: "USD"
            ) else {
                return XCTFail("A balanced group debt must validate for \(splitType)")
            }

            let request = DebtCreationSupport.buildGroupRequest(from: input, note: nil)
            let data = try JSONEncoder().encode(request)
            let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

            XCTAssertEqual(object["creditor_id"] as? Int, 44)
            XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("borrower_id"))
        }
    }

    func testDebtDecodesDirectionAndAbsoluteIdsAndToleratesUnknownDirection() throws {
        let debt = try decodedDebt(
            #"{"id":18,"creator_id":44,"borrower_id":44,"creditor_id":44,"debtor_id":45,"direction":"i_owe_them","mode":1,"status":1}"#
        )
        XCTAssertEqual(debt.direction, .iOweThem)
        XCTAssertEqual(debt.creditorId, 44)
        XCTAssertEqual(debt.debtorId, 45)

        // A direction the server invents later must not take the list down with it.
        let unknown = try decodedDebt(
            #"{"id":18,"creator_id":44,"borrower_id":44,"creditor_id":44,"debtor_id":45,"direction":"someday_maybe","mode":1,"status":1}"#
        )
        XCTAssertNil(unknown.direction)

        // `borrower_id` is GONE from every debt payload and from the create input
        // (§0.0.8) — it was a duplicate of `creditor_id` emitted in nine places,
        // under a name that read backwards. A server that still sends it must not
        // be able to supply a creditor by the old name: an absent creditor stays
        // absent, which is what stops "unknown" from collapsing into user 0 and
        // reading as "you owe" for both parties.
        let legacy = try decodedDebt(#"{"id":19,"creator_id":44,"borrower_id":20,"mode":1,"status":1}"#)
        XCTAssertNil(legacy.creditorId)

        // §0.0.9: every debt payload now carries `planned_amount`, so a DRAFT has
        // an amount from creation instead of only inside its participants' shares.
        let draft = try decodedDebt(
            #"{"id":20,"creator_id":44,"creditor_id":44,"planned_amount":"50000.00","mode":1,"status":1}"#
        )
        XCTAssertEqual(draft.plannedAmount, "50000.00")
        XCTAssertNil(draft.finalizedAmount)
        XCTAssertEqual(DebtDetailSnapshot.plannedTotalMinor(for: draft), 5_000_000)

        // §7.1: both are null when there is no single answer — a group debt with
        // three participants has no one debtor, and a bystander reading a debt
        // between two others is not a party to it.
        let bystanderView = try decodedDebt(#"{"id":21,"creator_id":44,"creditor_id":44,"mode":1,"status":2}"#)
        XCTAssertNil(bystanderView.debtorId)
        XCTAssertNil(bystanderView.direction)
    }

    func testDebtDetailSnapshotReportsDirectionAndNeverInfersItFromCreator() throws {
        let pairDebt = try decodedDebt(
            #"{"id":18,"scope_id":9,"creator_id":44,"creditor_id":45,"debtor_id":44,"direction":"i_owe_them","title":"Doc sample","mode":1,"status":1}"#
        )
        // The creator sees "I owe them": the snapshot did not infer from creatorId.
        XCTAssertEqual(
            DebtDetailSnapshot.make(debt: pairDebt, currentUserId: 44).directionText,
            "debt_dir_i_owe".localized
        )

        let groupDebt = try decodedDebt(
            #"{"id":20,"scope_id":7,"creator_id":10,"creditor_id":44,"title":"Trip","mode":2,"status":1}"#
        )
        XCTAssertEqual(
            DebtDetailSnapshot.make(debt: groupDebt, currentUserId: 44).directionText,
            "debt_dir_they_owe".localized
        )

        let unknownDebt = try decodedDebt(
            #"{"id":21,"scope_id":7,"creator_id":10,"title":"Trip","mode":2,"status":1}"#
        )
        XCTAssertNil(DebtDetailSnapshot.make(debt: unknownDebt, currentUserId: 44).directionText)
    }

    func testDebtParticipantTagsLeadWithCreditorNotCreator() throws {
        let iOwe = try decodedDebt(
            #"{"id":18,"scope_id":9,"creator_id":44,"creditor_id":45,"debtor_id":44,"direction":"i_owe_them","title":"Doc sample","mode":1,"status":1}"#
        )
        let iOweTags = MoneyChatParticipantSupport.debtParticipantTags(
            debt: iOwe,
            currentUserId: 44,
            fallbackName: { "User \($0)" },
            excludeCreatorIfPossible: false
        )
        XCTAssertEqual(iOweTags.first?.id, 45)
        XCTAssertFalse(iOweTags.contains { $0.id == 44 })

        let theyOwe = try decodedDebt(
            #"{"id":19,"scope_id":9,"creator_id":44,"creditor_id":44,"debtor_id":45,"direction":"they_owe_me","title":"Doc sample","mode":1,"status":1}"#
        )
        XCTAssertEqual(
            MoneyChatParticipantSupport.debtParticipantTags(
                debt: theyOwe,
                currentUserId: 44,
                fallbackName: { "User \($0)" },
                excludeCreatorIfPossible: false
            ).first?.id,
            44
        )

        // Neither direction nor creditor id: omit the tag rather than name user 0.
        let unknown = try decodedDebt(
            #"{"id":20,"scope_id":9,"creator_id":44,"title":"Doc sample","mode":1,"status":1}"#
        )
        let unknownTags = MoneyChatParticipantSupport.debtParticipantTags(
            debt: unknown,
            currentUserId: 44,
            fallbackName: { "User \($0)" },
            excludeCreatorIfPossible: false
        )
        XCTAssertTrue(unknownTags.isEmpty)
        XCTAssertFalse(unknownTags.contains { $0.id == 0 })
    }

    private func decodedDebt(_ json: String) throws -> Debt {
        try JSONDecoder().decode(Debt.self, from: Data(json.utf8))
    }
}

final class BalanceContractTests: XCTestCase {
    func testBalanceMajorAmountStringsDecodeToMinorUnits() throws {
        let item = try JSONDecoder().decode(
            MeBalanceItem.self,
            from: Data(
                #"{"type":"pay","amounts":{"total":"1150.00","remaining":"900.00","paid":"250.00","currency_code":"UZS"}}"#.utf8
            )
        )

        XCTAssertEqual(item.totalAmount, 115_000)
        XCTAssertEqual(item.remainingAmount, 90_000)
        XCTAssertEqual(item.paidAmount, 25_000)
        XCTAssertEqual(item.displayCurrencyCode, "UZS")
    }
}

final class CashPaymentPresentationTests: XCTestCase {
    func testCashRequestUsesItsOwnCurrency() throws {
        let request = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(
                #"{"id":17,"status":1,"amount":"9.00","currency_code":"USD"}"#.utf8
            )
        )

        XCTAssertEqual(
            PayFlowComponentSupport.cashRequestAmountText(request, fallbackCurrencyCode: "UZS"),
            MoneyCodec.currencyString(fromMinorUnits: 900, code: "USD")
        )
    }

    /// The inverse of what this test used to assert. `tender_amount`,
    /// `tender_currency_code` and `reviewed_fx_rate` exist in no migration and no
    /// formatter on `wepay@dev` — they came from the vendored `backend/` spec. A cash
    /// request is denominated only in its own `amount`/`currency_code`, so preferring
    /// "tender evidence" rendered a $9.00 request as 10 800 000 so'm.
    func testCashRequestAmountUsesTheRowsOwnAmountAndCurrency() throws {
        let request = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(
                #"{"id":18,"status":1,"amount":"9.00","currency_code":"USD","tender_amount":"108000.00","tender_currency_code":"UZS","reviewed_fx_rate":"12000.000000000000"}"#.utf8
            )
        )

        XCTAssertEqual(request.amount, 900)
        XCTAssertEqual(request.currencyCode, "USD")
        XCTAssertEqual(
            PayFlowComponentSupport.cashRequestAmountText(request, fallbackCurrencyCode: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 900, code: "USD")
        )
    }

    func testPairHistoryRecoversPendingCashRequestAndOnlyShowsRoleSafeActions() throws {
        let item = try JSONDecoder().decode(
            PairHistoryItem.self,
            from: Data(
                #"{"type":"cash_payment_request","id":17,"pair_id":7,"event_at":"2026-07-21T10:00:00Z","payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":1}"#.utf8
            )
        )
        let request = try XCTUnwrap(item.cashPaymentRequest)

        XCTAssertEqual(request.amount, 900)
        XCTAssertEqual(request.currencyCode, "USD")
        XCTAssertEqual(
            CashPaymentRequestActionSupport.availableActions(for: request, currentUserId: 20),
            [.confirm, .dispute]
        )
        XCTAssertEqual(
            CashPaymentRequestActionSupport.availableActions(for: request, currentUserId: 10),
            [.cancel]
        )
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: request, currentUserId: 99).isEmpty
        )
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: request, currentUserId: nil).isEmpty
        )
    }

    func testCashRequestWithMissingStatusExposesNoFinancialAction() throws {
        let request = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(
                #"{"id":19,"payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD"}"#.utf8
            )
        )

        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: request, currentUserId: 20).isEmpty
        )
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: request, currentUserId: 10).isEmpty
        )
    }

    func testAvailableActionsAreEmptyForEveryTerminalStatus() throws {
        let pending = try decodedRequest(#"{"id":1,"payer_id":10,"receiver_id":20,"status":1}"#)
        XCTAssertEqual(
            CashPaymentRequestActionSupport.availableActions(for: pending, currentUserId: 20),
            [.confirm, .dispute]
        )
        XCTAssertEqual(
            CashPaymentRequestActionSupport.availableActions(for: pending, currentUserId: 10),
            [.cancel]
        )

        // CONFIRMED(2), CANCELLED(3), DISPUTED(4) and EXPIRED(5) are all final on
        // the server: confirm, cancel and dispute each answer 409 from here, so a
        // button would only buy the payer an error.
        for status in [2, 3, 4, 5] {
            let terminal = try decodedRequest(
                #"{"id":2,"payer_id":10,"receiver_id":20,"status":\#(status)}"#
            )
            XCTAssertEqual(terminal.status?.rawValue, status)
            XCTAssertTrue(
                CashPaymentRequestActionSupport.availableActions(for: terminal, currentUserId: 20).isEmpty,
                "receiver, status \(status)"
            )
            XCTAssertTrue(
                CashPaymentRequestActionSupport.availableActions(for: terminal, currentUserId: 10).isEmpty,
                "payer, status \(status)"
            )
        }

        let statusless = try decodedRequest(#"{"id":3,"payer_id":10,"receiver_id":20}"#)
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: statusless, currentUserId: 20).isEmpty
        )
        XCTAssertTrue(
            CashPaymentRequestActionSupport.availableActions(for: pending, currentUserId: 99).isEmpty
        )
    }

    func testCashRequestStatusLabelCoversAllFiveCodes() {
        let labels = CashPaymentRequestStatus.allCodes.map {
            PayFlowComponentSupport.cashRequestStatusLabel($0)
        }

        for (status, label) in zip(CashPaymentRequestStatus.allCodes, labels) {
            let resolved = label ?? ""
            XCTAssertFalse(resolved.isEmpty, "\(status)")
            // `status_label` is English prose the contract reserves the right to
            // reword, so the client owns the wording in all three languages.
            XCTAssertNotEqual(resolved, "Pending receiver confirmation", "\(status)")
        }
        XCTAssertNil(PayFlowComponentSupport.cashRequestStatusLabel(nil))
    }

    func testExecutionOutcomeNeverClaimsSuccessWithoutACashRequest() throws {
        // POST /pay never settles anything, so an empty cash_payment_requests is a
        // 200 that left nothing to confirm and nothing recorded — not a payment.
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"pending_receiver_confirmation","cash_payment_requests":[]}"#
                )
            ),
            .inconsistent
        )
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"pending_receiver_confirmation","cash_payment_requests":[{"id":16,"payer_id":51,"receiver_id":50,"status":1}]}"#
                )
            ),
            .awaitingConfirmation
        )
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"recorded","cash_payment_requests":[{"id":16,"payer_id":51,"receiver_id":50,"status":2}]}"#
                )
            ),
            .recorded
        )
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"not_recorded","cash_payment_requests":[{"id":16,"status":3},{"id":17,"status":4},{"id":18,"status":5}]}"#
                )
            ),
            .notRecorded
        )
        // Three different labels that agree the ledger took nothing must NOT read as
        // a split result — only a confirmed leg beside an unconfirmed one does. A
        // group pay fans out one request per creditor, so this is reachable, and
        // calling it "recorded" would claim a leg settled that never touched the
        // ledger.
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"recorded","cash_payment_requests":[{"id":16,"status":2},{"id":17,"status":3}]}"#
                )
            ),
            .mixed
        )
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"pending_receiver_confirmation","cash_payment_requests":[{"id":16,"status":2},{"id":17,"status":1}]}"#
                )
            ),
            .mixed
        )
        // No row code at all: the response's own ledger word is the fallback.
        XCTAssertEqual(
            PayFlowComponentSupport.executionOutcome(
                for: try decodedExecution(
                    #"{"success":true,"ledger_status":"recorded","cash_payment_requests":[{"id":16,"payer_id":51,"receiver_id":50}]}"#
                )
            ),
            .recorded
        )
    }

    private func decodedRequest(_ json: String) throws -> CashPaymentRequest {
        try JSONDecoder().decode(CashPaymentRequest.self, from: Data(json.utf8))
    }

    private func decodedExecution(_ json: String) throws -> PayExecutionResult {
        try JSONDecoder().decode(PayExecutionResult.self, from: Data(json.utf8))
    }
}

private extension CashPaymentRequestStatus {
    /// §9 `payments.cash_request_status`, in wire order.
    static let allCodes: [CashPaymentRequestStatus] = [
        .pending, .confirmed, .cancelled, .disputed, .expired
    ]
}

/// §1 "Errors": a failure has to reach the UI whole. `code` and Laravel's
/// `errors` map coexist on the same 422, and only `status` says what the person
/// is allowed to do next.
final class ServerErrorPayloadContractTests: XCTestCase {
    func testServerErrorPayloadKeepsCodeAlongsideValidationErrors() async throws {
        let client = APIClient(tokenStore: ErrorPayloadTokenStore(token: "token")) { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 422, httpVersion: nil, headerFields: nil)
            )
            let data = Data(
                #"{"message":"Validation error.","code":"debt.participants_required","errors":{"participants":["required"]}}"#.utf8
            )
            return (data, response)
        }

        do {
            _ = try await client.requestData(.me)
            XCTFail("Expected a server error")
        } catch APIError.serverError(let payload) {
            // The old flattener dropped `code` whenever `errors` was present —
            // i.e. on exactly the responses that carry field errors.
            XCTAssertEqual(payload.status, 422)
            XCTAssertEqual(payload.code, "debt.participants_required")
            XCTAssertEqual(payload.fieldErrors["participants"], ["required"])
            XCTAssertEqual(payload.fieldMessages(for: "participants"), ["required"])
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRecoveryFollowsContractStatusPolicy() {
        XCTAssertEqual(APIErrorPayload(status: 403).recovery, .notAllowed)
        XCTAssertFalse(APIErrorPayload(status: 403).recovery.allowsRetry)
        XCTAssertEqual(APIErrorPayload(status: 404).recovery, .refresh)
        XCTAssertFalse(APIErrorPayload(status: 404).recovery.allowsRetry)
        XCTAssertEqual(APIErrorPayload(status: 409).recovery, .refetch)
        XCTAssertTrue(APIErrorPayload(status: 409).recovery.allowsRetry)
        XCTAssertEqual(APIErrorPayload(status: 422).recovery, .fieldError)
        XCTAssertEqual(APIErrorPayload(status: 503).recovery, .retry)
        XCTAssertTrue(APIErrorPayload(status: 503).recovery.allowsRetry)

        let throttled = APIErrorPayload(status: 429, retryAfter: 45)
        XCTAssertEqual(throttled.recovery, .countdown(seconds: 45))
        XCTAssertFalse(throttled.recovery.allowsRetry)
    }

    func testRetryAfterIsParsedFromBodyThenHeader() async throws {
        let fromBody = try await payload(
            statusCode: 429,
            body: #"{"code":"auth.otp_resend_cooldown","retry_after":59}"#
        )
        XCTAssertEqual(fromBody.retryAfter, 59)
        let expectedAvailability = fromBody.receivedAt.addingTimeInterval(59)
        let availableAt = try XCTUnwrap(fromBody.retryAvailableAt)
        XCTAssertEqual(availableAt.timeIntervalSince(expectedAvailability), 0, accuracy: 0.001)

        // A proxy that rewrites the body still leaves the standard header.
        let fromHeader = try await payload(
            statusCode: 429,
            body: #"{"code":"auth.otp_resend_cooldown"}"#,
            headers: ["Retry-After": "30"]
        )
        XCTAssertEqual(fromHeader.retryAfter, 30)

        // Neither: a plain Retry, never a countdown stuck at zero.
        let neither = try await payload(statusCode: 429, body: #"{"code":"auth.rate_limited"}"#)
        XCTAssertNil(neither.retryAfter)
        XCTAssertNil(neither.retryAvailableAt)
    }

    func testMalformedRetryAfterDoesNotDiscardTheCode() async throws {
        // A strict synthesized decoder would fail the whole payload over
        // `retry_after` and lose the one field the client cannot do without.
        let stringSeconds = try await payload(
            statusCode: 429,
            body: #"{"message":"Too many attempts.","code":"auth.otp_attempts_exceeded","retry_after":"59"}"#
        )
        XCTAssertEqual(stringSeconds.code, "auth.otp_attempts_exceeded")
        XCTAssertEqual(stringSeconds.retryAfter, 59)

        let boolSeconds = try await payload(
            statusCode: 429,
            body: #"{"message":"Too many attempts.","code":"auth.otp_attempts_exceeded","retry_after":true}"#
        )
        XCTAssertEqual(boolSeconds.code, "auth.otp_attempts_exceeded")
        XCTAssertNil(boolSeconds.retryAfter)
    }

    func testAPIErrorAdvisesTheServersRetryWindow() {
        // Replaces the hardcoded 60s guess: the server is the only party that
        // knows how much of its own window is left.
        XCTAssertEqual(
            AuthRetryAdvice.seconds(
                from: APIError.serverError(
                    APIErrorPayload(status: 429, code: "auth.otp_resend_cooldown", retryAfter: 59)
                )
            ),
            59
        )
        XCTAssertNil(
            AuthRetryAdvice.seconds(
                from: APIError.serverError(APIErrorPayload(status: 422, code: "auth.otp_invalid"))
            )
        )
    }

    private func payload(
        statusCode: Int,
        body: String,
        headers: [String: String]? = nil
    ) async throws -> APIErrorPayload {
        let client = APIClient(tokenStore: ErrorPayloadTokenStore(token: "token")) { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: url,
                    statusCode: statusCode,
                    httpVersion: nil,
                    headerFields: headers
                )
            )
            return (Data(body.utf8), response)
        }

        do {
            _ = try await client.requestData(.me)
        } catch APIError.serverError(let payload) {
            return payload
        }
        // NOT XCTSkip. "The transport did not surface a server error payload" is
        // precisely the regression the callers of this helper guard against, and
        // a skip reported it as nothing at all while the run still exited 0.
        // Fail loudly, then throw so the caller cannot continue on a fabricated
        // payload.
        XCTFail("Expected a server error payload from status \(statusCode); none was thrown")
        throw ErrorPayloadHelperFailure.noServerErrorPayload
    }
}

private enum ErrorPayloadHelperFailure: Error {
    case noServerErrorPayload
}

private final class ErrorPayloadTokenStore: SessionTokenStore {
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

@MainActor
final class ExpenseDraftDeletionContractTests: XCTestCase {
    func testDraftDeleteUsesTheExistingGroupAndPairExpenseDetailRoutes() async throws {
        let cases: [(ScopeContext, String)] = [
            (.group(12), "/groups/12/expenses/73"),
            (.pair(7), "/pairs/7/expenses/73")
        ]

        for (scope, expectedPathSuffix) in cases {
            let recorder = RequestRecorder()
            let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
                await recorder.record(request)
                let url = try XCTUnwrap(request.url)
                let response = try XCTUnwrap(
                    HTTPURLResponse(url: url, statusCode: 204, httpVersion: nil, headerFields: nil)
                )
                return (Data(), response)
            }
            let viewModel = ExpensesViewModel(scope: scope, apiClient: client)

            let deleted = await viewModel.deleteDraftExpense(expenseId: 73)
            XCTAssertTrue(deleted)
            let captured = await recorder.lastRequest()
            XCTAssertEqual(captured?.method, "DELETE")
            XCTAssertTrue(captured?.path.hasSuffix(expectedPathSuffix) == true)
        }
    }
}

@MainActor
final class MutationCompletionContractTests: XCTestCase {
    func testPairExpenseCreateInsertsCreatedDraftIntoTheList() async throws {
        let recorder = RequestRecorder()
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            await recorder.record(request)
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 201, httpVersion: nil, headerFields: nil)
            )
            // The pair endpoint returns the created DRAFT in the same `data`
            // envelope the group endpoint does; discarding it left the new row
            // invisible until the next full refetch.
            let data = Data(
                #"{"data":{"id":42,"scope_type":2,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":1,"split_type":1,"planned_amount":"500000.00","total_paid":"0.00"}}"#.utf8
            )
            return (data, response)
        }
        let viewModel = ExpensesViewModel(scope: .pair(7), apiClient: client)

        let created = await viewModel.createExpense(
            title: "Dinner",
            amount: "500000",
            splitType: .equal,
            participants: []
        )

        XCTAssertTrue(created)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.expenses.first?.id, 42)
        let requests = await recorder.allRequests()
        XCTAssertEqual(requests.count, 1, "The create must not be followed by a refetch")
        XCTAssertEqual(requests.first?.method, "POST")
        XCTAssertTrue(requests.first?.path.hasSuffix("/pairs/7/expenses") == true)
    }

    func testPairDebtCreationCompletesWithoutWaitingForAListRefresh() async throws {
        let recorder = RequestRecorder()
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            await recorder.record(request)
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 201, httpVersion: nil, headerFields: nil)
            )
            let data = Data(
                #"{"data":{"id":404,"scope_type":2,"scope_id":7,"creator_id":1,"borrower_id":1,"title":"Rent","mode":2,"currency_code":"UZS","split_type":2,"status":1}}"#.utf8
            )
            return (data, response)
        }
        let viewModel = DebtsViewModel(scope: .pair(7), apiClient: client)

        let created = await viewModel.createPairDebt(title: "Rent", amount: "100000", mode: .collectOnly)

        XCTAssertTrue(created)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.debts.map(\.id), [404])
        let requests = await recorder.allRequests()
        XCTAssertEqual(requests.count, 1)
        XCTAssertEqual(requests.first?.method, "POST")
        XCTAssertTrue(requests.first?.path.hasSuffix("/pairs/7/debts") == true)
    }

    func testSuccessfulFinalizeReturnsWithoutWaitingForRefresh() async {
        let refresh = SuspendedRefresh()
        let refreshStarted = expectation(description: "refresh started")
        let returned = expectation(description: "finalize returned")
        let operation = Task {
            let success = await MoneyChatPresentationSupport.finalizeAndRefresh(
                finalize: { true },
                refreshOnSuccess: {
                    await refresh.run {
                        refreshStarted.fulfill()
                    }
                }
            )
            returned.fulfill()
            return success
        }

        await fulfillment(of: [refreshStarted], timeout: 0.5)
        let didStartRefresh = await refresh.isStarted
        XCTAssertTrue(didStartRefresh)
        await fulfillment(of: [returned], timeout: 0.5)

        await refresh.resume()
        let success = await operation.value
        XCTAssertTrue(success)
    }
}

/// The three finalizers — the operation that turns a draft into real obligations.
///
/// Each is covered on the two paths that decide whether money exists: a success,
/// where the local model has to end up saying what the server said, and a 409 with
/// a mapped code, where the MAPPED sentence (never the generic fallback) has to
/// reach the user and the local status has to stay exactly where it was.
@MainActor
final class FinalizeContractTests: XCTestCase {
    // MARK: Debt

    func testGroupDebtFinalizeAdoptsTheServerStateOnSuccess() async throws {
        let finalizedDebt = #"{"id":404,"scope_type":1,"scope_id":12,"creator_id":1,"creditor_id":1,"debtor_id":2,"title":"Rent","mode":2,"currency_code":"UZS","split_type":2,"status":2,"finalized_amount":"100000.00","finalized_at":"2026-07-21T10:00:00Z"}"#
        let recorder = RequestRecorder()
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            await recorder.record(request)
            let url = try XCTUnwrap(request.url)
            let isFinalize = request.httpMethod == "POST"
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: url,
                    statusCode: isFinalize ? 204 : 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            // Finalize answers 204, so everything the local model learns about the
            // new obligation arrives on the refresh that follows it.
            if isFinalize {
                return (Data(), response)
            }
            let body = url.path.hasSuffix("/debts/404")
                ? #"{"data":\#(finalizedDebt)}"#
                : #"{"data":[\#(finalizedDebt)]}"#
            return (Data(body.utf8), response)
        }
        let viewModel = DebtsViewModel(scope: .group(12), apiClient: client)

        let finalized = await viewModel.finalizeDebt(debtId: 404)

        XCTAssertTrue(finalized)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.selectedDebt?.status, .active)
        XCTAssertEqual(viewModel.selectedDebt?.finalizedAmount, "100000.00")
        XCTAssertEqual(viewModel.debts.map(\.id), [404])
        let requests = await recorder.allRequests()
        XCTAssertEqual(requests.first?.method, "POST")
        XCTAssertTrue(requests.first?.path.hasSuffix("/groups/12/debts/404/finalize") == true)
    }

    func testGroupDebtFinalizeRefusalShowsTheMappedCopyAndKeepsTheDraft() async throws {
        let draftDebt = #"{"id":404,"scope_type":1,"scope_id":12,"creator_id":1,"creditor_id":1,"debtor_id":2,"title":"Rent","mode":2,"currency_code":"UZS","split_type":2,"status":1}"#
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            let url = try XCTUnwrap(request.url)
            if request.httpMethod == "POST" {
                let refusal = try XCTUnwrap(
                    HTTPURLResponse(url: url, statusCode: 409, httpVersion: nil, headerFields: nil)
                )
                return (Data(#"{"code":"debt.invalid_state"}"#.utf8), refusal)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            return (Data(#"{"data":\#(draftDebt)}"#.utf8), response)
        }
        let viewModel = DebtsViewModel(scope: .group(12), apiClient: client)
        await viewModel.fetchDebtDetails(debtId: 404)

        let finalized = await viewModel.finalizeDebt(debtId: 404)

        XCTAssertFalse(finalized)
        XCTAssertFalse(viewModel.isLoading)
        // The line mapped from `debt.invalid_state`, not the generic 409 fallback.
        XCTAssertEqual(viewModel.errorMessage, "error_code_already_finalized".localized)
        XCTAssertNotEqual(viewModel.errorMessage, "unknown_error_message".localized)
        XCTAssertEqual(viewModel.errorPayload?.status, 409)
        XCTAssertEqual(viewModel.selectedDebt?.status, .draft)
    }

    // MARK: Expense

    func testPairExpenseFinalizeAdoptsTheServerStateOnSuccess() async throws {
        let finalizedExpense = #"{"id":73,"scope_type":2,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":2,"split_type":1,"planned_amount":"500000.00","total_paid":"0.00","participants":[{"user_id":10,"share_amount":"250000.00"},{"user_id":11,"share_amount":"250000.00"}]}"#
        // List rows carry no `participants`, which is the whole reason the finalize
        // body's confirmed set is kept as an override.
        let listRow = #"{"id":73,"scope_type":2,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":2,"split_type":1,"planned_amount":"500000.00","total_paid":"0.00"}"#
        let recorder = RequestRecorder()
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            await recorder.record(request)
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            let body = url.path.hasSuffix("/expenses")
                ? #"{"data":[\#(listRow)]}"#
                : #"{"data":\#(finalizedExpense)}"#
            return (Data(body.utf8), response)
        }
        let viewModel = ExpensesViewModel(scope: .pair(7), apiClient: client)

        let finalized = await viewModel.finalizeExpense(expenseId: 73)

        XCTAssertTrue(finalized)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertEqual(viewModel.participantOverridesByExpenseId[73], [10, 11])
        XCTAssertEqual(viewModel.selectedExpense?.status, .finalized)
        XCTAssertEqual(viewModel.expenses.map(\.id), [73])
        let requests = await recorder.allRequests()
        XCTAssertEqual(requests.first?.method, "POST")
        XCTAssertTrue(requests.first?.path.hasSuffix("/pairs/7/expenses/73/finalize") == true)
    }

    func testPairExpenseFinalizeRefusalShowsTheMappedCopyAndKeepsTheDraft() async throws {
        let draftExpense = #"{"id":73,"scope_type":2,"scope_id":7,"creator_id":10,"title":"Dinner","currency_code":"UZS","status":1,"split_type":1,"planned_amount":"500000.00","total_paid":"0.00"}"#
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            let url = try XCTUnwrap(request.url)
            if request.httpMethod == "POST" {
                let refusal = try XCTUnwrap(
                    HTTPURLResponse(url: url, statusCode: 409, httpVersion: nil, headerFields: nil)
                )
                // Was `expense.not_draft`, which §0.0.3 retired when DELETE
                // stopped being gated on draft status. This is a live 409 that
                // refuses the same way and leaves the draft standing.
                return (Data(#"{"code":"expense.obligations_locked_by_payments"}"#.utf8), refusal)
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            return (Data(#"{"data":\#(draftExpense)}"#.utf8), response)
        }
        let viewModel = ExpensesViewModel(scope: .pair(7), apiClient: client)
        await viewModel.fetchExpenseDetails(expenseId: 73)

        let finalized = await viewModel.finalizeExpense(expenseId: 73)

        XCTAssertFalse(finalized)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.errorMessage, "error_code_obligations_locked_by_payments".localized)
        XCTAssertNotEqual(viewModel.errorMessage, "unknown_error_message".localized)
        XCTAssertEqual(viewModel.selectedExpense?.status, .draft)
        XCTAssertTrue(viewModel.participantOverridesByExpenseId.isEmpty)
    }

    // MARK: Bundle

    func testBundleFinalizeAdoptsTheRefreshedBundleOnSuccess() async throws {
        let finalizedBundle = #"{"id":4,"group_id":7,"creator_id":10,"title":"Trip","note":null,"status":2,"finalized_at":"2026-07-21T10:00:00Z","settled_at":null,"created_at":"2026-07-20T10:00:00Z","expenses":[{"id":1,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"UZS","planned_amount":"820000.00","split_type":1,"status":2,"total_paid":"0.00"}],"summary":{"expenses_count":1,"total_planned_amount":"820000.00","total_paid":"0.00"}}"#
        let recorder = RequestRecorder()
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            await recorder.record(request)
            let url = try XCTUnwrap(request.url)
            let isFinalize = request.httpMethod == "POST"
            let response = try XCTUnwrap(
                HTTPURLResponse(
                    url: url,
                    statusCode: isFinalize ? 204 : 200,
                    httpVersion: nil,
                    headerFields: nil
                )
            )
            if isFinalize {
                return (Data(), response)
            }
            let body = url.path.hasSuffix("/obligations")
                ? #"{"data":[]}"#
                : #"{"data":\#(finalizedBundle)}"#
            return (Data(body.utf8), response)
        }
        let viewModel = BundlesViewModel(groupId: 7, apiClient: client)

        let finalized = await viewModel.finalizeBundle(bundleId: 4)

        XCTAssertTrue(finalized)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertNil(viewModel.obligationsError)
        XCTAssertEqual(viewModel.selectedBundle?.status, .finalized)
        XCTAssertEqual(viewModel.selectedBundle?.expenses?.count, 1)
        let requests = await recorder.allRequests()
        XCTAssertEqual(requests.first?.method, "POST")
        XCTAssertTrue(requests.first?.path.hasSuffix("/groups/7/expense-bundles/4/finalize") == true)
    }

    func testBundleFinalizeRefusalShowsTheMappedCopyAndKeepsTheDraft() async throws {
        let draftBundle = #"{"id":4,"group_id":7,"creator_id":10,"title":"Trip","note":null,"status":1,"finalized_at":null,"settled_at":null,"created_at":"2026-07-20T10:00:00Z","expenses":[{"id":1,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"UZS","planned_amount":"820000.00","split_type":1,"status":1,"total_paid":"0.00"}],"summary":{"expenses_count":1,"total_planned_amount":"820000.00","total_paid":"0.00"}}"#
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            let url = try XCTUnwrap(request.url)
            if request.httpMethod == "POST" {
                let refusal = try XCTUnwrap(
                    HTTPURLResponse(url: url, statusCode: 409, httpVersion: nil, headerFields: nil)
                )
                return (
                    Data(#"{"code":"expense_bundle.expense_not_finalized"}"#.utf8),
                    refusal
                )
            }
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            return (Data(#"{"data":\#(draftBundle)}"#.utf8), response)
        }
        let viewModel = BundlesViewModel(groupId: 7, apiClient: client)
        await viewModel.fetchBundleDetails(bundleId: 4)

        let finalized = await viewModel.finalizeBundle(bundleId: 4)

        XCTAssertFalse(finalized)
        XCTAssertFalse(viewModel.isLoading)
        XCTAssertEqual(viewModel.errorMessage, "error_code_not_finalized".localized)
        XCTAssertNotEqual(viewModel.errorMessage, "unknown_error_message".localized)
        XCTAssertEqual(viewModel.selectedBundle?.status, .draft)
    }
}

@MainActor
final class AppLockSecurityTests: XCTestCase {
    func testTokenBackedOnboardingIsAnAuthenticatedSession() {
        XCTAssertTrue(
            AppSessionState.onboarding(resumeStep: 2, user: nil).requiresAuthenticatedSession
        )
        XCTAssertFalse(AppSessionState.signedOut.requiresAuthenticatedSession)
    }

    func testAuthenticatedContentIsProtectedBeforePreparationAndWhileLocked() {
        XCTAssertTrue(
            AppLockManager.shouldProtectAuthenticatedContent(
                isLoggedIn: true,
                isFaceIDEnabled: true,
                didPrepareAtLaunch: false,
                isLocked: false
            )
        )
        XCTAssertTrue(
            AppLockManager.shouldProtectAuthenticatedContent(
                isLoggedIn: true,
                isFaceIDEnabled: true,
                didPrepareAtLaunch: true,
                isLocked: true
            )
        )
        XCTAssertFalse(
            AppLockManager.shouldProtectAuthenticatedContent(
                isLoggedIn: true,
                isFaceIDEnabled: true,
                didPrepareAtLaunch: true,
                isLocked: false
            )
        )
        XCTAssertFalse(
            AppLockManager.shouldProtectAuthenticatedContent(
                isLoggedIn: false,
                isFaceIDEnabled: true,
                didPrepareAtLaunch: false,
                isLocked: true
            )
        )
    }

    func testFreshSignInStaysUnlockedButLogoutClearsAnExistingLock() {
        let manager = AppLockManager()

        manager.prepareAtLaunch(isLoggedIn: false, isFaceIDEnabled: true)
        manager.handleSessionChange(isLoggedIn: true, isFaceIDEnabled: true)
        XCTAssertFalse(manager.isLocked)

        manager.handleScenePhaseChange(.background, isLoggedIn: true, isFaceIDEnabled: true)
        manager.handleSessionChange(isLoggedIn: true, isFaceIDEnabled: true)
        XCTAssertTrue(manager.isLocked)

        manager.handleSessionChange(isLoggedIn: false, isFaceIDEnabled: true)
        XCTAssertFalse(manager.isLocked)
    }

    func testInactiveInterruptionDoesNotLockButBackgroundQueuesAuthentication() {
        let manager = AppLockManager()

        manager.prepareAtLaunch(isLoggedIn: false, isFaceIDEnabled: true)
        manager.handleSessionChange(isLoggedIn: true, isFaceIDEnabled: true)

        manager.handleScenePhaseChange(.inactive, isLoggedIn: true, isFaceIDEnabled: true)
        XCTAssertFalse(manager.isLocked)
        XCTAssertFalse(manager.hasPendingAuthentication)

        manager.handleScenePhaseChange(.background, isLoggedIn: true, isFaceIDEnabled: true)
        XCTAssertTrue(manager.isLocked)
        XCTAssertTrue(manager.hasPendingAuthentication)
    }

    func testManualUnlockTapIsQueuedUntilTheAppCanPresentAuthentication() {
        let manager = AppLockManager()

        manager.prepareAtLaunch(isLoggedIn: false, isFaceIDEnabled: true)
        manager.handleSessionChange(isLoggedIn: true, isFaceIDEnabled: true)
        manager.handleFaceIDPreferenceChange(isFaceIDEnabled: true, isLoggedIn: true)

        XCTAssertTrue(manager.isLocked)
        XCTAssertFalse(manager.hasPendingAuthentication)

        manager.requestManualAuthentication()

        XCTAssertTrue(manager.hasPendingAuthentication)
    }

    func testAuthenticationAttemptWhileInactiveKeepsTheRequestQueued() async {
        let manager = AppLockManager()

        manager.prepareAtLaunch(isLoggedIn: true, isFaceIDEnabled: true)
        XCTAssertTrue(manager.hasPendingAuthentication)

        await manager.authenticateIfRequested(isApplicationActive: { false })

        XCTAssertTrue(manager.isLocked)
        XCTAssertFalse(manager.isAuthenticating)
        XCTAssertTrue(manager.hasPendingAuthentication)
    }
}

final class MyIDPersistenceSecurityTests: XCTestCase {
    func testBootstrapRemovesLegacyPersistedMyIDSession() throws {
        let suiteName = "MyIDPersistenceSecurityTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.set(Data("sensitive-session".utf8), forKey: "auth.pending_myid_session")

        AppPreferences.bootstrap(defaults: defaults)

        XCTAssertNil(defaults.object(forKey: "auth.pending_myid_session"))
        defaults.removePersistentDomain(forName: suiteName)
    }
}

final class AuthOnboardingResumeTests: XCTestCase {
    func testResumeRestartsVendorStepButKeepsPostVerificationSteps() {
        XCTAssertEqual(AppState.normalizedOnboardingResumeStep(3), 3)
        XCTAssertEqual(
            AppState.normalizedOnboardingResumeStep(4),
            3,
            "A vendor SDK session cannot be resumed after process death."
        )
        XCTAssertEqual(AppState.normalizedOnboardingResumeStep(5), 5)
        XCTAssertEqual(AppState.normalizedOnboardingResumeStep(6), 6)
        XCTAssertEqual(AppState.normalizedOnboardingResumeStep(0), 3)
    }
}

/// Attempt counter for the injected loader, which is called off the main actor.
private final class TestCounter: @unchecked Sendable {
    private var count = 0
    private let lock = NSLock()

    @discardableResult
    func increment() -> Int {
        lock.lock()
        defer { lock.unlock() }
        count += 1
        return count
    }

    var value: Int {
        lock.lock()
        defer { lock.unlock() }
        return count
    }
}

private final class TestSessionTokenStore: SessionTokenStore {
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

    func clearToken(ifMatches expectedToken: String?) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard token == expectedToken else { return false }
        token = nil
        return true
    }
}

private final class TestPushNotificationController: PushNotificationControlling {
    private(set) var activationCount = 0
    private(set) var currentUserId: Int?
    private(set) var sessionEndBackendModes: [Bool] = []

    func handleSessionActivated() {
        activationCount += 1
    }

    func handleSessionWillEnd(unregisterFromBackend: Bool) async {
        sessionEndBackendModes.append(unregisterFromBackend)
    }

    func syncCurrentUserId(_ userId: Int?) {
        currentUserId = userId
    }

    @MainActor
    func setOpenedNotificationHandler(_ handler: @escaping (PushNotificationRoute) -> Void) {}
}

private final class TestRealtimeController: RealtimeControlling {
    @MainActor
    func start(userId: Int, token: String) {}

    @MainActor
    func stop() {}
}

private actor RequestRecorder {
    private var requests: [(method: String?, path: String)] = []

    func record(_ request: URLRequest) {
        requests.append((request.httpMethod, request.url?.path ?? ""))
    }

    func lastRequest() -> (method: String?, path: String)? {
        requests.last
    }

    func allRequests() -> [(method: String?, path: String)] {
        requests
    }
}

private actor SuspendedRefresh {
    private var continuation: CheckedContinuation<Void, Never>?

    var isStarted: Bool { continuation != nil }

    func run(onStart: () -> Void) async {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            onStart()
        }
    }

    func resume() {
        continuation?.resume()
        continuation = nil
    }
}

private actor SuspendedDataLoader {
    private var request: URLRequest?
    private var continuation: CheckedContinuation<(Data, URLResponse), Error>?

    func load(_ request: URLRequest) async throws -> (Data, URLResponse) {
        self.request = request
        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
        }
    }

    func waitUntilStarted() async {
        while continuation == nil {
            await Task.yield()
        }
    }

    func authorizationHeader() -> String? {
        request?.value(forHTTPHeaderField: "Authorization")
    }

    func resume(statusCode: Int, data: Data) {
        guard let continuation else { return }
        self.continuation = nil
        guard let url = request?.url,
              let response = HTTPURLResponse(
                  url: url,
                  statusCode: statusCode,
                  httpVersion: nil,
                  headerFields: nil
              ) else {
            continuation.resume(throwing: URLError(.badURL))
            return
        }
        continuation.resume(returning: (data, response))
    }
}

/// §1: the payload's prose is a diagnostic, never copy. A timeline row's status
/// is the NUMERIC code — `status_label` is English the server may reword, and the
/// borrow-request rows carry no label at all.
final class PairTimelineStatusCopyTests: XCTestCase {
    func testPairTimelineStatusCopyMapsEveryBorrowRequestCodeAndNilsUnknownOnes() {
        // wepay `BorrowRequestStatusEnum` after the cash-loan rewrite. The set
        // is NOT contiguous: 3 and 5 were removed, 10 and 11 added.
        let codes = [1, 2, 4, 6, 7, 8, 9, 10, 11]
        let mapped = codes.map { PairTimelineStatusCopy.borrowRequest($0) }
        for (offset, label) in mapped.enumerated() {
            XCTAssertFalse((label ?? "").isEmpty, "borrow_requests.status \(codes[offset])")
        }
        // States that collapse into fewer words are states the reader cannot
        // tell apart on the screen that reports them.
        XCTAssertEqual(Set(mapped.compactMap { $0 }).count, codes.count)

        // Outside the enum there is no honest word, so the row omits the status
        // rather than printing "Unknown" or a bare code.
        XCTAssertNil(PairTimelineStatusCopy.borrowRequest(0))
        // 3 and 5 were removed from `BorrowRequestStatusEnum` by the cash-loan
        // rewrite; 10 and 11 were added and must NOT be nil, or an expired or
        // withdrawn loan renders no status at all.
        XCTAssertNil(PairTimelineStatusCopy.borrowRequest(3))
        XCTAssertNil(PairTimelineStatusCopy.borrowRequest(5))
        XCTAssertNotNil(PairTimelineStatusCopy.borrowRequest(10))
        XCTAssertNotNil(PairTimelineStatusCopy.borrowRequest(11))
        XCTAssertNil(PairTimelineStatusCopy.borrowRequest(nil))
    }

    func testPairTimelineStatusCopyMapsEveryCashHandoverCodeAndNilsUnknownOnes() {
        // wepay `CashHandoverStatusEnum` — note the gaps: 2, 3, 6, 7, 8 only.
        // The old 1/4/5 belonged to `borrow_request_disbursements`, a table the
        // cash-loan migration dropped.
        let codes = [2, 3, 6, 7, 8]
        let mapped = codes.map { PairTimelineStatusCopy.cashHandover($0) }
        for (offset, label) in mapped.enumerated() {
            XCTAssertFalse((label ?? "").isEmpty, "cash_handover_status \(codes[offset])")
        }
        XCTAssertEqual(Set(mapped.compactMap { $0 }).count, codes.count)

        XCTAssertNil(PairTimelineStatusCopy.cashHandover(nil))
        XCTAssertNil(PairTimelineStatusCopy.cashHandover(0))
        XCTAssertNil(PairTimelineStatusCopy.cashHandover(1))
        XCTAssertNil(PairTimelineStatusCopy.cashHandover(9))
    }

    func testPairTimelineStatusNeverEchoesServerStatusLabel() throws {
        let expense = try Self.historyItem(
            #"{"type":"expense","id":73,"pair_id":7,"event_at":"2026-07-21T10:00:00Z","title":"Dinner","amount":"500000.00","currency_code":"UZS","status":6,"status_label":"Server reworded this yesterday"}"#
        )

        XCTAssertEqual(expense.statusLabel, "Server reworded this yesterday")
        XCTAssertEqual(
            PairTimelineStatusCopy.historyItem(expense),
            "expense_approval_pending".localized
        )
        XCTAssertNotEqual(PairTimelineStatusCopy.historyItem(expense), expense.statusLabel)

        // Borrow-request rows carry no `status_label` at all — which is exactly
        // why the timeline used to render them as "Unknown".
        let borrowRequest = try Self.historyItem(
            #"{"type":"borrow_request","id":18,"pair_id":7,"event_at":"2026-07-21T10:00:00Z","title":"Loan","amount":"1000000.00","currency_code":"UZS","status":4}"#
        )

        XCTAssertNil(borrowRequest.statusLabel)
        XCTAssertEqual(
            PairTimelineStatusCopy.historyItem(borrowRequest),
            "loan_state_awaiting_borrower_receipt".localized
        )
        XCTAssertNotEqual(PairTimelineStatusCopy.historyItem(borrowRequest), "unknown".localized)
    }

    func testPairTimelineStatusDelegatesCashRowsToPayFlowSupport() throws {
        // A shared "status 4" means CLOSED on an expense and DISPUTED on a cash
        // request, so the row TYPE has to pick the mapping.
        let disputed = try Self.historyItem(
            #"{"type":"cash_payment_request","id":17,"pair_id":7,"event_at":"2026-07-21T10:00:00Z","payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":4}"#
        )

        XCTAssertNotNil(PairTimelineStatusCopy.historyItem(disputed))
        XCTAssertEqual(
            PairTimelineStatusCopy.historyItem(disputed),
            PayFlowComponentSupport.cashRequestStatusLabel(.disputed)
        )

        let outOfRange = try Self.historyItem(
            #"{"type":"cash_payment_request","id":18,"pair_id":7,"event_at":"2026-07-21T10:00:00Z","payer_id":10,"receiver_id":20,"amount":"9.00","currency_code":"USD","status":9}"#
        )

        XCTAssertNil(outOfRange.cashPaymentRequest?.status)
        XCTAssertNil(PairTimelineStatusCopy.historyItem(outOfRange))
    }

    private static func historyItem(_ json: String) throws -> PairHistoryItem {
        try JSONDecoder().decode(PairHistoryItem.self, from: Data(json.utf8))
    }
}

/// The receipt window is no longer a client-side guess.
///
/// `cash_handover.receipt_confirmation_expires_at` is on the wire and non-null
/// (`BuildBorrowRequestDataAction.php:103`), computed per record from
/// `config/borrow_requests.php:6` — which defaults to **72** hours, not the 24
/// this app used to assume. Reading the server's own instant is also what makes
/// both devices agree: the borrower, who never performed the handover, has no
/// local timestamp to date a deadline from.
final class PairBorrowHandoverClockTests: XCTestCase {
    private func handover(expiresAt: String?) throws -> CashHandover {
        let expiry = expiresAt.map { #""receipt_confirmation_expires_at":"\#($0)","# } ?? ""
        return try JSONDecoder().decode(
            CashHandover.self,
            from: Data(#"{"id":12,"status":2,\#(expiry)"handed_over_at":"2026-08-04T10:00:00Z"}"#.utf8)
        )
    }

    func testDeadlineComesFromTheServerNotAClientConstant() throws {
        let handover = try handover(expiresAt: "2026-08-07T10:00:00Z")
        let deadline = try XCTUnwrap(PairBorrowHandoverClock.deadline(for: handover))

        // 72 hours after the handover, as the server computed it — the value a
        // client-side 24-hour constant would have got wrong by two days.
        let handedOverAt = try XCTUnwrap(DateParser.parse(handover.handedOverAt))
        XCTAssertEqual(deadline.timeIntervalSince(handedOverAt), 72 * 3600, accuracy: 1)

        XCTAssertNotNil(PairBorrowHandoverClock.deadlineText(for: handover, isBorrower: true))
    }

    func testNoDeadlineIsInventedWhenTheServerSendsNone() throws {
        let handover = try handover(expiresAt: nil)
        XCTAssertNil(PairBorrowHandoverClock.deadline(for: handover))
        XCTAssertNil(PairBorrowHandoverClock.deadlineText(for: handover, isBorrower: true))
        XCTAssertNil(PairBorrowHandoverClock.deadline(for: nil))
    }

    func testExpiryCopyDiffersByRoleAndNeverTellsAnyoneToRecordTheDebtAgain() {
        let borrower = PairBorrowHandoverClock.expiredText(isBorrower: true)
        let lender = PairBorrowHandoverClock.expiredText(isBorrower: false)

        // The borrower is the one who has to act; the lender is told who they are
        // waiting on. One sentence for both addresses the wrong person half the time.
        XCTAssertNotEqual(borrower, lender)
        XCTAssertFalse(borrower.isEmpty)
        XCTAssertFalse(lender.isEmpty)

        // The old copy told the reader to "record it as a new debt", which
        // double-counts the moment either party confirms the original. A late
        // confirm still creates the obligation
        // (`ConfirmCashHandoverReceiptAction.php:151-157`).
        XCTAssertFalse(PairBorrowHandoverClock.disputedText.isEmpty)
        XCTAssertNotEqual(PairBorrowHandoverClock.disputedText, borrower)
    }
}

/// `OverdueBucket::fromDueDate` ships an English `label` beside every bucket. It
/// is never rendered — the token is mapped to app copy instead.
final class ObligationOverduePresentationTests: XCTestCase {
    func testOverduePresentationMapsEveryBackendBucketAndNeverLeaksTheEnglishLabel() throws {
        // Bucket token -> (the server's own English label, the tone the band gets).
        let backendBuckets: [(String, String, ObligationOverduePresentation.Severity)] = [
            ("current", "Current", .informational),
            ("unpaid_no_due_date", "Unpaid, no due date", .informational),
            ("1_30", "1-30 days overdue", .mild),
            ("31_60", "31-60 days overdue", .firm),
            ("61_90", "61-90 days overdue", .firm),
            ("90_plus", "90+ days overdue", .severe)
        ]

        for (bucket, englishLabel, severity) in backendBuckets {
            let presentation = try XCTUnwrap(
                ObligationOverduePresentation.make(
                    from: OverdueMetadata(bucket: bucket, dueDate: "2026-06-01", daysOverdue: 45)
                ),
                bucket
            )

            XCTAssertFalse(presentation.title.isEmpty, bucket)
            XCTAssertNotEqual(presentation.title, bucket, "the raw wire token reached the screen")
            XCTAssertNotEqual(presentation.title, englishLabel, "the server's English label reached the screen")
            XCTAssertEqual(presentation.severity, severity, bucket)
        }
    }

    func testOverduePresentationStaysSilentForSettledAndUnknownBuckets() {
        // "settled" is the backend's seventh, undocumented value; the status pill
        // already reports it. The rest is anything this build predates.
        for bucket in ["settled", "120_plus", "", "   "] {
            XCTAssertNil(
                ObligationOverduePresentation.make(
                    from: OverdueMetadata(bucket: bucket, dueDate: "2026-06-01", daysOverdue: 200)
                ),
                bucket
            )
        }

        XCTAssertNil(ObligationOverduePresentation.make(from: nil))
        XCTAssertNil(
            ObligationOverduePresentation.make(
                from: OverdueMetadata(bucket: nil, dueDate: "2026-06-01", daysOverdue: 12)
            )
        )
    }

    func testOverdueDayCountUsesRussianPluralForms() throws {
        let localization = LocalizationManager.shared
        let original = localization.language
        defer { localization.language = original }

        // The bundle carries plain `.strings` and no `.stringsdict`, so the count
        // picks its own form. "5 дня" is the exact wrongness this guards.
        localization.language = .russian
        let russian: [(Int, String)] = [
            (1, "день"), (21, "день"),
            (2, "дня"), (3, "дня"), (4, "дня"), (22, "дня"),
            (5, "дней"), (11, "дней"), (12, "дней"), (14, "дней"), (25, "дней"), (100, "дней")
        ]
        for (days, noun) in russian {
            let detail = try XCTUnwrap(Self.detail(daysOverdue: days), "\(days)")
            XCTAssertTrue(detail.hasPrefix("\(days) "), detail)
            for candidate in ["день", "дня", "дней"] {
                XCTAssertEqual(
                    detail.contains(" \(candidate) "),
                    candidate == noun,
                    "\(days) -> \(detail)"
                )
            }
        }

        localization.language = .english
        XCTAssertEqual(Self.detail(daysOverdue: 1), "1 day past the due date")
        XCTAssertEqual(Self.detail(daysOverdue: 2), "2 days past the due date")

        // Nothing worth stating: `current` reports 0, and a bucket without a count
        // must not render a bare "0".
        XCTAssertNil(Self.detail(daysOverdue: 0))
        XCTAssertNil(Self.detail(daysOverdue: nil))
    }

    private static func detail(daysOverdue: Int?) -> String? {
        ObligationOverduePresentation.make(
            from: OverdueMetadata(bucket: "1_30", dueDate: "2026-06-01", daysOverdue: daysOverdue)
        )?.detail
    }
}

/// `DELETE /{scope}/debts/{debt}` is gated on the MONEY TRUTH since §0.0.3 —
/// whether an obligation exists — not on the record still being a draft. So the
/// creator gets a real undo window, and loses it the moment somebody accepts.
final class DebtDraftDeletionAndOverdueTests: XCTestCase {
    func testDebtDetailSnapshotOffersDeleteUntilSomebodyHasAccepted() throws {
        let draft = try Self.debt(status: 1, creatorId: 10)
        XCTAssertTrue(DebtDetailSnapshot.make(debt: draft, currentUserId: 10).canDelete)

        // 403 debt.only_creator_allowed.
        XCTAssertFalse(DebtDetailSnapshot.make(debt: draft, currentUserId: 20).canDelete)
        // Signed-out / unresolved viewer: never offer a destructive control.
        XCTAssertFalse(DebtDetailSnapshot.make(debt: draft, currentUserId: nil).canDelete)

        // §0.0.3: finalized-but-undecided and REJECTED are BOTH removable now —
        // a rejection creates no obligation and nobody owes anything, so the
        // record used to sit in the timeline forever, removable by no one.
        for status in [2, 5, 6, 7] {
            let live = try Self.debt(status: status, creatorId: 10)
            XCTAssertTrue(
                DebtDetailSnapshot.make(debt: live, currentUserId: 10).canDelete,
                "status \(status)"
            )
        }

        // 409 debt.delete_has_obligations — acceptance is precisely what creates
        // the obligation, so it is what closes the window.
        let draftWithObligations = try Self.debt(
            status: 1,
            creatorId: 10,
            extraJSON: #","obligations":[{"id":91,"debtor_id":20,"currency_code":"UZS","amount":"125.00","status":1}]"#
        )
        XCTAssertFalse(
            DebtDetailSnapshot.make(debt: draftWithObligations, currentUserId: 10).canDelete
        )

        // The participant test is the primary predicate: list and seed payloads
        // carry no `obligations` key at all, so an absent list must not read as
        // "nothing owed". `2` is ACCEPTED on the unified enum (§0.0.11) — it used
        // to mean FULFILLED on a debt, and `3` used to mean ACCEPTED.
        let accepted = try Self.debt(
            status: 2,
            creatorId: 10,
            extraJSON: #","participants":[{"user_id":20,"planned_amount":"125.00","status":2}]"#
        )
        XCTAssertFalse(DebtDetailSnapshot.make(debt: accepted, currentUserId: 10).canDelete)

        let rejected = try Self.debt(
            status: 7,
            creatorId: 10,
            extraJSON: #","participants":[{"user_id":20,"planned_amount":"125.00","status":3}]"#
        )
        XCTAssertTrue(DebtDetailSnapshot.make(debt: rejected, currentUserId: 10).canDelete)
    }

    func testDebtDetailSnapshotSurfacesOverdueFromThePayload() throws {
        let debt = try Self.debt(
            status: 2,
            creatorId: 10,
            extraJSON: #","overdue":{"due_date":"2026-06-01","days_overdue":45,"bucket":"31_60","label":"31-60 days overdue","formal_notice_available":true,"evidence_package_recommended":false}"#
        )

        let overdue = try XCTUnwrap(
            DebtDetailSnapshot.make(debt: debt, currentUserId: 10).overdue
        )
        XCTAssertEqual(overdue.severity, .firm)
        XCTAssertEqual(overdue.title, "overdue_bucket_31_60".localized)
        XCTAssertNotEqual(overdue.title, "31-60 days overdue")
    }

    private static func debt(status: Int, creatorId: Int, extraJSON: String = "") throws -> Debt {
        try JSONDecoder().decode(
            Debt.self,
            from: Data(
                #"{"id":41,"scope_id":7,"creator_id":\#(creatorId),"title":"Loan","currency_code":"UZS","mode":2,"status":\#(status)\#(extraJSON)}"#.utf8
            )
        )
    }
}

/// `/enums` replaces the two-code bootstrap seed with the backend's 76
/// `CurrencyCodeEnum` cases MID-SESSION, while half-filled sheets are on screen.
final class CurrencyCatalogWideningTests: XCTestCase {
    /// wepay `App\Domain\Shared\Enums\CurrencyCodeEnum`, verbatim and in its own
    /// declaration order — the point is that the ORDER is the client's to decide.
    private static let backendCurrencyCodes = [
        "AED", "AFN", "AMD", "ARS", "AUD", "AZN", "BDT", "BGN", "BHD", "BND",
        "BRL", "BYN", "CAD", "CHF", "CNY", "CUP", "CZK", "DKK", "DZD", "EGP",
        "EUR", "GBP", "GEL", "HKD", "HUF", "IDR", "ILS", "INR", "IQD", "IRR",
        "ISK", "JOD", "JPY", "KGS", "KHR", "KRW", "KWD", "KZT", "LAK", "LBP",
        "LYD", "MAD", "MDL", "MMK", "MNT", "MXN", "MYR", "NOK", "NZD", "OMR",
        "PHP", "PKR", "PLN", "QAR", "RON", "RSD", "RUB", "SAR", "SDG", "SEK",
        "SGD", "SYP", "THB", "TJS", "TMT", "TND", "TRY", "UAH", "USD", "UYU",
        "UZS", "VES", "VND", "XDR", "YER", "ZAR"
    ]

    private static var widenedStorage: String {
        backendCurrencyCodes.joined(separator: ",")
    }

    func testMidSessionWideningKeepsTheCurrencyAnOpenFormAlreadyHolds() {
        XCTAssertEqual(Self.backendCurrencyCodes.count, 76)

        // Every code a form can be holding BEFORE the widening came from the seed,
        // and the widened list is a strict superset of it — so the reconciliation
        // cannot rewrite what the user picked, and the amount field cannot be
        // re-sanitized against a currency they never chose.
        for code in AppPreferenceDefaults.supportedCurrencyCodeSeed {
            XCTAssertEqual(
                CurrencySelectionSupport.validatedSelection(
                    current: code,
                    preferredRaw: "DEFAULT",
                    supportedRaw: Self.widenedStorage
                ),
                code
            )
        }
    }

    func testWideningDoesNotMoveTheHeadOfTheSupportedList() {
        let widened = CurrencyPreferences.parseSupportedCodes(Self.widenedStorage)

        XCTAssertEqual(widened.count, 76)
        // `options.first` seeds every fresh draft. Alphabetical would open a
        // soʻm-denominated app in dirhams.
        XCTAssertEqual(widened.first, "UZS")
        XCTAssertEqual(Array(widened.dropFirst().prefix(1)), ["USD"])
        XCTAssertEqual(Array(widened.dropFirst(2).prefix(1)), ["AED"])
    }

    func testUnsupportedSelectionStillFallsBackToPreferredThenHomeCurrency() {
        // A NARROWING is the only path to the fallback, and there keeping the held
        // code would guarantee a 422 currency_code on submit.
        XCTAssertEqual(
            CurrencySelectionSupport.validatedSelection(
                current: "EUR",
                preferredRaw: "USD",
                supportedRaw: "UZS,USD"
            ),
            "USD"
        )
        XCTAssertEqual(
            CurrencySelectionSupport.validatedSelection(
                current: "EUR",
                preferredRaw: "DEFAULT",
                supportedRaw: "UZS,USD"
            ),
            "UZS"
        )
    }

    func testParseSupportedCodesMemoReturnsFreshResultWhenStorageChanges() {
        // The one-entry memo keys on the RAW string. A cache that ignored the key
        // would serve the pre-widening list for the rest of the session.
        XCTAssertEqual(CurrencyPreferences.parseSupportedCodes("UZS,USD"), ["UZS", "USD"])
        XCTAssertEqual(CurrencyPreferences.parseSupportedCodes(Self.widenedStorage).count, 76)
        XCTAssertEqual(CurrencyPreferences.parseSupportedCodes("UZS,USD"), ["UZS", "USD"])
        XCTAssertEqual(CurrencyPreferences.parseSupportedCodes(Self.widenedStorage).first, "UZS")
    }

    func testCurrencyPickerPresentationThresholds() {
        XCTAssertEqual(CurrencyPickerPresentation.resolve(rowCount: 2, allowsSegmented: true), .segmented)
        // A compact trailing slot has no width for segments.
        XCTAssertEqual(CurrencyPickerPresentation.resolve(rowCount: 3, allowsSegmented: false), .menu)
        // Past the pull-down limit a menu is a blind scroll-hunt.
        XCTAssertEqual(CurrencyPickerPresentation.resolve(rowCount: 9, allowsSegmented: true), .searchSheet)
        XCTAssertEqual(CurrencyPickerPresentation.resolve(rowCount: 76, allowsSegmented: true), .searchSheet)
        XCTAssertEqual(CurrencyPickerPresentation.resolve(rowCount: 8, allowsSegmented: true), .menu)
    }

    func testCurrencySearchMatchesCodeAndLocalizedName() {
        let codes = ["UZS", "USD", "EUR", "RUB"]
        let locale = Locale(identifier: "en_US")

        XCTAssertTrue(CurrencyPickerCatalog.filtered(codes, query: "usd", locale: locale).contains("USD"))
        // Names are what make the sheet usable without knowing ISO codes.
        XCTAssertTrue(CurrencyPickerCatalog.filtered(codes, query: "euro", locale: locale).contains("EUR"))
        // An empty query is not a filter: the list stays whole AND in rank order.
        XCTAssertEqual(CurrencyPickerCatalog.filtered(codes, query: "", locale: locale), codes)
        XCTAssertEqual(CurrencyPickerCatalog.filtered(codes, query: "   ", locale: locale), codes)
    }

    func testRecentCurrenciesAreMostRecentFirstCappedAndSupportedOnly() throws {
        let suiteName = "CurrencyRecentsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        for code in ["USD", "EUR", "USD", "JPY", "KRW", "GBP"] {
            CurrencyRecents.record(code, defaults: defaults)
        }

        XCTAssertEqual(CurrencyRecents.limit, 4)
        // Most recent first and deduped: re-recording USD moved it back above EUR,
        // so EUR is the entry the four-slot cap drops — not USD.
        XCTAssertEqual(
            CurrencyRecents.codes(
                supported: ["UZS", "USD", "EUR", "JPY", "KRW", "GBP"],
                defaults: defaults
            ),
            ["GBP", "KRW", "JPY", "USD"]
        )

        // A code the backend stopped offering must not stay pinned at the top of a
        // picker that cannot select it.
        XCTAssertEqual(
            CurrencyRecents.codes(supported: ["GBP", "JPY", "USD"], defaults: defaults),
            ["GBP", "JPY", "USD"]
        )
    }

    func testProfileAndFormPickersShareOneParserAndOneSeed() {
        // Profile used to run `Array(Set(...)).sorted()`, i.e. plain alphabetical.
        XCTAssertEqual(
            ProfileCurrencySupport.currencyCodes(from: ""),
            AppPreferenceDefaults.supportedCurrencyCodeSeed
        )
        XCTAssertEqual(
            ProfileCurrencySupport.currencyCodes(from: "usd, uzs ,eur"),
            CurrencyPreferences.parseSupportedCodes("usd, uzs ,eur")
        )
        XCTAssertEqual(ProfileCurrencySupport.currencyCodes(from: "usd, uzs ,eur"), ["UZS", "USD", "EUR"])
    }
}

final class BundleCurrencyPresentationTests: XCTestCase {
    func testBundleDetailLabelsMoneyInTheExpensesCurrencyWhenSummaryOmitsIt() throws {
        // `ShowExpenseBundleAction` puts the code only inside `totals_by_currency`,
        // so `summary.currency_code` is nil against the live backend — and the old
        // `?? "UZS"` labelled every USD bundle in soʻm.
        let bundle = try Self.bundle(
            expensesJSON: #"[{"id":1,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"USD","planned_amount":"120.00","split_type":1,"status":2,"total_paid":"0.00"},{"id":2,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Taxi","currency_code":"USD","planned_amount":"80.00","split_type":1,"status":2,"total_paid":"0.00"}]"#,
            summaryJSON: #"{"expenses_count":2,"total_planned_amount":"200.00","total_paid":"0.00","totals_by_currency":[{"currency_code":"USD","total_planned_amount":"200.00","total_paid":"0.00"}]}"#
        )
        let obligations = try Self.obligations(
            #"[{"id":91,"from_user_id":20,"to_user_id":10,"currency_code":"USD","amount":"80.00","status":1,"settled_at":null}]"#
        )

        let snapshot = BundleDetailSnapshot.make(
            bundle: bundle,
            obligations: obligations,
            currentUserId: 20
        )

        XCTAssertEqual(
            snapshot.plannedAmountText,
            MoneyCodec.currencyString(fromMinorUnits: 20_000, code: "USD")
        )
        XCTAssertEqual(
            snapshot.yourShareText,
            MoneyCodec.currencyString(fromMinorUnits: 8_000, code: "USD")
        )
        XCTAssertNotEqual(
            snapshot.plannedAmountText,
            MoneyCodec.currencyString(fromMinorUnits: 20_000, code: "UZS")
        )
    }

    func testBundleDetailSuppressesCombinedTotalsForMultiCurrencyBundle() throws {
        // A mixed bundle leaves both totals null on the wire and the decoder folds
        // null to 0 — so rendering the summary would claim a combined total of zero.
        let bundle = try Self.bundle(
            expensesJSON: #"[{"id":1,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"USD","planned_amount":"120.00","split_type":1,"status":2,"total_paid":"0.00"},{"id":2,"bundle_id":4,"scope_type":1,"scope_id":7,"creator_id":10,"title":"Taxi","currency_code":"UZS","planned_amount":"50000.00","split_type":1,"status":2,"total_paid":"0.00"}]"#,
            summaryJSON: #"{"expenses_count":2,"total_planned_amount":null,"total_paid":null,"totals_by_currency":[{"currency_code":"USD","total_planned_amount":"120.00","total_paid":"0.00"},{"currency_code":"UZS","total_planned_amount":"50000.00","total_paid":"0.00"}]}"#
        )

        let snapshot = BundleDetailSnapshot.make(bundle: bundle, obligations: [], currentUserId: 20)

        // The trap in one line: the decoded figure IS zero, and it is not a fact.
        XCTAssertEqual(bundle.summary?.totalPlannedAmount, 0)
        XCTAssertEqual(bundle.summary?.totalPaid, 0)
        XCTAssertNil(snapshot.plannedAmountText)
        XCTAssertNil(snapshot.paidAmountText)
    }

    static func bundle(expensesJSON: String, summaryJSON: String) throws -> ExpenseBundle {
        try JSONDecoder().decode(
            ExpenseBundle.self,
            from: Data(
                #"{"id":4,"group_id":7,"creator_id":10,"title":"Trip","note":null,"status":2,"finalized_at":"2026-07-21T10:00:00Z","settled_at":null,"created_at":"2026-07-20T10:00:00Z","expenses":\#(expensesJSON),"summary":\#(summaryJSON)}"#.utf8
            )
        )
    }

    static func obligations(_ json: String) throws -> [ObligationSnapshot] {
        try JSONDecoder().decode([ObligationSnapshot].self, from: Data(json.utf8))
    }
}

final class PayFlowAmountFormattingTests: XCTestCase {
    func testPayFlowGroupedPreservesLeadingMinusLikeMoneyInput() {
        // The copy that used to live here dropped the sign, so "-1 000" became a
        // positive 1 000 in the create-debt fields while the parser still accepted
        // the minus everywhere else.
        XCTAssertEqual(PayFlowAmountFormatting.grouped("-1234567"), "-1 234 567")
        XCTAssertEqual(MoneyInput.grouped("-1234567"), "-1 234 567")
        XCTAssertEqual(PayFlowAmountFormatting.grouped("-1234567"), MoneyInput.grouped("-1234567"))
        XCTAssertEqual(PayFlowAmountFormatting.grouped("1234567.8"), MoneyInput.grouped("1234567.8"))
        XCTAssertEqual(PayFlowAmountFormatting.grouped(""), MoneyInput.grouped(""))
    }
}

/// §1: what the person may do next is keyed off the HTTP status, so a viewmodel
/// that stores only the resolved sentence has thrown that away.
@MainActor
final class ErrorRecoveryPayloadTests: XCTestCase {
    func testAPIErrorPayloadFromReturnsNilForNonServerFailures() {
        XCTAssertEqual(
            APIErrorPayload.from(
                APIError.serverError(APIErrorPayload(status: 403, code: "pair.not_member"))
            )?.status,
            403
        )

        // No HTTP status ever reached the client, so these keep the default
        // `.retry` grammar instead of inheriting some other request's status.
        XCTAssertNil(APIErrorPayload.from(URLError(.timedOut)))
        XCTAssertNil(APIErrorPayload.from(APIError.decodingError))
        XCTAssertNil(APIErrorPayload.from(CancellationError()))
        XCTAssertNil(APIErrorPayload.from(APIError.staleSession))
        XCTAssertNil(APIErrorPayload.from(APIError.unauthorized))
    }

    func testRecoveryGrammarWithholdsRetryWhereTheServerWouldOnlyRefuseAgain() {
        XCTAssertEqual(APIErrorPayload(status: 401).recovery, .reauthenticate)
        // A live Retry on a 403 or a 404 only earns a second refusal.
        XCTAssertFalse(APIErrorPayload(status: 403).recovery.allowsRetry)
        XCTAssertFalse(APIErrorPayload(status: 404).recovery.allowsRetry)
        XCTAssertTrue(APIErrorPayload(status: 409).recovery.allowsRetry)
        XCTAssertTrue(APIErrorPayload(status: 422).recovery.allowsRetry)
        XCTAssertTrue(APIErrorPayload(status: 503).recovery.allowsRetry)

        // 429 counts the server's own window down; only an elapsed one re-arms.
        XCTAssertEqual(
            APIErrorPayload(status: 429, retryAfter: 30).recovery,
            .countdown(seconds: 30)
        )
        XCTAssertFalse(APIErrorPayload(status: 429, retryAfter: 30).recovery.allowsRetry)
        XCTAssertTrue(APIErrorPayload(status: 429, retryAfter: 0).recovery.allowsRetry)
    }

    func testUsersViewModelCapturesThePayloadBehindItsFixedSentence() async throws {
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 403, httpVersion: nil, headerFields: nil)
            )
            return (Data(#"{"message":"Forbidden.","code":"group.not_member"}"#.utf8), response)
        }
        let viewModel = UsersViewModel(apiClient: client)

        await viewModel.fetchUsers(search: "ali")

        // The sentence is deliberately fixed, so the payload is the only thing left
        // that can tell AddMembersView to render no Retry.
        XCTAssertEqual(viewModel.errorMessage, "error_load_users".localized)
        XCTAssertEqual(viewModel.errorPayload?.status, 403)
        XCTAssertEqual(viewModel.errorPayload?.recovery, .notAllowed)
        XCTAssertFalse(viewModel.errorPayload?.recovery.allowsRetry == true)
    }
}

/// The three wire contracts the chat surfaces get money and money-adjacent
/// deadlines from. Each of these decoded to a plausible-looking wrong answer
/// before — a fabricated 0, a hardcoded "UZS", a timestamp nobody could read —
/// and none of them was visible to the compiler.
final class MoneyChatWireContractTests: XCTestCase {
    // MARK: - Balances currency

    /// `ShowPairAction.php:72` puts `balances_currency_code` beside the sums it
    /// describes, and `ShowPairController.php:19-21` nests the whole array under
    /// `pair` — so it decodes at the pair's own top level.
    func testPairDecodesBalancesCurrencyCodeThatItsConvertedSumsAreStatedIn() throws {
        let pair = try JSONDecoder().decode(
            Pair.self,
            from: Data(
                #"{"id":7,"balances_currency_code":"usd","current_user_owes_sum":"125.00","current_user_takes_sum":"0.00"}"#.utf8
            )
        )

        XCTAssertEqual(pair.balancesCurrencyCode, "USD")
        XCTAssertEqual(pair.currentUserOwesSum, 12_500)
    }

    /// The group endpoint spells the same fact differently:
    /// `ShowGroupController.php:22,34-36` consumes the action's
    /// `balances_currency_code` and re-emits it inside
    /// `current_user_obligations`, so there is no top-level key to read.
    func testGroupResolvesBalancesCurrencyCodeFromTheNestedObligationsBlock() throws {
        let group = try JSONDecoder().decode(
            AppGroup.self,
            from: Data(
                #"{"id":9,"title":"Studio","owner_id":3,"current_user_obligations":{"currency_code":"eur","owes":"40.00","takes":"0.00"}}"#.utf8
            )
        )

        XCTAssertEqual(group.balancesCurrencyCode, "EUR")
        XCTAssertEqual(group.currentUserOwesSum, 4_000)
    }

    /// A pair the snapshot has not loaded yet must state no opinion rather than
    /// let a default stand in: `PayFlowView` resolves its own fallback, and a
    /// guessed code now travels as `pay_currency_code` on the payment.
    func testBalancesCurrencyCodeStaysNilWhenThePayloadNamesNoCurrency() throws {
        let pair = try JSONDecoder().decode(
            Pair.self,
            from: Data(#"{"id":7,"current_user_owes_sum":"125.00"}"#.utf8)
        )

        XCTAssertNil(pair.balancesCurrencyCode)
    }

    // MARK: - Draft debt amounts

    /// The regression: a 500 000 so'm draft rendered as "0 so'm". `finalized_amount`
    /// is null until finalize (`CreateDebtCoreAction.php:66`), and the two keys the
    /// old fallback chain reached for — `target_amount`, `per_member_amount` — are
    /// not debt response keys at all, so the chain ran to its `return 0`.
    func testDraftDebtDisplayAmountSumsParticipantPlannedAmountsInsteadOfReturningZero() throws {
        let debt = try JSONDecoder().decode(
            Debt.self,
            from: Data(
                #"{"id":41,"scope_id":7,"creator_id":10,"creditor_id":10,"title":"Loan","currency_code":"UZS","mode":2,"status":1,"participants":[{"user_id":20,"full_name":"Ali","planned_amount":"300000.00","status":1},{"user_id":21,"full_name":"Vali","planned_amount":"200000.00","status":1}]}"#.utf8
            )
        )

        XCTAssertEqual(
            MoneyChatPaymentSupport.debtDisplayAmount(debt, fallbackAmount: nil),
            50_000_000
        )
    }

    /// Both list endpoints omit `participants` (`ListGroupDebtsAction.php:45-66`,
    /// `ListPairDebtsAction.php:40-75`), so a list-sourced draft genuinely has no
    /// figure. That has to read as unknown, never as a debt of nothing.
    func testDebtDisplayAmountIsNilRatherThanZeroWhenNoAmountIsOnTheWire() throws {
        let debt = try JSONDecoder().decode(
            Debt.self,
            from: Data(
                #"{"id":41,"scope_id":7,"creator_id":10,"title":"Loan","currency_code":"UZS","mode":2,"status":1}"#.utf8
            )
        )

        XCTAssertNil(MoneyChatPaymentSupport.debtDisplayAmount(debt, fallbackAmount: nil))
        // The create sheet's own figure is the last resort, and only on the
        // device that typed it.
        XCTAssertEqual(
            MoneyChatPaymentSupport.debtDisplayAmount(debt, fallbackAmount: 50_000_000),
            50_000_000
        )
    }

    /// A missing figure prints an em-dash, the same placeholder the debt detail
    /// screen uses — not a formatted zero, which states an amount the server
    /// never sent.
    func testDebtBubbleRendersEmDashForAnUnknownAmountAndRealMoneyOtherwise() throws {
        let debt = try JSONDecoder().decode(
            Debt.self,
            from: Data(
                #"{"id":41,"scope_id":7,"creator_id":10,"title":"Loan","currency_code":"UZS","mode":2,"status":1}"#.utf8
            )
        )

        XCTAssertEqual(Self.debtBubble(debt, displayAmount: nil).amount, "—")
        XCTAssertEqual(
            Self.debtBubble(debt, displayAmount: 50_000_000).amount,
            MoneyCodec.currencyString(fromMinorUnits: 50_000_000, code: "UZS")
        )
        XCTAssertNotEqual(
            Self.debtBubble(debt, displayAmount: nil).amount,
            MoneyCodec.currencyString(fromMinorUnits: 0, code: "UZS")
        )
    }

    /// No total means no derived "you owe" line and nothing to prefill a payment
    /// with — an unknown amount must not become a zero-amount claim either.
    func testDebtNetAndPayableRefuseToInventAFigureFromAnUnknownTotal() throws {
        let debt = try JSONDecoder().decode(
            Debt.self,
            from: Data(
                #"{"id":41,"scope_id":7,"creator_id":10,"creditor_id":10,"title":"Loan","currency_code":"UZS","mode":2,"status":2}"#.utf8
            )
        )

        XCTAssertNil(
            MoneyChatPaymentSupport.debtNetAmount(
                debt: debt,
                userId: 20,
                totalAmount: nil,
                allowNonParticipantFallback: true
            )
        )
        // Creditor on a REPAY_EXACT debt — the shape whose reverse leg would be
        // prefilled straight from `totalAmount` had one been known.
        XCTAssertNil(
            MoneyChatPaymentSupport.payableAmountForDebt(
                debt: debt,
                currentUserId: 10,
                targetOptions: [],
                totalAmount: nil,
                allowNonParticipantFallback: true
            )
        )
    }

    // MARK: - Cash handover

    /// `BuildBorrowRequestDataAction.php:38-207` is the only serializer for this
    /// entity. `latest_disbursement` is gone — the whole
    /// `borrow_request_disbursements` table was dropped by the cash-loan
    /// migration — and `cash_handover` replaced it as a single object or null.
    ///
    /// The three fields below are the ones the UI cannot function without:
    /// `state` drives every word on the card, `available_actions` drives every
    /// button, and `cash_handover.id` is what the three handover commands are
    /// addressed by. Decoding the loan while silently dropping any of them is
    /// exactly the failure that left a borrower with no Confirm button while the
    /// lender's cash was already gone.
    func testBorrowRequestDecodesTheCurrentCashLoanPayload() throws {
        let request = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(
                #"""
                {"id":31,"pair_id":9,"creator_id":44,"borrower_id":44,"lender_id":45,
                 "title":"Rent top-up","note":null,"amount":"500000.00","currency_code":"UZS",
                 "status":4,"state":"awaiting_borrower_receipt","kind":"borrow_request",
                 "initiation_type":1,"loan_terms_type":1,
                 "repayment":{"type":"fixed_date","due_date":"2026-09-30"},
                 "terms":{"principal_only":true,"interest_free":true,"fees":false,"penalties":false,"late_increase_allowed":false},
                 "cash_handover":{"id":12,"status":2,"failure_reason":null,
                   "handed_over_at":"2026-08-04T10:00:00Z","declared_handover_on":"2026-08-04",
                   "receipt_confirmation_expires_at":"2026-08-07T10:00:00Z",
                   "completed_at":null,"failed_at":null,"withdrawn_at":null},
                 "available_actions":[
                   {"code":"confirm_cash_receipt","method":"POST","href":"/api/cash-handovers/12/confirm-receipt"},
                   {"code":"dispute_cash_receipt","method":"POST","href":"/api/cash-handovers/12/dispute"}],
                 "action_document":{"document_type":"cash_loan_borrower_receipt_confirmation",
                   "version":"2026-07-30","display_locale":"uz","content_hash":"abc123",
                   "title":"Naqd pulni olish","acceptance_text":"...","checkbox_label":"...","legal_note":"..."},
                 "agreement_evidence_href":"/api/loan-requests/31/agreements",
                 "obligation":null}
                """#.utf8
            )
        )

        XCTAssertEqual(request.loanState, .awaitingBorrowerReceipt)
        XCTAssertEqual(request.loanKind, .borrowRequest)
        XCTAssertEqual(request.lenderId, 45)
        XCTAssertEqual(request.repayment?.dueDate, "2026-09-30")

        // A single object, never a list, and its id — not the request's — is what
        // the confirm/dispute/withdraw routes take.
        let handover = try XCTUnwrap(request.cashHandover)
        XCTAssertEqual(handover.id, 12)
        XCTAssertEqual(request.cashHandoverId, 12)
        XCTAssertNotEqual(request.cashHandoverId, request.id)
        XCTAssertEqual(handover.statusValue, .cashHandedOver)
        XCTAssertNotNil(handover.receiptDeadline)

        XCTAssertEqual(request.availableActions.count, 2)
        XCTAssertEqual(request.renderableActions.map(\.code), [.confirmCashReceipt, .disputeCashReceipt])
        XCTAssertEqual(request.actionDocument?.contentHash, "abc123")
        XCTAssertNil(request.obligation)
    }

    /// History rows are built with `includeDetails: false`, so they carry no
    /// actions at all. An empty list must not be read as "this loan is finished".
    func testHistoryShapedBorrowRequestHasNoActionsButKeepsItsState() throws {
        let request = try JSONDecoder().decode(
            BorrowRequest.self,
            from: Data(
                #"{"id":31,"pair_id":9,"title":"Loan","status":4,"state":"awaiting_borrower_receipt","amount":"500000.00","currency_code":"UZS"}"#.utf8
            )
        )

        XCTAssertTrue(request.availableActions.isEmpty)
        XCTAssertNil(request.cashHandover)
        XCTAssertEqual(request.loanState, .awaitingBorrowerReceipt)
        XCTAssertFalse(try XCTUnwrap(request.loanState).isTerminal)
    }

    /// The href the server advertises already carries `/api`, and `baseURL` ends
    /// in `/api`. Stacking them would 404 every command.
    func testServerAdvertisedHrefStripsExactlyOneAPIPrefix() {
        XCTAssertEqual(
            APIEndpoints.relativeAPIPath(fromServerHref: "/api/cash-handovers/12/confirm-receipt"),
            "/cash-handovers/12/confirm-receipt"
        )
        XCTAssertEqual(
            APIEndpoints.relativeAPIPath(fromServerHref: "/loan-requests/31/agreements"),
            "/loan-requests/31/agreements"
        )
        // An href is data off the network. It may not redirect a money command
        // at another origin, or climb out of the API namespace.
        XCTAssertNil(APIEndpoints.relativeAPIPath(fromServerHref: "https://evil.example/api/x"))
        XCTAssertNil(APIEndpoints.relativeAPIPath(fromServerHref: "//evil.example/x"))
        XCTAssertNil(APIEndpoints.relativeAPIPath(fromServerHref: "/api/../../etc/passwd"))
        XCTAssertNil(APIEndpoints.relativeAPIPath(fromServerHref: "relative/path"))
        XCTAssertNil(APIEndpoints.relativeAPIPath(fromServerHref: ""))
    }

    /// DISPUTED and EXPIRED_UNCONFIRMED stay open on purpose
    /// (`CashHandoverState.php:26-34`): the borrower can still confirm and the
    /// lender can still withdraw. Filing either away as finished is what strands
    /// handed-over cash off the ledger.
    func testDisputedAndExpiredCashLoansAreNotTerminal() {
        XCTAssertFalse(CashLoanState.disputed.isTerminal)
        XCTAssertFalse(CashLoanState.expiredUnconfirmed.isTerminal)
        XCTAssertFalse(CashLoanState.receiptConfirmationExpired.isTerminal)
        XCTAssertFalse(CashLoanState.active.isTerminal)

        XCTAssertTrue(CashLoanState.settled.isTerminal)
        XCTAssertTrue(CashLoanState.declined.isTerminal)
        XCTAssertTrue(CashLoanState.cancelled.isTerminal)
        XCTAssertTrue(CashLoanState.withdrawnByLender.isTerminal)

        // 6 = FUNDED is an active loan, not a finished one.
        XCTAssertFalse(PairBorrowRequestStatusRules.isTerminal(6))
        XCTAssertFalse(PairBorrowRequestStatusRules.isTerminal(9))
        XCTAssertFalse(PairBorrowRequestStatusRules.isTerminal(10))
    }

    /// `repayment.due_date` is `prohibited_unless:repayment.type,fixed_date`, so
    /// the key must be absent — not null — on an on-demand loan.
    func testOnDemandRepaymentOmitsDueDateEntirely() throws {
        let onDemand = CashLoanRepaymentInput(type: .onDemand, dueDate: "2026-09-30")
        let encoded = try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(onDemand)
        ) as? [String: Any]
        XCTAssertEqual(encoded?["type"] as? String, "on_demand")
        XCTAssertFalse(encoded?.keys.contains("due_date") ?? true)

        let fixed = CashLoanRepaymentInput(type: .fixedDate, dueDate: "2026-09-30")
        let encodedFixed = try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(fixed)
        ) as? [String: Any]
        XCTAssertEqual(encodedFixed?["due_date"] as? String, "2026-09-30")
    }

    /// The create payload must carry `repayment` and must never carry any of the
    /// six prohibited top-level keys.
    func testCreateBorrowRequestPayloadMatchesTheValidator() throws {
        let request = CreateBorrowRequestRequest(
            title: "Rent top-up",
            amount: "500000.00",
            note: nil,
            repayment: CashLoanRepaymentInput(type: .fixedDate, dueDate: "2026-09-30")
        )
        let object = try JSONSerialization.jsonObject(
            with: JSONEncoder().encode(request)
        ) as? [String: Any]

        XCTAssertEqual(object?["currency_code"] as? String, "UZS")
        XCTAssertNotNil(object?["repayment"])
        for prohibited in ["due_date", "interest", "interest_rate", "apr", "fee", "penalty"] {
            XCTAssertFalse(object?.keys.contains(prohibited) ?? true, prohibited)
        }
    }

    private static func debtBubble(_ debt: Debt, displayAmount: Int?) -> MoneyChatItemPresentation {
        MoneyChatPresentationSupport.debtPresentation(
            debt: debt,
            currentUserId: 20,
            displayAmount: displayAmount,
            currencyCode: "UZS",
            detail: nil,
            meta: nil,
            sender: nil,
            senderLabel: nil,
            avatarText: nil,
            hasPayableAmount: false,
            typeTitle: "type_debt".localized,
            badgeTitle: "badge_debt".localized,
            finalizeTitle: "finalize_debt".localized,
            payTitle: "pay_this_debt".localized,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
    }
}

final class BackendFieldParityTests: XCTestCase {
    func testAllCanonicalBackendOnlyRoutesHavePathsAndRequireVerification() {
        let routes: [(APIEndpoints.Path, String)] = [
            (
                .groupExpensePayments(groupId: 7, expenseId: 11),
                "/groups/7/expenses/11/payments"
            ),
            (
                .pairExpensePayments(pairId: 8, expenseId: 12),
                "/pairs/8/expenses/12/payments"
            ),
            // The four scoped pay routes were DELETED server-side (§0.0.10) and
            // the cases with them; `POST /pay` and `POST /pay/preview` are the
            // only way to pay. Closing a debt is new (§0.0.12).
            (.unifiedPayPreview, "/pay/preview"),
            (.unifiedPayExecute, "/pay"),
            (.closeDebt(groupId: 7, debtId: 3), "/groups/7/debts/3/close"),
            (.closePairDebt(pairId: 8, debtId: 3), "/pairs/8/debts/3/close"),
        ]

        for (endpoint, expectedPath) in routes {
            XCTAssertEqual(endpoint.string, expectedPath)
        }
    }

    func testEnumsResponseRetainsEveryCurrentBackendEnumNode() throws {
        let response = try JSONDecoder().decode(
            AppEnumsResponse.self,
            from: Data(
                #"""
                {
                  "borrow_requests": {
                    "status": [{"key":"PENDING","value":1}],
                    "cash_handover_status": [{"key":"CASH_HANDED_OVER","value":2}]
                  },
                  "debts": {
                    "mode": [{"key":"COLLECT_ONLY","value":1}],
                    "status": [{"key":"DRAFT","value":1}],
                    "participant_status": [{"key":"PENDING","value":1}]
                  },
                  "expenses": {
                    "status": [{"key":"DRAFT","value":1}],
                    "participant_status": [{"key":"PENDING","value":1}]
                  },
                  "expense_bundles": {
                    "status": [{"key":"DRAFT","value":1}]
                  },
                  "shared": {
                    "currency_code": [{"key":"UZS","value":"UZS"}],
                    "split_type": [{"key":"EQUAL","value":1}],
                    "obligations": {
                      "source_type": [{"key":"DEBT","value":1}],
                      "status": [{"key":"OPEN","value":1}]
                    },
                    "obligation_consolidations": {
                      "status": [{"key":"PENDING","value":1}]
                    }
                  },
                  "groups": {
                    "status": [{"key":"ACTIVE","value":1}],
                    "member_role": [{"key":"OWNER","value":1}],
                    "member_status": [{"key":"ACTIVE","value":2}]
                  },
                  "users": {
                    "status": [{"key":"ACTIVE","value":1}],
                    "identification_status": [{"key":"UNVERIFIED","value":1}]
                  },
                  "payments": {
                    "mode": [{"key":"ALL","value":"all"}],
                    "method": [{"key":"CASH","value":"cash"}],
                    "cash_request_status": [{"key":"PENDING","value":1}]
                  },
                  "scope_type": [{"key":"GROUP","value":1}]
                }
                """#.utf8
            )
        )

        XCTAssertNotNil(response.borrowRequests?["status"])
        // `disbursement_method`/`disbursement_status` were removed with the
        // disbursements table; `cash_handover_status` replaced them.
        XCTAssertNotNil(response.borrowRequests?["cash_handover_status"])
        XCTAssertNil(response.borrowRequests?["disbursement_status"])
        XCTAssertNotNil(response.debts?["mode"])
        XCTAssertNotNil(response.debts?["status"])
        XCTAssertNotNil(response.debts?["participant_status"])
        XCTAssertNotNil(response.expenses?["status"])
        XCTAssertNotNil(response.expenses?["participant_status"])
        XCTAssertNotNil(response.expenseBundles?["status"])
        XCTAssertNotNil(response.shared?["currency_code"])
        XCTAssertNotNil(response.shared?["split_type"])

        guard case .object(let obligations)? = response.shared?["obligations"],
              case .object(let consolidations)? = response.shared?["obligation_consolidations"] else {
            return XCTFail("Nested shared enum families were not retained.")
        }
        XCTAssertNotNil(obligations["source_type"])
        XCTAssertNotNil(obligations["status"])
        XCTAssertNotNil(consolidations["status"])

        XCTAssertNotNil(response.groups?["status"])
        XCTAssertNotNil(response.groups?["member_role"])
        XCTAssertNotNil(response.groups?["member_status"])
        XCTAssertNotNil(response.users?["status"])
        XCTAssertNotNil(response.users?["identification_status"])
        XCTAssertNotNil(response.payments?["mode"])
        XCTAssertNotNil(response.payments?["method"])
        XCTAssertNotNil(response.payments?["cash_request_status"])
        XCTAssertNotNil(response.scopeType)
    }

    func testPairDueAndOverdueMetadataDecodeCompletePayloads() throws {
        let due = try JSONDecoder().decode(
            PairDueSummary.self,
            from: Data(
                #"""
                {
                  "pair_id": 9,
                  "actor_id": 44,
                  "other_user_id": 45,
                  "currency_code": "UZS",
                  "total_due": "50000.00",
                  "total_due_by_currency": {"UZS":"50000.00","USD":"12.55"}
                }
                """#.utf8
            )
        )
        XCTAssertEqual(due.currencyCode, "UZS")
        XCTAssertEqual(due.totalDue, 5_000_000)
        XCTAssertEqual(due.totalDueByCurrency, ["UZS": 5_000_000, "USD": 1_255])

        let overdue = try JSONDecoder().decode(
            OverdueMetadata.self,
            from: Data(
                #"""
                {
                  "due_date":"2026-05-01",
                  "days_overdue":61,
                  "bucket":"61_90",
                  "label":"61-90 days overdue",
                  "formal_notice_available":true,
                  "evidence_package_recommended":false
                }
                """#.utf8
            )
        )
        XCTAssertEqual(overdue.label, "61-90 days overdue")
        XCTAssertEqual(overdue.formalNoticeAvailable, true)
        XCTAssertEqual(overdue.evidencePackageRecommended, false)
    }

    func testAcceptanceDocumentsRetainObligationAndConsolidationFields() throws {
        let obligation = try JSONDecoder().decode(
            ObligationAcceptanceDocument.self,
            from: Data(
                #"""
                {
                  "document_type":"obligation_acceptance",
                  "version":"2026-05-02",
                  "title":"Debt obligation acceptance",
                  "source_type":1,
                  "source_type_label":"Debt",
                  "source_id":18,
                  "scope_type":2,
                  "scope_id":9,
                  "participant_user_id":45,
                  "creditor_id":44,
                  "debtor_id":45,
                  "amount":"50000.00",
                  "amount_minor":5000000,
                  "currency_code":"UZS",
                  "due_date":"2026-09-01",
                  "legalization_requested":true,
                  "legal_evidence_eligible":true,
                  "overdue":{
                    "due_date":"2026-09-01",
                    "days_overdue":0,
                    "bucket":"current",
                    "label":"Current",
                    "formal_notice_available":false,
                    "evidence_package_recommended":false
                  },
                  "summary":{"title":"Sample","creditor_name":"A","debtor_name":"B"},
                  "acceptance_text":"Accept",
                  "checkbox_label":"Reviewed",
                  "legal_note":"Legal",
                  "expense":{"creator_id":44,"paid_by_user_id":44,"planned_amount":"50000.00","split_type":2},
                  "debt":{"creator_id":44,"recipient_id":44,"mode":1,"split_type":2},
                  "content_hash":"hash-obligation"
                }
                """#.utf8
            )
        )
        XCTAssertEqual(obligation.version, "2026-05-02")
        XCTAssertEqual(obligation.sourceType, 1)
        XCTAssertEqual(obligation.scopeType, 2)
        XCTAssertEqual(obligation.participantUserId, 45)
        XCTAssertEqual(obligation.creditorId, 44)
        XCTAssertEqual(obligation.debtorId, 45)
        XCTAssertEqual(obligation.amountMinor, 5_000_000)
        // `overdue`, `legalization_requested` and `legal_evidence_eligible` LEFT
        // the hashed document in §0.0.14 — `overdue` because it is computed
        // against `now()` and moved the `content_hash` of every past-due record at
        // UTC midnight. They are no longer modelled here; `overdue` stays on the
        // debt and expense payloads themselves.
        XCTAssertEqual(obligation.expense?.paidByUserId, 44)
        XCTAssertEqual(obligation.expense?.plannedAmount, "50000.00")
        XCTAssertEqual(obligation.debt?.recipientId, 44)

        let consolidation = try JSONDecoder().decode(
            ObligationAcceptanceDocument.self,
            from: Data(
                #"""
                {
                  "document_type":"obligation_consolidation_proposal",
                  "version":"2026-05-02",
                  "title":"Pair obligation consolidation proposal",
                  "pair_id":9,
                  "requester_id":45,
                  "reviewer_id":44,
                  "debtor_id":45,
                  "creditor_id":44,
                  "summary":{"title":"Combined","source_items_count":1},
                  "target_currency_code":"UZS",
                  "target_amount":"50000.00",
                  "target_amount_minor":5000000,
                  "source_totals":[
                    {"currency_code":"USD","amount":"40.00","amount_minor":4000}
                  ],
                  "source_items":[{
                    "obligation_id":26,
                    "source_type":1,
                    "source_type_label":"Debt",
                    "source_id":20,
                    "title":"Loan",
                    "period":"July",
                    "due_date":"2026-09-01",
                    "original_amount":"50.00",
                    "original_amount_minor":5000,
                    "remaining_amount":"40.00",
                    "remaining_amount_minor":4000,
                    "original_currency_code":"USD",
                    "target_currency_code":"UZS",
                    "converted_amount":"50000.00",
                    "converted_amount_minor":5000000,
                    "fx_rate":"1250.0000"
                  }],
                  "acceptance_text":"Accept",
                  "checkbox_label":"Reviewed",
                  "legal_note":"Legal",
                  "content_hash":"hash-consolidation"
                }
                """#.utf8
            )
        )
        XCTAssertEqual(consolidation.pairId, 9)
        XCTAssertEqual(consolidation.requesterId, 45)
        XCTAssertEqual(consolidation.reviewerId, 44)
        XCTAssertEqual(consolidation.targetCurrencyCode, "UZS")
        XCTAssertEqual(consolidation.targetAmountMinor, 5_000_000)
        XCTAssertEqual(consolidation.sourceTotals?.first?.amountMinor, 4_000)
        XCTAssertEqual(consolidation.sourceItems?.first?.sourceTypeLabel, "Debt")
        XCTAssertEqual(consolidation.sourceItems?.first?.convertedAmountMinor, 5_000_000)
    }

    func testPayResponsesRetainPreviewExecutionAndCashRequestFields() throws {
        let allocation = #"""
        {
          "obligation_id":26,
          "source_type":1,
          "source_id":20,
          "creditor_id":48,
          "currency_code":"UZS",
          "remaining_before":"50000.00",
          "allocate_amount":"50000.00",
          "remaining_after":"0.00"
        }
        """#
        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(
                """
                {
                  "allocations":[\(allocation)],
                  "total_allocated":"50000.00",
                  "amount_left":"0.00",
                  "requested_amount":"50000.00",
                  "requested_pay_amount":"50000.00",
                  "total_allocated_pay_amount":"50000.00",
                  "amount_left_pay_amount":"0.00",
                  "source_currency_code":"UZS",
                  "source_currency_code_filter":"UZS",
                  "pay_currency_code":"UZS",
                  "fx_rate":null
                }
                """.utf8
            )
        )
        XCTAssertEqual(preview.requestedAmount, 5_000_000)
        XCTAssertEqual(preview.sourceCurrencyCodeFilter, "UZS")
        XCTAssertEqual(preview.allocations.first?.currencyCode, "UZS")

        let execution = try JSONDecoder().decode(
            PayExecutionResult.self,
            from: Data(
                """
                {
                  "success":true,
                  "status":"pending_receiver_confirmation",
                  "message":"Pending",
                  "payment_method":"cash",
                  "settlement_type":"manual_cash",
                  "ledger_status":"pending_receiver_confirmation",
                  "money_movement_status":"not_initiated_by_qarz_qurs",
                  "qarz_qurs_initiated_money_movement":false,
                  "idempotent_replay":true,
                  "requested_amount":"50000.00",
                  "total_allocated":"50000.00",
                  "amount_left":"0.00",
                  "requested_pay_amount":"50000.00",
                  "total_allocated_pay_amount":"50000.00",
                  "amount_left_pay_amount":"0.00",
                  "source_currency_code":"UZS",
                  "source_currency_code_filter":"UZS",
                  "pay_currency_code":"UZS",
                  "fx_rate":null,
                  "allocations":[\(allocation)],
                  "executed":[],
                  "cash_payment_requests":[{
                    "id":16,
                    "scope_type":2,
                    "scope_id":12,
                    "payer_id":51,
                    "receiver_id":50,
                    "amount":"50000.00",
                    "requested_amount":"50000.00",
                    "shortfall_amount":"0.00",
                    "currency_code":"UZS",
                    "status":1,
                    "status_label":"Pending receiver confirmation",
                    "idempotency_key":"550e8400-e29b-41d4-a716-446655440000",
                    "allocations":[{
                      "obligation_id":27,
                      "source_type":1,
                      "source_id":21,
                      "creditor_id":50,
                      "debtor_id":51,
                      "amount":"50000.00",
                      "currency_code":"UZS"
                    }]
                  }]
                }
                """.utf8
            )
        )
        XCTAssertEqual(execution.paymentMethod, "cash")
        XCTAssertEqual(execution.settlementType, "manual_cash")
        XCTAssertEqual(execution.moneyMovementStatus, "not_initiated_by_qarz_qurs")
        XCTAssertEqual(execution.qarzQursInitiatedMoneyMovement, false)
        XCTAssertEqual(execution.idempotentReplay, true)
        XCTAssertEqual(execution.sourceCurrencyCodeFilter, "UZS")
        XCTAssertEqual(execution.cashPaymentRequests?.first?.statusLabel, "Pending receiver confirmation")
        XCTAssertEqual(
            execution.cashPaymentRequests?.first?.idempotencyKey,
            "550e8400-e29b-41d4-a716-446655440000"
        )
        XCTAssertEqual(execution.cashPaymentRequests?.first?.allocations?.first?.debtorId, 51)
        XCTAssertEqual(execution.cashPaymentRequests?.first?.allocations?.first?.amount, 5_000_000)

        let replaced = execution.replacingCashPaymentRequests(execution.cashPaymentRequests ?? [])
        XCTAssertEqual(replaced.paymentMethod, execution.paymentMethod)
        XCTAssertEqual(replaced.settlementType, execution.settlementType)
        XCTAssertEqual(replaced.idempotentReplay, execution.idempotentReplay)
    }

    func testNewResponseFieldsRemainAdditiveWhenAbsent() throws {
        let due = try JSONDecoder().decode(
            PairDueSummary.self,
            from: Data(#"{"pair_id":1,"actor_id":2,"other_user_id":3,"total_due":"0.00"}"#.utf8)
        )
        XCTAssertNil(due.currencyCode)
        XCTAssertTrue(due.totalDueByCurrency.isEmpty)

        let document = try JSONDecoder().decode(
            ObligationAcceptanceDocument.self,
            from: Data(#"{"content_hash":"hash"}"#.utf8)
        )
        XCTAssertNil(document.version)
        XCTAssertNil(document.sourceItems)

        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(#"{"allocations":[],"total_allocated":"0.00","amount_left":"0.00"}"#.utf8)
        )
        XCTAssertNil(preview.requestedAmount)
        XCTAssertNil(preview.sourceCurrencyCodeFilter)

        let execution = try JSONDecoder().decode(PayExecutionResult.self, from: Data("{}".utf8))
        XCTAssertNil(execution.paymentMethod)
        XCTAssertNil(execution.idempotentReplay)

        let cashRequest = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(#"{"id":1}"#.utf8)
        )
        XCTAssertNil(cashRequest.idempotencyKey)
        XCTAssertNil(cashRequest.allocations)
    }
}
