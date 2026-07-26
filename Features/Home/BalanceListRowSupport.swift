import Foundation
// `ObligationOverduePresentation` carries a `Color`; the row presentation stores one.
import SwiftUI

enum BalanceListRowCardState: Equatable {
    case draft
    case open
    case settled
    case closed
}

enum BalanceListRowAccentRole: Equatable {
    case primary
    case success
    case warning
    case muted
}

struct BalanceListRowPersonTag: Identifiable, Equatable {
    let id: String
    let name: String
    let isCurrentUser: Bool

    var initials: String {
        BalanceListRowSupport.initials(from: name)
    }
}

struct BalanceListRowProgress: Equatable {
    let paid: Int
    let total: Int
    let text: String
}

enum BalanceListRowFooter: Equatable {
    case payNow(amountText: String)
    case status(text: String)
}

struct BalanceListRowPresentation: Equatable {
    let primaryTitle: String
    let subtitle: String?
    let amountMinor: Int
    let amountText: String
    let currencyCode: String
    let directionText: String
    /// People-first direction wording for VoiceOver ("You are owed" / "You owe"),
    /// the same pair the Home hero and recent-activity rows announce.
    let directionAccessibilityTitle: String
    let directionIconName: String
    let sourceBadge: String?
    let scopeBadge: String?
    let participantTags: [BalanceListRowPersonTag]
    let paymentProgress: BalanceListRowProgress?
    let statusLabel: String?
    let cardState: BalanceListRowCardState
    let accentRole: BalanceListRowAccentRole
    let createdAtLabel: String?
    /// "Due: 12 Aug 2026", or nil when this item has no agreed date. The raw
    /// `due_date` string is never rendered: "2026-08-12" reads as machine output in
    /// all three languages.
    let dueDateLabel: String?
    /// How late this item is, in the same words and the same pill the debt, expense
    /// and pay-picker screens already use. Nil unless there is real lateness to
    /// report — see `overduePresentation(for:cardState:)`.
    let overdue: ObligationOverduePresentation?
    let canPayNow: Bool
    let footer: BalanceListRowFooter?

    var metaBadges: [String] {
        [sourceBadge, scopeBadge].compactMap { $0 }
    }
}

enum BalanceListRowSupport {
    static func presentation(
        for item: MeBalanceItem,
        type: BalanceType,
        hasPayNowAction: Bool
    ) -> BalanceListRowPresentation {
        let primaryTitle = primaryTitle(for: item)
        let subtitle = subtitle(for: item)
        let amountMinor = max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
        let currencyCode = item.displayCurrencyCode ?? "UZS"
        let amountText = MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode)
        let cardState = cardState(for: item)
        let accentRole = accentRole(for: item, type: type, cardState: cardState)
        let statusLabel = statusLabel(for: item, cardState: cardState)
        let participantTags = participantTags(for: item)
        let paymentProgress = paymentProgress(for: item, currencyCode: currencyCode)
        let canPayNow = canPayNow(
            for: item,
            type: type,
            amountMinor: amountMinor,
            cardState: cardState,
            hasPayNowAction: hasPayNowAction
        )

        return BalanceListRowPresentation(
            primaryTitle: primaryTitle,
            subtitle: subtitle,
            amountMinor: amountMinor,
            amountText: amountText,
            currencyCode: currencyCode,
            directionText: directionText(for: type),
            directionAccessibilityTitle: type == .receive
                ? "home_balance_receivable".localized
                : "home_balance_payable".localized,
            directionIconName: type == .receive ? "arrow.down.left" : "arrow.up.right",
            sourceBadge: item.quickPayResolvedSourceType?.title,
            scopeBadge: scopeBadge(for: item),
            participantTags: participantTags,
            paymentProgress: paymentProgress,
            statusLabel: statusLabel,
            cardState: cardState,
            accentRole: accentRole,
            createdAtLabel: DateParser.shortDateLabel(from: item.createdAt),
            dueDateLabel: dueDateLabel(for: item),
            overdue: overduePresentation(for: item, cardState: cardState),
            canPayNow: canPayNow,
            footer: footer(
                type: type,
                canPayNow: canPayNow,
                amountText: amountText,
                cardState: cardState,
                statusLabel: statusLabel
            )
        )
    }

    /// One initials rule for the whole app: a person pill here must read the same as
    /// that person's avatar on Home, in Groups, and in chat.
    static func initials(from name: String) -> String {
        AppAvatar.initials(from: name)
    }

    private static func primaryTitle(for item: MeBalanceItem) -> String {
        if let explicit = nonEmpty(item.title) {
            return explicit
        }
        if let sourceTitle = nonEmpty(item.sourceTitle) {
            return sourceTitle
        }
        if let sourceType = item.sourceType {
            return sourceType.title
        }
        return "balance_item".localized
    }

    private static func subtitle(for item: MeBalanceItem) -> String? {
        if let counterparty = nonEmpty(item.counterpartyFullName) {
            return counterparty
        }
        if let scopeTitle = nonEmpty(item.scopeTitle) {
            return scopeTitle
        }
        if let scopeType = item.scopeType {
            return scopeType.title
        }
        return nil
    }

    private static func scopeBadge(for item: MeBalanceItem) -> String? {
        guard let scopeType = item.scopeType else { return nil }
        return scopeType.title
    }

    private static func directionText(for type: BalanceType) -> String {
        type == .receive ? "balance_incoming".localized : "balance_outgoing".localized
    }

    private static func cardState(for item: MeBalanceItem) -> BalanceListRowCardState {
        if isDraftLike(item) {
            return .draft
        }

        guard let status = item.status else { return .open }
        switch status {
        case .open:
            return .open
        case .settled:
            return .settled
        case .closed:
            return .closed
        }
    }

    private static func accentRole(
        for item: MeBalanceItem,
        type: BalanceType,
        cardState: BalanceListRowCardState
    ) -> BalanceListRowAccentRole {
        switch cardState {
        case .draft:
            return .warning
        case .open:
            return sourceTypeAccentRole(for: item.quickPayResolvedSourceType, type: type)
        case .settled:
            return .success
        case .closed:
            return .muted
        }
    }

    private static func sourceTypeAccentRole(
        for sourceType: ObligationSourceType?,
        type: BalanceType
    ) -> BalanceListRowAccentRole {
        switch sourceType {
        case .expense:
            return .warning
        case .debt:
            return .primary
        case .expenseBundle:
            return .success
        case .borrowRequest:
            return .primary
        case .consolidation:
            return .primary
        case .none:
            return type == .receive ? .success : .warning
        }
    }

    private static func statusLabel(
        for item: MeBalanceItem,
        cardState: BalanceListRowCardState
    ) -> String? {
        switch cardState {
        case .draft:
            return "expense_draft".localized
        case .open:
            return item.status?.title ?? "obligation_status_open".localized
        case .settled:
            return item.status?.title ?? "settled".localized
        case .closed:
            return item.status?.title ?? "obligation_status_closed".localized
        }
    }

    /// The agreed date, in the reader's locale.
    ///
    /// `/me/balances` selects `due_date` per source type (wepay
    /// ListCurrentUserBalanceItemsAction.php:141-146,203) and the item also restates
    /// it inside its `overdue` block, so `MeBalanceItem.dueDate` is populated on both
    /// paths. Same formatting as the debt detail screen
    /// (`DebtDetailSnapshot.make`), so a date does not read two ways on two screens.
    /// An unparseable string is dropped rather than shown raw.
    private static func dueDateLabel(for item: MeBalanceItem) -> String? {
        guard let date = DateParser.parse(item.dueDate) else { return nil }
        return String(format: "due_date_value".localized, AppDateFormat.date(date))
    }

    /// Lateness worth acting on, or nil.
    ///
    /// This list exists to answer "which of these should I settle first?", and the
    /// `overdue` bucket the backend already ships on every row
    /// (`OverdueBucket::fromDueDate`, ListCurrentUserBalanceItemsAction.php:204) is
    /// the only thing that can answer it. It was decoded and read by nothing.
    ///
    /// Two narrowings, both borrowed from the surfaces that render this bucket
    /// already:
    ///
    /// - Informational buckets are dropped, exactly as `PayFlowOverdueLine` drops
    ///   them. Stamping "Not overdue" on every row buries the one item that is three
    ///   months late under wallpaper; `dueDateLabel`, which the row renders on its
    ///   own line, already says everything an on-time item has to say.
    /// - A settled or closed row says nothing: the status pill already reports that,
    ///   and "Overdue" on a paid item is simply false. Nothing upstream enforces
    ///   this. `OverdueBucket::fromDueDate` only emits the self-suppressing `settled`
    ///   bucket when it is *told* the row is settled (OverdueBucket.php:21-24), and
    ///   this endpoint never passes that flag — it just restricts the feed to OPEN
    ///   obligations (ListCurrentUserBalanceItemsAction.php:83) and computes the
    ///   bucket from the date alone (:204). So the guard is what keeps a row whose
    ///   status moved on ahead of its bucket — a cached page, a locally derived
    ///   item — from wearing a lateness pill it has already paid off.
    private static func overduePresentation(
        for item: MeBalanceItem,
        cardState: BalanceListRowCardState
    ) -> ObligationOverduePresentation? {
        guard cardState == .open || cardState == .draft else { return nil }
        guard let presentation = ObligationOverduePresentation.make(from: item.overdue),
              presentation.severity != .informational else { return nil }
        return presentation
    }

    private static func participantTags(for item: MeBalanceItem) -> [BalanceListRowPersonTag] {
        var tags: [BalanceListRowPersonTag] = []

        if let name = nonEmpty(item.counterpartyFullName) {
            let stableId = item.counterpartyUserId.map(String.init) ?? name.lowercased()
            tags.append(
                BalanceListRowPersonTag(
                    id: "counterparty-\(stableId)",
                    name: name,
                    isCurrentUser: false
                )
            )
        } else if item.counterpartyUserId != nil {
            tags.append(
                BalanceListRowPersonTag(
                    id: "counterparty",
                    name: "member".localized,
                    isCurrentUser: false
                )
            )
        }

        if !tags.isEmpty {
            tags.append(
                BalanceListRowPersonTag(
                    id: "current-user",
                    name: "label_you_lowercase".localized,
                    isCurrentUser: true
                )
            )
        }

        return tags
    }

    private static func paymentProgress(
        for item: MeBalanceItem,
        currencyCode: String
    ) -> BalanceListRowProgress? {
        guard let total = item.totalAmount, total > 0 else { return nil }
        let paid = max(min(item.paidAmount ?? 0, total), 0)
        let paidStr = MoneyCodec.currencyString(fromMinorUnits: paid, code: currencyCode)
        let totalStr = MoneyCodec.currencyString(fromMinorUnits: total, code: currencyCode)
        return BalanceListRowProgress(
            paid: paid,
            total: total,
            text: String(format: "payment_progress_format".localized, paidStr, totalStr)
        )
    }

    private static func canPayNow(
        for item: MeBalanceItem,
        type: BalanceType,
        amountMinor: Int,
        cardState: BalanceListRowCardState,
        hasPayNowAction: Bool
    ) -> Bool {
        type == .pay &&
        hasPayNowAction &&
        amountMinor > 0 &&
        hasRequiredPayTargetData(item) &&
        cardState != .settled &&
        cardState != .closed &&
        cardState != .draft
    }

    private static func footer(
        type: BalanceType,
        canPayNow: Bool,
        amountText: String,
        cardState: BalanceListRowCardState,
        statusLabel: String?
    ) -> BalanceListRowFooter? {
        guard type == .pay else { return nil }
        if canPayNow {
            return .payNow(amountText: amountText)
        }
        if (cardState == .settled || cardState == .closed), let statusLabel {
            return .status(text: statusLabel)
        }
        return nil
    }

    private static func hasRequiredPayTargetData(_ item: MeBalanceItem) -> Bool {
        item.scopeType != nil &&
        item.scopeId != nil &&
        item.quickPayResolvedSourceType != nil &&
        item.sourceId != nil
    }

    private static func isDraftLike(_ item: MeBalanceItem) -> Bool {
        containsDraftKeyword(in: item.title) ||
        containsDraftKeyword(in: item.sourceTitle) ||
        containsDraftKeyword(in: item.status?.title)
    }

    private static func containsDraftKeyword(in text: String?) -> Bool {
        guard let normalized = nonEmpty(text)?
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased() else {
            return false
        }
        // Russian ships as a first-class locale: without "черновик" a backend-titled
        // draft reads to a Russian user as an open, payable obligation.
        return normalized.contains("draft")
            || normalized.contains("qoralama")
            || normalized.contains("черновик")
    }

    private static func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
