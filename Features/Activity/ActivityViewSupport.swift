import Foundation

struct ActivityViewDebugSeed {
    struct QuickPaySeed {
        let scope: ScopeContext
        let target: PayTarget
        let defaultAmount: Int?
        let defaultPayCurrencyCode: String?
        let defaultSourceCurrencyCode: String?
        let autoFocusAmountField: Bool

        init(
            scope: ScopeContext,
            target: PayTarget,
            defaultAmount: Int? = nil,
            defaultPayCurrencyCode: String? = nil,
            defaultSourceCurrencyCode: String? = nil,
            autoFocusAmountField: Bool = false
        ) {
            self.scope = scope
            self.target = target
            self.defaultAmount = defaultAmount
            self.defaultPayCurrencyCode = defaultPayCurrencyCode
            self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
            self.autoFocusAmountField = autoFocusAmountField
        }
    }

    let quickPay: QuickPaySeed?
    let isExporting: Bool
    let exportFileURL: URL?
    let currentUserId: Int?

    init(
        quickPay: QuickPaySeed? = nil,
        isExporting: Bool = false,
        exportFileURL: URL? = nil,
        currentUserId: Int? = nil
    ) {
        self.quickPay = quickPay
        self.isExporting = isExporting
        self.exportFileURL = exportFileURL
        self.currentUserId = currentUserId
    }
}

enum ActivityFilter: String, CaseIterable, Identifiable {
    case all
    case open
    case settled

    var id: String { rawValue }

    /// "Total" named a sum where the control offers a filter. These are three
    /// equal options — All / Open / Settled — and the numeral above them is the
    /// only thing allowed to make a claim about size.
    var title: String {
        switch self {
        case .all:
            return "total".localized
        case .open:
            // Share the status key so the filter chip and the rows it selects
            // read the same word ("Unpaid"), the way .settled already does.
            return "obligation_status_open".localized
        case .settled:
            return "settled".localized
        }
    }

    func includes(_ obligation: Obligation) -> Bool {
        switch self {
        case .all:
            return true
        case .open:
            return obligation.status == .open
        case .settled:
            return obligation.status == .settled || obligation.status == .closed
        }
    }
}

struct ActivitySummaryCounts {
    var total = 0
    var open = 0
    var settled = 0
    /// Counts are computed over the pages already fetched. Until the last page
    /// is in, they are a floor, not a total — the chips say so rather than
    /// printing a number that grows as the reader scrolls.
    var isComplete = false
    /// Nothing has been fetched yet, so the ledger's size is simply unknown.
    /// A confident "0" here would read as a settled ledger, not as loading.
    var isUnknown = false

    static func make(
        from obligations: [Obligation],
        isComplete: Bool = true,
        isUnknown: Bool = false
    ) -> ActivitySummaryCounts {
        var counts = ActivitySummaryCounts()
        counts.isComplete = isComplete
        counts.isUnknown = isUnknown

        for obligation in obligations {
            counts.total += 1
            if obligation.status == .open {
                counts.open += 1
            }
        }

        counts.settled = max(counts.total - counts.open, 0)
        return counts
    }

    /// The chip numeral: an em-dash while the size is unknown, an "at least"
    /// form while pages remain, the plain count once the ledger is whole.
    func displayText(for filter: ActivityFilter) -> String {
        if isUnknown { return "—" }

        let value: Int
        switch filter {
        case .all:
            value = total
        case .open:
            value = open
        case .settled:
            value = settled
        }

        return isComplete ? "\(value)" : "\(value)+"
    }
}

/// Day-header copy for the timeline. Resolved where it is drawn rather than
/// where the page is fetched: switching the app language mid-session must not
/// leave English "Today" headers standing under Russian chrome. Dates outside
/// the current year carry their year, so a debt from last July cannot be read
/// as this one's.
enum ActivitySectionTitleSupport {
    static func title(for date: Date) -> String {
        if date == .distantPast { return "unknown_date".localized }

        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today".localized }
        if calendar.isDateInYesterday(date) { return "yesterday".localized }
        if !calendar.isDate(date, equalTo: Date(), toGranularity: .year) {
            return AppDateFormat.date(date)
        }
        return AppDateFormat.day(date)
    }
}

/// The moment after a cash handover is acknowledged. Held briefly so the
/// strongest action in the app resolves into something the reader can see —
/// a vanishing row is indistinguishable from a background refresh.
struct ActivitySettledCashConfirmation: Identifiable, Equatable {
    let id: Int
    let amountText: String?
    let counterpartyName: String?
}

struct ActivityItemPresentation {
    let title: String
    let subtitle: String
    let detail: String?
    let progress: String?
}

enum ActivityItemPresentationSupport {
    static func make(
        obligation: Obligation,
        item: MeBalanceItem?
    ) -> ActivityItemPresentation {
        let title = normalizedText(item?.sourceTitle)
            ?? normalizedText(item?.title)
            ?? obligation.sourceType.title
        // A middot separates metadata; a spaced hyphen reads as a minus sign
        // one glyph away from a money amount.
        let subtitle = [obligation.sourceType.title, obligation.status.title]
            .filter { !$0.isEmpty }
            .joined(separator: " · ")

        return ActivityItemPresentation(
            title: title,
            subtitle: subtitle,
            detail: detailText(for: item),
            progress: progressText(for: item, fallbackCurrencyCode: obligation.currencyCode)
        )
    }

    private static func detailText(for item: MeBalanceItem?) -> String? {
        guard let item else { return nil }

        var parts: [String] = []
        if let counterparty = normalizedText(item.counterpartyFullName) {
            switch item.balanceType {
            case .pay:
                parts.append(String(format: "activity_detail_you_owe".localized, counterparty))
            case .receive:
                parts.append(String(format: "activity_detail_owes_you".localized, counterparty))
            case .none:
                parts.append(String(format: "activity_detail_with".localized, counterparty))
            }
        }

        if let scopeTitle = normalizedText(item.scopeTitle),
           scopeTitle != normalizedText(item.counterpartyFullName) {
            parts.append(String(format: "activity_detail_in_scope".localized, scopeTitle))
        }

        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private static func progressText(
        for item: MeBalanceItem?,
        fallbackCurrencyCode: String?
    ) -> String? {
        guard let item,
              let paidAmount = item.paidAmount,
              let totalAmount = item.totalAmount,
              totalAmount > 0,
              paidAmount > 0 || item.status != .open else {
            return nil
        }

        let currencyCode = item.displayCurrencyCode
            ?? MoneyCodec.normalizedCurrencyCode(fallbackCurrencyCode)
            ?? "UZS"
        let paidText = MoneyCodec.currencyString(fromMinorUnits: paidAmount, code: currencyCode)
        let totalText = MoneyCodec.currencyString(fromMinorUnits: totalAmount, code: currencyCode)
        return String(format: "activity_detail_paid_of".localized, paidText, totalText)
    }

    private static func normalizedText(_ value: String?) -> String? {
        let normalized = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return normalized?.isEmpty == false ? normalized : nil
    }
}

struct ActivityQuickPayRequest: Identifiable {
    let id = UUID()
    let scope: ScopeContext
    let target: PayTarget
    let defaultAmount: Int?
    let defaultPayCurrencyCode: String?
    let defaultSourceCurrencyCode: String?
    let payFlowDebugSeed: PayFlowDebugSeed?

    init(
        scope: ScopeContext,
        target: PayTarget,
        defaultAmount: Int?,
        defaultPayCurrencyCode: String?,
        defaultSourceCurrencyCode: String?,
        payFlowDebugSeed: PayFlowDebugSeed? = nil
    ) {
        self.scope = scope
        self.target = target
        self.defaultAmount = defaultAmount
        self.defaultPayCurrencyCode = defaultPayCurrencyCode
        self.defaultSourceCurrencyCode = defaultSourceCurrencyCode
        self.payFlowDebugSeed = payFlowDebugSeed
    }

    init(seed: ActivityViewDebugSeed.QuickPaySeed) {
        self.init(
            scope: seed.scope,
            target: seed.target,
            defaultAmount: seed.defaultAmount,
            defaultPayCurrencyCode: seed.defaultPayCurrencyCode,
            defaultSourceCurrencyCode: seed.defaultSourceCurrencyCode,
            payFlowDebugSeed: PayFlowDebugSeed(autoFocusAmountField: seed.autoFocusAmountField)
        )
    }
}

struct ActivityExportShareItem: Identifiable {
    let id = UUID()
    let fileURL: URL
}

enum ActivityQuickPaySupport {
    static func makeRequest(
        obligation: Obligation,
        item: MeBalanceItem?
    ) -> ActivityQuickPayRequest? {
        guard obligation.status == .open,
              let item,
              isPayDirection(item: item, obligation: obligation),
              let scope = scopeContext(from: item) else {
            return nil
        }

        guard let targetSourceType = item.quickPayResolvedSourceType else { return nil }
        guard let targetSourceId = item.sourceId ?? (obligation.sourceId > 0 ? obligation.sourceId : nil) else {
            return nil
        }

        let target = PayTarget(sourceType: targetSourceType, sourceId: targetSourceId)
        let defaultAmount = max(
            item.remainingAmount
                ?? item.amount
                ?? item.totalAmount
                ?? absoluteMinorUnits(from: obligation),
            0
        )
        let currencyCode = item.displayCurrencyCode
            ?? MoneyCodec.normalizedCurrencyCode(obligation.currencyCode)

        return ActivityQuickPayRequest(
            scope: scope,
            target: target,
            defaultAmount: defaultAmount > 0 ? defaultAmount : nil,
            defaultPayCurrencyCode: currencyCode,
            defaultSourceCurrencyCode: currencyCode
        )
    }

    private static func scopeContext(from item: MeBalanceItem) -> ScopeContext? {
        guard let scopeType = item.scopeType,
              let scopeId = item.scopeId else {
            return nil
        }

        switch scopeType {
        case .group:
            return .group(scopeId)
        case .pair:
            return .pair(scopeId)
        }
    }

    private static func isPayDirection(item: MeBalanceItem, obligation: Obligation) -> Bool {
        if let balanceType = item.balanceType {
            return balanceType == .pay
        }
        return signedMinorUnits(from: obligation) < 0
    }

    private static func signedMinorUnits(from obligation: Obligation) -> Int {
        if let minor = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return minor
        }
        let doubleValue = Double(obligation.amount) ?? 0
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue))
    }

    private static func absoluteMinorUnits(from obligation: Obligation) -> Int {
        abs(signedMinorUnits(from: obligation))
    }
}
