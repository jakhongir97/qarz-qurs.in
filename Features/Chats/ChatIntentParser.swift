import Foundation

enum ChatIntentType: String, CaseIterable {
    case debt = "Debt"
    case expense = "Expense"
}

struct ChatIntent: Identifiable {
    let id = UUID()
    var type: ChatIntentType
    var amount: Int
    var currency: String
    var title: String
    var rawText: String
    var counterpartyName: String?
    var counterpartyId: Int?
    var participantIds: Set<Int>
    var isBorrowerCurrentUser: Bool
    var debtMode: DebtMode
    var debtSplitType: SplitType
    var debtCustomAmounts: [Int: Int]

    static var empty: ChatIntent {
        ChatIntent(
            type: .debt,
            amount: 0,
            currency: "UZS",
            title: "",
            rawText: "",
            counterpartyName: nil,
            counterpartyId: nil,
            participantIds: [],
            isBorrowerCurrentUser: true,
            debtMode: .repayExact,
            debtSplitType: .equal,
            debtCustomAmounts: [:]
        )
    }
}

enum ChatIntentError: LocalizedError {
    case empty
    case missingAmount
    case unknownType

    var errorDescription: String? {
        switch self {
        case .empty:
            return "Type a message first."
        case .missingAmount:
            return "I couldn’t find an amount. Try: “one million sum” or “1 000 000 sum”."
        case .unknownType:
            return "I couldn’t tell if this is a debt or expense. Try adding “borrow”, “loan”, or “expense”."
        }
    }
}

struct ChatIntentParser {
    static func parse(
        _ text: String,
        defaultCounterpartyName: String?,
        members: [GroupMember]?,
        currentUserName: String?
    ) -> Result<ChatIntent, ChatIntentError> {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return .failure(.empty) }

        let lower = trimmed.lowercased()
        let normalized = normalize(trimmed)

        guard let type = detectType(in: normalized) else {
            return .failure(.unknownType)
        }

        guard let amount = extractAmount(from: normalized) else {
            return .failure(.missingAmount)
        }

        let currency = detectCurrency(in: lower)
        let isBorrowerCurrentUser = detectBorrowerDirection(in: normalized)
        let debtMode = detectDebtMode(in: normalized)

        let counterparty = detectCounterparty(in: normalized, members: members, currentUserName: currentUserName)
        let counterpartyName = counterparty?.name ?? defaultCounterpartyName
        let counterpartyId = counterparty?.id
        let participantIds = defaultParticipants(from: members)

        let title = makeTitle(
            type: type,
            counterpartyName: counterpartyName,
            isBorrowerCurrentUser: isBorrowerCurrentUser,
            fallbackName: currentUserName
        )

        let intent = ChatIntent(
            type: type,
            amount: amount,
            currency: currency,
            title: title,
            rawText: trimmed,
            counterpartyName: counterpartyName,
            counterpartyId: counterpartyId,
            participantIds: participantIds,
            isBorrowerCurrentUser: isBorrowerCurrentUser,
            debtMode: debtMode,
            debtSplitType: .equal,
            debtCustomAmounts: [:]
        )

        return .success(intent)
    }

    private static func normalize(_ text: String) -> String {
        let lowered = text.lowercased()
        let dequoted = lowered.replacingOccurrences(
            of: "[’']",
            with: "",
            options: .regularExpression
        )
        let cleaned = dequoted.replacingOccurrences(
            of: "[^\\p{L}\\p{N}\\s]",
            with: " ",
            options: .regularExpression
        )
        let collapsed = cleaned.replacingOccurrences(
            of: "\\s+",
            with: " ",
            options: .regularExpression
        )
        return collapsed.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func defaultParticipants(from members: [GroupMember]?) -> Set<Int> {
        guard let members, !members.isEmpty else { return [] }
        return Set(members.map { $0.userId })
    }

    private static func detectType(in text: String) -> ChatIntentType? {
        let debtKeywords = [
            "give me", "lend me", "loan me", "borrow", "borrowed", "loan", "take loan", "owe", "owed", "iou",
            "qarz", "qarz ber", "qarz ol", "qarzga", "olib ber", "berib tur", "debt"
        ]
        let expenseKeywords = [
            "expense", "spent", "paid", "pay for", "payment", "bill", "invoice",
            "bought", "buy", "purchase", "split", "shared", "share", "owe for"
        ]

        let debtScore = debtKeywords.filter { text.contains($0) }.count
        let expenseScore = expenseKeywords.filter { text.contains($0) }.count

        if debtScore == 0 && expenseScore == 0 { return nil }
        if debtScore == expenseScore {
            return debtScore > 0 ? .debt : nil
        }
        return debtScore > expenseScore ? .debt : .expense
    }

    private static func detectBorrowerDirection(in text: String) -> Bool {
        let borrowerKeywords = [
            "give me", "lend me", "loan me", "borrow", "borrowed", "take loan", "need loan", "owe you",
            "qarz", "qarz ber", "qarz ol", "qarzga", "olib ber", "berib tur"
        ]
        let lenderKeywords = [
            "i lent", "i gave", "i loaned", "lend you", "gave you", "loaned you",
            "you owe", "pay me back", "lent to", "loan to"
        ]

        if borrowerKeywords.contains(where: { text.contains($0) }) { return true }
        if lenderKeywords.contains(where: { text.contains($0) }) { return false }
        return true
    }

    private static func detectCurrency(in text: String) -> String {
        if text.contains("usd") || text.contains("dollar") || text.contains("$") {
            return "USD"
        }
        if text.contains("sum") || text.contains("som") || text.contains("soum") || text.contains("uzs") || text.contains("so'm") {
            return "UZS"
        }
        return "UZS"
    }

    private static func detectDebtMode(in text: String) -> DebtMode {
        let collectOnlyKeywords = [
            "collect only", "collection only", "fundraise", "fund raising", "pool money", "chipping in"
        ]

        if collectOnlyKeywords.contains(where: { text.contains($0) }) {
            return .collectOnly
        }

        return .repayExact
    }

    private static func extractAmount(from text: String) -> Int? {
        if let scaled = extractScaledAmount(from: text) {
            return scaled
        }

        if let wordAmount = extractWordAmount(from: text) {
            return wordAmount
        }

        let pattern = "\\b\\d{1,3}(?:[\\s,]\\d{3})+\\b|\\b\\d+\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, options: [], range: range)
        guard let match = matches.last,
              let matchRange = Range(match.range, in: text) else {
            return nil
        }

        let raw = String(text[matchRange])
        let cleaned = raw.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: "")
        guard let value = Int(cleaned) else { return nil }

        if text.contains("million") || text.contains("mln") {
            if value < 1000 { return value * 1_000_000 }
        }
        if text.contains("thousand") || text.contains("k ") || text.hasSuffix("k") || text.contains("ming") {
            if value < 1000 { return value * 1_000 }
        }

        return value
    }

    private static func extractScaledAmount(from text: String) -> Int? {
        let pattern = "\\b(\\d{1,3}(?:[\\s,]\\d{3})+|\\d+)(?:\\s?)(million|mln|m|thousand|k|ming)\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              let valueRange = Range(match.range(at: 1), in: text),
              let unitRange = Range(match.range(at: 2), in: text) else {
            return nil
        }

        let raw = String(text[valueRange])
        let cleaned = raw.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: "")
        guard let base = Int(cleaned) else { return nil }
        let unit = String(text[unitRange])

        switch unit {
        case "million", "mln", "m":
            return base * 1_000_000
        case "thousand", "k", "ming":
            return base * 1_000
        default:
            return nil
        }
    }

    private static func extractWordAmount(from text: String) -> Int? {
        let wordValues: [String: Int] = [
            "one": 1, "two": 2, "three": 3, "four": 4, "five": 5,
            "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10,
            "bir": 1, "ikki": 2, "uch": 3, "tort": 4, "to'rt": 4,
            "besh": 5, "olti": 6, "yetti": 7, "sakkiz": 8, "toqiz": 9, "to'qqiz": 9,
            "toqqiz": 9, "on": 10, "o'n": 10
        ]

        let pattern = "\\b(one|two|three|four|five|six|seven|eight|nine|ten|bir|ikki|uch|tort|to'rt|besh|olti|yetti|sakkiz|toqiz|to'qqiz|toqqiz|on|o'n)\\s+(million|thousand|ming|mln)\\b"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)

        if let match = regex.firstMatch(in: text, options: [], range: range) {
            if let wordRange = Range(match.range(at: 1), in: text),
               let unitRange = Range(match.range(at: 2), in: text) {
                let word = String(text[wordRange])
                let unit = String(text[unitRange])
                if let base = wordValues[word] {
                    if unit == "million" || unit == "mln" { return base * 1_000_000 }
                    if unit == "thousand" || unit == "ming" { return base * 1_000 }
                }
            }
        }

        return nil
    }

    private static func detectCounterparty(
        in text: String,
        members: [GroupMember]?,
        currentUserName: String?
    ) -> (id: Int, name: String)? {
        guard let members, !members.isEmpty else { return nil }
        let currentName = currentUserName.map { normalize($0) }
        for member in members {
            guard let fullName = member.fullName, !fullName.isEmpty else { continue }
            let normalizedName = normalize(fullName)
            if let currentName, normalizedName == currentName {
                continue
            }
            if text.contains(normalizedName) {
                return (member.userId, fullName)
            }
            let tokens = normalizedName.split(separator: " ").map(String.init)
            for token in tokens where token.count >= 3 {
                if text.contains(token) {
                    return (member.userId, fullName)
                }
            }
        }
        return nil
    }

    private static func makeTitle(
        type: ChatIntentType,
        counterpartyName: String?,
        isBorrowerCurrentUser: Bool,
        fallbackName: String?
    ) -> String {
        let name = counterpartyName ?? fallbackName ?? "chat_intent_contact_fallback".localized
        switch type {
        case .debt:
            return isBorrowerCurrentUser ? String(format: "chat_intent_loan_from".localized, name) : String(format: "chat_intent_loan_to".localized, name)
        case .expense:
            return String(format: "chat_intent_expense_with".localized, name)
        }
    }
}
