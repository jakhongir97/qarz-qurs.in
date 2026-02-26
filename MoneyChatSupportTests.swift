import Foundation
import Testing
@testable import WePay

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

    @Test("currency display sort prioritizes USD then UZS")
    func testCurrencyDisplaySort() {
        let sorted = ["EUR", "UZS", "USD", "AED"].sorted(by: CurrencyDisplaySupport.codeSort)
        #expect(sorted == ["USD", "UZS", "AED", "EUR"])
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
