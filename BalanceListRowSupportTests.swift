import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Balance List Row Support")
struct BalanceListRowSupportTests {
    @Test("presentation prefers source title and scope title fallbacks")
    func testPresentationUsesFallbackTitlesAndSubtitle() throws {
        let item = try makeBalanceItem(
            obligationId: 1,
            type: .receive,
            title: "   ",
            sourceType: .expense,
            sourceId: 401,
            sourceTitle: "Dinner",
            scopeType: .group,
            scopeId: 99,
            scopeTitle: "Weekend Trip",
            amount: 900_00,
            remainingAmount: 900_00,
            currencyCode: "usd"
        )

        let presentation = BalanceListRowSupport.presentation(
            for: item,
            type: .receive,
            hasPayNowAction: false
        )

        #expect(presentation.primaryTitle == "Dinner")
        #expect(presentation.subtitle == "Weekend Trip")
        #expect(presentation.sourceBadge == ObligationSourceType.expense.title)
        #expect(presentation.scopeBadge == "\(ScopeType.group.title) #99")
        #expect(presentation.directionText == "balance_incoming".localized)
        #expect(presentation.amountText == MoneyCodec.currencyString(fromMinorUnits: 900_00, code: "USD"))
        #expect(presentation.footer == nil)
    }

    @Test("presentation builds open pay row tags progress and pay footer")
    func testPresentationBuildsActivePayRow() throws {
        let item = try makeBalanceItem(
            obligationId: 2,
            type: .pay,
            title: "Loan",
            sourceType: .debt,
            sourceId: 501,
            sourceTitle: "Loan",
            scopeType: .pair,
            scopeId: 12,
            counterpartyUserId: 77,
            counterpartyFullName: "Ali Valiyev",
            totalAmount: 500_00,
            paidAmount: 180_00,
            amount: 500_00,
            remainingAmount: 320_00,
            currencyCode: "usd",
            status: .open
        )

        let presentation = BalanceListRowSupport.presentation(
            for: item,
            type: .pay,
            hasPayNowAction: true
        )

        let expectedProgressText = String(
            format: "payment_progress_format".localized,
            MoneyCodec.currencyString(fromMinorUnits: 180_00, code: "USD"),
            MoneyCodec.currencyString(fromMinorUnits: 500_00, code: "USD")
        )

        #expect(presentation.cardState == .open)
        #expect(presentation.accentRole == .primary)
        #expect(presentation.participantTags.map(\.name) == ["Ali Valiyev", "label_you_lowercase".localized])
        #expect(presentation.participantTags.first?.initials == "AV")
        #expect(presentation.paymentProgress == BalanceListRowProgress(paid: 180_00, total: 500_00, text: expectedProgressText))
        #expect(presentation.canPayNow)
        #expect(
            presentation.footer == .payNow(
                amountText: MoneyCodec.currencyString(fromMinorUnits: 320_00, code: "USD")
            )
        )
    }

    @Test("presentation shows status footer for settled pay row")
    func testPresentationShowsStatusFooterForSettledPayRow() throws {
        let item = try makeBalanceItem(
            obligationId: 3,
            type: .pay,
            title: "Trip split",
            sourceType: .expense,
            sourceId: 601,
            scopeType: .group,
            scopeId: 20,
            amount: 120_00,
            remainingAmount: 20_00,
            currencyCode: "usd",
            status: .settled
        )

        let presentation = BalanceListRowSupport.presentation(
            for: item,
            type: .pay,
            hasPayNowAction: true
        )

        #expect(presentation.cardState == .settled)
        #expect(presentation.accentRole == .success)
        #expect(!presentation.canPayNow)
        #expect(presentation.footer == .status(text: ObligationStatus.settled.title))
    }

    @Test("presentation treats draft keywords as draft and disables pay")
    func testPresentationTreatsDraftKeywordAsDraft() throws {
        let item = try makeBalanceItem(
            obligationId: 4,
            type: .pay,
            title: "Qoralama debt",
            sourceType: .debt,
            sourceId: 701,
            scopeType: .pair,
            scopeId: 30,
            amount: 200_00,
            remainingAmount: 200_00,
            currencyCode: "usd",
            status: .open
        )

        let presentation = BalanceListRowSupport.presentation(
            for: item,
            type: .pay,
            hasPayNowAction: true
        )

        #expect(presentation.cardState == .draft)
        #expect(presentation.accentRole == .warning)
        #expect(presentation.statusLabel == "expense_draft".localized)
        #expect(!presentation.canPayNow)
        #expect(presentation.footer == nil)
    }

    @Test("presentation falls back to counterparty user id when name is missing")
    func testPresentationUsesCounterpartyIdFallback() throws {
        let item = try makeBalanceItem(
            obligationId: 5,
            type: .receive,
            title: "Request",
            sourceType: .debt,
            sourceId: 801,
            scopeType: .pair,
            scopeId: 44,
            counterpartyUserId: 42,
            amount: 150_00,
            remainingAmount: 150_00,
            currencyCode: "usd"
        )

        let presentation = BalanceListRowSupport.presentation(
            for: item,
            type: .receive,
            hasPayNowAction: false
        )

        #expect(
            presentation.participantTags.map(\.name) == [
                String(format: "user_id_format".localized, 42),
                "label_you_lowercase".localized
            ]
        )
        #expect(presentation.scopeBadge == "\(ScopeType.pair.title) #44")
    }

    private func makeBalanceItem(
        obligationId: Int,
        type: BalanceType,
        title: String? = nil,
        sourceType: ObligationSourceType? = nil,
        sourceId: Int? = nil,
        sourceTitle: String? = nil,
        scopeType: ScopeType? = nil,
        scopeId: Int? = nil,
        scopeTitle: String? = nil,
        counterpartyUserId: Int? = nil,
        counterpartyFullName: String? = nil,
        totalAmount: Int? = nil,
        paidAmount: Int? = nil,
        amount: Int,
        remainingAmount: Int,
        currencyCode: String,
        status: ObligationStatus? = nil,
        createdAt: String = "2026-04-06T10:00:00Z"
    ) throws -> MeBalanceItem {
        var payload: [String: Any] = [
            "obligation_id": obligationId,
            "type": type.rawValue,
            "amount": amount,
            "remaining_amount": remainingAmount,
            "currency_code": currencyCode,
            "created_at": createdAt
        ]

        if let title {
            payload["title"] = title
        }

        if sourceType != nil || sourceId != nil || sourceTitle != nil {
            var source: [String: Any] = [:]
            if let sourceType {
                source["type"] = sourceType.rawValue
            }
            if let sourceId {
                source["id"] = sourceId
            }
            if let sourceTitle {
                source["title"] = sourceTitle
            }
            source["currency_code"] = currencyCode
            payload["source"] = source
        }

        if scopeType != nil || scopeId != nil || scopeTitle != nil {
            var scope: [String: Any] = [:]
            if let scopeType {
                scope["type"] = scopeType == .group ? "group" : "pair"
            }
            if let scopeId {
                scope["id"] = scopeId
            }
            if let scopeTitle {
                scope["title"] = scopeTitle
            }
            payload["scope"] = scope
        }

        if counterpartyUserId != nil || counterpartyFullName != nil {
            var counterparty: [String: Any] = [:]
            if let counterpartyUserId {
                counterparty["user_id"] = counterpartyUserId
            }
            if let counterpartyFullName {
                counterparty["full_name"] = counterpartyFullName
            }
            payload["counterparty"] = counterparty
        }

        if totalAmount != nil || paidAmount != nil {
            var amounts: [String: Any] = [
                "currency_code": currencyCode
            ]
            if let totalAmount {
                amounts["total"] = totalAmount
            }
            if let paidAmount {
                amounts["paid"] = paidAmount
            }
            payload["amounts"] = amounts
        }

        if let status {
            payload["status"] = status.rawValue
        }

        let data = try JSONSerialization.data(withJSONObject: payload)
        return try JSONDecoder().decode(MeBalanceItem.self, from: data)
    }
}
