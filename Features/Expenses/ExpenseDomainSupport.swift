import Foundation

enum ExpenseAmountPresentationSupport {
    static func primaryAmountText(for expense: Expense) -> String {
        amountText(expense.plannedAmount, currencyCode: expense.currencyCode)
    }

    static func amountText(_ amount: Int, currencyCode: String?) -> String {
        MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS"
        )
    }
}

struct ExpenseCreateInput {
    let title: String
    let amountMinor: Int
    let splitType: SplitType
    let participants: [Int]
    let customSharesByUserId: [Int: String]
    let selectedCustomSharesMinorByUserId: [Int: Int]
    let bundleId: Int?
    let currencyCode: String
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?
}

struct ExpenseParticipantOverrideMatch {
    let expenseId: Int
    let participantIds: [Int]
}

enum ExpenseCreationSupport {
    static func validateInput(
        scope: ScopeContext,
        title: String,
        amount: String,
        splitType: SplitType,
        participants: [Int],
        customSharesByUserId: [Int: String],
        bundleId: Int?,
        currencyCode: String,
        period: String? = nil,
        dueDate: String? = nil,
        paidByUserId: Int? = nil
    ) -> Result<ExpenseCreateInput, DomainMessageError> {
        let normalizedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedAmountInput = amount.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalizedTitle.isEmpty, !normalizedAmountInput.isEmpty else {
            return .failure(DomainMessageError(message: "title_amount_required".localized))
        }

        let sanitizedAmount = MoneyCodec.minorUnits(fromMajorString: normalizedAmountInput) ?? 0
        guard sanitizedAmount > 0 else {
            return .failure(DomainMessageError(message: "enter_valid_amount".localized))
        }

        let uniqueParticipants = Array(Set(participants)).sorted()
        if case .group = scope, uniqueParticipants.isEmpty {
            return .failure(DomainMessageError(message: "select_participant".localized))
        }

        let cleanedCustomShares = customSharesByUserId.reduce(into: [Int: String]()) { partialResult, entry in
            let cleaned = entry.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            partialResult[entry.key] = cleaned
        }

        var selectedCustomSharesMinorByUserId: [Int: Int] = [:]
        if splitType == .custom {
            guard !customSharesByUserId.isEmpty else {
                return .failure(DomainMessageError(message: "enter_custom_shares".localized))
            }

            for participantId in uniqueParticipants {
                guard let raw = cleanedCustomShares[participantId],
                      let parsed = MoneyCodec.minorUnits(fromMajorString: raw),
                      parsed > 0 else {
                    return .failure(DomainMessageError(message: "custom_share_invalid".localized))
                }
                selectedCustomSharesMinorByUserId[participantId] = parsed
            }

            let customTotal = selectedCustomSharesMinorByUserId.values.reduce(0, +)
            guard customTotal == sanitizedAmount else {
                return .failure(DomainMessageError(message: "error_custom_shares_total".localized))
            }
        }

        return .success(
            ExpenseCreateInput(
                title: normalizedTitle,
                amountMinor: sanitizedAmount,
                splitType: splitType,
                participants: uniqueParticipants,
                customSharesByUserId: cleanedCustomShares,
                selectedCustomSharesMinorByUserId: selectedCustomSharesMinorByUserId,
                bundleId: bundleId,
                currencyCode: MoneyCodec.normalizedCurrencyCode(currencyCode) ?? "UZS",
                period: trimmedOptional(period),
                dueDate: trimmedOptional(dueDate),
                paidByUserId: paidByUserId
            )
        )
    }

    static func buildGroupRequest(from input: ExpenseCreateInput) -> Encodable {
        if input.splitType == .custom {
            let shareParticipants: [ExpenseShareParticipant] = input.participants.compactMap { participantId in
                guard let shareMinor = input.selectedCustomSharesMinorByUserId[participantId] else { return nil }
                return ExpenseShareParticipant(
                    userId: participantId,
                    shareAmount: MoneyCodec.decimalString(fromMinorUnits: shareMinor)
                )
            }
            return CreateExpenseCustomRequest(
                title: input.title,
                note: nil,
                plannedAmount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
                currencyCode: input.currencyCode,
                splitType: input.splitType.rawValue,
                participants: shareParticipants,
                bundleId: input.bundleId,
                period: input.period,
                dueDate: input.dueDate,
                paidByUserId: input.paidByUserId
            )
        }

        return CreateExpenseEqualRequest(
            title: input.title,
            note: nil,
            plannedAmount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
            currencyCode: input.currencyCode,
            splitType: input.splitType.rawValue,
            participants: input.participants,
            bundleId: input.bundleId,
            period: input.period,
            dueDate: input.dueDate,
            paidByUserId: input.paidByUserId
        )
    }

    static func buildPairRequest(
        from input: ExpenseCreateInput,
        pairUsers: [PairUser]
    ) throws -> Encodable {
        if input.splitType == .equal {
            return CreatePairExpenseRequest(
                title: input.title,
                amount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
                note: nil,
                currencyCode: input.currencyCode,
                splitType: input.splitType.rawValue,
                period: input.period,
                dueDate: input.dueDate,
                paidByUserId: input.paidByUserId
            )
        }

        let userIds = Array(Set(pairUsers.map(\.id))).sorted()
        guard userIds.count == 2 else {
            throw pairBuildError("pair_split_both".localized)
        }

        let shares: [Int: Int]
        if input.customSharesByUserId.isEmpty {
            shares = distributeAmount(input.amountMinor, across: userIds)
        } else {
            guard userIds.allSatisfy({ input.customSharesByUserId.keys.contains($0) }) else {
                throw pairBuildError("pair_split_inclusive".localized)
            }

            var parsed: [Int: Int] = [:]
            var totalCustom = 0
            for (userId, raw) in input.customSharesByUserId {
                guard let value = MoneyCodec.minorUnits(fromMajorString: raw), value > 0 else {
                    throw pairBuildError("custom_share_invalid".localized)
                }
                parsed[userId] = value
                totalCustom += value
            }

            guard totalCustom == input.amountMinor else {
                throw pairBuildError("custom_share_sum_mismatch".localized)
            }
            shares = parsed
        }

        let shareParticipants = userIds.map {
            ExpenseShareParticipant(
                userId: $0,
                shareAmount: MoneyCodec.decimalString(fromMinorUnits: shares[$0] ?? 0)
            )
        }

        return CreatePairExpenseCustomRequest(
            title: input.title,
            amount: MoneyCodec.decimalString(fromMinorUnits: input.amountMinor),
            note: nil,
            currencyCode: input.currencyCode,
            splitType: input.splitType.rawValue,
            participants: shareParticipants,
            period: input.period,
            dueDate: input.dueDate,
            paidByUserId: input.paidByUserId
        )
    }

    static func resolveParticipantOverride(
        expenses: [Expense],
        requestedParticipants: [Int],
        title: String,
        plannedAmount: Int,
        splitType: SplitType,
        currencyCode: String,
        iso8601Formatter: ISO8601DateFormatter
    ) -> ExpenseParticipantOverrideMatch? {
        let normalizedRequested = Array(Set(requestedParticipants)).sorted()
        guard !normalizedRequested.isEmpty else { return nil }

        let normalizedTitle = title
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let normalizedCurrency = MoneyCodec.normalizedCurrencyCode(currencyCode)

        let candidate = expenses
            .filter { expense in
                guard expense.splitType == splitType else { return false }
                guard expense.plannedAmount == plannedAmount else { return false }
                guard expense.title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedTitle else {
                    return false
                }
                if let normalizedCurrency {
                    return MoneyCodec.normalizedCurrencyCode(expense.currencyCode) == normalizedCurrency
                }
                return true
            }
            .sorted { lhs, rhs in
                let lhsDate = isoDate(from: lhs.createdAt, formatter: iso8601Formatter)
                let rhsDate = isoDate(from: rhs.createdAt, formatter: iso8601Formatter)
                if let lhsDate, let rhsDate, lhsDate != rhsDate {
                    return lhsDate > rhsDate
                }
                return lhs.id > rhs.id
            }
            .first

        guard let candidate else { return nil }

        let decodedIds = Set(candidate.participants?.map(\.userId) ?? [])
        let requestedSet = Set(normalizedRequested)
        guard !decodedIds.isSuperset(of: requestedSet) else { return nil }

        return ExpenseParticipantOverrideMatch(
            expenseId: candidate.id,
            participantIds: normalizedRequested
        )
    }

    static func prunedParticipantOverrides(
        overrides: [Int: [Int]],
        expenses: [Expense]
    ) -> [Int: [Int]] {
        guard !overrides.isEmpty else { return overrides }

        let decodedParticipantsByExpenseId = Dictionary(uniqueKeysWithValues: expenses.map { expense in
            (expense.id, Set(expense.participants?.map(\.userId) ?? []))
        })

        return overrides.filter { expenseId, overrideIds in
            guard let decodedIds = decodedParticipantsByExpenseId[expenseId] else { return false }
            return decodedIds.isEmpty || !decodedIds.isSuperset(of: Set(overrideIds))
        }
    }

    private static func distributeAmount(_ amount: Int, across participants: [Int]) -> [Int: Int] {
        guard !participants.isEmpty else { return [:] }
        let base = amount / participants.count
        let remainder = amount % participants.count
        var result: [Int: Int] = [:]
        for (index, userId) in participants.enumerated() {
            result[userId] = base + (index < remainder ? 1 : 0)
        }
        return result
    }

    private static func isoDate(from value: String?, formatter: ISO8601DateFormatter) -> Date? {
        guard let value, !value.isEmpty else { return nil }
        return formatter.date(from: value)
    }

    private static func pairBuildError(_ description: String) -> NSError {
        NSError(
            domain: "ExpensesViewModel",
            code: 400,
            userInfo: [NSLocalizedDescriptionKey: description]
        )
    }

    private static func trimmedOptional(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}

struct ExpensePayloadResponse: Decodable {
    let data: Expense

    private enum CodingKeys: String, CodingKey {
        case data
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.container(keyedBy: CodingKeys.self),
           container.contains(.data) {
            data = try container.decode(Expense.self, forKey: .data)
        } else {
            data = try Expense(from: decoder)
        }
    }
}

private struct CreateExpenseEqualRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let currencyCode: String
    let splitType: Int
    let participants: [Int]
    let bundleId: Int?
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, period, participants
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case bundleId = "bundle_id"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}

private struct ExpenseShareParticipant: Encodable {
    let userId: Int
    let shareAmount: String

    enum CodingKeys: String, CodingKey {
        case userId = "user_id"
        case shareAmount = "share_amount"
    }
}

private struct CreateExpenseCustomRequest: Encodable {
    let title: String
    let note: String?
    let plannedAmount: String
    let currencyCode: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]
    let bundleId: Int?
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, note, period, participants
        case plannedAmount = "planned_amount"
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case bundleId = "bundle_id"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}

private struct CreatePairExpenseRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let splitType: Int
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, amount, note, period
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}

private struct CreatePairExpenseCustomRequest: Encodable {
    let title: String
    let amount: String
    let note: String?
    let currencyCode: String
    let splitType: Int
    let participants: [ExpenseShareParticipant]
    let period: String?
    let dueDate: String?
    let paidByUserId: Int?

    enum CodingKeys: String, CodingKey {
        case title, amount, note, period, participants
        case currencyCode = "currency_code"
        case splitType = "split_type"
        case dueDate = "due_date"
        case paidByUserId = "paid_by_user_id"
    }
}
