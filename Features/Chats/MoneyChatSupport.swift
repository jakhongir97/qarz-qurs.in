import SwiftUI
import UIKit

enum MoneyChatFormatSupport {
    static func cleanedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    static func initials(from name: String) -> String {
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    static func pairDisplayName(_ pair: Pair, currentUserId: Int?) -> String {
        if let name = cleanedName(pair.other?.fullName) {
            return name
        }

        if let users = pair.users {
            if let currentUserId,
               let otherName = users
                .first(where: { $0.id != currentUserId })?
                .fullName
                .flatMap(cleanedName) {
                return otherName
            }

            if let firstNamed = users
                .compactMap({ cleanedName($0.fullName) })
                .first {
                return firstNamed
            }
        }

        if let currentUserId {
            if let otherId = [pair.userMinId, pair.userMaxId]
                .compactMap({ $0 })
                .first(where: { $0 != currentUserId }) {
                return String(format: "user_id_format".localized, otherId)
            }
        }

        if let knownId = pair.userMinId ?? pair.userMaxId {
            return String(format: "user_id_format".localized, knownId)
        }

        return "user_default_name".localized
    }

    static func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        var seen = Set<Int>()
        return tags.filter { tag in
            seen.insert(tag.id).inserted
        }
    }

    static func parseDate(_ isoString: String?) -> Date? {
        guard let isoString else { return nil }
        let formatter = ISO8601DateFormatter()
        return formatter.date(from: isoString)
    }

    static func timeLabel(
        _ isoString: String?,
        todayLocalizationKey: String,
        yesterdayLocalizationKey: String
    ) -> String? {
        guard let date = parseDate(isoString) else { return nil }
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return todayLocalizationKey.localized }
        if calendar.isDateInYesterday(date) { return yesterdayLocalizationKey.localized }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    static func sortedByCreatedAtAscending<Item>(
        _ items: [Item],
        createdAt: (Item) -> String?
    ) -> [Item] {
        items.sorted { lhs, rhs in
            let leftDate = parseDate(createdAt(lhs)) ?? .distantPast
            let rightDate = parseDate(createdAt(rhs)) ?? .distantPast
            return leftDate < rightDate
        }
    }
}

enum MoneyChatBalanceSupport {
    static func netByCurrency(
        takesByCurrency: [String: Int],
        owesByCurrency: [String: Int]
    ) -> [String: Int] {
        var net: [String: Int] = [:]
        for (code, amount) in takesByCurrency where amount != 0 {
            net[code, default: 0] += amount
        }
        for (code, amount) in owesByCurrency where amount != 0 {
            net[code, default: 0] -= amount
        }
        return net.filter { $0.value != 0 }
    }

    static func displayNetMinor(
        netAmount: Int,
        netByCurrency: [String: Int]
    ) -> Int {
        if netByCurrency.count == 1, let single = netByCurrency.values.first {
            return single
        }
        return netAmount
    }

    static func uniqueCurrencyCode(from codes: [String?]) -> String? {
        let normalized = Set(codes.compactMap { MoneyCodec.normalizedCurrencyCode($0) })
        return normalized.count == 1 ? normalized.first : nil
    }

    static func byCurrencySummaryText(netByCurrency: [String: Int]) -> String? {
        guard !netByCurrency.isEmpty else { return nil }
        return netByCurrency
            .sorted { lhs, rhs in
                CurrencyDisplaySupport.codeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                let sign = amount > 0 ? "+" : "-"
                let text = MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
                return "\(sign)\(text)"
            }
            .joined(separator: " • ")
    }
}

enum MoneyChatContextSupport {
    static func tone(for netAmount: Int) -> MoneyChatContextTone {
        if netAmount > 0 { return .positive }
        if netAmount < 0 { return .caution }
        return .neutral
    }

    static func iconName(for netAmount: Int) -> String {
        if netAmount > 0 { return "arrow.down.right.circle.fill" }
        if netAmount < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }
}

enum MoneyChatContextMetricsSupport {
    static func netAmount(takes: Int, owes: Int) -> Int {
        max(takes, 0) - max(owes, 0)
    }

    static func summaryCurrencyCode(
        takesByCurrency: [String: Int],
        owesByCurrency: [String: Int],
        fallbackCurrencyCode: String?
    ) -> String? {
        let allCodes = Array(owesByCurrency.keys) + Array(takesByCurrency.keys)
        if let byCurrencyCode = MoneyChatBalanceSupport.uniqueCurrencyCode(from: allCodes.map(Optional.some)) {
            return byCurrencyCode
        }

        guard allCodes.isEmpty else { return nil }
        return MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
    }

    static func openItemCount(openExpenses: Int, openDebts: Int, openBundles: Int = 0) -> Int {
        openExpenses + openDebts + openBundles
    }
}

struct MoneyChatDetailTextConfig {
    let positiveFormatKey: String
    let negativeFormatKey: String
    let settledKey: String
}

enum MoneyChatDetailSupport {
    static func detailLine(
        for net: Int,
        currencyCode: String?,
        textConfig: MoneyChatDetailTextConfig
    ) -> MoneyChatDetail {
        if net > 0 {
            return MoneyChatDetail(
                text: String(
                    format: textConfig.positiveFormatKey.localized,
                    MoneyCodec.currencyString(fromMinorUnits: net, code: currencyCode ?? "UZS")
                ),
                tone: .positive
            )
        }
        if net < 0 {
            return MoneyChatDetail(
                text: String(
                    format: textConfig.negativeFormatKey.localized,
                    MoneyCodec.currencyString(fromMinorUnits: -net, code: currencyCode ?? "UZS")
                ),
                tone: .negative
            )
        }
        return MoneyChatDetail(text: textConfig.settledKey.localized, tone: .neutral)
    }

    static func draftAwareDetailLine(
        isDraft: Bool,
        draftTextKey: String,
        netAmount: Int?,
        currencyCode: String?,
        textConfig: MoneyChatDetailTextConfig
    ) -> MoneyChatDetail? {
        if isDraft {
            return MoneyChatDetail(text: draftTextKey.localized, tone: .neutral)
        }
        guard let netAmount else { return nil }
        return detailLine(for: netAmount, currencyCode: currencyCode, textConfig: textConfig)
    }
}

enum MoneyChatParticipantSupport {
    static func participantTag(
        userId: Int,
        preferredName: String?,
        currentUserId: Int?,
        fallbackName: (Int) -> String
    ) -> MoneyChatParticipantTag {
        let resolvedName = MoneyChatFormatSupport.cleanedName(preferredName) ?? fallbackName(userId)
        return MoneyChatParticipantTag(
            id: userId,
            name: resolvedName,
            isCurrentUser: currentUserId == userId
        )
    }

    static func participantTags(
        fromUserIds ids: [Int],
        currentUserId: Int?,
        fallbackName: (Int) -> String
    ) -> [MoneyChatParticipantTag] {
        deduplicatedParticipantTags(
            ids.map {
                participantTag(
                    userId: $0,
                    preferredName: nil,
                    currentUserId: currentUserId,
                    fallbackName: fallbackName
                )
            }
        )
    }

    static func deduplicatedParticipantTags(_ tags: [MoneyChatParticipantTag]) -> [MoneyChatParticipantTag] {
        MoneyChatFormatSupport.deduplicatedParticipantTags(tags)
    }

    static func creatorFilteredTags(_ tags: [MoneyChatParticipantTag], creatorId: Int) -> [MoneyChatParticipantTag] {
        let unique = deduplicatedParticipantTags(tags)
        let withoutCreator = unique.filter { $0.id != creatorId }
        return withoutCreator.isEmpty ? unique : withoutCreator
    }

    static func uniqueUserIds(_ ids: [Int]) -> [Int] {
        var seen = Set<Int>()
        return ids.filter { seen.insert($0).inserted }
    }
}

enum MoneyChatIntentSupport {
    static func parseDraftIntent(
        draftMessage: String,
        defaultCounterpartyName: String?,
        members: [GroupMember]?,
        currentUserName: String?
    ) -> Result<ChatIntent, ChatIntentError>? {
        let trimmed = draftMessage.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return ChatIntentParser.parse(
            trimmed,
            defaultCounterpartyName: defaultCounterpartyName,
            members: members,
            currentUserName: currentUserName
        )
    }

    @discardableResult
    static func applySubmissionOutcome(
        _ outcome: ChatIntentSubmitOutcome,
        draftMessage: inout String,
        pendingIntent: inout ChatIntent?,
        showIntentSheet: inout Bool,
        intentError: inout String?
    ) -> Bool {
        switch outcome {
        case .success:
            draftMessage = ""
            pendingIntent = nil
            showIntentSheet = false
            return true
        case .failure(let message):
            intentError = message
            return false
        }
    }
}

struct MoneyChatTargetedPayDefaults {
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

struct MoneyChatTargetedPayRequest: Identifiable {
    let id = UUID()
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
}

enum MoneyChatPaymentSupport {
    static func parseAmount(_ amount: String?) -> Int? {
        guard let amount else { return nil }
        return MoneyCodec.minorUnits(fromMajorString: amount)
    }

    static func expenseDisplayAmount(_ expense: Expense) -> Int {
        if expense.totalPaid > 0 { return expense.totalPaid }
        if expense.plannedAmount > 0 { return expense.plannedAmount }
        return 0
    }

    static func debtDisplayAmount(_ debt: Debt, fallbackAmount: Int?) -> Int {
        if let value = parseAmount(debt.finalizedAmount) { return value }
        if let value = parseAmount(debt.targetAmount) { return value }
        if let perMember = parseAmount(debt.perMemberAmount),
           let count = debt.participants?.count,
           count > 0 {
            return perMember * count
        }
        if let perMember = parseAmount(debt.perMemberAmount) { return perMember }
        if let fallbackAmount { return fallbackAmount }
        return 0
    }

    static func netAmount(from obligations: [ObligationSnapshot], userId: Int) -> Int? {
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

    static func participantUserIds(from obligations: [ObligationSnapshot]?) -> [Int] {
        guard let obligations, !obligations.isEmpty else { return [] }
        return obligations.flatMap { obligation -> [Int] in
            var ids: [Int] = []
            if let debtorId = obligation.debtorId ?? obligation.fromUserId {
                ids.append(debtorId)
            }
            if let creditorId = obligation.creditorId ?? obligation.toUserId {
                ids.append(creditorId)
            }
            return ids
        }
    }

    static func currencyCode(from obligations: [ObligationSnapshot]?) -> String? {
        guard let obligations else { return nil }
        let codes = Set(obligations.compactMap { MoneyCodec.normalizedCurrencyCode($0.currencyCode) })
        return codes.count == 1 ? codes.first : nil
    }

    static func expenseCurrencyCode(_ expense: Expense) -> String? {
        expense.currencyCode ?? currencyCode(from: expense.obligations)
    }

    static func debtCurrencyCode(_ debt: Debt) -> String? {
        debt.currencyCode ?? currencyCode(from: debt.obligations)
    }

    static func debtNetAmountWithoutObligations(
        debt: Debt,
        userId: Int,
        totalAmount: Int,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        guard totalAmount > 0 else { return nil }
        if debt.borrowerId == userId { return totalAmount }
        if let participants = debt.participants {
            if let match = participants.first(where: { $0.userId == userId }),
               let planned = parseAmount(match.plannedAmount) {
                return -planned
            }
            return allowNonParticipantFallback ? -totalAmount : nil
        }
        return -totalAmount
    }

    static func expenseNetAmount(
        expense: Expense,
        userId: Int,
        displayAmount: Int,
        shareAmount: Int?
    ) -> Int? {
        if let obligations = expense.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        guard displayAmount > 0, let shareAmount else { return nil }
        return expense.creatorId == userId ? displayAmount - shareAmount : -shareAmount
    }

    static func debtNetAmount(
        debt: Debt,
        userId: Int,
        totalAmount: Int,
        allowNonParticipantFallback: Bool
    ) -> Int? {
        if let obligations = debt.obligations, !obligations.isEmpty {
            return netAmount(from: obligations, userId: userId)
        }
        return debtNetAmountWithoutObligations(
            debt: debt,
            userId: userId,
            totalAmount: totalAmount,
            allowNonParticipantFallback: allowNonParticipantFallback
        )
    }

    static func targetedPayDefaults(
        sourceType: ObligationSourceType,
        sourceId: Int,
        defaultAmount: Int?,
        currencyCode: String?
    ) -> MoneyChatTargetedPayDefaults {
        MoneyChatTargetedPayDefaults(
            target: PayTarget(sourceType: sourceType, sourceId: sourceId),
            defaultAmount: defaultAmount,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    static func targetedPayRequest(
        sourceType: ObligationSourceType,
        sourceId: Int,
        defaultAmount: Int?,
        currencyCode: String?
    ) -> MoneyChatTargetedPayRequest {
        let defaults = targetedPayDefaults(
            sourceType: sourceType,
            sourceId: sourceId,
            defaultAmount: defaultAmount,
            currencyCode: currencyCode
        )
        return MoneyChatTargetedPayRequest(
            target: defaults.target,
            defaultAmount: defaults.defaultAmount,
            defaultPayCurrencyCode: defaults.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: defaults.defaultSourceCurrencyCode
        )
    }

    static func targetRemainingAmount(
        options: [PayTargetOption],
        sourceType: ObligationSourceType,
        sourceId: Int
    ) -> Int? {
        guard let option = options.first(where: { option in
            option.sourceType == sourceType && option.sourceId == sourceId
        }) else {
            return nil
        }
        let remaining = max(option.remainingAmount, 0)
        return remaining > 0 ? remaining : nil
    }

    static func payableAmountForExpense(
        expense: Expense,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        netAmount: (Expense, Int) -> Int?
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .expense, sourceId: expense.id) {
            return remaining
        }
        guard let currentUserId,
              let net = netAmount(expense, currentUserId),
              net < 0 else { return nil }
        return -net
    }

    static func payableAmountForDebt(
        debt: Debt,
        currentUserId: Int?,
        targetOptions: [PayTargetOption],
        debtDisplayAmount: () -> Int,
        netAmount: (Debt, Int) -> Int?
    ) -> Int? {
        if let remaining = targetRemainingAmount(options: targetOptions, sourceType: .debt, sourceId: debt.id) {
            return remaining
        }
        guard let currentUserId,
              let net = netAmount(debt, currentUserId) else { return nil }
        if net < 0 { return -net }
        if debt.mode == .repayExact, debt.borrowerId == currentUserId {
            let fallback = debtDisplayAmount()
            return fallback > 0 ? fallback : nil
        }
        return nil
    }
}

enum MoneyChatPresentationSupport {
    static func refreshContentAndPayTargets(
        fetchContent: () async -> Void,
        fetchTargetOptions: () async -> Void
    ) async {
        async let content: Void = fetchContent()
        async let targets: Void = fetchTargetOptions()
        _ = await (content, targets)
    }

    static func presentPendingTargetedPayIfNeeded<Request>(
        pendingRequest: inout Request?,
        activeRequest: inout Request?,
        blockers: [Bool]
    ) {
        guard let pending = pendingRequest else { return }
        guard activeRequest == nil else { return }
        guard !blockers.contains(true) else { return }

        pendingRequest = nil
        activeRequest = pending
    }

    static func keyboardAnimationDuration(from notification: Notification) -> Double {
        let value = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber
        return value?.doubleValue ?? 0.25
    }

    static func isKeyboardVisibleFromFrame(_ notification: Notification) -> Bool {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return false
        }
        return keyboardFrame.minY < UIScreen.main.bounds.height
    }

    static func keyboardAnimation(from notification: Notification) -> Animation {
        let duration = keyboardAnimationDuration(from: notification)
        guard let rawValue = (notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.intValue,
              let curve = UIView.AnimationCurve(rawValue: rawValue) else {
            return .easeOut(duration: duration)
        }

        switch curve {
        case .easeInOut:
            return .easeInOut(duration: duration)
        case .easeIn:
            return .easeIn(duration: duration)
        case .easeOut:
            return .easeOut(duration: duration)
        case .linear:
            return .linear(duration: duration)
        @unknown default:
            return .easeOut(duration: duration)
        }
    }

    static func scrollToBottom(
        anchorId: String,
        using scrollProxy: ScrollViewProxy,
        animated: Bool
    ) {
        scrollToBottom(
            anchorId: anchorId,
            using: scrollProxy,
            animation: animated ? .easeOut(duration: 0.2) : nil
        )
    }

    static func scrollToBottom(
        anchorId: String,
        using scrollProxy: ScrollViewProxy,
        animation: Animation?
    ) {
        let performScroll = {
            scrollProxy.scrollTo(anchorId, anchor: .bottom)
        }

        if let animation {
            withAnimation(animation) {
                performScroll()
            }
        } else {
            performScroll()
        }
    }
}
