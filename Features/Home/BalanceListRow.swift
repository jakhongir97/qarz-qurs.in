import SwiftUI

struct BalanceListRow: View {
    let item: MeBalanceItem
    let type: BalanceType
    let onPayNow: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    private enum BalanceCardState {
        case draft
        case open
        case settled
        case closed
        case unknown
    }

    private struct BalancePersonTag: Identifiable {
        let id: String
        let name: String
        let isCurrentUser: Bool
    }

    private var primaryTitle: String {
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

    private var subtitle: String? {
        if let counterparty = nonEmpty(item.counterpartyFullName) {
            return counterparty
        }
        if let scopeTitle = nonEmpty(item.scopeTitle) {
            return scopeTitle
        }
        if let scopeType = item.scopeType {
            if let scopeId = item.scopeId {
                return "\(scopeType.title) #\(scopeId)"
            }
            return scopeType.title
        }
        if let sourceId = item.sourceId {
            return "ID #\(sourceId)"
        }
        return nil
    }

    private var amountMinor: Int {
        max(item.remainingAmount ?? item.amount ?? item.totalAmount ?? 0, 0)
    }

    private var currencyCode: String {
        item.displayCurrencyCode ?? "UZS"
    }

    private var directionAccentColor: Color {
        type == .receive ? AppColors.success : AppColors.warning
    }

    private var sourceTypeAccentColor: Color {
        switch item.quickPayResolvedSourceType {
        case .expense:
            return AppColors.warning
        case .debt:
            return AppColors.primary
        case .expenseBundle:
            return AppColors.success
        case .none:
            return directionAccentColor
        }
    }

    private var isDraftLike: Bool {
        containsDraftKeyword(in: item.title) ||
        containsDraftKeyword(in: item.sourceTitle) ||
        containsDraftKeyword(in: item.status?.title)
    }

    private var cardState: BalanceCardState {
        if isDraftLike { return .draft }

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

    private var rowAccentColor: Color {
        switch cardState {
        case .draft:
            return AppColors.warning
        case .open:
            return sourceTypeAccentColor
        case .settled:
            return AppColors.success
        case .closed:
            return AppColors.muted
        case .unknown:
            return sourceTypeAccentColor
        }
    }

    private var amountColor: Color {
        switch cardState {
        case .closed:
            return colorScheme == .dark ? Color.white.opacity(0.84) : Color.primary.opacity(0.72)
        default:
            return rowAccentColor
        }
    }

    private var directionText: String {
        type == .receive ? "balance_incoming".localized : "balance_outgoing".localized
    }

    private var sourceBadge: String? {
        item.quickPayResolvedSourceType?.title
    }

    private var scopeBadge: String? {
        guard let scopeType = item.scopeType else { return nil }
        if let scopeId = item.scopeId {
            return "\(scopeType.title) #\(scopeId)"
        }
        return scopeType.title
    }

    private var participantTags: [BalancePersonTag] {
        var tags: [BalancePersonTag] = []

        if let name = nonEmpty(item.counterpartyFullName) {
            let stableId = item.counterpartyUserId.map(String.init) ?? name.lowercased()
            tags.append(
                BalancePersonTag(
                    id: "counterparty-\(stableId)",
                    name: name,
                    isCurrentUser: false
                )
            )
        } else if let counterpartyId = item.counterpartyUserId {
            tags.append(
                BalancePersonTag(
                    id: "counterparty-\(counterpartyId)",
                    name: String(format: "user_id_format".localized, counterpartyId),
                    isCurrentUser: false
                )
            )
        }

        if !tags.isEmpty {
            tags.append(
                BalancePersonTag(
                    id: "current-user",
                    name: "label_you_lowercase".localized,
                    isCurrentUser: true
                )
            )
        }

        return tags
    }

    private var paymentProgress: (paid: Int, total: Int)? {
        guard let total = item.totalAmount, total > 0 else { return nil }
        let paid = max(min(item.paidAmount ?? 0, total), 0)
        return (paid: paid, total: total)
    }

    private var paymentProgressText: String? {
        guard let paymentProgress else { return nil }
        let paidStr = MoneyCodec.currencyString(fromMinorUnits: paymentProgress.paid, code: currencyCode)
        let totalStr = MoneyCodec.currencyString(fromMinorUnits: paymentProgress.total, code: currencyCode)
        return String(format: "payment_progress_format".localized, paidStr, totalStr)
    }

    private var statusLabel: String? {
        switch cardState {
        case .draft:
            return "expense_draft".localized
        case .open:
            return item.status?.title ?? "obligation_status_open".localized
        case .settled:
            return item.status?.title ?? "settled".localized
        case .closed:
            return item.status?.title ?? "obligation_status_closed".localized
        case .unknown:
            return item.status?.title
        }
    }

    private var statusColor: Color {
        rowAccentColor
    }

    private var isSettledOrClosed: Bool {
        cardState == .settled || cardState == .closed
    }

    private var hasRequiredPayTargetData: Bool {
        item.scopeType != nil &&
        item.scopeId != nil &&
        item.quickPayResolvedSourceType != nil &&
        item.sourceId != nil
    }

    private var canPayNow: Bool {
        type == .pay &&
        onPayNow != nil &&
        amountMinor > 0 &&
        hasRequiredPayTargetData &&
        !isSettledOrClosed &&
        cardState != .draft
    }

    private var createdAtLabel: String? {
        DateParser.shortDateLabel(from: item.createdAt)
    }

    private var borderColor: Color {
        let palette = ChatPalette(colorScheme: colorScheme)
        return palette.border
    }

    private var borderWidth: CGFloat {
        1
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                ZStack {
                    Circle()
                        .fill(palette.surfaceAlt)
                        .frame(width: 38, height: 38)
                        .overlay(
                            Circle()
                                .stroke(palette.border, lineWidth: 1)
                        )
                    Image(systemName: type == .receive ? "arrow.down.left" : "arrow.up.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)
                }
                .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Text(primaryTitle)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if let statusLabel {
                            BalanceStatusPill(text: statusLabel, color: statusColor)
                        }
                    }

                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                    }

                    Text(directionText)
                        .font(.system(size: 11, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode))
                        .font(.system(size: 18, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(amountColor)
                        .multilineTextAlignment(.trailing)

                    if let createdAtLabel {
                        Text(createdAtLabel)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                    }
                }
            }

            if sourceBadge != nil || scopeBadge != nil {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        if let sourceBadge {
                            BalanceMetaPill(text: sourceBadge)
                        }
                        if let scopeBadge {
                            BalanceMetaPill(text: scopeBadge)
                        }
                    }
                }
            }

            if !participantTags.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(participantTags) { tag in
                            participantPill(for: tag)
                        }
                    }
                }
            }

            if let paymentProgress, let paymentProgressText {
                VStack(alignment: .leading, spacing: 6) {
                    Text(paymentProgressText)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(palette.textSecondary)

                    ProgressView(value: Double(paymentProgress.paid), total: Double(paymentProgress.total))
                        .tint(rowAccentColor)
                }
            }

            if type == .pay {
                payNowSection
            }
        }
        .padding(15)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(palette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(borderColor, lineWidth: borderWidth)
                )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.24 : 0.04),
            radius: colorScheme == .dark ? 14 : 9,
            x: 0,
            y: 6
        )
    }

    @ViewBuilder
    private var payNowSection: some View {
        if canPayNow, let onPayNow {
            let buttonAccent = AppColors.primary
            Button(action: onPayNow) {
                HStack(spacing: 8) {
                    Image(systemName: "creditcard.fill")
                        .font(.system(size: 13, weight: .bold))
                    Text("button_pay_now".localized)
                        .font(.system(size: 13, weight: .bold))
                    Spacer(minLength: 8)
                    Text(MoneyCodec.currencyString(fromMinorUnits: amountMinor, code: currencyCode))
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(AppColors.background)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(buttonAccent)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        } else if isSettledOrClosed, let statusLabel {
            HStack {
                Spacer(minLength: 0)
                BalanceStatusPill(text: statusLabel, color: statusColor)
                Spacer(minLength: 0)
            }
        }
    }

    @ViewBuilder
    private func participantPill(for tag: BalancePersonTag) -> some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 6) {
            Text(initials(from: tag.name))
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(.primary)
                .frame(width: 15, height: 15)
                .background(
                    Circle()
                        .fill(palette.surfaceAlt)
                )

            Text(tag.name)
                .font(.system(size: 10, weight: .semibold))
                .lineLimit(1)
                .foregroundStyle(.primary.opacity(tag.isCurrentUser ? 0.82 : 0.9))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(palette.surfaceAlt)
        )
        .overlay(
            Capsule()
                .stroke(palette.border, lineWidth: 0.9)
        )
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

    private func containsDraftKeyword(in text: String?) -> Bool {
        guard let normalized = nonEmpty(text)?
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .lowercased() else {
            return false
        }
        return normalized.contains("draft") || normalized.contains("qoralama")
    }

    private func nonEmpty(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct BalanceMetaPill: View {
    let text: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        Text(text)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.border, lineWidth: 1)
            )
    }
}

private struct BalanceStatusPill: View {
    let text: String
    let color: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        Text(text)
            .font(.system(size: 9, weight: .bold))
            .tracking(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .foregroundStyle(color.opacity(0.88))
            .background(palette.surfaceAlt)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(palette.border, lineWidth: 1)
            )
    }
}
