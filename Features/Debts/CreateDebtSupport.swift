import Foundation

struct CreateGroupDebtDraft {
    var title: String = ""
    var mode: DebtMode = .repayExact
    var splitType: SplitType = .equal
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var perMemberAmount: String = ""
    var period: String = ""
    var dueDate: String = ""
    var selectedMemberIds: Set<Int> = []
    var customAmountInputs: [Int: String] = [:]

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedLenderIds: [Int] {
        Array(selectedMemberIds).sorted()
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !perMemberAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !selectedMemberIds.isEmpty ||
        !customAmountInputs.isEmpty
    }

    var totalAmountForRequestMinor: Int? {
        guard !selectedMemberIds.isEmpty else { return nil }

        switch splitType {
        case .equal:
            guard let perMemberMinor = MoneyCodec.minorUnits(fromMajorString: perMemberAmount),
                  perMemberMinor > 0 else {
                return nil
            }
            return perMemberMinor * selectedMemberIds.count
        case .custom:
            var total = 0
            for lenderId in selectedLenderIds {
                guard let raw = customAmountInputs[lenderId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return nil
                }
                total += parsed
            }
            return total > 0 ? total : nil
        }
    }

    var totalAmountPreviewText: String? {
        guard let amountMinor = totalAmountForRequestMinor else { return nil }
        return MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode)
    }

    var isFormValid: Bool {
        !normalizedTitle.isEmpty &&
        !selectedMemberIds.isEmpty &&
        totalAmountForRequestMinor != nil
    }

    var filteredCustomAmountsByLenderId: [Int: String] {
        guard splitType == .custom else { return [:] }

        return selectedLenderIds.reduce(into: [:]) { partialResult, lenderId in
            guard let raw = customAmountInputs[lenderId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[lenderId] = cleaned
        }
    }

    mutating func toggleLender(_ lenderId: Int) {
        if selectedMemberIds.contains(lenderId) {
            selectedMemberIds.remove(lenderId)
            customAmountInputs.removeValue(forKey: lenderId)
        } else {
            selectedMemberIds.insert(lenderId)
        }
    }

    func submission(borrowerId: Int) -> CreateGroupDebtSubmission? {
        guard let totalMinor = totalAmountForRequestMinor,
              !normalizedTitle.isEmpty,
              !selectedLenderIds.isEmpty else {
            return nil
        }

        return CreateGroupDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: totalMinor),
            borrowerId: borrowerId,
            lenderIds: selectedLenderIds,
            mode: mode,
            splitType: splitType,
            customAmountsByLenderId: filteredCustomAmountsByLenderId,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreateGroupDebtSubmission {
    let title: String
    let amount: String
    let borrowerId: Int
    let lenderIds: [Int]
    let mode: DebtMode
    let splitType: SplitType
    let customAmountsByLenderId: [Int: String]
    let currencyCode: String
    let period: String
    let dueDate: String
}

struct CreatePairDebtDraft {
    var title: String = ""
    var amount: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    var mode: DebtMode = .repayExact

    var normalizedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var amountMinor: Int? {
        guard let parsed = MoneyCodec.minorUnits(fromMajorString: amount),
              parsed > 0 else {
            return nil
        }

        return parsed
    }

    var isFormValid: Bool {
        !normalizedTitle.isEmpty && amountMinor != nil
    }

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func submission() -> CreatePairDebtSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty else {
            return nil
        }

        return CreatePairDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            mode: mode,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreatePairDebtSubmission {
    let title: String
    let amount: String
    let mode: DebtMode
    let currencyCode: String
    let period: String
    let dueDate: String
}
