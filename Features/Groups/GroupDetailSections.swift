import SwiftUI

struct GroupDetailContent: View {
    let snapshot: GroupProfileSnapshot
    let members: [GroupMember]
    let isRefreshing: Bool
    let errorMessage: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 16) {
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

            GroupProfileStatGrid(
                items: [
                    GroupProfileStatItem(title: "label_members".localized, value: "\(snapshot.memberCount)"),
                    GroupProfileStatItem(title: "label_expenses".localized, value: "\(snapshot.expenseCount)"),
                    GroupProfileStatItem(title: "label_open_debts".localized, value: "\(snapshot.openDebtsCount)"),
                    GroupProfileStatItem(title: "label_bundles".localized, value: "\(snapshot.bundleCount)")
                ]
            )

            GroupProfileOverviewCard(
                totalSpendText: snapshot.totalSpendText,
                netText: snapshot.netText,
                netTone: netTone(for: snapshot.netAmountMinorUnits)
            )

            GroupProfileSectionHeader(
                title: "label_members".localized,
                subtitle: String(format: "subtitle_members_count".localized, snapshot.memberCount)
            )

            if members.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "person.3")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                    Text("label_no_members".localized)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .chatCardStyle(cornerRadius: 20)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(members) { member in
                        GroupProfileMemberRow(member: member)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 24)
    }

    private func netTone(for netAmountMinorUnits: Int) -> MoneyChatContextTone {
        if netAmountMinorUnits > 0 {
            return .positive
        }
        if netAmountMinorUnits < 0 {
            return .caution
        }
        return .neutral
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

        HStack(alignment: .center, spacing: 10) {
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
        .padding(12)
        .background(palette.surfaceAlt)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct GroupProfileHeaderCard: View {
    let snapshot: GroupProfileSnapshot
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 56, height: 56)
                    .overlay(
                        Circle()
                            .stroke(palette.border, lineWidth: 1)
                    )
                Text(snapshot.initials)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(snapshot.title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(snapshot.description)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)

                Text(String(format: "label_created".localized, snapshot.createdAtText))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text(snapshot.statusText.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(snapshot.isArchived ? Color.secondary : AppColors.success)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(palette.surfaceAlt)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(palette.border, lineWidth: 1)
                )
        }
        .padding(16)
        .chatCardStyle(cornerRadius: 22)
    }
}

private struct GroupProfileStatItem {
    let title: String
    let value: String
}

private struct GroupProfileStatGrid: View {
    let items: [GroupProfileStatItem]
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                    Text(item.value)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .chatCardStyle(cornerRadius: 16)
            }
        }
    }
}

private struct GroupProfileOverviewCard: View {
    let totalSpendText: String
    let netText: String
    let netTone: MoneyChatContextTone
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("label_overview".localized)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.primary)
                Spacer()
            }

            HStack {
                Text("label_total_spent".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Text(totalSpendText)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
            }

            HStack {
                Text("label_your_net_position".localized)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Text(netText)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(netTone.accent)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 20)
    }
}

private struct GroupProfileSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
    }
}

private struct GroupProfileMemberRow: View {
    let member: GroupMember
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let presentation = GroupMemberPresentation(member: member)

        HStack(spacing: 12) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 40, height: 40)
                .overlay(
                    Text(presentation.initials)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.primary)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(presentation.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(presentation.userIdText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(presentation.roleText)
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1)
                    .foregroundStyle(.primary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(palette.surfaceAlt)
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(palette.border, lineWidth: 1)
                    )

                Text(presentation.statusText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}
