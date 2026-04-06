import Testing
@testable import Qarz_Qurs

@Suite("DebtsViewModel - Validation and Creation")
@MainActor
struct DebtsViewModelTests {
    @Test("Rejects empty title amount or lenders")
    func rejectsMissingGroupDebtFields() async {
        let vm = DebtsViewModel(scope: .group(1))
        let result = await vm.createDebt(
            title: "",
            amount: "",
            borrowerId: 1,
            lenderIds: []
        )

        #expect(result == false)
        #expect(vm.errorMessage == "title_amount_lender_required".localized)
    }

    @Test("Rejects borrower-only lender selection")
    func rejectsBorrowerOnlySelection() async {
        let vm = DebtsViewModel(scope: .group(1))
        let result = await vm.createDebt(
            title: "Rent",
            amount: "10",
            borrowerId: 7,
            lenderIds: [7]
        )

        #expect(result == false)
        #expect(vm.errorMessage == "borrower_cannot_be_participant".localized)
    }

    @Test("Equal split requires evenly divisible total")
    func rejectsUnevenEqualSplit() async {
        let vm = DebtsViewModel(scope: .group(1))
        let result = await vm.createDebt(
            title: "Rent",
            amount: "10.01",
            borrowerId: 1,
            lenderIds: [2, 3],
            splitType: .equal
        )

        #expect(result == false)
        #expect(vm.errorMessage == "equal_split_divide_evenly".localized)
    }

    @Test("Custom split rejects total mismatch")
    func rejectsCustomTotalMismatch() async {
        let vm = DebtsViewModel(scope: .group(1))
        let result = await vm.createDebt(
            title: "Trip",
            amount: "10",
            borrowerId: 1,
            lenderIds: [2, 3],
            splitType: .custom,
            customAmountsByLenderId: [2: "4", 3: "5"]
        )

        #expect(result == false)
        #expect(vm.errorMessage == "custom_amounts_total_mismatch".localized)
    }
}
