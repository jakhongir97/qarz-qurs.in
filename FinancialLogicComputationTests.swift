import Testing
@testable import Qarz_Qurs

private struct Obligation {
    let creditorId: Int?
    let debtorId: Int?
    let fromUserId: Int?
    let toUserId: Int?
    let amount: Int
    let remainingAmount: Int?
}

private func netAmount(from obligations: [Obligation], userId: Int) -> Int? {
    var net = 0
    var involved = false
    for obligation in obligations {
        let amount = obligation.remainingAmount ?? obligation.amount
        if obligation.creditorId == userId || obligation.toUserId == userId {
            net += amount
            involved = true
        }
        if obligation.debtorId == userId || obligation.fromUserId == userId {
            net -= amount
            involved = true
        }
    }
    return involved ? net : nil
}

@Suite("Financial Computation Helpers")
struct FinancialLogicComputationTests {
    @Test("Net amount from obligations, positive and negative")
    func testNetAmountObligations() {
        let obligations = [
            Obligation(creditorId: 2, debtorId: 1, fromUserId: nil, toUserId: nil, amount: 1500, remainingAmount: nil),
            Obligation(creditorId: 1, debtorId: 2, fromUserId: nil, toUserId: nil, amount: 500, remainingAmount: nil)
        ]
        #expect(netAmount(from: obligations, userId: 1) == -1000)
        #expect(netAmount(from: obligations, userId: 2) == 1000)
        #expect(netAmount(from: obligations, userId: 3) == nil)
    }

    @Test("Net amount with remaining amount precedence")
    func testNetAmountRemainingAmountTakesPrecedence() {
        let obligations = [
            Obligation(creditorId: 2, debtorId: 1, fromUserId: nil, toUserId: nil, amount: 1000, remainingAmount: 700)
        ]
        #expect(netAmount(from: obligations, userId: 1) == -700)
        #expect(netAmount(from: obligations, userId: 2) == 700)
    }

    @Test("Zero/empty obligations returns nil")
    func testNetAmountEmptyOrNoInvolvement() {
        let obligations: [Obligation] = []
        #expect(netAmount(from: obligations, userId: 1) == nil)
        let unrelated = [Obligation(creditorId: 3, debtorId: 4, fromUserId: nil, toUserId: nil, amount: 200, remainingAmount: nil)]
        #expect(netAmount(from: unrelated, userId: 1) == nil)
    }
}
