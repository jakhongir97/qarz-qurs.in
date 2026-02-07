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
    let typeLabel: String
    let typeColor: Color

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(typeColor.opacity(0.2))
                    .frame(width: 44, height: 44)
                Text(avatar)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Text(typeLabel)
                .font(.system(size: 9, weight: .bold))
                .tracking(1.1)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .foregroundStyle(typeColor)
                .background(typeColor.opacity(0.16))
                .clipShape(Capsule())
        }
        .padding(14)
        .liquidCardStyle(accent: typeColor, cornerRadius: 18)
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

struct MoneyChatBubble: View {
    let senderLabel: String?
    let title: String
    let amount: String
    let detail: MoneyChatDetail?
    let meta: String?
    let status: String?
    let badge: String?
    let timestamp: String?
    let isOutgoing: Bool

    var body: some View {
        HStack {
            if isOutgoing { Spacer(minLength: 40) }
            bubbleContent
                .frame(maxWidth: bubbleMaxWidth, alignment: .leading)
            if !isOutgoing { Spacer(minLength: 40) }
        }
    }

    private var bubbleContent: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let senderLabel {
                Text(senderLabel)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                if badge != nil || status != nil {
                    HStack(spacing: 8) {
                        if let badge {
                            Text(badge)
                                .font(.system(size: 9, weight: .bold))
                                .tracking(1.2)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(AppColors.surfaceHighlight)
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
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(amount)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)

                if let detail {
                    Text(detail.text)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(detail.tone.color)
                }

                if let meta {
                    Text(meta)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                if let timestamp {
                    Text(timestamp)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .liquidCardStyle(accent: bubbleAccent, cornerRadius: 20)
        }
    }

    private var bubbleMaxWidth: CGFloat {
        min(UIScreen.main.bounds.width * CGFloat(0.74), CGFloat(360))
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
}

struct MoneyChatEmptyState: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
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
    let actions: [MoneyChatComposerAction]
    let primaryAction: MoneyChatComposerAction?
    @State private var showTools = false

    var body: some View {
        VStack(spacing: 6) {
            if showTools {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(actions) { item in
                            MoneyChatToolChip(
                                title: item.title,
                                systemImage: item.systemImage,
                                action: item.action
                            )
                        }

                        ForEach(MoneyChatCustomField.defaults) { field in
                            MoneyChatToolChip(
                                title: field.title,
                                systemImage: field.systemImage,
                                action: { appendCustomField(field) }
                            )
                        }
                    }
                    .padding(.horizontal, 2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 34)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            HStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showTools.toggle()
                    }
                } label: {
                    Image(systemName: showTools ? "xmark.circle.fill" : "plus.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 30, height: 30)
                }

                TextField("Message or note (optional)", text: $text, axis: .vertical)
                    .lineLimit(1...4)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)

                if let primaryAction {
                    Button(action: primaryAction.action) {
                        Image(systemName: primaryAction.systemImage)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(.black)
                            .frame(width: 34, height: 34)
                            .background(.white)
                            .clipShape(Circle())
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.clear)
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.primary.opacity(0.22), lineWidth: 1)
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.clear)
    }

    private func appendCustomField(_ field: MoneyChatCustomField) {
        let current = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if current.isEmpty {
            text = field.snippet
            return
        }
        text += " \(field.snippet)"
    }
}

private struct MoneyChatCustomField: Identifiable {
    let id: String
    let title: String
    let systemImage: String
    let snippet: String

    static let defaults: [MoneyChatCustomField] = [
        MoneyChatCustomField(id: "mention", title: "@mention", systemImage: "at", snippet: "@"),
        MoneyChatCustomField(id: "amount", title: "Amount", systemImage: "sum", snippet: "amount:"),
        MoneyChatCustomField(id: "split", title: "Split", systemImage: "person.2", snippet: "split:"),
        MoneyChatCustomField(id: "due", title: "Due", systemImage: "calendar", snippet: "due:"),
        MoneyChatCustomField(id: "note", title: "Note", systemImage: "text.alignleft", snippet: "note:"),
        MoneyChatCustomField(id: "tag", title: "Tag", systemImage: "tag", snippet: "tag:"),
        MoneyChatCustomField(id: "fx", title: "FX", systemImage: "dollarsign.arrow.circlepath", snippet: "fx:"),
        MoneyChatCustomField(id: "ref", title: "Ref", systemImage: "number", snippet: "ref:")
    ]
}

private struct MoneyChatToolChip: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 12, weight: .semibold))
                Text(title.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.2)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(Color.clear)
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Color.primary.opacity(0.16), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
