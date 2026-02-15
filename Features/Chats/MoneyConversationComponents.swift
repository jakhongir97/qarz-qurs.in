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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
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
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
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
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.32 : 0.06),
            radius: colorScheme == .dark ? 12 : 8,
            x: 0,
            y: 5
        )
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
            return Color(hex: "3B82F6")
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

struct MoneyChatBubble: View {
    let senderLabel: String?
    let avatarText: String?
    let title: String
    let amount: String
    let detail: MoneyChatDetail?
    let meta: String?
    let status: String?
    let badge: String?
    let timestamp: String?
    let isOutgoing: Bool
    @Environment(\.colorScheme) private var colorScheme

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
                                .foregroundStyle(Color.white)
                                .background(Color.white.opacity(0.24))
                                .clipShape(Capsule())
                        }

                        Spacer(minLength: 8)

                        if let status {
                            Text(status)
                                .font(.system(size: 9, weight: .bold))
                                .tracking(1.05)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .foregroundStyle(Color.white)
                                .background(Color.white.opacity(0.24))
                                .clipShape(Capsule())
                        }
                    }
                }

                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.white)

                Text(amount)
                    .font(.system(size: 20, weight: .black))
                    .monospacedDigit()
                    .foregroundStyle(Color.white)

                if let detail {
                    Text(detail.text)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.9))
                }

                if let meta {
                    Text(meta)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.84))
                }

                if let timestamp {
                    Text(timestamp)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(Color.white.opacity(0.72))
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(bubbleBackground)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(
                        isOutgoing ? Color.white.opacity(0.16) : palette.border,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.07),
                radius: colorScheme == .dark ? 12 : 8,
                x: 0,
                y: 4
            )
        }
    }

    private var bubbleBackground: some View {
        bubbleAccent
    }

    private var bubbleMaxWidth: CGFloat {
        min(UIScreen.main.bounds.width * CGFloat(0.75), CGFloat(340))
    }

    private func statusColor(for status: String) -> Color {
        switch status.uppercased() {
        case "DRAFT": return .orange
        case "FINALIZED", "ACTIVE": return .blue
        case "SETTLED": return .green
        case "CLOSED": return .gray
        case "CANCELLED": return .red
        default: return .secondary
        }
    }

    private var bubbleAccent: Color {
        if let badge {
            switch badge.uppercased() {
            case "EXPENSE": return .orange
            case "DEBT": return .blue
            case "BUNDLE": return .mint
            default: break
            }
        }
        if let status {
            return statusColor(for: status)
        }
        return .secondary
    }

    private var avatarView: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return Text(avatarLabel)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.primary)
            .frame(width: 28, height: 28)
            .background(Color(UIColor.secondarySystemBackground))
            .clipShape(Circle())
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
                                colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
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
