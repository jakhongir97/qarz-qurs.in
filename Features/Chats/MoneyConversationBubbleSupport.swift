import CoreGraphics
import Foundation

enum MoneyChatCardType: Equatable {
    case expense
    case debt
    case bundle
}

enum MoneyChatCardStatus: Equatable {
    case draft
    case active
    case finalized
    case settled
    case closed
    case cancelled
    case unknown

    /// Optional because the wire status is (handoff §19.1): a status this build
    /// does not know renders the `.unknown` card — never a specific state.
    init(expenseStatus: ExpenseStatus?) {
        guard let expenseStatus else {
            self = .unknown
            return
        }
        switch expenseStatus {
        case .draft:
            self = .draft
        case .finalized:
            self = .finalized
        case .settled:
            self = .settled
        case .closed:
            self = .closed
        case .partiallyAccepted, .approvalPending:
            self = .finalized
        case .rejected:
            self = .cancelled
        }
    }

    /// Same rule as `init(expenseStatus:)` — unknown is `.unknown`, never a lie.
    init(debtStatus: DebtStatus?) {
        guard let debtStatus else {
            self = .unknown
            return
        }
        switch debtStatus {
        case .draft:
            self = .draft
        case .active:
            self = .active
        case .settled:
            self = .settled
        // `4` used to be CANCELLED on a debt and is now CLOSED (handoff §0.0.11,
        // §0.0.12) — a settled debt the creator filed away. It maps where the
        // identical expense status already maps, not onto "cancelled", which
        // would tell the bubble a paid-up debt had been called off.
        case .closed:
            self = .closed
        case .partiallyAccepted, .approvalPending:
            self = .finalized
        case .rejected:
            self = .cancelled
        }
    }

    init(bundleStatus: BundleStatus) {
        switch bundleStatus {
        case .draft:
            self = .draft
        case .finalized:
            self = .finalized
        case .settled:
            self = .settled
        }
    }
}

struct MoneyChatParticipantTag: Identifiable, Hashable {
    let id: Int
    let name: String
    let isCurrentUser: Bool
}

enum MoneyChatBubbleTone: Equatable {
    case expense
    case debt
    case bundle
    case draft
    case settled
    case closed
    case cancelled
    case neutral
}

struct MoneyChatBubbleResolvedStyle: Equatable {
    let cardType: MoneyChatCardType?
    let cardStatus: MoneyChatCardStatus
    let dominantTone: MoneyChatBubbleTone
    let badgeTone: MoneyChatBubbleTone
    let statusTone: MoneyChatBubbleTone

    /// Resolved and not-yet-live cards (settled, closed, cancelled, draft) step
    /// their amount down a type scale and into secondary ink, so the one open
    /// obligation stays the loudest thing in the thread.
    var usesQuietAmount: Bool {
        switch cardStatus {
        case .draft, .settled, .closed, .cancelled:
            return true
        case .active, .finalized, .unknown:
            return false
        }
    }

    /// Monochrome glyph for the status pill. It gives state a shape the plain
    /// type caption on the opposite corner never has, so category and status
    /// stop reading as the same thing.
    var statusSymbolName: String? {
        switch cardStatus {
        case .settled:
            return "checkmark"
        case .closed:
            return "lock.fill"
        case .cancelled:
            return "xmark"
        case .draft:
            return "pencil"
        case .active, .finalized, .unknown:
            return nil
        }
    }
}

struct MoneyChatBubbleParticipantLayout: Equatable {
    let visibleTags: [MoneyChatParticipantTag]
    let hiddenCount: Int
}

enum MoneyChatBubbleSupport {
    static func bubbleMaxWidth(screenWidth: CGFloat) -> CGFloat {
        min(screenWidth * 0.75, 340)
    }

    static func participantLayout(
        tags: [MoneyChatParticipantTag],
        limit: Int = 3
    ) -> MoneyChatBubbleParticipantLayout {
        participantLayout(tags: tags, limit: limit, defaultLimit: 3)
    }

    static func compactParticipantLayout(
        tags: [MoneyChatParticipantTag],
        limit: Int = 6
    ) -> MoneyChatBubbleParticipantLayout {
        participantLayout(tags: tags, limit: limit, defaultLimit: 6)
    }

    static func participantLabel(_ participant: MoneyChatParticipantTag) -> String {
        participant.isCurrentUser ? "label_you_lowercase".localized : participant.name
    }

    static func avatarLabel(
        avatarText: String?,
        senderLabel: String?,
        isOutgoing: Bool
    ) -> String {
        if let avatarText = MoneyChatFormatSupport.cleanedName(avatarText) {
            return avatarText
        }

        if let senderLabel = MoneyChatFormatSupport.cleanedName(senderLabel) {
            return initials(from: senderLabel)
        }

        return isOutgoing ? "ME" : "?"
    }

    static func initials(from name: String) -> String {
        MoneyChatFormatSupport.initials(from: name)
    }

    static func resolvedStyle(
        cardType: MoneyChatCardType?,
        badge: String?,
        cardStatus: MoneyChatCardStatus?,
        status: String?
    ) -> MoneyChatBubbleResolvedStyle {
        let resolvedCardType = resolvedCardType(cardType: cardType, badge: badge)
        let effectiveStatus = resolvedCardStatus(cardStatus: cardStatus, status: status) ?? .unknown
        let dominantTone = dominantTone(cardType: resolvedCardType, cardStatus: effectiveStatus)

        return MoneyChatBubbleResolvedStyle(
            cardType: resolvedCardType,
            cardStatus: effectiveStatus,
            dominantTone: dominantTone,
            badgeTone: tone(for: resolvedCardType) ?? dominantTone,
            statusTone: statusTone(cardType: resolvedCardType, cardStatus: effectiveStatus, dominantTone: dominantTone)
        )
    }

    static func resolvedCardType(
        cardType: MoneyChatCardType?,
        badge: String?
    ) -> MoneyChatCardType? {
        if let cardType {
            return cardType
        }

        guard let normalizedBadge = normalizedToken(badge) else {
            return nil
        }

        if normalizedBadge.contains("EXPENSE") || normalizedBadge.contains("XARAJAT") {
            return .expense
        }

        if normalizedBadge.contains("DEBT") || normalizedBadge.contains("QARZ") {
            return .debt
        }

        if normalizedBadge.contains("BUNDLE") {
            return .bundle
        }

        return nil
    }

    static func resolvedCardStatus(
        cardStatus: MoneyChatCardStatus?,
        status: String?
    ) -> MoneyChatCardStatus? {
        if let cardStatus {
            return cardStatus
        }

        guard let status = MoneyChatFormatSupport.cleanedName(status) else {
            return nil
        }

        return parseStatus(status)
    }

    static func parseStatus(_ rawStatus: String) -> MoneyChatCardStatus {
        switch normalizedToken(rawStatus) {
        case "DRAFT", "QORALAMA":
            return .draft
        case "ACTIVE", "FAOL":
            return .active
        case "FINALIZED", "YAKUNLANGAN":
            return .finalized
        case "SETTLED", "HISOBKITOBQILINGAN", "TOLANGAN":
            return .settled
        case "CLOSED", "YOPILGAN":
            return .closed
        case "CANCELLED", "CANCELED", "BEKORQILINGAN":
            return .cancelled
        default:
            return .unknown
        }
    }

    static func tone(for type: MoneyChatCardType?) -> MoneyChatBubbleTone? {
        switch type {
        case .expense:
            return .expense
        case .debt:
            return .debt
        case .bundle:
            return .bundle
        case .none:
            return nil
        }
    }

    static func dominantTone(
        cardType: MoneyChatCardType?,
        cardStatus: MoneyChatCardStatus
    ) -> MoneyChatBubbleTone {
        switch cardStatus {
        case .draft:
            return .draft
        case .settled:
            return .settled
        case .closed:
            return .closed
        case .cancelled:
            return .cancelled
        case .active, .finalized:
            return tone(for: cardType) ?? .debt
        case .unknown:
            return tone(for: cardType) ?? .neutral
        }
    }

    static func statusTone(
        cardType: MoneyChatCardType?,
        cardStatus: MoneyChatCardStatus,
        dominantTone: MoneyChatBubbleTone
    ) -> MoneyChatBubbleTone {
        switch cardStatus {
        case .draft:
            return .draft
        case .settled:
            return .settled
        case .closed:
            return .closed
        case .cancelled:
            return .cancelled
        case .active, .finalized:
            return tone(for: cardType) ?? .debt
        case .unknown:
            return dominantTone
        }
    }

    private static func participantLayout(
        tags: [MoneyChatParticipantTag],
        limit: Int,
        defaultLimit: Int
    ) -> MoneyChatBubbleParticipantLayout {
        let safeLimit = max(limit, 0)
        let clampedLimit = safeLimit == 0 ? defaultLimit : safeLimit
        let visibleTags = Array(tags.prefix(clampedLimit))
        return MoneyChatBubbleParticipantLayout(
            visibleTags: visibleTags,
            hiddenCount: max(tags.count - visibleTags.count, 0)
        )
    }

    private static func normalizedToken(_ raw: String?) -> String? {
        MoneyChatFormatSupport.cleanedName(raw)?
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .uppercased()
            .replacingOccurrences(of: "[^A-Z0-9]", with: "", options: .regularExpression)
    }
}
