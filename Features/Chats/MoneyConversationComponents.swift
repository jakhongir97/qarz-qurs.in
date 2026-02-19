import SwiftUI

struct MoneyFlowStep: Identifiable {
    let id: String
    let title: String
    let isDone: Bool
    let isCurrent: Bool
}

struct MoneyFlowTimeline: View {
    let steps: [MoneyFlowStep]

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                VStack(spacing: 6) {
                    Circle()
                        .fill(dotColor(for: step))
                        .frame(width: 9, height: 9)

                    Text(step.title.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(labelColor(for: step))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                }

                if index < steps.count - 1 {
                    Rectangle()
                        .fill(connectorColor(from: step))
                        .frame(height: 1.5)
                        .padding(.top, 4)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func dotColor(for step: MoneyFlowStep) -> Color {
        if step.isDone { return AppColors.success }
        if step.isCurrent { return .primary }
        return .secondary.opacity(0.35)
    }

    private func labelColor(for step: MoneyFlowStep) -> Color {
        if step.isDone || step.isCurrent { return .primary }
        return .secondary
    }

    private func connectorColor(from step: MoneyFlowStep) -> Color {
        if step.isDone { return AppColors.success.opacity(0.7) }
        return .secondary.opacity(0.25)
    }
}

struct MoneyConversationListRow: View {
    let avatar: String
    let title: String
    let subtitle: String
    let subtitleColor: Color
    let typeLabel: String
    let typeColor: Color

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(typeColor.opacity(0.18))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(typeColor.opacity(0.28), lineWidth: 1)
                    )
                Text(avatar)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AuthFlowPalette.textPrimary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(2)
            }

            Spacer()

            Text(typeLabel)
                .font(.system(size: 9, weight: .bold))
                .tracking(1.2)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .foregroundStyle(typeColor)
                .background(typeColor.opacity(0.16))
                .clipShape(Capsule())
        }
        .padding(14)
        .authFlowCardStyle(cornerRadius: 20)
    }
}

struct MoneyTagSelectionRow: View {
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(AppColors.surfaceHighlight)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: isSelected ? "checkmark" : "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.primary)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()
            }
            .padding(12)
            .background(AppColors.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }
}

struct MoneyNextStepCard: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.secondary)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)

            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .tint(.black)
                    }
                    Text(buttonTitle)
                        .font(.system(size: 15, weight: .bold))
                }
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(14)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

enum MoneyChatContextTone {
    case neutral
    case positive
    case caution

    var accent: Color {
        switch self {
        case .neutral:
            return AppColors.info
        case .positive:
            return AppColors.success
        case .caution:
            return AppColors.warning
        }
    }
}

struct MoneyChatContextCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let value: String
    let tone: MoneyChatContextTone
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [tone.accent.opacity(0.35), tone.accent.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(tone.accent.opacity(0.35), lineWidth: 1.2)
                    )
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .shadow(radius: 6, y: 2)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 10)

            Text(value)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(tone.accent)
                .multilineTextAlignment(.trailing)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            tone.accent.opacity(colorScheme == .dark ? 0.18 : 0.14),
                            palette.surface.opacity(colorScheme == .dark ? 0.9 : 0.96)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(palette.border.opacity(0.7), lineWidth: 1)
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.12), radius: 12, x: 0, y: 8)
    }
}

struct MoneyChatDetail {
    let text: String
    let tone: MoneyChatDetailTone
}

enum MoneyChatDetailTone {
    case positive
    case negative
    case neutral

    var color: Color {
        switch self {
        case .positive: return AppColors.success
        case .negative: return AppColors.error
        case .neutral: return .secondary
        }
    }
}

struct ChatSummaryItem: Identifiable {
    let id: String
    let type: String
    let title: String
    let amount: String
    let status: String?
    let canFinalize: Bool
    let finalizeTitle: String?
    let finalizedStatusText: String?
    let onFinalize: (() async -> Bool)?
    let canPay: Bool
    let payTitle: String?
    let onPay: (() -> Void)?
    let detail: String?
    let meta: String?
    let sender: String?
    let timestamp: String?
}

struct ChatItemSummarySheet: View {
    let summary: ChatSummaryItem
    @Environment(\.dismiss) private var dismiss
    @State private var statusText: String
    @State private var canFinalize: Bool
    @State private var canPay: Bool
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    init(summary: ChatSummaryItem) {
        self.summary = summary
        _statusText = State(initialValue: summary.status ?? "")
        _canFinalize = State(initialValue: summary.canFinalize)
        _canPay = State(initialValue: summary.canPay)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("section_overview".localized) {
                    infoRow(title: "row_type".localized, value: summary.type)
                    infoRow(title: "row_title".localized, value: summary.title)
                    infoRow(title: "row_amount".localized, value: summary.amount)
                    if !statusText.isEmpty {
                        infoRow(title: "row_status".localized, value: statusText)
                    }
                }

                if let detail = summary.detail {
                    Section("section_your_position".localized) {
                        infoRow(title: "row_result".localized, value: detail)
                    }
                }

                if let meta = summary.meta {
                    Section("section_details".localized) {
                        infoRow(title: "row_info".localized, value: meta)
                    }
                }

                if let sender = summary.sender {
                    Section("section_created_by".localized) {
                        infoRow(title: "row_user".localized, value: sender)
                    }
                }

                if let timestamp = summary.timestamp {
                    Section("section_created".localized) {
                        infoRow(title: "row_when".localized, value: timestamp)
                    }
                }

                if canPay || (canFinalize && summary.finalizeTitle != nil && summary.onFinalize != nil) {
                    Section("section_actions".localized) {
                        if canPay, let payTitle = summary.payTitle, let onPay = summary.onPay {
                            Button(payTitle) {
                                pay(using: onPay)
                            }
                        }

                        if canFinalize, let finalizeTitle = summary.finalizeTitle, let onFinalize = summary.onFinalize {
                            Button {
                                Task { await finalize(using: onFinalize) }
                            } label: {
                                if isSubmitting {
                                    HStack {
                                        Spacer()
                                        ProgressView()
                                        Spacer()
                                    }
                                } else {
                                    Text(finalizeTitle)
                                }
                            }
                            .disabled(isSubmitting)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(ChatBackground())
            .navigationTitle("title_review".localized)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("button_done".localized) { dismiss() }
                }
            }
            .alert("alert_finalize_error".localized, isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("button_ok".localized, role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func finalize(using action: @escaping () async -> Bool) async {
        guard !isSubmitting else { return }
        isSubmitting = true
        let success = await action()
        isSubmitting = false
        if success {
            if let finalizedText = summary.finalizedStatusText {
                statusText = finalizedText
            }
            canFinalize = false
        } else {
            errorMessage = "error_try_again".localized
        }
    }

    private func pay(using action: @escaping () -> Void) {
        canPay = false
        dismiss()
        DispatchQueue.main.async {
            action()
        }
    }

    @ViewBuilder
    private func infoRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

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

    private var bubbleBackground: some View {
        LinearGradient(
            colors: [bubbleTopColor, bubbleBottomColor],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var bubbleMaxWidth: CGFloat {
        min(UIScreen.main.bounds.width * CGFloat(0.75), CGFloat(340))
    }

    private var bubbleTopColor: Color {
        let accent = dominantAccentColor
        switch effectiveStatus {
        case .draft:
            return accent.opacity(colorScheme == .dark ? 0.06 : 0.10)
        case .settled:
            return accent.opacity(colorScheme == .dark ? 0.16 : 0.12)
        case .closed:
            return accent.opacity(colorScheme == .dark ? 0.11 : 0.08)
        case .cancelled:
            return accent.opacity(colorScheme == .dark ? 0.14 : 0.11)
        case .active, .finalized:
            return accent.opacity(colorScheme == .dark ? 0.18 : 0.12)
        case .unknown:
            return accent.opacity(colorScheme == .dark ? 0.10 : 0.07)
        }
    }

    private var bubbleBottomColor: Color {
        let palette = ChatPalette(colorScheme: colorScheme)
        switch effectiveStatus {
        case .draft:
            return palette.surface.opacity(colorScheme == .dark ? 0.96 : 0.99)
        case .cancelled:
            return palette.surface.opacity(colorScheme == .dark ? 0.90 : 0.97)
        default:
            return palette.surface.opacity(colorScheme == .dark ? 0.86 : 0.98)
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

struct MoneyChatEmptyState: View {
    let title: String
    let subtitle: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 58, height: 58)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
            }

            Text(title)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 18)
        .padding(.vertical, 28)
        .chatCardStyle(cornerRadius: 24)
    }
}

struct MoneyChatComposerAction: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let action: () -> Void

    init(id: String? = nil, title: String, systemImage: String, action: @escaping () -> Void) {
        self.id = id ?? title.lowercased()
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
}

struct MoneyChatComposer: View {
    @Binding var text: String
    let menuActions: [MoneyChatComposerAction]
    let suggestion: String?
    let onSend: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        VStack(spacing: 8) {
            if let suggestion, trimmed.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .bold))
                    Text(suggestion)
                        .lineLimit(1)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
            }

            HStack(spacing: 12) {
                if menuActions.count == 1, let action = menuActions.first {
                    Button(action: action.action) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.primary)
                            .frame(width: 34, height: 34)
                            .background(palette.surfaceAlt)
                            .clipShape(Circle())
                    }
                } else {
                    Menu {
                        ForEach(menuActions) { item in
                            Button(action: item.action) {
                                Label(item.title, systemImage: item.systemImage)
                            }
                        }
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.primary)
                            .frame(width: 34, height: 34)
                            .background(palette.surfaceAlt)
                            .clipShape(Circle())
                    }
                }

                ZStack(alignment: .leading) {
                    if text.isEmpty {
                        Text("message".localized)
                            .font(.caption)
                            .fontWeight(.bold)
                            .foregroundStyle(Color.secondary)
                    }

                    TextField("", text: $text)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.primary)
                        .submitLabel(.send)
                        .onSubmit {
                            let current = text.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !current.isEmpty {
                                onSend()
                            }
                        }
                }

                Button(action: onSend) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 15, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(
                            LinearGradient(
                                colors: [AppColors.info, AppColors.info],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .clipShape(Circle())
                }
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.5 : 1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(palette.composerFill)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .stroke(palette.composerStroke, lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.clear)
    }
}
