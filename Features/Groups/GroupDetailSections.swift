import SwiftUI

struct GroupDetailContent: View {
    let groupId: Int
    let snapshot: GroupProfileSnapshot
    let members: [GroupMember]
    let isRefreshing: Bool
    let errorMessage: String?
    let groupViewModel: GroupDetailViewModel
    var onRetry: (() -> Void)? = nil
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xxLarge) {
            GroupProfileHeaderCard(snapshot: snapshot)

            if isRefreshing {
                GroupProfileStatusCard(
                    icon: "arrow.clockwise",
                    tint: AppColors.primary,
                    message: "group_profile_refreshing".localized,
                    showsProgress: true
                )
            }

            if let errorMessage, !errorMessage.isEmpty {
                GroupProfileStatusCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage,
                    actionTitle: onRetry == nil ? nil : "retry".localized,
                    action: onRetry
                )
            }

            GroupProfileSectionHeader(
                title: "label_members".localized,
                // An empty group already says "no members yet" inside the
                // card; a "0 people" subtitle would state the same fact twice.
                subtitle: members.isEmpty
                    ? nil
                    : String(format: "subtitle_members_count".localized, snapshot.memberCount)
            )

            if members.isEmpty {
                // Inviting people is the single most important next step for a
                // fresh group, so the empty card carries the action itself.
                VStack(spacing: AppSpacing.small) {
                    Image(systemName: "person.3")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityHidden(true)
                    Text("label_no_members_yet".localized)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text("subtitle_no_members_yet".localized)
                        .font(.footnote)
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)

                    if !snapshot.isArchived {
                        NavigationLink(
                            destination: AddMembersView(groupId: groupId, groupViewModel: groupViewModel)
                        ) {
                            Label("button_invite_members".localized, systemImage: "person.badge.plus")
                                .font(.subheadline.weight(.bold))
                        }
                        .buttonStyle(.appPrimary())
                        .padding(.top, AppSpacing.xSmall)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, AppSpacing.large)
                .padding(.vertical, AppSpacing.xLarge)
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                        GroupProfileMemberRow(member: member)

                        if index < members.count - 1 {
                            Divider()
                                .padding(.leading, 64)
                                .padding(.trailing, AppSpacing.medium)
                        }
                    }
                }
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }
        }
        .padding(.horizontal, AppSpacing.large)
        .padding(.top, AppSpacing.medium)
        .padding(.bottom, AppSpacing.xxLarge)
    }

}

private struct GroupProfileStatusCard: View {
    let icon: String
    let tint: Color
    let message: String
    var showsProgress = false
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .center, spacing: AppSpacing.small) {
            if showsProgress {
                ProgressView()
                    .tint(tint)
            } else {
                Image(systemName: icon)
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(tint)
            }

            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)

            // An error the user cannot act on is a dead end; recovery must be
            // offered in place, not left to pull-to-refresh archaeology.
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(AppColors.primary)
                    .appMinimumHitTarget(AppIconSize.medium)
            }
        }
        .padding(AppSpacing.medium)
        .appSurface(
            cornerRadius: AppRadius.medium,
            shadow: .none,
            fill: palette.surfaceAlt,
            border: palette.border
        )
    }
}

private struct GroupProfileHeaderCard: View {
    let snapshot: GroupProfileSnapshot

    var body: some View {
        // The one dominant inverse financial surface of the screen — same
        // grammar as the Home hero: primary fill, onPrimary content. Light
        // mode gets the signature near-black anchor; dark mode gets the
        // inverse white card, so the boundary survives in both themes.
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            HStack(alignment: .center, spacing: AppSpacing.medium) {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.onPrimary)
                    .frame(width: AppIconSize.large, height: AppIconSize.large)
                    .overlay {
                        Text(snapshot.initials)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(AppColors.primary)
                    }

                // The nav bar already carries the group name; in the card it
                // is a compact identity row so the money stays the headline.
                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.title)
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary)
                        .lineLimit(2)

                    Label(
                        snapshot.statusText,
                        systemImage: snapshot.isArchived ? "archivebox" : "checkmark.circle.fill"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))

                    Text(String(format: "label_created_format".localized, snapshot.createdAtText))
                        .font(.caption)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                }

                Spacer(minLength: AppSpacing.small)
            }

            Text(snapshot.description)
                .font(.footnote)
                .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                Text("label_your_net_position".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))

                Text(snapshot.netText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(AppColors.onPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            ViewThatFits(in: .horizontal) {
                HStack(spacing: AppSpacing.xLarge) {
                    GroupProfileMetric(title: "label_total_spent".localized, value: snapshot.totalSpendText)
                    GroupProfileMetric(title: "label_members".localized, value: "\(snapshot.memberCount)")
                }

                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    GroupProfileMetric(title: "label_total_spent".localized, value: snapshot.totalSpendText)
                    GroupProfileMetric(title: "label_members".localized, value: "\(snapshot.memberCount)")
                }
            }

            Text("\(snapshot.expenseCount) \("label_expenses".localized.lowercased())  ·  \(snapshot.openDebtsCount) \("label_open_debts".localized.lowercased())  ·  \(snapshot.bundleCount) \("label_bundles".localized.lowercased())")
                .font(.subheadline)
                .foregroundStyle(AppColors.onPrimary.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
        .accessibilityElement(children: .combine)
    }
}

private struct GroupProfileMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.72))
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GroupProfileSectionHeader: View {
    let title: String
    var subtitle: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GroupProfileMemberRow: View {
    let member: GroupMember
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let presentation = GroupMemberPresentation(member: member)

        HStack(spacing: AppSpacing.medium) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .overlay(
                    Text(presentation.initials)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.primary)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(presentation.displayName)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(presentation.roleText)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 8)

            Text(presentation.statusText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.textSecondary)
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.medium)
        .contentShape(Rectangle())
    }
}
