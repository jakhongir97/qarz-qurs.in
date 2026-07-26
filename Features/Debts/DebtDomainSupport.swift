import Foundation

struct DomainMessageError: Error {
    let message: String
}

struct DebtGroupCreateInput {
    let title: String
    let amountMinor: Int
    /// The user the participants owe. A group debt has no direction — the shape
    /// only ever points one way — so this absolute id is the whole story.
    let creditorId: Int
    let lenderIds: [Int]
    let mode: DebtMode
    let splitType: SplitType
    let customAmountsByLenderId: [Int: String]
    let currencyCode: String
    let period: String?
    let dueDate: String?
}

struct DebtPairCreateInput {
    let title: String
    let amountMinor: Int
    /// Sent to the server, which derives creditor/debtor from it. Without it the
    /// server silently records THEY_OWE_ME and half the debts are backwards.
    let direction: DebtDirection
    let mode: DebtMode
    let currencyCode: String
    let period: String?
    let dueDate: String?
}

enum DebtCreationSupport {
    static func validateGroupInput(
        title: String,
        amount: String,
        creditorId: Int,
        lenderIds: [Int],
        mode: DebtMode,
        splitType: SplitType,
        customAmountsByLenderId: [Int: String],
        currencyCode: String,
        period: String? = nil,
        dueDate: String? = nil
    ) -> Result<DebtGroupCreateInput, DomainMessageError> {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty, !lenderIds.isEmpty else {
            return .failure(DomainMessageError(message: "title_amount_lender_required".localized))
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            return .failure(DomainMessageError(message: "enter_valid_amount".localized))
        }

        let uniqueLenderIds = Array(Set(lenderIds.filter { $0 != creditorId })).sorted()
        guard !uniqueLenderIds.isEmpty else {
            return .failure(DomainMessageError(message: "borrower_cannot_be_participant".localized))
        }

        switch splitType {
        case .equal:
            if sanitizedAmount < uniqueLenderIds.count {
                return .failure(DomainMessageError(message: "amount_too_small_equal".localized))
            }
            if sanitizedAmount % uniqueLenderIds.count != 0 {
                return .failure(DomainMessageError(message: "equal_split_divide_evenly".localized))
            }
        case .custom:
            guard !customAmountsByLenderId.isEmpty else {
                return .failure(DomainMessageError(message: "enter_custom_amounts".localized))
            }

            var filteredCustomAmounts: [Int: String] = [:]
            var customSum = 0
            for lenderId in uniqueLenderIds {
                let cleaned = customAmountsByLenderId[lenderId]?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard let cleaned,
                      let parsed = MoneyCodec.minorUnits(fromMajorString: cleaned),
                      parsed > 0 else {
                    return .failure(DomainMessageError(message: "custom_amount_invalid".localized))
                }
                filteredCustomAmounts[lenderId] = cleaned
                customSum += parsed
            }

            guard customSum == sanitizedAmount else {
                return .failure(DomainMessageError(message: "custom_amounts_total_mismatch".localized))
            }

            return .success(
                DebtGroupCreateInput(
                    title: normalizedTitle,
                    amountMinor: sanitizedAmount,
                    creditorId: creditorId,
                    lenderIds: uniqueLenderIds,
                    mode: mode,
                    splitType: splitType,
                    customAmountsByLenderId: filteredCustomAmounts,
                    currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
                    period: trimmedOptional(period),
                    dueDate: trimmedOptional(dueDate)
                )
            )
        }

        return .success(
            DebtGroupCreateInput(
                title: normalizedTitle,
                amountMinor: sanitizedAmount,
                creditorId: creditorId,
                lenderIds: uniqueLenderIds,
                mode: mode,
                splitType: splitType,
                customAmountsByLenderId: [:],
                currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
                period: trimmedOptional(period),
                dueDate: trimmedOptional(dueDate)
            )
        )
    }

    static func validatePairInput(
        title: String,
        amount: String,
        direction: DebtDirection,
        mode: DebtMode,
        currencyCode: String,
        period: String? = nil,
        dueDate: String? = nil
    ) -> Result<DebtPairCreateInput, DomainMessageError> {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty else {
            return .failure(DomainMessageError(message: "title_amount_required".localized))
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            return .failure(DomainMessageError(message: "enter_valid_amount".localized))
        }

        return .success(
            DebtPairCreateInput(
                title: normalizedTitle,
                amountMinor: sanitizedAmount,
                direction: direction,
                mode: mode,
                currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
                period: trimmedOptional(period),
                dueDate: trimmedOptional(dueDate)
            )
        )
    }

    static func buildGroupRequest(from input: DebtGroupCreateInput, note: String?) -> Encodable {
        if input.splitType == .equal {
            let count = input.lenderIds.count
            let perMemberAmount = input.amountMinor / count
            return CreateDebtEqualRequest(
                title: input.title,
                note: trimmedOptional(note),
                creditorId: input.creditorId,
                mode: input.mode.rawValue,
                splitType: input.splitType.rawValue,
                perMemberAmount: MoneyCodec.decimalString(fromMinorUnits: perMemberAmount),
                currencyCode: input.currencyCode,
                period: input.period,
                dueDate: input.dueDate,
                participants: input.lenderIds
            )
        }

        let defaultSplit = distributeAmount(input.amountMinor, across: input.lenderIds)
        let participants = input.lenderIds.map { userId in
            let customMinorAmount = input.customAmountsByLenderId[userId]
                .flatMap { MoneyCodec.minorUnits(fromMajorString: $0) }
            let plannedAmount = max(customMinorAmount ?? defaultSplit[userId] ?? 0, 1)
            return DebtPlannedParticipant(
                userId: userId,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: plannedAmount)
            )
        }

        return CreateDebtCustomRequest(
            title: input.title,
            note: trimmedOptional(note),
            creditorId: input.creditorId,
            mode: input.mode.rawValue,
            splitType: input.splitType.rawValue,
            currencyCode: input.currencyCode,
            period: input.period,
            dueDate: input.dueDate,
            participants: participants
        )
    }

    static func buildPairRequest(from input: DebtPairCreateInput, note: String?) -> CreatePairDebtRequest {
        CreatePairDebtRequest(
            title: input.title,
            amount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
            note: trimmedOptional(note),
            currencyCode: input.currencyCode,
            period: input.period,
            dueDate: input.dueDate,
            mode: input.mode.rawValue,
            direction: input.direction
        )
    }

    static func trimmedOptional(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    /// Even split with the remainder spread one minor unit at a time over the
    /// first participants. The create form previews the same numbers it sends.
    static func distributeAmount(_ amount: Int, across participantIds: [Int]) -> [Int: Int] {
        guard !participantIds.isEmpty else { return [:] }
        let base = amount / participantIds.count
        let remainder = amount % participantIds.count
        var result: [Int: Int] = [:]
        for (index, userId) in participantIds.enumerated() {
            result[userId] = base + (index < remainder ? 1 : 0)
        }
        return result
    }
}

private struct CreateDebtEqualRequest: Encodable {
    let title: String
    let note: String?
    let creditorId: Int
    let mode: Int
    let splitType: Int
    let perMemberAmount: String
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let participants: [Int]

    enum CodingKeys: String, CodingKey {
        case title, note, mode, period, participants
        case dueDate = "due_date"
        case creditorId = "creditor_id"
        case splitType = "split_type"
        case perMemberAmount = "per_member_amount"
        case currencyCode = "currency_code"
    }
}

private struct DebtPlannedParticipant: Encodable {
    let userId: Int
    let plannedAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case plannedAmount = "planned_amount"
    }
}

private struct CreateDebtCustomRequest: Encodable {
    let title: String
    let note: String?
    let creditorId: Int
    let mode: Int
    let splitType: Int
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let participants: [DebtPlannedParticipant]

    enum CodingKeys: String, CodingKey {
        case title, note, mode, period, participants
        case dueDate = "due_date"
        case creditorId = "creditor_id"
        case splitType = "split_type"
        case currencyCode = "currency_code"
    }
}

struct CreatePairDebtRequest: Codable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let mode: Int
    /// Always sent. The server defaults an omitted direction to THEY_OWE_ME, so
    /// leaving it off records every "I owe them" debt the wrong way round.
    let direction: DebtDirection

    enum CodingKeys: String, CodingKey {
        case title, amount, note, period, mode, direction
        case dueDate = "due_date"
        case currencyCode = "currency_code"
    }
}
