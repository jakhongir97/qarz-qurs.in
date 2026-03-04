import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Money Chat Support")
struct MoneyChatSupportTests {
    @Test("cleaned name and initials normalize user labels")
    func testCleanedNameAndInitials() {
        #expect(MoneyChatFormatSupport.cleanedName("  Ali Valiyev  ") == "Ali Valiyev")
        #expect(MoneyChatFormatSupport.cleanedName("   ") == nil)
        #expect(MoneyChatFormatSupport.initials(from: "Ali Valiyev") == "AV")
        #expect(MoneyChatFormatSupport.initials(from: "Ali") == "A")
    }

    @Test("pair display name resolves other participant and cached other payload")
    func testPairDisplayNameResolution() throws {
        let pairWithOther = try decodePair(
            [
                "id": 1,
                "other": [
                    "id": 11,
                    "full_name": "  Nodira Saidova  "
                ]
            ]
        )
        #expect(
            MoneyChatFormatSupport.pairDisplayName(pairWithOther, currentUserId: 99) == "Nodira Saidova"
        )

        let pairWithUsers = try decodePair(
            [
                "id": 2,
                "users": [
                    [
                        "id": 10,
                        "full_name": "Ali Valiyev"
                    ],
                    [
                        "id": 12,
                        "full_name": "Madina Ismoilova"
                    ]
                ]
            ]
        )
        #expect(
            MoneyChatFormatSupport.pairDisplayName(pairWithUsers, currentUserId: 10) == "Madina Ismoilova"
        )
    }

    @Test("pair decoding falls back to nested obligations balances")
    func testPairDecodingWithNestedObligations() throws {
        let pair = try decodePair(
            [
                "id": 3,
                "current_user_obligations": [
                    "takes": 2_500,
                    "owes": 1_000,
                    "takes_by_currency": [
                        "usd": 2_500
                    ],
                    "owes_by_currency": [
                        "eur": 1_000
                    ]
                ]
            ]
        )

        #expect(pair.currentUserTakesSum == 2_500)
        #expect(pair.currentUserOwesSum == 1_000)
        #expect(pair.currentUserTakesByCurrency?["USD"] == 2_500)
        #expect(pair.currentUserOwesByCurrency?["EUR"] == 1_000)
    }

    @Test("currency display sort prioritizes USD then UZS")
    func testCurrencyDisplaySort() {
        let sorted = ["EUR", "UZS", "USD", "AED"].sorted(by: CurrencyDisplaySupport.codeSort)
        #expect(sorted == ["USD", "UZS", "AED", "EUR"])
    }

    @Test("chat item sorter uses createdAt and keeps nil dates at start")
    func testSortedByCreatedAtAscending() {
        struct Item {
            let id: String
            let createdAt: String?
        }

        let items: [Item] = [
            Item(id: "b", createdAt: "2025-01-02T12:00:00Z"),
            Item(id: "a", createdAt: nil),
            Item(id: "c", createdAt: "2025-01-01T12:00:00Z")
        ]
        let sorted = MoneyChatFormatSupport.sortedByCreatedAtAscending(items) { $0.createdAt }
        #expect(sorted.map(\.id) == ["a", "c", "b"])
    }

    @Test("balance helpers compute net display and summary text")
    func testBalanceHelpers() {
        let net = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: ["USD": 1_500, "UZS": 0],
            owesByCurrency: ["USD": 500, "EUR": 200]
        )
        #expect(net == ["USD": 1_000, "EUR": -200])

        #expect(MoneyChatBalanceSupport.displayNetMinor(netAmount: 9_999, netByCurrency: net) == 9_999)
        #expect(
            MoneyChatBalanceSupport.displayNetMinor(
                netAmount: 9_999,
                netByCurrency: ["USD": 1_000]
            ) == 1_000
        )

        let summary = MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: net)
        let usd = MoneyCodec.currencyString(fromMinorUnits: 1_000, code: "USD")
        let eur = MoneyCodec.currencyString(fromMinorUnits: 200, code: "EUR")
        #expect(summary == "+\(usd) • -\(eur)")
    }

    @Test("currency resolution and context helpers normalize values")
    func testCurrencyResolutionAndContextHelpers() {
        #expect(
            MoneyChatBalanceSupport.uniqueCurrencyCode(from: ["usd", nil, "USD"]) == "USD"
        )
        #expect(
            MoneyChatBalanceSupport.uniqueCurrencyCode(from: ["USD", "EUR"]) == nil
        )

        #expect(MoneyChatContextSupport.tone(for: 10) == .positive)
        #expect(MoneyChatContextSupport.tone(for: -10) == .caution)
        #expect(MoneyChatContextSupport.tone(for: 0) == .neutral)

        #expect(MoneyChatContextSupport.iconName(for: 10) == "arrow.down.right.circle.fill")
        #expect(MoneyChatContextSupport.iconName(for: -10) == "arrow.up.right.circle.fill")
        #expect(MoneyChatContextSupport.iconName(for: 0) == "checkmark.seal.fill")
    }

    @Test("context metrics helper resolves net amount, currency, and open item counts")
    func testContextMetricsSupport() {
        #expect(MoneyChatContextMetricsSupport.netAmount(takes: 1_500, owes: 400) == 1_100)
        #expect(MoneyChatContextMetricsSupport.netAmount(takes: -50, owes: 400) == -400)

        let uniqueCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: ["usd": 100],
            owesByCurrency: ["USD": 50],
            fallbackCurrencyCode: "UZS"
        )
        #expect(uniqueCurrency == "USD")

        let fallbackCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: [:],
            owesByCurrency: [:],
            fallbackCurrencyCode: " uzs "
        )
        #expect(fallbackCurrency == "UZS")

        let mixedCurrency = MoneyChatContextMetricsSupport.summaryCurrencyCode(
            takesByCurrency: ["USD": 100],
            owesByCurrency: ["EUR": 50],
            fallbackCurrencyCode: "UZS"
        )
        #expect(mixedCurrency == nil)

        #expect(
            MoneyChatContextMetricsSupport.openItemCount(
                openExpenses: 2,
                openDebts: 3,
                openBundles: 4
            ) == 9
        )
    }

    @Test("debt net amount fallback policy respects participant membership")
    func testDebtNetAmountFallbackPolicy() throws {
        let debt = try decodeDebt(
            [
                "id": 21,
                "borrower_id": 1,
                "participants": [
                    [
                        "user_id": 2,
                        "planned_amount": "12.00",
                        "status": 1
                    ]
                ]
            ]
        )

        let memberNet = MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: 2,
            totalAmount: 5_000,
            allowNonParticipantFallback: false
        )
        #expect(memberNet == -1_200)

        let nonMemberPairNet = MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: 3,
            totalAmount: 5_000,
            allowNonParticipantFallback: true
        )
        #expect(nonMemberPairNet == -5_000)

        let nonMemberGroupNet = MoneyChatPaymentSupport.debtNetAmountWithoutObligations(
            debt: debt,
            userId: 3,
            totalAmount: 5_000,
            allowNonParticipantFallback: false
        )
        #expect(nonMemberGroupNet == nil)
    }

    @Test("detail line uses localized templates with computed currency values")
    func testDetailLineUsesLocalization() {
        let config = MoneyChatDetailTextConfig(
            positiveFormatKey: "you_are_owed",
            negativeFormatKey: "you_owe",
            settledKey: "settled"
        )

        let positive = MoneyChatDetailSupport.detailLine(for: 2_500, currencyCode: "USD", textConfig: config)
        #expect(positive.tone == .positive)
        #expect(
            positive.text == String(
                format: "you_are_owed".localized,
                MoneyCodec.currencyString(fromMinorUnits: 2_500, code: "USD")
            )
        )

        let negative = MoneyChatDetailSupport.detailLine(for: -700, currencyCode: "USD", textConfig: config)
        #expect(negative.tone == .negative)
        #expect(
            negative.text == String(
                format: "you_owe".localized,
                MoneyCodec.currencyString(fromMinorUnits: 700, code: "USD")
            )
        )

        let settled = MoneyChatDetailSupport.detailLine(for: 0, currencyCode: "USD", textConfig: config)
        #expect(settled.tone == .neutral)
        #expect(settled.text == "settled".localized)
    }

    @Test("draft-aware detail line returns draft text before net evaluation")
    func testDraftAwareDetailLine() {
        let config = MoneyChatDetailTextConfig(
            positiveFormatKey: "you_are_owed",
            negativeFormatKey: "you_owe",
            settledKey: "settled"
        )

        let draft = MoneyChatDetailSupport.draftAwareDetailLine(
            isDraft: true,
            draftTextKey: "finalize_to_calculate",
            netAmount: nil,
            currencyCode: "USD",
            textConfig: config
        )
        #expect(draft?.tone == .neutral)
        #expect(draft?.text == "finalize_to_calculate".localized)

        let nonDraft = MoneyChatDetailSupport.draftAwareDetailLine(
            isDraft: false,
            draftTextKey: "finalize_to_calculate",
            netAmount: 500,
            currencyCode: "USD",
            textConfig: config
        )
        #expect(nonDraft?.tone == .positive)
    }

    @Test("deduplicated tags keep first occurrence per user id")
    func testDeduplicatedParticipantTags() {
        let tags = [
            MoneyChatParticipantTag(id: 1, name: "Ali", isCurrentUser: false),
            MoneyChatParticipantTag(id: 1, name: "Ali Duplicate", isCurrentUser: false),
            MoneyChatParticipantTag(id: 2, name: "Madina", isCurrentUser: false)
        ]

        let deduplicated = MoneyChatFormatSupport.deduplicatedParticipantTags(tags)
        #expect(deduplicated.count == 2)
        #expect(deduplicated[0].name == "Ali")
        #expect(deduplicated[1].id == 2)
    }

    @Test("participant helper resolves names, deduplicates, and filters creator")
    func testParticipantSupportHelpers() {
        let resolved = MoneyChatParticipantSupport.participantTag(
            userId: 5,
            preferredName: "  Nodira  ",
            currentUserId: 8,
            fallbackName: { "User \($0)" }
        )
        #expect(resolved.name == "Nodira")
        #expect(resolved.isCurrentUser == false)

        let tags = MoneyChatParticipantSupport.participantTags(
            fromUserIds: [8, 8, 9],
            currentUserId: 8,
            fallbackName: { "User \($0)" }
        )
        #expect(tags.map(\.id) == [8, 9])
        #expect(tags.first?.isCurrentUser == true)

        let filtered = MoneyChatParticipantSupport.creatorFilteredTags(tags, creatorId: 8)
        #expect(filtered.map(\.id) == [9])
    }

    @Test("draft parse helper skips empty messages and parses non-empty input")
    func testDraftParseHelper() {
        let emptyResult = MoneyChatIntentSupport.parseDraftIntent(
            draftMessage: "   ",
            defaultCounterpartyName: nil,
            members: nil,
            currentUserName: nil
        )
        #expect(emptyResult == nil)

        let parsedResult = MoneyChatIntentSupport.parseDraftIntent(
            draftMessage: "qarz 1000",
            defaultCounterpartyName: "Ali",
            members: nil,
            currentUserName: "Me"
        )
        switch parsedResult {
        case .success(let intent)?:
            #expect(intent.type == .debt)
            #expect(intent.counterpartyName == "Ali")
        default:
            #expect(false)
        }
    }

    @Test("parse result helper updates pending intent and errors without extra side effects")
    func testParseResultHelper() {
        var pendingIntent: ChatIntent?
        var showIntentSheet = false
        var intentError: String? = "existing-error"

        var parsedIntent = ChatIntent.empty
        parsedIntent.title = "Taxi"
        MoneyChatIntentSupport.applyParseResult(
            .success(parsedIntent),
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(pendingIntent?.title == "Taxi")
        #expect(showIntentSheet == true)
        #expect(intentError == "existing-error")

        pendingIntent = nil
        showIntentSheet = false
        intentError = nil
        MoneyChatIntentSupport.applyParseResult(
            .failure(.missingAmount),
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(intentError == ChatIntentError.missingAmount.localizedDescription)
    }

    @Test("submission lifecycle helper starts and completes submission state")
    func testSubmissionLifecycleHelper() {
        var pendingIntent: ChatIntent? = .empty
        var isSubmittingIntent = false

        let intentToSubmit = MoneyChatIntentSupport.beginSubmission(
            pendingIntent: pendingIntent,
            isSubmittingIntent: &isSubmittingIntent
        )
        #expect(intentToSubmit != nil)
        #expect(isSubmittingIntent == true)

        var draft = "hello"
        var showIntentSheet = true
        var intentError: String?
        let shouldRefresh = MoneyChatIntentSupport.completeSubmission(
            .success,
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent
        )
        #expect(shouldRefresh == true)
        #expect(isSubmittingIntent == false)
        #expect(draft.isEmpty)
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(intentError == nil)

        pendingIntent = .empty
        isSubmittingIntent = true
        draft = "next"
        showIntentSheet = true
        let failureShouldRefresh = MoneyChatIntentSupport.completeSubmission(
            .failure("failed"),
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError,
            isSubmittingIntent: &isSubmittingIntent
        )
        #expect(failureShouldRefresh == false)
        #expect(isSubmittingIntent == false)
        #expect(draft == "next")
        #expect(pendingIntent != nil)
        #expect(showIntentSheet == true)
        #expect(intentError == "failed")
    }

    @Test("submission outcome helper applies success and failure state changes")
    func testSubmissionOutcomeHelper() {
        var draft = "hello"
        var pendingIntent: ChatIntent? = .empty
        var showIntentSheet = true
        var intentError: String?

        let success = MoneyChatIntentSupport.applySubmissionOutcome(
            .success,
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(success == true)
        #expect(draft.isEmpty)
        #expect(pendingIntent == nil)
        #expect(showIntentSheet == false)
        #expect(intentError == nil)

        pendingIntent = .empty
        showIntentSheet = true
        draft = "next"
        let failure = MoneyChatIntentSupport.applySubmissionOutcome(
            .failure("failed"),
            draftMessage: &draft,
            pendingIntent: &pendingIntent,
            showIntentSheet: &showIntentSheet,
            intentError: &intentError
        )
        #expect(failure == false)
        #expect(draft == "next")
        #expect(pendingIntent != nil)
        #expect(showIntentSheet == true)
        #expect(intentError == "failed")
    }

    @Test("refresh helper runs content and target refresh closures")
    func testRefreshContentAndPayTargets() async {
        actor Probe {
            var values: [String] = []
            func append(_ value: String) { values.append(value) }
            func snapshot() -> [String] { values }
        }

        let probe = Probe()
        await MoneyChatPresentationSupport.refreshContentAndPayTargets(
            fetchContent: { await probe.append("content") },
            fetchTargetOptions: { await probe.append("targets") }
        )
        let snapshot = await probe.snapshot().sorted()
        #expect(snapshot == ["content", "targets"])
    }

    @Test("time label maps current date to localized today key")
    func testTimeLabelToday() {
        let now = ISO8601DateFormatter().string(from: Date())
        let label = MoneyChatFormatSupport.timeLabel(
            now,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
        #expect(label == "today".localized)
    }

    @Test("time label parses current date with fractional seconds")
    func testTimeLabelTodayWithFractionalSeconds() {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let now = formatter.string(from: Date())
        let label = MoneyChatFormatSupport.timeLabel(
            now,
            todayLocalizationKey: "today",
            yesterdayLocalizationKey: "yesterday"
        )
        #expect(label == "today".localized)
    }

    @Test("chat item sorter supports createdAt with fractional seconds")
    func testSortedByCreatedAtAscendingWithFractionalSeconds() {
        struct Item {
            let id: String
            let createdAt: String?
        }

        let items: [Item] = [
            Item(id: "b", createdAt: "2025-01-01T12:00:00.500Z"),
            Item(id: "a", createdAt: "2025-01-01T12:00:00Z")
        ]
        let sorted = MoneyChatFormatSupport.sortedByCreatedAtAscending(items) { $0.createdAt }
        #expect(sorted.map(\.id) == ["a", "b"])
    }

    @Test("target remaining amount returns only positive values")
    func testTargetRemainingAmount() {
        let options = [
            PayTargetOption(
                sourceType: .expense,
                sourceId: 11,
                title: "Taxi",
                subtitle: nil,
                remainingAmount: 8_500,
                createdAt: nil
            ),
            PayTargetOption(
                sourceType: .debt,
                sourceId: 3,
                title: "Loan",
                subtitle: nil,
                remainingAmount: 0,
                createdAt: nil
            )
        ]

        #expect(
            MoneyChatPaymentSupport.targetRemainingAmount(
                options: options,
                sourceType: .expense,
                sourceId: 11
            ) == 8_500
        )
        #expect(
            MoneyChatPaymentSupport.targetRemainingAmount(
                options: options,
                sourceType: .debt,
                sourceId: 3
            ) == nil
        )
    }

    @Test("targeted pay request helper carries default amount and currency")
    func testTargetedPayRequestHelper() {
        let request = MoneyChatPaymentSupport.targetedPayRequest(
            sourceType: .expense,
            sourceId: 42,
            defaultAmount: 9_900,
            currencyCode: "USD"
        )

        #expect(request.target == PayTarget(sourceType: .expense, sourceId: 42))
        #expect(request.defaultAmount == 9_900)
        #expect(request.defaultPayCurrencyCode == "USD")
        #expect(request.defaultSourceCurrencyCode == "USD")
    }

    @Test("obligation math resolves currency and net amount")
    func testObligationMath() throws {
        let obligations = try decodeObligations(
            [
                [
                    "id": 1,
                    "creditor_id": 8,
                    "debtor_id": 3,
                    "currency_code": "usd",
                    "amount": 1_000
                ],
                [
                    "id": 2,
                    "creditor_id": 3,
                    "debtor_id": 8,
                    "currency_code": "USD",
                    "amount": 400
                ]
            ]
        )

        #expect(MoneyChatPaymentSupport.currencyCode(from: obligations) == "USD")
        #expect(MoneyChatPaymentSupport.netAmount(from: obligations, userId: 8) == 600)
        #expect(MoneyChatPaymentSupport.netAmount(from: obligations, userId: 99) == nil)
        #expect(MoneyChatPaymentSupport.participantUserIds(from: obligations) == [3, 8, 8, 3])
    }

    @Test("payable amount helpers prefer target remaining and repay exact fallback")
    func testPayableAmountHelpers() throws {
        let expense = try decodeExpense(["id": 15, "creator_id": 1, "planned_amount": 5_000])
        let debt = try decodeDebt(["id": 21, "borrower_id": 1, "mode": DebtMode.repayExact.rawValue])
        let options = [
            PayTargetOption(
                sourceType: .expense,
                sourceId: 15,
                title: "Dinner",
                subtitle: nil,
                remainingAmount: 2_500,
                createdAt: nil
            )
        ]

        let expensePayable = MoneyChatPaymentSupport.payableAmountForExpense(
            expense: expense,
            currentUserId: 1,
            targetOptions: options,
            netAmount: { _, _ in -9_999 }
        )
        #expect(expensePayable == 2_500)

        let debtPayable = MoneyChatPaymentSupport.payableAmountForDebt(
            debt: debt,
            currentUserId: 1,
            targetOptions: [],
            debtDisplayAmount: { 4_200 },
            netAmount: { _, _ in 100 }
        )
        #expect(debtPayable == 4_200)
    }

    @Test("expense and debt net helpers keep fallback semantics")
    func testExpenseAndDebtNetHelpers() throws {
        let expense = try decodeExpense(
            [
                "id": 33,
                "creator_id": 7,
                "planned_amount": 4_000
            ]
        )
        #expect(
            MoneyChatPaymentSupport.expenseNetAmount(
                expense: expense,
                userId: 7,
                displayAmount: 4_000,
                shareAmount: 1_000
            ) == 3_000
        )

        let debtWithObligations = try decodeDebt(
            [
                "id": 91,
                "borrower_id": 7,
                "obligations": [
                    [
                        "id": 1,
                        "creditor_id": 7,
                        "debtor_id": 10,
                        "amount": 2_000
                    ]
                ]
            ]
        )
        #expect(
            MoneyChatPaymentSupport.debtNetAmount(
                debt: debtWithObligations,
                userId: 7,
                totalAmount: 999,
                allowNonParticipantFallback: false
            ) == 2_000
        )

        let debtWithoutObligations = try decodeDebt(
            [
                "id": 92,
                "borrower_id": 7
            ]
        )
        #expect(
            MoneyChatPaymentSupport.debtNetAmount(
                debt: debtWithoutObligations,
                userId: 11,
                totalAmount: 3_500,
                allowNonParticipantFallback: true
            ) == -3_500
        )
    }

    private func decodeExpense(_ payload: [String: Any]) throws -> Expense {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Expense.self, from: data)
    }

    private func decodeDebt(_ payload: [String: Any]) throws -> Debt {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Debt.self, from: data)
    }

    private func decodePair(_ payload: [String: Any]) throws -> Pair {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(Pair.self, from: data)
    }

    private func decodeObligations(_ payload: [[String: Any]]) throws -> [ObligationSnapshot] {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode([ObligationSnapshot].self, from: data)
    }
}
