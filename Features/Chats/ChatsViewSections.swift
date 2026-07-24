import SwiftUI

struct ChatsConversationSection: View {
    let title: String
    let loadingTitle: String
    let emptyTitle: String
    let emptySubtitle: String
    let emptyButtonTitle: String
    let emptySecondaryButtonTitle: String
    let items: [ChatsConversationRowItem]
    let isLoading: Bool
    var hasLoadError: Bool = false
    var onRetry: (() -> Void)? = nil
    let emptyAction: () -> Void
    let emptySecondaryAction: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // A populated list needs no in-content header: the large nav title
            // already names the screen, and a bare trailing count reads as an
            // unexplained alert in a debt app. The header returns only for the
            // states that have no rows to speak for themselves.
            if items.isEmpty {
                AppSectionHeader(title: title)
            }

            if isLoading && items.isEmpty {
                ChatsLoadingRow(title: loadingTitle)
                    .padding(AppSpacing.large)
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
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
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else if items.isEmpty {
                // Same empty-state vocabulary as Activity, Home and the money
                // threads: tinted-circle glyph, centered title, capped subtitle.
                // Chats keeps its two routes underneath because it is where the
                // app's first conversation is actually born.
                ChatsEmptyRow(
                    title: emptyTitle,
                    subtitle: emptySubtitle,
                    buttonTitle: emptyButtonTitle,
                    secondaryButtonTitle: emptySecondaryButtonTitle,
                    action: emptyAction,
                    secondaryAction: emptySecondaryAction
                )
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        NavigationLink(destination: destinationView(for: item.destination)) {
                            ChatsConversationRow(item: item)
                        }
                        .buttonStyle(.plain)

                        if index < items.count - 1 {
                            // Derived from the row's own metrics so the rule
                            // underlines the title column instead of cutting
                            // into the avatar at a magic 78pt.
                            AppRowSeparator(
                                leadingInset: AppRowSeparator.textColumnInset(
                                    rowPadding: AppSpacing.large,
                                    glyphSize: ChatsConversationRow.avatarBaseSize,
                                    gap: AppSpacing.medium
                                )
                            )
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

private struct ChatsConversationRow: View {
    /// The unscaled avatar diameter. The separator inset is derived from it,
    /// so the two must read the same number.
    static let avatarBaseSize: CGFloat = 58

    let item: ChatsConversationRowItem

    // The whole avatar cluster grows with the user's text size: initials use a
    // scaling text style, so a frozen circle crowds them at the first step and
    // the pair/group badge — the only visual type cue — stays sub-legible.
    @ScaledMetric(relativeTo: .body) private var avatarSize: CGFloat = ChatsConversationRow.avatarBaseSize
    @ScaledMetric(relativeTo: .body) private var badgeSize: CGFloat = 22

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: item.title, size: avatarSize)
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: item.typeIcon)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .frame(width: badgeSize, height: badgeSize)
                        .background(AppColors.primary, in: Circle())
                        .overlay(Circle().stroke(AppColors.surface, lineWidth: 2))
                }
                .accessibilityHidden(true)

            // Below AppSpacing.xSmall the scale is typographic, not layout:
            // this directory uses 2 inside a text stack and 4 between adjacent
            // labels, so no third in-between value can drift in.
            VStack(alignment: .leading, spacing: 2) {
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
                    HStack(spacing: 4) {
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
                    VStack(alignment: .trailing, spacing: 2) {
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
    let secondaryButtonTitle: String
    let action: () -> Void
    let secondaryAction: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            AppEmptyState(
                systemImage: "bubble.left.and.bubble.right.fill",
                title: title,
                subtitle: subtitle
            )

            // The copy offers two routes, so the card does too: the toolbar "+"
            // menu was previously the only way to reach group creation.
            VStack(spacing: AppSpacing.small) {
                Button(buttonTitle, action: action)
                    .font(.headline)
                    .buttonStyle(.appPrimary())

                Button(secondaryButtonTitle, action: secondaryAction)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .frame(maxWidth: .infinity)
                    .appMinimumHitTarget()
            }
            .padding(.horizontal, AppSpacing.large)
            .padding(.bottom, AppSpacing.large)
        }
        .frame(maxWidth: .infinity)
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
