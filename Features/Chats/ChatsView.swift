import SwiftUI

struct ChatsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme

    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    @State private var showContacts = false
    @State private var showCreateGroup = false
    @State private var navigationTarget: ChatNavigationTarget?
    @State private var hasLoadedChats = false
    @State private var realtimeReloadTask: Task<Void, Never>?
    @State private var pendingRealtimeReloadTargets: RealtimeListRefreshTarget = []
    @State private var isLoadingChats = false
    @State private var queuedReloadTargets: RealtimeListRefreshTarget = []
    @State private var queuedForceRefresh = false
    @State private var lastChatsLoadFinishedAt: Date?
    private let shouldAutoLoad: Bool
    private let automaticReloadThrottle: TimeInterval = 1.5

    private var overviewSubtitle: String {
        totalChatCount == 0
            ? "start_chat_hint".localized
            : String(format: "chats_status_format".localized, totalChatCount, unsettledChatCount)
    }

    private var overviewMetric: String {
        unsettledChatCount == 0
            ? "all_settled".localized
            : String(format: "open_chats_count".localized, unsettledChatCount)
    }

    private var overviewMetricColor: Color {
        unsettledChatCount == 0 ? AppColors.positiveStateAccent : AppColors.attentionAccent
    }

    private var pairItems: [ChatsConversationRowItem] {
        let currentUserId = appState.currentUser?.id
        return pairsViewModel.pairs.map { pair in
            ChatsListSupport.makePairRowItem(
                pair,
                currentUserId: currentUserId,
                cachedBalance: pairsViewModel.balanceByPairId[pair.id]
            )
        }
    }

    private var groupItems: [ChatsConversationRowItem] {
        return groupsViewModel.groups.map { group in
            ChatsListSupport.makeGroupRowItem(
                group,
                cachedBalance: groupsViewModel.balanceByGroupId[group.id]
            )
        }
    }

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

        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: AppSpacing.xLarge) {
                    ChatsOverviewCard(
                        title: "money_chats_title".localized,
                        subtitle: overviewSubtitle,
                        metric: overviewMetric,
                        metricColor: overviewMetricColor
                    )

                    ForEach(chatErrorMessages, id: \.self) { errorMessage in
                        ChatsStatusCard(
                            icon: "exclamationmark.triangle.fill",
                            text: errorMessage,
                            tint: AppColors.error
                        )
                    }

                    ChatsConversationSection(
                        title: "section_direct_messages".localized,
                        subtitle: "direct_messages_subtitle".localized,
                        loadingTitle: "loading_direct_chats".localized,
                        emptyTitle: "no_direct_chats".localized,
                        emptySubtitle: "start_chat_desc".localized,
                        emptyButtonTitle: "start_chat_button".localized,
                        items: pairItems,
                        isLoading: pairsViewModel.isLoading,
                        emptyAction: presentContacts
                    )

                    ChatsConversationSection(
                        title: "section_group_chats".localized,
                        subtitle: "group_chats_subtitle".localized,
                        loadingTitle: "loading_group_chats".localized,
                        emptyTitle: "no_groups_yet".localized,
                        emptySubtitle: "create_group_desc".localized,
                        emptyButtonTitle: "create_group_button".localized,
                        items: groupItems,
                        isLoading: groupsViewModel.isLoading,
                        emptyAction: presentCreateGroup
                    )
                }
                .padding(.horizontal, AppSpacing.large)
                .padding(.top, AppSpacing.medium)
                .padding(.bottom, AppSpacing.xxLarge)
            }
        }
        .navigationTitle("chats_title".localized)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button {
                        presentContacts()
                    } label: {
                        Label("new_direct_chat".localized, systemImage: "person.crop.circle.badge.plus")
                    }

                    Button {
                        presentCreateGroup()
                    } label: {
                        Label("new_group_chat".localized, systemImage: "person.3.fill")
                    }
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .appToolbarGlassIconStyle()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("new_chat_accessibility".localized)
            }
        }
        .navigationDestination(isPresented: $showCreateGroup) {
            CreateGroupView(viewModel: groupsViewModel)
        }
        .navigationDestination(isPresented: $showContacts) {
            ContactsView()
        }
        .navigationDestination(
            isPresented: pendingNavigationBinding
        ) {
            pendingNavigationDestination
        }
        .task {
            await ensureInitialLoad()
        }
        .refreshable {
            await refreshAllChats()
        }
        .onChange(of: showContacts, perform: handleContactsVisibilityChange)
        .onAppear(perform: handleAppear)
        .onDisappear(perform: handleDisappear)
        .onChange(of: scenePhase, perform: handleScenePhaseChange)
        .onReceive(NotificationCenter.default.publisher(for: .realtimeScopeUpdated), perform: handleRealtimeUpdate)
        .onChange(of: appState.pendingChatNavigation?.id) { _ in
            handlePendingNavigation()
        }
    }

    private var pendingNavigationBinding: Binding<Bool> {
        Binding(
            get: { navigationTarget != nil },
            set: { isPresented in
                if !isPresented {
                    navigationTarget = nil
                }
            }
        )
    }

    private func presentContacts() {
        showContacts = true
    }

    private func presentCreateGroup() {
        showCreateGroup = true
    }

    @MainActor
    private func ensureInitialLoad() async {
        guard shouldAutoLoad else { return }
        guard !hasLoadedChats else { return }
        hasLoadedChats = true
        await loadChats(forceRefresh: false)
    }

    @MainActor
    private func refreshAllChats() async {
        await loadChats(forceRefresh: true)
    }

    private func handleContactsVisibilityChange(_ isActive: Bool) {
        guard !isActive else { return }
        Task {
            await refreshAllChats()
        }
    }

    private func handleAppear() {
        appState.setActivePushRoutingContext(nil)
        handlePendingNavigation()
        if hasLoadedChats {
            scheduleDebouncedReload(targets: .all)
        }
    }

    private func handleDisappear() {
        realtimeReloadTask?.cancel()
        realtimeReloadTask = nil
        pendingRealtimeReloadTargets = []
    }

    private func handleScenePhaseChange(_ phase: ScenePhase) {
        if phase == .active, hasLoadedChats {
            scheduleDebouncedReload(targets: .all)
        }
    }

    private func handleRealtimeUpdate(_ notification: Notification) {
        guard hasLoadedChats else { return }
        let event = notification.object as? ScopeUpdatedEvent
        let targets = RealtimeRefreshSupport.chatListRefreshTarget(for: event)
        scheduleDebouncedReload(targets: targets)
    }

    @MainActor
    private func loadChats(
        forceRefresh: Bool,
        targets: RealtimeListRefreshTarget = .all
    ) async {
        guard !targets.isEmpty else { return }

        if isLoadingChats {
            queuedReloadTargets.formUnion(targets)
            queuedForceRefresh = queuedForceRefresh || forceRefresh
            return
        }

        var nextTargets = targets
        var nextForceRefresh = forceRefresh

        repeat {
            queuedReloadTargets = []
            queuedForceRefresh = false

            if shouldThrottleReload(forceRefresh: nextForceRefresh) {
                nextTargets = queuedReloadTargets
                nextForceRefresh = queuedForceRefresh
                continue
            }

            let loadTargets = nextTargets
            let loadForceRefresh = nextForceRefresh
            isLoadingChats = true
            await withTaskGroup(of: Void.self) { group in
                if loadTargets.contains(.groups) {
                    group.addTask {
                        await groupsViewModel.fetchGroups(forceRefresh: loadForceRefresh)
                    }
                }
                if loadTargets.contains(.pairs) {
                    group.addTask {
                        await pairsViewModel.fetchPairs(forceRefresh: loadForceRefresh)
                    }
                }
            }
            isLoadingChats = false
            lastChatsLoadFinishedAt = Date()

            nextTargets = queuedReloadTargets
            nextForceRefresh = queuedForceRefresh
        } while !nextTargets.isEmpty
    }

    @MainActor
    private func scheduleDebouncedReload(targets: RealtimeListRefreshTarget) {
        pendingRealtimeReloadTargets.formUnion(targets)
        realtimeReloadTask?.cancel()
        realtimeReloadTask = Task { @MainActor in
            do {
                try await Task.sleep(nanoseconds: 300_000_000)
            } catch {
                return
            }
            if Task.isCancelled { return }
            let targetsToReload = pendingRealtimeReloadTargets
            pendingRealtimeReloadTargets = []
            await loadChats(forceRefresh: true, targets: targetsToReload)
        }
    }

    private func shouldThrottleReload(forceRefresh: Bool) -> Bool {
        guard forceRefresh,
              hasLoadedChats,
              let lastChatsLoadFinishedAt else {
            return false
        }
        return Date().timeIntervalSince(lastChatsLoadFinishedAt) < automaticReloadThrottle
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
        ChatsListSupport.unsettledChatCount(
            pairs: pairsViewModel.pairs,
            groups: groupsViewModel.groups,
            pairBalances: pairsViewModel.balanceByPairId,
            groupBalances: groupsViewModel.balanceByGroupId
        )
    }
}
