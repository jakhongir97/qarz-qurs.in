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
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(typeColor.opacity(0.14))
                    .frame(width: 36, height: 36)
                Text(avatar)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(subtitleColor)
                    .lineLimit(1)
            }

            Spacer()

            Text(typeLabel)
                .font(.system(size: 8, weight: .bold))
                .tracking(1.1)
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .foregroundStyle(typeColor)
                .background(typeColor.opacity(0.16))
                .clipShape(Capsule())
        }
        .padding(10)
        .chatCardStyle(cornerRadius: 16)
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
                Section("Overview") {
                    infoRow(title: "Type", value: summary.type)
                    infoRow(title: "Title", value: summary.title)
                    infoRow(title: "Amount", value: summary.amount)
                    if !statusText.isEmpty {
                        infoRow(title: "Status", value: statusText)
                    }
                }

                if let detail = summary.detail {
                    Section("Your Position") {
                        infoRow(title: "Result", value: detail)
                    }
                }

                if let meta = summary.meta {
                    Section("Details") {
                        infoRow(title: "Info", value: meta)
                    }
                }

                if let sender = summary.sender {
                    Section("Created By") {
                        infoRow(title: "User", value: sender)
                    }
                }

                if let timestamp = summary.timestamp {
                    Section("Created") {
                        infoRow(title: "When", value: timestamp)
                    }
                }

                if canPay || (canFinalize && summary.finalizeTitle != nil && summary.onFinalize != nil) {
                    Section("Actions") {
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
            .navigationTitle("Review")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .alert("Couldn’t finalize", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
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
            errorMessage = "Please try again."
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
            } else {
                Spacer(minLength: 24)
            }

            bubbleContent
                .frame(maxWidth: bubbleMaxWidth, alignment: .leading)

            if isOutgoing {
                avatarView
            } else {
                Spacer(minLength: 24)
            }
        }
    }

    private var bubbleContent: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 4) {
            if let senderLabel {
                Text(senderLabel)
                    .font(.system(size: 8, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 8) {
                if badge != nil || status != nil {
                    HStack(spacing: 8) {
                        if let badge {
                            Text(badge)
                                .font(.system(size: 9, weight: .bold))
                                .tracking(1.2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(palette.surfaceAlt)
                                .clipShape(Capsule())
                        }

                        Spacer(minLength: 8)

                        if let status {
                            Text(status)
                                .font(.system(size: 9, weight: .bold))
                                .tracking(1.1)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .foregroundStyle(statusColor(for: status))
                                .background(statusColor(for: status).opacity(0.14))
                                .clipShape(Capsule())
                        }
                    }
                }

                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(amount)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)

                if let detail {
                    Text(detail.text)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(detail.tone.color)
                }

                if let meta {
                    Text(meta)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                if let timestamp {
                    Text(timestamp)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .chatCardStyle(cornerRadius: 20)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isOutgoing ? bubbleAccent.opacity(0.4) : Color.clear, lineWidth: isOutgoing ? 1 : 0)
            )
        }
    }

    private var bubbleMaxWidth: CGFloat {
        min(UIScreen.main.bounds.width * CGFloat(0.72), CGFloat(340))
    }

    private func statusColor(for status: String) -> Color {
        switch status.uppercased() {
        case "DRAFT": return .orange
        case "FINALIZED", "ACTIVE": return .blue
        case "SETTLED": return .green
        case "CLOSED", "CANCELLED": return .gray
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
        return isOutgoing ? .blue : .secondary
    }

    private var avatarView: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return Text(avatarLabel)
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.primary)
            .frame(width: 24, height: 24)
            .background(palette.surfaceAlt)
            .clipShape(Circle())
            .overlay(
                Circle()
                    .stroke(palette.border, lineWidth: 1)
            )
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
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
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
        VStack(spacing: 6) {
            if let suggestion, trimmed.isEmpty {
                Text(suggestion)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
            }

            HStack(spacing: 10) {
                if menuActions.count == 1, let action = menuActions.first {
                    Button(action: action.action) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 30)
                    }
                } else {
                    Menu {
                        ForEach(menuActions) { item in
                            Button(action: item.action) {
                                Label(item.title, systemImage: item.systemImage)
                            }
                        }
                    } label: {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.primary)
                            .frame(width: 30, height: 30)
                    }
                }

                ZStack(alignment: .leading) {
                    if text.isEmpty {
                        Text("Message or note (optional)")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }

                    TextField("", text: $text, axis: .vertical)
                        .lineLimit(1...4)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.primary)
                }

                Button(action: onSend) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 34, height: 34)
                        .background(.white)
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
        .padding(.vertical, 8)
        .background(Color.clear)
    }
}
