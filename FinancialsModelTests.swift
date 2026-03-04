import Testing
@testable import Qarz_Qurs
import Foundation

@Suite("Financials Expense and Debt Model Decoding")
struct FinancialsModelTests {
    @Test("Decode Expense with participants and currency")
    func testExpenseDecodingWithParticipants() throws {
        let json = """
        {
            "id": 1,
            "title": "Lunch",
            "scope_id": 10,
            "creator_id": 2,
            "currency_code": "usd",
            "status": 1,
            "split_type": 1,
            "planned_amount": "15.50",
            "participants": [
                {"user_id": 2, "full_name": "Alice"},
                {"user_id": 3, "full_name": "Bob"}
            ]
        }
        """.data(using: .utf8)!
        let expense = try JSONDecoder().decode(Expense.self, from: json)
        #expect(expense.id == 1)
        #expect(expense.title == "Lunch")
        #expect(expense.currencyCode == "USD")
        #expect(expense.plannedAmount == 1550)
        #expect(expense.participants?.count == 2)
        #expect(expense.participants?.first?.fullName == "Alice")
    }

    @Test("Decode Debt with obligations and normalization")
    func testDebtDecodingWithObligations() throws {
        let json = """
        {
            "id": 7,
            "scope_id": 21,
            "creator_id": 5,
            "borrower_id": 3,
            "title": "Loan",
            "currency_code": "UZS",
            "mode": 2,
            "status": 2,
            "obligations": [
              {"id": 9, "creditor_id": 5, "debtor_id": 3, "currency_code": "uzs", "amount": "500.00", "status": 1}
            ]
        }
        """.data(using: .utf8)!
        let debt = try JSONDecoder().decode(Debt.self, from: json)
        #expect(debt.id == 7)
        #expect(debt.currencyCode == "UZS")
        #expect(debt.obligations?.count == 1)
        #expect(debt.obligations?.first?.amount == 50000)
    }

    @Test("Expense participant fallback parsing")
    func testExpenseParticipantFallbackParsing() throws {
        let json = """
        {"id": 2, "scope_id": 10, "creator_id": 2, "title": "Taxi", "planned_amount": "7", "participants": [2, 4]}
        """.data(using: .utf8)!
        let expense = try JSONDecoder().decode(Expense.self, from: json)
        #expect(expense.participants?.count == 2)
        #expect(expense.participants?.map { $0.userId }.sorted() == [2, 4])
    }

    @Test("Missing or malformed fields are handled gracefully")
    func testMalformedJSONHandling() throws {
        let json = """
        {"id": 3, "scope_id": 11, "creator_id": 2, "title": "Book", "planned_amount": "8.00"}
        """.data(using: .utf8)!
        let expense = try JSONDecoder().decode(Expense.self, from: json)
        #expect(expense.title == "Book")
        #expect(expense.currencyCode == nil)
        #expect(expense.participants == nil)
    }

    @Test("Currency support normalizes string/int/double maps")
    func testCurrencyMinorUnitsSupportNormalization() {
        let stringMap = CurrencyMinorUnitsSupport.normalized(from: ["usd": "12.50", "uzs": "1000"])
        #expect(stringMap?["USD"] == 1_250)
        #expect(stringMap?["UZS"] == 100_000)

        let intMap = CurrencyMinorUnitsSupport.normalized(from: ["usd": 500, "uzs": 2_000])
        #expect(intMap?["USD"] == 500)
        #expect(intMap?["UZS"] == 2_000)

        let doubleMap = CurrencyMinorUnitsSupport.normalized(from: ["usd": 5.25, "uzs": 10.0])
        #expect(doubleMap?["USD"] == 525)
        #expect(doubleMap?["UZS"] == 1_000)
    }

    @Test("Pair list response supports nested paginated payload")
    func testPairListResponseNestedPagination() throws {
        let json = """
        {
          "data": {
            "data": [
              { "id": 10, "user_min_id": 1, "user_max_id": 2 }
            ],
            "current_page": 1,
            "per_page": 40,
            "last_page": 2,
            "total": 41,
            "has_more_pages": true
          }
        }
        """.data(using: .utf8)!

        let response = try JSONDecoder().decode(PairListResponse.self, from: json)
        #expect(response.data.count == 1)
        #expect(response.data.first?.id == 10)
        #expect(response.pagination?.currentPage == 1)
        #expect(response.pagination?.lastPage == 2)
        #expect(response.pagination?.hasMorePages == true)
    }
}
