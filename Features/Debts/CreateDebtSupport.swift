import Foundation

struct CreateGroupDebtDraft: Equatable {
    var title: String = ""
    var mode: DebtMode = .repayExact
    var splitType: SplitType = .equal
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    /// The hero holds the figure a borrower actually knows — the total they
    /// took — and the per-member share is derived from it, never the reverse.
    var totalAmount: String = ""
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
        !totalAmount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !selectedMemberIds.isEmpty ||
        !customAmountInputs.isEmpty
    }

    var totalAmountForRequestMinor: Int? {
        guard !selectedMemberIds.isEmpty else { return nil }

        switch splitType {
        case .equal:
            // Every lender has to end up with at least one minor unit, which is
            // also the floor the create endpoint enforces.
            guard let totalMinor = MoneyCodec.minorUnits(fromMajorString: totalAmount),
                  totalMinor >= selectedMemberIds.count else {
                return nil
            }
            return totalMinor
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

    /// The hero's read-only face in custom split: grouped digits only, because
    /// the field renders the currency word as its own trailing unit.
    var totalAmountDigitsText: String {
        guard let amountMinor = totalAmountForRequestMinor else { return "0" }
        return PayFlowAmountFormatting.grouped(MoneyCodec.inputString(fromMinorUnits: amountMinor))
    }

    /// Even split of the total across lenders, the remainder spread one minor
    /// unit at a time — the same rule the custom path already uses — so a total
    /// that does not divide evenly is still a legal equal split.
    var perMemberSplitMinor: [Int: Int] {
        guard splitType == .equal, let totalMinor = totalAmountForRequestMinor else { return [:] }
        return DebtCreationSupport.distributeAmount(totalMinor, across: selectedLenderIds)
    }

    /// What each lender ends up owed, shown as a range when the total cannot be
    /// divided to the minor unit.
    var perMemberAmountPreviewText: String? {
        let shares = perMemberSplitMinor.values
        guard let lowest = shares.min(), let highest = shares.max() else { return nil }

        let lowestText = MoneyCodec.currencyString(fromMinorUnits: lowest, code: currencyCode)
        let highestText = MoneyCodec.currencyString(fromMinorUnits: highest, code: currencyCode)
        // A sub-display remainder (UZS hides tiyin) must not render as a range
        // between two identical figures.
        guard lowestText != highestText else { return lowestText }

        return String(format: "amount_range".localized, lowestText, highestText)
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

    func submission(creditorId: Int) -> CreateGroupDebtSubmission? {
        guard let totalMinor = totalAmountForRequestMinor,
              !normalizedTitle.isEmpty,
              !selectedLenderIds.isEmpty else {
            return nil
        }

        // A total that does not divide evenly is still an equal split to the
        // user; it travels as explicit planned amounts so the leftover tiyin
        // lands on a real lender instead of coming back as a rejected request.
        let needsRemainderSplit = splitType == .equal
            && totalMinor % selectedLenderIds.count != 0
        let resolvedSplitType: SplitType = needsRemainderSplit ? .custom : splitType
        let resolvedCustomAmounts: [Int: String] = needsRemainderSplit
            ? perMemberSplitMinor.mapValues { MoneyCodec.decimalString(fromMinorUnits: $0) }
            : filteredCustomAmountsByLenderId

        return CreateGroupDebtSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: totalMinor),
            creditorId: creditorId,
            lenderIds: selectedLenderIds,
            mode: mode,
            splitType: resolvedSplitType,
            customAmountsByLenderId: resolvedCustomAmounts,
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreateGroupDebtSubmission {
    let title: String
    let amount: String
    /// The user the participants owe. In this form that is always the creator:
    /// the group shape has no direction to express anything else.
    let creditorId: Int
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
    /// Matches the server's own default for an omitted `direction`, so an
    /// untouched form can never persist the opposite of what it displays.
    var direction: DebtDirection = .theyOweMe
    /// Independent of `direction` — the settlement rule, not who owes whom.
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
            direction: direction,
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
    let direction: DebtDirection
    let mode: DebtMode
    let currencyCode: String
    let period: String
    let dueDate: String
}
