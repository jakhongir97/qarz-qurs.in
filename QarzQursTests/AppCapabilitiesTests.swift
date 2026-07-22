import XCTest
@testable import Qarz_Qurs

final class AppCapabilitiesTests: XCTestCase {
    func testSupportedLanguagesIncludeRussian() throws {
        XCTAssertEqual(
            LocalizationManager.Language.allCases.map(\.rawValue),
            ["en", "uz", "ru"]
        )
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
        XCTAssertFalse(response.resolvedCapabilities.cashPaymentRecoveryEnabled)
        XCTAssertFalse(response.resolvedCapabilities.obligationConsolidationEnabled)
        XCTAssertFalse(response.resolvedCapabilities.activityCSVExportEnabled)
    }

    func testMissingCapabilitiesFailClosed() throws {
        let response = try JSONDecoder().decode(AppEnumsResponse.self, from: Data("{}".utf8))

        XCTAssertEqual(response.resolvedCapabilities, .unavailable)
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

    func testContactSyncNormalizationMatchesBackendContractAndFormatsDisplay() {
        XCTAssertEqual(ContactPhoneNormalization.normalize("+998 (90) 137-15-00"), "998901371500")
        XCTAssertEqual(ContactPhoneNormalization.normalize("90 137 15 00"), "998901371500")
        XCTAssertEqual(ContactPhoneNormalization.normalize("00998 90 137 15 00"), "998901371500")
        XCTAssertNil(ContactPhoneNormalization.normalize("+44 20 7946 0958"))
        XCTAssertNil(ContactPhoneNormalization.normalize("00123456789"))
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
        let error = APIError.serverError("Too many requests [auth.otp_rate_limited]")

        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(for: error),
            "auth_otp_rate_limited".localized
        )
    }

    func testIdentityAndAccountLifecycleCodesResolveToUserFacingCopy() {
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIError.serverError("MyID production is not configured [identity.myid.not_configured]")
            ),
            "auth_identity_unavailable".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIError.serverError("Identity expired [identity.verification.session_mismatch]")
            ),
            "auth_myid_verification_expired".localized
        )
        XCTAssertEqual(
            ErrorMessageResolver.readableMessage(
                for: APIError.serverError("Blocked [user.delete_has_unresolved_borrow_activity]")
            ),
            "account_delete_unresolved_borrow_activity".localized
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

    func testNetworkBodyLogsExposeOnlyShapeMetadata() throws {
        let capability = "one-time-invite-capability"
        let data = Data(
            #"{"invite_link":"https://example.test/invite/one-time-invite-capability","title":"Private dinner","amount":"125000.00"}"#.utf8
        )

        let description = try XCTUnwrap(NetworkLogRedaction.sanitizedBodyDescription(data))

        XCTAssertEqual(description, "<JSON object 3 fields omitted>")
        XCTAssertFalse(description.contains(capability))
        XCTAssertTrue(NetworkLogRedaction.isSensitiveKey("invite_link"))
    }

    func testPrivacyPolicyUsesPublicHTTPSURL() {
        XCTAssertEqual(ProfileLegalSupport.privacyPolicyURL.scheme, "https")
        XCTAssertEqual(ProfileLegalSupport.privacyPolicyURL.host, "qarz-qurs.uz")
        XCTAssertEqual(ProfileLegalSupport.privacyPolicyURL.path, "/privacy")
    }
#endif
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
    func testExecuteRequestAlwaysEncodesIdempotencyAndReviewProof() throws {
        let idempotencyKey = UUID().uuidString
        let request = UnifiedPayExecuteRequest(
            scopeType: .pair,
            scopeId: 7,
            amount: 900,
            mode: .target,
            target: PayTarget(sourceType: .expense, sourceId: 41),
            payCurrencyCode: "UZS",
            sourceCurrencyCode: "USD",
            paymentChannel: .cashOffline,
            idempotencyKey: idempotencyKey,
            reviewToken: "signed-review-token"
        )

        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )

        XCTAssertEqual(object["idempotency_key"] as? String, idempotencyKey)
        XCTAssertEqual(object["review_token"] as? String, "signed-review-token")
    }

    func testPreviewFailsClosedWithoutServerReviewProof() {
        XCTAssertThrowsError(
            try JSONDecoder().decode(
                PayPreviewResult.self,
                from: Data(
                    #"{"allocations":[],"total_allocated":"9.00","amount_left":"0.00"}"#.utf8
                )
            )
        )
    }

    func testReviewedSnapshotThreadsServerProofIntoExecution() throws {
        let input = payInput(amount: 900)
        var state = PayReviewState()
        let revision = state.beginPreview(for: input)
        let snapshot = try XCTUnwrap(state.accept(payPreview(), for: revision))
        let request = snapshot.input.makeExecuteRequest(
            paymentChannel: .cashOffline,
            idempotencyKey: UUID().uuidString,
            reviewToken: snapshot.reviewToken
        )
        let object = try XCTUnwrap(
            JSONSerialization.jsonObject(with: JSONEncoder().encode(request)) as? [String: Any]
        )

        XCTAssertEqual(snapshot.reviewToken, "signed-review-token")
        XCTAssertEqual(object["review_token"] as? String, snapshot.reviewToken)
    }

    func testPreviewUsesSourceCurrencyForSourceAllocations() throws {
        let preview = try JSONDecoder().decode(
            PayPreviewResult.self,
            from: Data(
                #"{"allocations":[],"total_allocated":"9.00","amount_left":"0.00","total_allocated_pay_amount":"115650.00","amount_left_pay_amount":"0.00","source_currency_code":"USD","pay_currency_code":"UZS","fx_rate":"12850.00","review_token":"signed-review-token","review_expires_at":"2026-07-21T10:05:00Z"}"#.utf8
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
        XCTAssertEqual(PayFlowTargetSupport.targetDescription(for: allocation), allocation.sourceType.title)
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
            PayTargetOptionsSupport.build(from: [item], scope: .pair(7)).first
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
                #"{"allocations":[],"total_allocated":"9.00","amount_left":"0.00","source_currency_code":"USD","pay_currency_code":"UZS","review_token":"signed-review-token","review_expires_at":"2026-07-21T10:05:00Z"}"#.utf8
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
                #"{"id":41,"scope_id":7,"creator_id":10,"borrower_id":20,"title":"Loan","currency_code":"USD","mode":2,"status":2,"target_amount":"125.00","participants":[{"user_id":20,"full_name":"Ali","planned_amount":"125.00","status":1}],"obligations":[{"id":91,"debtor_id":20,"currency_code":"USD","amount":"125.00","amount_paid":"25.00","remaining_amount":"100.00","status":1}]}"#.utf8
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
        let usdExpense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":1,"scope_id":7,"creator_id":10,"title":"Hotel","currency_code":"USD","status":2,"split_type":1,"planned_amount":"10.00","total_paid":"10.00"}"#.utf8
            )
        )
        let uzsExpense = try JSONDecoder().decode(
            Expense.self,
            from: Data(
                #"{"id":2,"scope_id":7,"creator_id":10,"title":"Taxi","currency_code":"UZS","status":2,"split_type":1,"planned_amount":"50000.00","total_paid":"50000.00"}"#.utf8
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
                #"{"id":17,"status":"pending","amount":"9.00","currency_code":"USD"}"#.utf8
            )
        )

        XCTAssertEqual(
            PayFlowComponentSupport.cashRequestAmountText(request, fallbackCurrencyCode: "UZS"),
            MoneyCodec.currencyString(fromMinorUnits: 900, code: "USD")
        )
    }

    func testCashRequestPrefersReviewedCrossCurrencyTenderEvidence() throws {
        let request = try JSONDecoder().decode(
            CashPaymentRequest.self,
            from: Data(
                #"{"id":18,"status":"pending","amount":"9.00","currency_code":"USD","tender_amount":"108000.00","tender_currency_code":"UZS","reviewed_fx_rate":"12000.000000000000"}"#.utf8
            )
        )

        XCTAssertEqual(request.amount, 900)
        XCTAssertEqual(request.currencyCode, "USD")
        XCTAssertEqual(request.tenderAmount, 10_800_000)
        XCTAssertEqual(request.tenderCurrencyCode, "UZS")
        XCTAssertEqual(request.reviewedFxRate, "12000.000000000000")
        XCTAssertEqual(
            PayFlowComponentSupport.cashRequestAmountText(request, fallbackCurrencyCode: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 10_800_000, code: "UZS")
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
    func testPairExpenseCreationCompletesWithoutWaitingForAListRefresh() async throws {
        let recorder = RequestRecorder()
        let client = APIClient(tokenStore: TestSessionTokenStore(token: "token")) { request in
            await recorder.record(request)
            let url = try XCTUnwrap(request.url)
            let response = try XCTUnwrap(
                HTTPURLResponse(url: url, statusCode: 201, httpVersion: nil, headerFields: nil)
            )
            return (Data(), response)
        }
        let viewModel = ExpensesViewModel(scope: .pair(7), apiClient: client)

        let created = await viewModel.createExpense(
            title: "Dinner",
            amount: "100",
            splitType: .equal,
            participants: []
        )

        XCTAssertTrue(created)
        XCTAssertFalse(viewModel.isLoading)
        let requests = await recorder.allRequests()
        XCTAssertEqual(requests.count, 1)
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

        let created = await viewModel.createPairDebt(title: "Rent", amount: "100000")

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
