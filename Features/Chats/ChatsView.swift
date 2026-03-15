import SwiftUI

struct ChatsView: View {
    private struct ChatListSummary {
        let text: String
        let color: Color
    }

    private struct ChatNavigationTarget: Identifiable, Hashable {
        let id: UUID
        let route: PushNotificationRoute
    }

    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @State private var showContacts = false
    @State private var showCreateGroup = false
    @State private var navigationTarget: ChatNavigationTarget?
    @State private var hasLoadedChats = false
    @State private var realtimeReloadTask: Task<Void, Never>?
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    private let shouldAutoLoad: Bool

    @MainActor
    init(shouldAutoLoad: Bool = true) {
        self.init(
            groupsViewModel: GroupsViewModel(),
            pairsViewModel: PairsViewModel(),
            shouldAutoLoad: shouldAutoLoad
        )
    }

    @MainActor
    init(
        groupsViewModel: GroupsViewModel,
        pairsViewModel: PairsViewModel,
        shouldAutoLoad: Bool = true
    ) {
        _groupsViewModel = StateObject(wrappedValue: groupsViewModel)
        _pairsViewModel = StateObject(wrappedValue: pairsViewModel)
        self.shouldAutoLoad = shouldAutoLoad
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let chatErrors = chatErrorMessages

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

                    ForEach(chatErrors, id: \.self) { errorMessage in
                        ChatsStatusCard(
                            icon: "exclamationmark.triangle.fill",
                            text: errorMessage,
                            tint: AppColors.error
                        )
                    }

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
                                ) {
                                    MoneyConversationListRow(
                                        avatar: MoneyChatFormatSupport.initials(from: pairDisplayName(pair)),
                                        title: pairDisplayName(pair),
                                        subtitle: summary.text,
                                        subtitleColor: summary.color,
                                        typeLabel: "type_pair".localized,
                                        typeColor: AppColors.primary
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
                                ) {
                                    MoneyConversationListRow(
                                        avatar: MoneyChatFormatSupport.initials(from: group.title),
                                        title: group.title,
                                        subtitle: summary.text,
                                        subtitleColor: summary.color,
                                        typeLabel: "type_group".localized,
                                        typeColor: AppColors.primary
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
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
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
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .appToolbarGlassIconStyle()
                }
                .buttonStyle(.plain)
            }
        }
        .navigationDestination(isPresented: $showCreateGroup) {
            CreateGroupView(viewModel: groupsViewModel)
        }
        .navigationDestination(isPresented: $showContacts) {
            ContactsView()
        }
        .navigationDestination(
            isPresented: Binding(
                get: { navigationTarget != nil },
                set: { isPresented in
                    if !isPresented {
                        navigationTarget = nil
                    }
                }
            )
        ) {
            pendingNavigationDestination
        }
        .task {
            guard shouldAutoLoad else { return }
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
                await loadChats(forceRefresh: true)
            }
        }
        .onAppear {
            appState.setActivePushRoutingContext(nil)
            handlePendingNavigation()
            if hasLoadedChats {
                scheduleDebouncedReload()
            }
        }
        .onDisappear {
            realtimeReloadTask?.cancel()
            realtimeReloadTask = nil
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active, hasLoadedChats {
                Task { await loadChats(forceRefresh: true) }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .realtimeScopeUpdated)) { _ in
            guard hasLoadedChats else { return }
            scheduleDebouncedReload()
        }
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            handlePendingNavigation()
        }
    }

    private func loadChats(forceRefresh: Bool) async {
        async let groupsTask: Void = groupsViewModel.fetchGroups(forceRefresh: forceRefresh)
        async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: forceRefresh)
        _ = await (groupsTask, pairsTask)
    }

    private func scheduleDebouncedReload() {
        realtimeReloadTask?.cancel()
        realtimeReloadTask = Task {
            do {
                try await Task.sleep(nanoseconds: 300_000_000)
            } catch {
                return
            }
            if Task.isCancelled { return }
            await loadChats(forceRefresh: true)
        }
    }

    private func handlePendingNavigation() {
        guard let pendingChatNavigation = appState.pendingChatNavigation else { return }
        guard appState.activePushRoutingContext != pendingChatNavigation.context else { return }

        navigationTarget = ChatNavigationTarget(
            id: pendingChatNavigation.id,
            route: pendingChatNavigation.route
        )
        appState.consumePendingChatNavigation(id: pendingChatNavigation.id)
    }

    @ViewBuilder
    private var pendingNavigationDestination: some View {
        switch navigationTarget?.route.context {
        case .pair(let pairId):
            PairChatView(
                pairId: pairId,
                initialPushRoute: navigationTarget?.route
            )
        case .group(let groupId):
            GroupDetailChatView(
                groupId: groupId,
                initialPushRoute: navigationTarget?.route
            )
        case .none:
            EmptyView()
        }
    }

    private func pairDisplayName(_ pair: Pair) -> String {
        MoneyChatFormatSupport.pairDisplayName(
            pair,
            currentUserId: appState.currentUser?.id
        )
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

        let netByCurrency = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takes,
            owesByCurrency: owes
        )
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

        let oweText = String(
            format: "you_owe".localized,
            unsignedCurrencySummary(from: negatives)
        )
        let getText = String(
            format: "you_get_format".localized,
            unsignedCurrencySummary(from: positives)
        )

        return ChatListSummary(
            text: "\(oweText) • \(getText)",
            color: AppColors.error
        )
    }

    private func unsignedCurrencySummary(from amountsByCurrency: [String: Int]) -> String {
        amountsByCurrency
            .sorted { lhs, rhs in
                CurrencyDisplaySupport.codeSort(lhs.key, rhs.key)
            }
            .map { code, amount in
                MoneyCodec.currencyString(fromMinorUnits: Swift.abs(amount), code: code)
            }
            .joined(separator: " + ")
    }

    private func formatMinorCurrency(_ minorAmount: Int) -> String {
        MoneyCodec.currencyString(fromMinorUnits: minorAmount)
    }

    private var totalChatCount: Int {
        pairsViewModel.pairs.count + groupsViewModel.groups.count
    }

    private var chatErrorMessages: [String] {
        [pairsViewModel.errorMessage, groupsViewModel.errorMessage]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .uniquedPreservingOrder()
    }

    private var unsettledChatCount: Int {
        let unsettledPairs = pairsViewModel.pairs.filter { pair in
            if hasUnsettledCurrencyBalance(
                takes: pair.currentUserTakesByCurrency,
                owes: pair.currentUserOwesByCurrency
            ) {
                return true
            }
            guard let balance = pairBalance(for: pair) else { return false }
            return balance.owes != balance.gets
        }.count

        let unsettledGroups = groupsViewModel.groups.filter { group in
            if hasUnsettledCurrencyBalance(
                takes: group.currentUserTakesByCurrency,
                owes: group.currentUserOwesByCurrency
            ) {
                return true
            }
            guard let balance = groupBalance(for: group) else { return false }
            return balance.owes != balance.gets
        }.count

        return unsettledPairs + unsettledGroups
    }

    private func hasUnsettledCurrencyBalance(
        takes: [String: Int]?,
        owes: [String: Int]?
    ) -> Bool {
        let netByCurrency = MoneyChatBalanceSupport.netByCurrency(
            takesByCurrency: takes ?? [:],
            owesByCurrency: owes ?? [:]
        )
        return !netByCurrency.isEmpty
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
                    .fill(palette.surfaceAlt)
                    .frame(width: 44, height: 44)
                    .overlay(
                        Circle()
                            .stroke(palette.border, lineWidth: 1)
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
                .background(palette.surfaceAlt)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(palette.border, lineWidth: 1)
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
                .foregroundStyle(AppColors.background)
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

private struct ChatsStatusCard: View {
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
