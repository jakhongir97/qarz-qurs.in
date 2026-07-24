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
    var hasLoadError: Bool = false
    var onRetry: (() -> Void)? = nil
    let emptyAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            ChatsSectionHeader(
                title: title,
                subtitle: subtitle,
                count: items.count
            )

            if isLoading && items.isEmpty {
                ChatsLoadingRow(title: loadingTitle)
                    .padding(AppSpacing.large)
                    .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
            } else if items.isEmpty, hasLoadError {
                // Never promise "no chats yet" beneath an error banner — a
                // failed load is unknown state, and it must offer retry.
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    Text("chats_load_failed".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if let onRetry {
                        Button("retry".localized, action: onRetry)
                            .font(.headline)
                            .foregroundStyle(AppColors.primary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(AppSpacing.large)
                .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
            } else if items.isEmpty {
                ChatsEmptyRow(
                    title: emptyTitle,
                    subtitle: emptySubtitle,
                    buttonTitle: emptyButtonTitle,
                    action: emptyAction
                )
                .padding(AppSpacing.large)
                .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        NavigationLink(destination: destinationView(for: item.destination)) {
                            ChatsConversationRow(item: item)
                        }
                        .buttonStyle(.plain)

                        if index < items.count - 1 {
                            Divider()
                                .padding(.leading, 78)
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

private struct ChatsSectionHeader: View {
    let title: String
    let subtitle: String
    let count: Int

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.medium) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.title2.bold())
                    .foregroundStyle(.primary)
                    .textCase(nil)

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .textCase(nil)
            }

            Spacer(minLength: AppSpacing.small)

            if count > 0 {
                Text(count, format: .number)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private struct ChatsConversationRow: View {
    let item: ChatsConversationRowItem

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Circle()
                .fill(AppColors.secondaryBackground)
                .frame(width: 58, height: 58)
                .overlay {
                    Text(item.avatar)
                        .font(.headline.bold())
                        .foregroundStyle(AppColors.textPrimary)
                }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: item.typeIcon)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .frame(width: 22, height: 22)
                        .background(AppColors.primary, in: Circle())
                        .overlay(Circle().stroke(AppColors.surface, lineWidth: 2))
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Label(item.subtitle, systemImage: item.balancePolarity.systemImage)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: AppSpacing.small)

            trailingCluster
        }
        .padding(AppSpacing.large)
        .frame(minHeight: 92)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityHint("chat_open_hint".localized)
    }

    // Trailing column: relative last-activity date and unsettled dot on top,
    // the amount — the core datum — in semibold primary beneath, with the
    // direction word under it. Weight and position carry meaning; the
    // palette stays monochrome.
    @ViewBuilder
    private var trailingCluster: some View {
        if item.timestampText != nil || item.amountText != nil || item.isUnsettled {
            VStack(alignment: .trailing, spacing: 4) {
                if item.timestampText != nil || item.isUnsettled {
                    HStack(spacing: 5) {
                        if let timestampText = item.timestampText {
                            Text(timestampText)
                                .font(.footnote)
                                .foregroundStyle(AppColors.textSecondary)
                                .lineLimit(1)
                        }

                        if item.isUnsettled {
                            Circle()
                                .fill(AppColors.textPrimary)
                                .frame(width: 8, height: 8)
                        }
                    }
                }

                if let amountText = item.amountText {
                    VStack(alignment: .trailing, spacing: 1) {
                        Text(amountText)
                            .font(.body.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)

                        if let directionText = item.directionText {
                            Text(directionText)
                                .font(.footnote)
                                .foregroundStyle(AppColors.textSecondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }

    private var accessibilityDescription: String {
        var parts = [item.title, item.typeLabel, item.subtitle]
        if let directionText = item.directionText, let amountText = item.amountText {
            parts.append("\(directionText) \(amountText)")
        }
        if let timestampText = item.timestampText {
            parts.append(timestampText)
        }
        if item.isUnsettled {
            parts.append("chats_unsettled_indicator".localized)
        }
        return parts.joined(separator: ", ")
    }
}

private struct ChatsEmptyRow: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button(action: action) {
                Label(buttonTitle, systemImage: "plus")
                    .font(.headline)
            }
            .buttonStyle(.appPrimary())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AppSpacing.small)
    }
}

private struct ChatsLoadingRow: View {
    let title: String

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            ProgressView()
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AppSpacing.medium)
        .accessibilityElement(children: .combine)
    }
}

struct ChatsStatusCard: View {
    let icon: String
    let text: String
    let tint: Color
    // Optional in-place recovery: failure banners must never be dead ends.
    var onRetry: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            Label {
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(tint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            if let onRetry {
                Button(action: onRetry) {
                    Text("retry".localized)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, onRetry == nil ? AppSpacing.small : 0)
    }
}
