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
        VStack(spacing: 12) {
            ChatsSectionHeader(title: title, subtitle: subtitle)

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
                LazyVStack(spacing: 12) {
                    ForEach(items) { item in
                        NavigationLink(destination: destinationView(for: item.destination)) {
                            MoneyConversationListRow(
                                avatar: item.avatar,
                                title: item.title,
                                subtitle: item.subtitle,
                                subtitleColor: item.subtitleColor,
                                typeLabel: item.typeLabel,
                                typeColor: item.typeColor
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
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

        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(AppColors.primarySoft)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(AppColors.primary.opacity(0.26), lineWidth: 1)
                    )
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(AppColors.primary)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 10)

            Text(metric)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(metricColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(metricColor.opacity(colorScheme == .dark ? 0.18 : 0.11))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(metricColor.opacity(0.26), lineWidth: 1)
                )
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 20)
    }
}

private struct ChatsSectionHeader: View {
    let title: String
    let subtitle: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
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

        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.primary)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                    Text(buttonTitle)
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(AppColors.onPrimary)
                .frame(height: 40)
                .padding(.horizontal, 16)
                .background(AppColors.primary)
                .clipShape(Capsule())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .chatCardStyle(cornerRadius: 20)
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
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .chatCardStyle(cornerRadius: 20)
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
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .chatCardStyle(cornerRadius: 20)
    }
}
