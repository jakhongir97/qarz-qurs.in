import Foundation

struct CreateGroupExpenseDraft {
    var title: String = ""
    var amount: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    var splitType: SplitType = .equal
    var selectedMemberIds: Set<Int> = []
    var customShareInputs: [Int: String] = [:]
    /// Who actually paid the whole bill. `nil` keeps the backend's implicit
    /// default (the creator); a non-nil id is always one of the participants.
    var paidByUserId: Int? = nil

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

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !selectedMemberIds.isEmpty ||
        !customShareInputs.isEmpty
    }

    func participantIds(currentUserId: Int?) -> [Int] {
        var participantIds = selectedMemberIds
        if let currentUserId {
            participantIds.insert(currentUserId)
        }
        return Array(participantIds).sorted()
    }

    func customShareTotalsMatch(currentUserId: Int?) -> Bool {
        guard splitType == .custom,
              let amountMinor else {
            return splitType != .custom
        }

        let participants = participantIds(currentUserId: currentUserId)
        guard !participants.isEmpty else { return false }

        let parsedShares = participants.compactMap { participantId in
            customShareInputs[participantId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
        }

        guard parsedShares.count == participants.count else { return false }
        return parsedShares.reduce(0, +) == amountMinor
    }

    func isFormValid(currentUserId: Int?) -> Bool {
        guard !normalizedTitle.isEmpty,
              amountMinor != nil,
              !selectedMemberIds.isEmpty else {
            return false
        }

        guard splitType == .custom else { return true }

        let participants = participantIds(currentUserId: currentUserId)
        for participantId in participants {
            guard let raw = customShareInputs[participantId],
                  let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                  parsed > 0 else {
                return false
            }
        }

        return customShareTotalsMatch(currentUserId: currentUserId)
    }

    var filteredSelectedShareInputs: [Int: String] {
        selectedMemberIds.reduce(into: [:]) { partialResult, participantId in
            guard let raw = customShareInputs[participantId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[participantId] = cleaned
        }
    }

    mutating func toggleParticipant(_ participantId: Int) {
        if selectedMemberIds.contains(participantId) {
            selectedMemberIds.remove(participantId)
            customShareInputs.removeValue(forKey: participantId)
            // A dropped participant can't stay the payer.
            if paidByUserId == participantId {
                paidByUserId = nil
            }
        } else {
            selectedMemberIds.insert(participantId)
        }
    }

    func submission(currentUserId: Int?) -> CreateGroupExpenseSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty,
              !selectedMemberIds.isEmpty else {
            return nil
        }

        let participants = participantIds(currentUserId: currentUserId)
        let filteredCustomShares: [Int: String] = participants.reduce(into: [:]) { partialResult, participantId in
            guard let raw = customShareInputs[participantId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[participantId] = cleaned
        }

        guard splitType != .custom || isFormValid(currentUserId: currentUserId) else {
            return nil
        }

        // Only forward a payer that is actually on the bill; a stale id would be
        // rejected by the backend and silently orphan the balance.
        let resolvedPayer = paidByUserId.flatMap { participants.contains($0) ? $0 : nil }

        return CreateGroupExpenseSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            splitType: splitType,
            participants: participants,
            customSharesByUserId: splitType == .custom ? filteredCustomShares : [Int: String](),
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines),
            paidByUserId: resolvedPayer
        )
    }
}

struct CreateGroupExpenseSubmission {
    let title: String
    let amount: String
    let splitType: SplitType
    let participants: [Int]
    let customSharesByUserId: [Int: String]
    let currencyCode: String
    let period: String
    let dueDate: String
    let paidByUserId: Int?
}

struct CreatePairExpenseDraft {
    var title: String = ""
    var amount: String = ""
    var currencyCode: String = CurrencyPreferences.defaultSelectionFromDefaults()
    var period: String = ""
    var dueDate: String = ""
    var splitType: SplitType = .equal
    var customShareInputs: [Int: String] = [:]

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

    var hasUnsavedChanges: Bool {
        !normalizedTitle.isEmpty ||
        !amount.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !period.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !dueDate.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
        !customShareInputs.isEmpty
    }

    func customSharesMatchAmount(participantIds: [Int]) -> Bool {
        guard splitType == .custom,
              let amountMinor else {
            return splitType != .custom
        }

        let uniqueParticipantIds = Array(Set(participantIds)).sorted()
        guard !uniqueParticipantIds.isEmpty else { return false }

        let shares = uniqueParticipantIds.compactMap { userId in
            customShareInputs[userId].flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
        }

        guard shares.count == uniqueParticipantIds.count else { return false }
        return shares.reduce(0, +) == amountMinor
    }

    func isFormValid(participantIds: [Int]) -> Bool {
        guard !normalizedTitle.isEmpty,
              amountMinor != nil else {
            return false
        }

        guard splitType == .custom else { return true }

        let uniqueParticipantIds = Array(Set(participantIds)).sorted()
        guard uniqueParticipantIds.count == 2 else { return false }

        for userId in uniqueParticipantIds {
            guard let raw = customShareInputs[userId],
                  let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                  parsed > 0 else {
                return false
            }
        }

        return customSharesMatchAmount(participantIds: uniqueParticipantIds)
    }

    func submission(participantIds: [Int]) -> CreatePairExpenseSubmission? {
        guard let amountMinor,
              !normalizedTitle.isEmpty else {
            return nil
        }

        let uniqueParticipantIds = Array(Set(participantIds)).sorted()
        guard splitType != .custom || isFormValid(participantIds: uniqueParticipantIds) else {
            return nil
        }

        let filteredCustomShares: [Int: String] = uniqueParticipantIds.reduce(into: [:]) { partialResult, participantId in
            guard let raw = customShareInputs[participantId] else { return }
            let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[participantId] = cleaned
        }

        return CreatePairExpenseSubmission(
            title: normalizedTitle,
            amount: MoneyCodec.decimalString(fromMinorUnits: amountMinor),
            splitType: splitType,
            participants: uniqueParticipantIds,
            customSharesByUserId: splitType == .custom ? filteredCustomShares : [Int: String](),
            currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
            period: period.trimmingCharacters(in: .whitespacesAndNewlines),
            dueDate: dueDate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }
}

struct CreatePairExpenseSubmission {
    let title: String
    let amount: String
    let splitType: SplitType
    let participants: [Int]
    let customSharesByUserId: [Int: String]
    let currencyCode: String
    let period: String
    let dueDate: String
}
