import SwiftUI

struct ChatsView: View {
    private struct ChatListSummary {
        let text: String
        let color: Color
    }

    @Binding var hideBottomButtons: Bool
    @StateObject private var groupsViewModel = GroupsViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @State private var showContacts = false
    @State private var showCreateGroup = false
    @State private var hasLoadedChats = false
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 20) {
                    ChatsOverviewCard(
                        title: "money_chats_title".localized,
                        subtitle: totalChatCount == 0
                            ? "start_chat_hint".localized
                            : String(format: "chats_status_format".localized, totalChatCount, unsettledChatCount),
                        metric: unsettledChatCount == 0 ? "all_settled".localized : String(format: "open_chats_count".localized, unsettledChatCount),
                        metricColor: unsettledChatCount == 0 ? AppColors.success : AppColors.warning
                    )

                    ChatsSectionHeader(title: "section_direct_messages".localized, subtitle: "direct_messages_subtitle".localized)

                    if pairsViewModel.isLoading && pairsViewModel.pairs.isEmpty {
                        ChatsLoadingCard(title: "loading_direct_chats".localized)
                    } else if pairsViewModel.pairs.isEmpty {
                        ChatsEmptyCard(
                            title: "no_direct_chats".localized,
                            subtitle: "start_chat_desc".localized,
                            buttonTitle: "start_chat_button".localized,
                            action: { showContacts = true }
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(pairsViewModel.pairs) { pair in
                                let summary = pairSummary(for: pair)
                                NavigationLink(
                                    destination: PairChatView(pairId: pair.id)
                                        .onAppear { hideBottomButtons = true }
                                        .onDisappear { hideBottomButtons = false }
                                ) {
                                    MoneyConversationListRow(
                                        avatar: initials(from: pairDisplayName(pair)),
                                        title: pairDisplayName(pair),
                                        subtitle: summary.text,
                                        subtitleColor: summary.color,
                                        typeLabel: "type_pair".localized,
                                        typeColor: Color(hex: "3B82F6")
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    ChatsSectionHeader(title: "section_group_chats".localized, subtitle: "group_chats_subtitle".localized)

                    if groupsViewModel.isLoading && groupsViewModel.groups.isEmpty {
                        ChatsLoadingCard(title: "loading_group_chats".localized)
                    } else if groupsViewModel.groups.isEmpty {
                        ChatsEmptyCard(
                            title: "no_groups_yet".localized,
                            subtitle: "create_group_desc".localized,
                            buttonTitle: "create_group_button".localized,
                            action: { showCreateGroup = true }
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(groupsViewModel.groups) { group in
                                let summary = groupSummary(for: group)
                                NavigationLink(
                                    destination: GroupDetailChatView(groupId: group.id)
                                        .onAppear { hideBottomButtons = true }
                                        .onDisappear { hideBottomButtons = false }
                                ) {
                                    MoneyConversationListRow(
                                        avatar: initials(from: group.title),
                                        title: group.title,
                                        subtitle: summary.text,
                                        subtitleColor: summary.color,
                                        typeLabel: "type_group".localized,
                                        typeColor: Color(hex: "10B981")
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("chats_title".localized)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showContacts = true
                    } label: {
                        Label("new_direct_chat".localized, systemImage: "person.crop.circle.badge.plus")
                    }

                    Button {
                        showCreateGroup = true
                    } label: {
                        Label("new_group_chat".localized, systemImage: "person.3.fill")
                    }
                } label: {
                    Image(systemName: "plus")
                        .foregroundStyle(.primary)
                }
            }
        }
        .navigationDestination(isPresented: $showCreateGroup) {
            CreateGroupView(viewModel: groupsViewModel)
        }
        .background(
            NavigationLink(
                destination: ContactsView(),
                isActive: $showContacts,
                label: { EmptyView() }
            )
        )
        .task {
            guard !hasLoadedChats else { return }
            hasLoadedChats = true
            await loadChats(forceRefresh: false)
        }
        .refreshable {
            await loadChats(forceRefresh: true)
        }
        .onChange(of: showContacts) { isActive in
            guard !isActive else { return }
            Task {
                await pairsViewModel.fetchPairs(forceRefresh: true)
            }
        }
        .onAppear {
            hideBottomButtons = false
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active, hasLoadedChats {
                Task { await loadChats(forceRefresh: true) }
            }
        }
    }

    private func loadChats(forceRefresh: Bool) async {
        async let groupsTask: Void = groupsViewModel.fetchGroups(forceRefresh: forceRefresh)
        async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: forceRefresh)
        _ = await (groupsTask, pairsTask)
    }

    private func pairDisplayName(_ pair: Pair) -> String {
        if let name = cleanedName(pair.other?.fullName) {
            return name
        }

        if let users = pair.users {
            if let currentUserId = appState.currentUser?.id,
               let otherName = users.first(where: { $0.id != currentUserId }).flatMap({ cleanedName($0.fullName) }) {
                return otherName
            }

            if let firstNamed = users.compactMap({ cleanedName($0.fullName) }).first {
                return firstNamed
            }
        }

        if let currentUserId = appState.currentUser?.id {
            if let otherId = [pair.userMinId, pair.userMaxId].compactMap({ $0 }).first(where: { $0 != currentUserId }) {
                return String(format: "user_id_format".localized, otherId)
            }
        }

        if let knownId = pair.userMinId ?? pair.userMaxId {
            return String(format: "user_id_format".localized, knownId)
        }

        return "user_default_name".localized
    }

    private func cleanedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func pairSummary(for pair: Pair) -> ChatListSummary {
        if let summaryByCurrency = summaryByCurrency(
            takes: pair.currentUserTakesByCurrency,
            owes: pair.currentUserOwesByCurrency
        ) {
            return summaryByCurrency
        }

        let fallback = ChatListSummary(
            text: "chat_default_description".localized,
            color: .secondary
        )
        guard let balance = pairBalance(for: pair) else { return fallback }
        return summaryFromBalance(balance)
    }

    private func groupSummary(for group: AppGroup) -> ChatListSummary {
        if let summaryByCurrency = summaryByCurrency(
            takes: group.currentUserTakesByCurrency,
            owes: group.currentUserOwesByCurrency
        ) {
            return summaryByCurrency
        }

        let fallback = ChatListSummary(
            text: group.description ?? "chat_default_description".localized,
            color: .secondary
        )
        guard let balance = groupBalance(for: group) else { return fallback }
        return summaryFromBalance(balance)
    }

    private func pairBalance(for pair: Pair) -> (owes: Int, gets: Int)? {
        if let cached = pairsViewModel.balanceByPairId[pair.id] {
            return cached
        }
        return makeBalance(owes: pair.currentUserOwesSum, gets: pair.currentUserTakesSum)
    }

    private func groupBalance(for group: AppGroup) -> (owes: Int, gets: Int)? {
        if let cached = groupsViewModel.balanceByGroupId[group.id] {
            return cached
        }
        return makeBalance(
            owes: group.currentUserOwesSum ?? group.currentUserObligations?.owes,
            gets: group.currentUserTakesSum ?? group.currentUserObligations?.takes
        )
    }

    private func makeBalance(owes: Int?, gets: Int?) -> (owes: Int, gets: Int)? {
        guard owes != nil || gets != nil else { return nil }
        return (max(owes ?? 0, 0), max(gets ?? 0, 0))
    }

    private func summaryFromBalance(_ balance: (owes: Int, gets: Int)) -> ChatListSummary {
        let net = balance.gets - balance.owes
        if net > 0 {
            return ChatListSummary(
                text: String(format: "you_get_format".localized, formatMinorCurrency(net)),
                color: AppColors.success
            )
        }
        if net < 0 {
            return ChatListSummary(
                text: String(format: "you_owe".localized, formatMinorCurrency(-net)),
                color: AppColors.error
            )
        }
        return ChatListSummary(text: "settled".localized, color: .secondary)
    }

    private func summaryByCurrency(
        takes: [String: Int]?,
        owes: [String: Int]?
    ) -> ChatListSummary? {
        let takes = takes ?? [:]
        let owes = owes ?? [:]
        guard !takes.isEmpty || !owes.isEmpty else { return nil }

        var netByCurrency: [String: Int] = [:]

        for (code, amount) in takes where amount != 0 {
            netByCurrency[code, default: 0] += amount
        }

        for (code, amount) in owes where amount != 0 {
            netByCurrency[code, default: 0] -= amount
        }

        netByCurrency = netByCurrency.filter { $0.value != 0 }
        guard !netByCurrency.isEmpty else {
            return ChatListSummary(text: "settled".localized, color: .secondary)
        }

        let positives = netByCurrency.filter { $0.value > 0 }
        let negatives = netByCurrency.filter { $0.value < 0 }

        if negatives.isEmpty {
            return ChatListSummary(
                text: String(format: "you_get_format".localized, unsignedCurrencySummary(from: positives)),
                color: AppColors.success
            )
        }

        if positives.isEmpty {
            return ChatListSummary(
                text: String(format: "you_owe".localized, unsignedCurrencySummary(from: negatives)),
                color: AppColors.error
            )
        }

        return ChatListSummary(
            text: signedCurrencySummary(from: netByCurrency),
            color: .secondary
        )
    }

    private func unsignedCurrencySummary(from amountsByCurrency: [String: Int]) -> String {
        amountsByCurrency
            .sorted { lhs, rhs in
                currencyCodeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
            }
            .joined(separator: " + ")
    }

    private func signedCurrencySummary(from amountsByCurrency: [String: Int]) -> String {
        amountsByCurrency
            .sorted { lhs, rhs in
                currencyCodeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                let sign = amount > 0 ? "+" : "-"
                let text = MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
                return "\(sign)\(text)"
            }
            .joined(separator: " • ")
    }

    private func currencyCodeSort(_ lhs: String, _ rhs: String) -> Bool {
        func rank(_ code: String) -> Int {
            switch code {
            case "USD":
                return 0
            case "UZS":
                return 1
            default:
                return 2
            }
        }

        let lhsRank = rank(lhs)
        let rhsRank = rank(rhs)
        if lhsRank != rhsRank {
            return lhsRank < rhsRank
        }

        return lhs.localizedCaseInsensitiveCompare(rhs) == .orderedAscending
    }

    private func formatMinorCurrency(_ minorAmount: Int) -> String {
        MoneyCodec.currencyString(fromMinorUnits: minorAmount)
    }

    private var totalChatCount: Int {
        pairsViewModel.pairs.count + groupsViewModel.groups.count
    }

    private var unsettledChatCount: Int {
        let unsettledPairs = pairsViewModel.pairs.filter { pair in
            guard let balance = pairBalance(for: pair) else { return false }
            return balance.owes != balance.gets
        }.count

        let unsettledGroups = groupsViewModel.groups.filter { group in
            guard let balance = groupBalance(for: group) else { return false }
            return balance.owes != balance.gets
        }.count

        return unsettledPairs + unsettledGroups
    }
}

private struct ChatsOverviewCard: View {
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
                    .fill(Color(hex: "3B82F6").opacity(0.18))
                    .frame(width: 44, height: 44)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color(hex: "3B82F6"))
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
                .background(metricColor.opacity(0.15))
                .clipShape(Capsule())
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 20)
    }
}

private struct ChatsSectionHeader: View {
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
                .foregroundStyle(.secondary)

            Button(action: action) {
                HStack(spacing: 8) {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16, weight: .semibold))
                    Text(buttonTitle)
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundStyle(.white)
                .frame(height: 40)
                .padding(.horizontal, 16)
                .background(
                    LinearGradient(
                        colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(Capsule())
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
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
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
    }
}

private func initials(from name: String) -> String {
    let words = name.split(separator: " ")
    if let first = words.first?.first {
        if words.count > 1, let second = words.last?.first {
            return "\(first)\(second)".uppercased()
        }
        return String(first).uppercased()
    }
    return "?"
}
