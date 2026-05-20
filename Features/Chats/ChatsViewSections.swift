import SwiftUI

struct ChatsConversationSection: View {
    let title: String
    let subtitle: String
    let loadingTitle: String
    let emptyTitle: String
    let emptySubtitle: String
    let emptyButtonTitle: String
    let items: [ChatsConversationRowItem]
    let isLoading: Bool
    let emptyAction: () -> Void

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            ChatsSectionHeader(title: title, subtitle: subtitle, count: items.count)

            if isLoading && items.isEmpty {
                ChatsLoadingCard(title: loadingTitle)
            } else if items.isEmpty {
                ChatsEmptyCard(
                    title: emptyTitle,
                    subtitle: emptySubtitle,
                    buttonTitle: emptyButtonTitle,
                    action: emptyAction
                )
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        VStack(spacing: 0) {
                            NavigationLink(destination: destinationView(for: item.destination)) {
                                MoneyConversationListRow(
                                    avatar: item.avatar,
                                    title: item.title,
                                    subtitle: item.subtitle,
                                    subtitleColor: item.subtitleColor,
                                    typeLabel: item.typeLabel,
                                    typeIcon: item.typeIcon,
                                    typeColor: item.typeColor
                                )
                            }
                            .buttonStyle(.plain)

                            if index < items.count - 1 {
                                Divider()
                                    .padding(.leading, 68)
                                    .padding(.trailing, AppSpacing.medium)
                            }
                        }
                    }
                }
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }
        }
    }

    @ViewBuilder
    private func destinationView(for destination: ChatsConversationDestination) -> some View {
        switch destination {
        case .pair(let pairId):
            PairChatView(pairId: pairId)
        case .group(let groupId):
            GroupDetailChatView(groupId: groupId)
        }
    }
}

struct ChatsOverviewCard: View {
    let title: String
    let subtitle: String
    let metric: String
    let metricColor: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: AppSpacing.medium) {
            ZStack {
                Circle()
                    .fill(AppColors.primarySoft)
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)

                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColors.primary)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 10)

            Text(metric)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(metricColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(metricColor.opacity(colorScheme == .dark ? 0.18 : 0.11))
                .clipShape(Capsule())
        }
        .padding(AppSpacing.medium)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct ChatsSectionHeader: View {
    let title: String
    let subtitle: String
    let count: Int
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: AppSpacing.small)

            if count > 0 {
                Text("\(count)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(AppColors.surfaceHighlight)
                    .clipShape(Capsule())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ChatsEmptyCard: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                    Text(buttonTitle)
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundStyle(AppColors.onPrimary)
                .frame(height: 40)
                .padding(.horizontal, 16)
                .background(AppColors.primary)
                .clipShape(Capsule())
            }
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct ChatsLoadingCard: View {
    let title: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 10) {
            ProgressView()
                .tint(.primary)
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

struct ChatsStatusCard: View {
    let icon: String
    let text: String
    let tint: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tint)

            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appSurface(
            cornerRadius: AppRadius.medium,
            shadow: .none,
            fill: palette.surfaceAlt,
            border: palette.border
        )
    }
}
