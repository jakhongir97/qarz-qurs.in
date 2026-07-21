import SwiftUI

struct GroupDetailContent: View {
    let snapshot: GroupProfileSnapshot
    let members: [GroupMember]
    let isRefreshing: Bool
    let errorMessage: String?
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
                    message: errorMessage
                )
            }

            GroupProfileSectionHeader(
                title: "label_members".localized,
                subtitle: String(format: "subtitle_members_count".localized, snapshot.memberCount)
            )

            if members.isEmpty {
                VStack(spacing: AppSpacing.small) {
                    Image(systemName: "person.3")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text("label_no_members".localized)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.xxLarge)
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

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .center, spacing: AppSpacing.small) {
            if showsProgress {
                ProgressView()
                    .tint(tint)
            } else {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(tint)
            }

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: AppSpacing.large) {
            HStack(spacing: AppSpacing.medium) {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary)
                    .frame(width: AppIconSize.large, height: AppIconSize.large)
                    .overlay {
                        Text(snapshot.initials)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                    }

                VStack(alignment: .leading, spacing: 2) {
                    Label(
                        snapshot.statusText,
                        systemImage: snapshot.isArchived ? "archivebox" : "checkmark.circle.fill"
                    )
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)

                    Text(String(format: "label_created_format".localized, snapshot.createdAtText))
                        .font(.caption)
                        .foregroundStyle(palette.textSecondary)
                }

                Spacer(minLength: AppSpacing.small)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                Text(snapshot.title)
                    .font(.largeTitle.weight(.bold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(snapshot.description)
                    .font(.body)
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("label_your_net_position".localized)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(palette.textSecondary)

                Text(snapshot.netText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.68)
            }

            Divider()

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
                .foregroundStyle(palette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.xLarge, shadow: .raised)
    }
}

private struct GroupProfileMetric: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GroupProfileSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                        .font(.system(size: 13, weight: .bold))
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
