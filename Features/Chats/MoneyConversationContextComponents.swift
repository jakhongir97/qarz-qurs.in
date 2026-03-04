import SwiftUI

struct MoneyFlowStep: Identifiable {
    let id: String
    let title: String
    let isDone: Bool
    let isCurrent: Bool
}

struct MoneyFlowTimeline: View {
    let steps: [MoneyFlowStep]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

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
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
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
                    .fill(palette.surfaceAlt)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(palette.border, lineWidth: 1)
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
                    .lineLimit(2)
            }

            Spacer()

            Text(typeLabel)
                .font(.system(size: 9, weight: .bold))
                .tracking(1.2)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .foregroundStyle(.primary)
                .background(palette.surfaceAlt)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(palette.border, lineWidth: 1)
                )
        }
        .padding(14)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.35 : 0.08),
            radius: colorScheme == .dark ? 12 : 8,
            x: 0,
            y: 6
        )
    }
}

struct MoneyTagSelectionRow: View {
    let title: String
    let subtitle: String?
    let isSelected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(isSelected ? AppColors.primary.opacity(0.18) : palette.surfaceAlt)
                    .frame(width: 34, height: 34)
                    .overlay(
                        Image(systemName: isSelected ? "checkmark" : "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(isSelected ? AppColors.primary : .primary)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    if let subtitle {
                        Text(subtitle)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                    }
                }

                Spacer()
            }
            .padding(12)
            .chatCardStyle(cornerRadius: 14)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(palette.textSecondary)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            Button(action: action) {
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView()
                            .tint(AppColors.background)
                    }
                    Text(buttonTitle)
                        .font(.system(size: 15, weight: .bold))
                }
                .foregroundStyle(AppColors.background)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}

enum MoneyChatContextTone {
    case neutral
    case positive
    case caution

    var accent: Color {
        switch self {
        case .neutral:
            return AppColors.primary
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
                    .fill(palette.surfaceAlt)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(palette.border, lineWidth: 1)
                    )
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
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
                .fill(palette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.12), radius: 12, x: 0, y: 8)
    }
}
