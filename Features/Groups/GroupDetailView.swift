import SwiftUI

struct GroupDetailView: View {
    let groupId: Int
    @StateObject private var viewModel: GroupDetailViewModel
    @Environment(\.colorScheme) private var colorScheme
    private let shouldAutoLoadGroupDetails: Bool

    init(groupId: Int) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        self.shouldAutoLoadGroupDetails = true
    }

    @MainActor
    init(groupId: Int, viewModel: GroupDetailViewModel, shouldAutoLoadGroupDetails: Bool) {
        self.groupId = groupId
        _viewModel = StateObject(wrappedValue: viewModel)
        self.shouldAutoLoadGroupDetails = shouldAutoLoadGroupDetails
    }

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var groupTitle: String {
        viewModel.group?.title ?? "label_group".localized
    }

    private var groupDescription: String {
        let value = viewModel.group?.description?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (value?.isEmpty == false) ? value! : "no_description".localized
    }

    private var groupInitials: String {
        let words = groupTitle.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private var statusText: String {
        viewModel.group?.status.title ?? "status_active".localized
    }

    private var statusColor: Color {
        switch viewModel.group?.status {
        case .archived:
            return .secondary
        default:
            return AppColors.success
        }
    }

    private var createdAtText: String {
        guard let isoString = viewModel.group?.createdAt,
              let date = ISO8601DateFormatter().date(from: isoString) else {
            return "unknown".localized
        }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }

    private var netAmount: Int {
        let takes = max(viewModel.group?.currentUserTakesSum ?? viewModel.group?.currentUserObligations?.takes ?? 0, 0)
        let owes = max(viewModel.group?.currentUserOwesSum ?? viewModel.group?.currentUserObligations?.owes ?? 0, 0)
        return takes - owes
    }

    private var totalSpend: Int {
        viewModel.expenses.reduce(0) { $0 + $1.totalPaid }
    }

    private var openDebtsCount: Int {
        viewModel.debts.filter { $0.status == .draft || $0.status == .active }.count
    }

    var body: some View {
        ZStack {
            ChatBackground()

            if viewModel.isLoading && viewModel.group == nil {
                ProgressView()
                    .tint(.primary)
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        GroupProfileHeaderCard(
                            initials: groupInitials,
                            title: groupTitle,
                            description: groupDescription,
                            createdAt: createdAtText,
                            statusText: statusText,
                            statusColor: statusColor
                        )

                        if viewModel.isLoading && viewModel.group != nil {
                            GroupProfileStatusCard(
                                icon: "arrow.clockwise",
                                tint: AppColors.primary,
                                message: "group_profile_refreshing".localized,
                                showsProgress: true
                            )
                        }

                        if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                            GroupProfileStatusCard(
                                icon: "exclamationmark.triangle.fill",
                                tint: AppColors.error,
                                message: errorMessage
                            )
                        }

                        GroupProfileStatGrid(
                            items: [
                                GroupProfileStatItem(title: "label_members".localized, value: "\(viewModel.members.count)"),
                                GroupProfileStatItem(title: "label_expenses".localized, value: "\(viewModel.expenses.count)"),
                                GroupProfileStatItem(title: "label_open_debts".localized, value: "\(openDebtsCount)"),
                                GroupProfileStatItem(title: "label_bundles".localized, value: "\(viewModel.bundles.count)")
                            ]
                        )

                        GroupProfileOverviewCard(
                            totalSpendText: MoneyCodec.currencyString(fromMinorUnits: totalSpend),
                            netText: netAmount == 0 ? "label_settled".localized : MoneyCodec.currencyString(fromMinorUnits: abs(netAmount)),
                            netTone: netAmount > 0 ? .positive : (netAmount < 0 ? .caution : .neutral)
                        )

                        GroupProfileSectionHeader(
                            title: "label_members".localized,
                            subtitle: String(format: "subtitle_members_count".localized, viewModel.members.count)
                        )

                        if viewModel.members.isEmpty {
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
                                ForEach(viewModel.members) { member in
                                    GroupProfileMemberRow(member: member)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("label_group_profile".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            guard shouldAutoLoadGroupDetails else { return }
            await viewModel.fetchGroupDetails()
        }
        .refreshable {
            await viewModel.fetchGroupDetails()
        }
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
    let initials: String
    let title: String
    let description: String
    let createdAt: String
    let statusText: String
    let statusColor: Color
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
                Text(initials)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(description)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(3)

                Text(String(format: "label_created".localized, createdAt))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Text(statusText.uppercased())
                .font(.system(size: 9, weight: .bold))
                .tracking(1)
                .foregroundStyle(statusColor)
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

    private var displayName: String {
        if let resolved = member.resolvedFullName {
            return resolved
        }
        return String(format: "label_user_id".localized, member.userId)
    }

    private var initials: String {
        let words = displayName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    private var statusText: String {
        switch member.status {
        case .invited:
            return "status_invited".localized
        case .active:
            return "status_active".localized
        case .left:
            return "status_left".localized
        case .removed:
            return "status_removed".localized
        }
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(spacing: 12) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 40, height: 40)
                .overlay(
                    Text(initials)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.primary)
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(String(format: "label_user_id".localized, member.userId))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(member.role.title.uppercased())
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

                Text(statusText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }
}
