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

    init(
        quickPay: QuickPaySeed? = nil,
        isExporting: Bool = false,
        exportFileURL: URL? = nil
    ) {
        self.quickPay = quickPay
        self.isExporting = isExporting
        self.exportFileURL = exportFileURL
    }
}

enum ActivityFilter: String, CaseIterable, Identifiable {
    case all
    case open
    case settled

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all:
            return "total".localized
        case .open:
            return "open".localized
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

    static func make(from obligations: [Obligation]) -> ActivitySummaryCounts {
        var counts = ActivitySummaryCounts()

        for obligation in obligations {
            counts.total += 1
            if obligation.status == .open {
                counts.open += 1
            }
        }

        counts.settled = max(counts.total - counts.open, 0)
        return counts
    }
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
        let subtitle = [obligation.sourceType.title, obligation.status.title]
            .filter { !$0.isEmpty }
            .joined(separator: " - ")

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

        return parts.isEmpty ? nil : parts.joined(separator: " - ")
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

        let targetSourceType = item.quickPayResolvedSourceType ?? obligation.sourceType
        guard isPayableSourceType(targetSourceType) else { return nil }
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

    private static func isPayableSourceType(_ sourceType: ObligationSourceType) -> Bool {
        sourceType == .expense || sourceType == .debt || sourceType == .consolidation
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
