import Testing
@testable import Qarz_Qurs

@Suite("ExpensesViewModel - Validation and Creation")
@MainActor
struct ExpensesViewModelTests {
    @Test("Rejects empty title and amount")
    func testEmptyTitleAndAmount() async {
        let vm = ExpensesViewModel(scope: .group(1))
        let result = await vm.createExpense(title: "", amount: "", splitType: .equal, participants: [1,2])
        #expect(result == false)
        #expect(vm.errorMessage == "title_amount_required".localized)
    }

    @Test("Rejects zero/negative amount")
    func testZeroAmount() async {
        let vm = ExpensesViewModel(scope: .group(1))
        let result = await vm.createExpense(title: "Lunch", amount: "0", splitType: .equal, participants: [1,2])
        #expect(result == false)
        #expect(vm.errorMessage == "enter_valid_amount".localized)
    }

    @Test("Rejects missing group participants")
    func testMissingGroupParticipants() async {
        let vm = ExpensesViewModel(scope: .group(1))
        let result = await vm.createExpense(title: "Lunch", amount: "10", splitType: .equal, participants: [])
        #expect(result == false)
        #expect(vm.errorMessage == "select_participant".localized)
    }

    @Test("Custom split: rejects missing shares")
    func testCustomSplitRequiresShares() async {
        let vm = ExpensesViewModel(scope: .group(1))
        let result = await vm.createExpense(title: "Lunch", amount: "10", splitType: .custom, participants: [1,2])
        #expect(result == false)
        #expect(vm.errorMessage == "enter_custom_shares".localized)
    }

    @Test("Custom split: rejects invalid share value")
    func testCustomSplitRejectsInvalidShare() async {
        let vm = ExpensesViewModel(scope: .group(1))
        let result = await vm.createExpense(title: "Lunch", amount: "10", splitType: .custom, participants: [1,2], customSharesByUserId: [1: "5", 2: "0"])
        #expect(result == false)
        #expect(vm.errorMessage == "custom_share_invalid".localized)
    }

    @Test("Custom split: rejects total mismatch")
    func testCustomSplitShareTotalMismatch() async {
        let vm = ExpensesViewModel(scope: .group(1))
        let result = await vm.createExpense(title: "Lunch", amount: "10", splitType: .custom, participants: [1,2], customSharesByUserId: [1: "5", 2: "3"])
        #expect(result == false)
        #expect(vm.errorMessage == "error_custom_shares_total".localized)
    }
}
