import SwiftUI

enum MoneyChatCardType {
    case expense
    case debt
    case bundle
}

enum MoneyChatCardStatus {
    case draft
    case active
    case finalized
    case settled
    case closed
    case cancelled
    case unknown

    init(expenseStatus: ExpenseStatus) {
        switch expenseStatus {
        case .draft:
            self = .draft
        case .finalized:
            self = .finalized
        case .settled:
            self = .settled
        case .closed:
            self = .closed
        }
    }

    init(debtStatus: DebtStatus) {
        switch debtStatus {
        case .draft:
            self = .draft
        case .active:
            self = .active
        case .settled:
            self = .settled
        case .cancelled:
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

struct MoneyChatBubble: View {
    let senderLabel: String?
    let avatarText: String?
    let title: String
    let amount: String
    let detail: MoneyChatDetail?
    let meta: String?
    let status: String?
    let badge: String?
    let cardType: MoneyChatCardType?
    let cardStatus: MoneyChatCardStatus?
    let participantTags: [MoneyChatParticipantTag]
    let compactParticipantTags: [MoneyChatParticipantTag]
    let timestamp: String?
    let isOutgoing: Bool
    @Environment(\.colorScheme) private var colorScheme

    init(
        senderLabel: String?,
        avatarText: String?,
        title: String,
        amount: String,
        detail: MoneyChatDetail?,
        meta: String?,
        status: String?,
        badge: String?,
        cardType: MoneyChatCardType? = nil,
        cardStatus: MoneyChatCardStatus? = nil,
        participantTags: [MoneyChatParticipantTag] = [],
        compactParticipantTags: [MoneyChatParticipantTag] = [],
        timestamp: String?,
        isOutgoing: Bool
    ) {
        self.senderLabel = senderLabel
        self.avatarText = avatarText
        self.title = title
        self.amount = amount
        self.detail = detail
        self.meta = meta
        self.status = status
        self.badge = badge
        self.cardType = cardType
        self.cardStatus = cardStatus
        self.participantTags = participantTags
        self.compactParticipantTags = compactParticipantTags
        self.timestamp = timestamp
        self.isOutgoing = isOutgoing
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if !isOutgoing {
                avatarView
            }

            bubbleContent
                .frame(maxWidth: bubbleMaxWidth, alignment: .leading)

            if !isOutgoing {
                Spacer(minLength: 26)
            }
        }
        .frame(maxWidth: .infinity, alignment: isOutgoing ? .trailing : .leading)
    }

    private var bubbleContent: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: isOutgoing ? .trailing : .leading, spacing: 5) {
            if let senderLabel, !isOutgoing {
                Text(senderLabel)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 6)
            }

            VStack(alignment: .leading, spacing: 9) {
                if badge != nil || status != nil {
                    HStack(spacing: 8) {
                        if let badge {
                            Text(badge)
                                .font(.system(size: 9, weight: .bold))
                                .tracking(1.1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .foregroundStyle(chipTextColor)
                                .background(chipBackground(for: badgeTone))
                                .overlay(
                                    Capsule()
                                        .stroke(chipStroke(for: badgeTone), lineWidth: 0.8)
                                )
                                .clipShape(Capsule())
                        }

                        Spacer(minLength: 8)

                        if let status {
                            Text(status)
                                .font(.system(size: 9, weight: .bold))
                                .tracking(1.05)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .foregroundStyle(chipTextColor)
                                .background(chipBackground(for: statusTone))
                                .overlay(
                                    Capsule()
                                        .stroke(chipStroke(for: statusTone), lineWidth: 0.8)
                                )
                                .clipShape(Capsule())
                        }
                    }
                }

                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(contentPrimaryColor)

                Text(amount)
                    .font(.system(size: 20, weight: .black))
                    .monospacedDigit()
                    .foregroundStyle(amountColor)

                if let detail {
                    Text(detail.text)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(contentSecondaryColor)
                }

                if let meta {
                    Text(meta)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(contentSecondaryColor)
                }

                if !participantTags.isEmpty {
                    participantTagsView
                }

                if !compactParticipantTags.isEmpty {
                    compactParticipantsView
                }

                if let timestamp {
                    Text(timestamp)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(contentTertiaryColor)
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(bubbleBackground)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        bubbleBorderColor,
                        lineWidth: bubbleBorderWidth
                    )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.05),
                radius: colorScheme == .dark ? 12 : 8,
                x: 0,
                y: 4
            )
        }
    }

    private var bubbleBackground: Color {
        bubbleFillColor
    }

    private var bubbleMaxWidth: CGFloat {
        min(UIScreen.main.bounds.width * CGFloat(0.75), CGFloat(340))
    }

    private var bubbleFillColor: Color {
        let palette = ChatPalette(colorScheme: colorScheme)
        let accent = dominantAccentColor
        switch effectiveStatus {
        case .draft:
            return accent.opacity(colorScheme == .dark ? 0.12 : 0.08)
        case .settled:
            return accent.opacity(colorScheme == .dark ? 0.20 : 0.12)
        case .closed:
            return palette.surfaceAlt
        case .cancelled:
            return accent.opacity(colorScheme == .dark ? 0.18 : 0.10)
        case .active, .finalized:
            return accent.opacity(colorScheme == .dark ? 0.18 : 0.10)
        default:
            return palette.surface
        }
    }

    private var bubbleBorderColor: Color {
        switch effectiveStatus {
        case .draft:
            return AppColors.warning.opacity(colorScheme == .dark ? 0.68 : 0.52)
        case .settled:
            return AppColors.success.opacity(colorScheme == .dark ? 0.52 : 0.40)
        case .closed:
            return AppColors.muted.opacity(colorScheme == .dark ? 0.46 : 0.36)
        case .cancelled:
            return AppColors.error.opacity(colorScheme == .dark ? 0.54 : 0.42)
        case .active, .finalized, .unknown:
            return dominantAccentColor.opacity(colorScheme == .dark ? 0.46 : 0.34)
        }
    }

    private var bubbleBorderWidth: CGFloat {
        effectiveStatus == .draft ? 1.2 : 1
    }

    private var avatarView: some View {
        return Text(avatarLabel)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(contentPrimaryColor)
            .frame(width: 28, height: 28)
            .background(
                Circle()
                    .fill(dominantAccentColor.opacity(colorScheme == .dark ? 0.17 : 0.10))
                    .overlay(
                        Circle()
                            .stroke(dominantAccentColor.opacity(colorScheme == .dark ? 0.30 : 0.22), lineWidth: 1)
                    )
            )
    }

    private var participantTagsView: some View {
        HStack(spacing: 6) {
            ForEach(visibleParticipantTags) { participant in
                participantChip(for: participant)
            }
            if hiddenParticipantCount > 0 {
                Text("+\(hiddenParticipantCount)")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(contentPrimaryColor.opacity(0.85))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(dominantAccentColor.opacity(colorScheme == .dark ? 0.12 : 0.07))
                    )
                    .overlay(
                        Capsule()
                            .stroke(dominantAccentColor.opacity(colorScheme == .dark ? 0.30 : 0.22), lineWidth: 0.9)
                    )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func participantChip(for participant: MoneyChatParticipantTag) -> some View {
        HStack(spacing: 5) {
            Text(initials(from: participant.name))
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(contentPrimaryColor)
                .frame(width: 15, height: 15)
                .background(
                    Circle()
                        .fill(dominantAccentColor.opacity(colorScheme == .dark ? 0.24 : 0.14))
                )
            Text(participantLabel(participant))
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(contentPrimaryColor.opacity(0.88))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(dominantAccentColor.opacity(colorScheme == .dark ? 0.11 : 0.07))
        )
        .overlay(
            Capsule()
                .stroke(dominantAccentColor.opacity(colorScheme == .dark ? 0.30 : 0.22), lineWidth: 0.9)
        )
    }

    private var visibleParticipantTags: [MoneyChatParticipantTag] {
        Array(participantTags.prefix(3))
    }

    private var hiddenParticipantCount: Int {
        max(participantTags.count - visibleParticipantTags.count, 0)
    }

    private var compactVisibleParticipantTags: [MoneyChatParticipantTag] {
        Array(compactParticipantTags.prefix(6))
    }

    private var compactHiddenParticipantCount: Int {
        max(compactParticipantTags.count - compactVisibleParticipantTags.count, 0)
    }

    private func participantLabel(_ participant: MoneyChatParticipantTag) -> String {
        if participant.isCurrentUser {
            return "label_you_lowercase".localized
        }
        return participant.name
    }

    private var compactParticipantsView: some View {
        HStack(spacing: 0) {
            ForEach(Array(compactVisibleParticipantTags.enumerated()), id: \.element.id) { index, participant in
                compactParticipantCircle(for: participant)
                    .offset(x: CGFloat(-index * 8))
                    .zIndex(Double(compactVisibleParticipantTags.count - index))
            }

            if compactHiddenParticipantCount > 0 {
                Text("+\(compactHiddenParticipantCount)")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(contentPrimaryColor.opacity(0.86))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(dominantAccentColor.opacity(colorScheme == .dark ? 0.12 : 0.08))
                    )
                    .overlay(
                        Capsule()
                            .stroke(dominantAccentColor.opacity(colorScheme == .dark ? 0.32 : 0.24), lineWidth: 1)
                    )
                    .offset(x: CGFloat(-compactVisibleParticipantTags.count * 8))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 2)
    }

    private func compactParticipantCircle(for participant: MoneyChatParticipantTag) -> some View {
        Text(initials(from: participant.name))
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(contentPrimaryColor)
            .frame(width: 24, height: 24)
            .background(
                Circle()
                    .fill(dominantAccentColor.opacity(colorScheme == .dark ? 0.30 : 0.18))
            )
            .overlay(
                Circle()
                    .stroke(
                        participant.isCurrentUser
                            ? AppColors.info.opacity(colorScheme == .dark ? 0.95 : 0.80)
                            : Color.white.opacity(colorScheme == .dark ? 0.80 : 0.64),
                        lineWidth: participant.isCurrentUser ? 1.4 : 1
                    )
            )
    }

    private var effectiveStatus: MoneyChatCardStatus {
        resolvedCardStatus ?? .unknown
    }

    private var contentPrimaryColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.95) : Color.primary
    }

    private var contentSecondaryColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.84) : Color.primary.opacity(0.72)
    }

    private var contentTertiaryColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.72) : Color.secondary
    }

    private var amountColor: Color {
        switch effectiveStatus {
        case .draft, .settled, .cancelled:
            return dominantAccentColor
        case .active, .finalized, .closed, .unknown:
            return contentPrimaryColor
        }
    }

    private var chipTextColor: Color {
        colorScheme == .dark ? Color.white.opacity(0.95) : Color.primary
    }

    private var dominantAccentColor: Color {
        accentColor(for: dominantTone)
    }

    private var dominantTone: BubbleTone {
        switch effectiveStatus {
        case .draft:
            return .draft
        case .settled:
            return .settled
        case .closed:
            return .closed
        case .cancelled:
            return .cancelled
        case .active, .finalized:
            if let typeTone = tone(for: resolvedCardType) {
                return typeTone
            }
            return .debt
        case .unknown:
            if let typeTone = tone(for: resolvedCardType) {
                return typeTone
            }
            return .neutral
        }
    }

    private var badgeTone: BubbleTone {
        tone(for: resolvedCardType) ?? dominantTone
    }

    private var statusTone: BubbleTone {
        switch effectiveStatus {
        case .draft:
            return .draft
        case .settled:
            return .settled
        case .closed:
            return .closed
        case .cancelled:
            return .cancelled
        case .active, .finalized:
            return tone(for: resolvedCardType) ?? .debt
        case .unknown:
            return dominantTone
        }
    }

    private var resolvedCardType: MoneyChatCardType? {
        if let cardType {
            return cardType
        }
        guard let normalizedBadge = badge?
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased() else {
            return nil
        }
        if normalizedBadge.contains("expense") || normalizedBadge.contains("xarajat") {
            return .expense
        }
        if normalizedBadge.contains("debt") || normalizedBadge.contains("qarz") {
            return .debt
        }
        if normalizedBadge.contains("bundle") {
            return .bundle
        }
        return nil
    }

    private var resolvedCardStatus: MoneyChatCardStatus? {
        if let cardStatus {
            return cardStatus
        }
        guard let status else {
            return nil
        }
        return parseStatus(status)
    }

    private func chipBackground(for tone: BubbleTone) -> Color {
        accentColor(for: tone).opacity(colorScheme == .dark ? 0.18 : 0.09)
    }

    private func chipStroke(for tone: BubbleTone) -> Color {
        accentColor(for: tone).opacity(colorScheme == .dark ? 0.38 : 0.24)
    }

    private func accentColor(for tone: BubbleTone) -> Color {
        switch tone {
        case .expense:
            return AppColors.warning
        case .debt:
            return AppColors.info
        case .bundle:
            return AppColors.success
        case .draft:
            return AppColors.warning
        case .settled:
            return AppColors.success
        case .closed:
            return AppColors.muted
        case .cancelled:
            return AppColors.error
        case .neutral:
            return AppColors.muted
        }
    }

    private func tone(for type: MoneyChatCardType?) -> BubbleTone? {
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

    private func parseStatus(_ rawStatus: String) -> MoneyChatCardStatus {
        let normalized = rawStatus
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .uppercased()
            .replacingOccurrences(of: "[^A-Z0-9]", with: "", options: .regularExpression)

        switch normalized {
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

    private enum BubbleTone {
        case expense
        case debt
        case bundle
        case draft
        case settled
        case closed
        case cancelled
        case neutral
    }

    private var avatarLabel: String {
        if let avatarText, !avatarText.isEmpty {
            return avatarText
        }
        if let senderLabel, !senderLabel.isEmpty {
            return initials(from: senderLabel)
        }
        return isOutgoing ? "ME" : "?"
    }

    private func initials(from name: String) -> String {
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
}
