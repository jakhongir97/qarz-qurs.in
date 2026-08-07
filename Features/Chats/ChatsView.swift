import SwiftUI

struct ChatsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var groupsViewModel: GroupsViewModel
    @StateObject private var pairsViewModel: PairsViewModel
    // The client-local mute/archive store, shared with the pair thread. Observed
    // here so muting or archiving a row from the list re-renders the directory
    // (archiving also re-projects `pairsViewModel.pairs`, dropping the row).
    @ObservedObject private var pairLocalState = PairChatLocalStateStore.shared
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

    private var pairItems: [ChatsConversationRowItem] {
        let currentUserId = appState.currentUser?.id
        return pairsViewModel.pairs.map { pair in
            ChatsListSupport.makePairRowItem(
                pair,
                currentUserId: currentUserId,
                cachedBalance: pairsViewModel.balanceByPairId[pair.id],
                isMuted: pairLocalState.isMuted(pair.id)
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

    // One recency-ordered list. Concatenating pairs then groups buried every
    // group under every direct chat regardless of activity; the avatar badge
    // already says which kind a row is, so type must not drive order.
    private var conversationItems: [ChatsConversationRowItem] {
        (pairItems + groupItems).sorted(by: ChatsListSupport.isMoreRecent)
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
        ZStack {
            ChatBackground()

            switch appState.identityAccessState {
            case .unknown:
                VStack(spacing: AppSpacing.small) {
                    ProgressView()
                    Text("loading".localized)
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textSecondary)
                    // A cold launch whose `/me` failed leaves this branch forever:
                    // the failure is silent, nothing on this tab re-asks, and
                    // `.refreshable` has no scroll view here to attach to. Without
                    // a way to re-ask, the whole tab is a spinner with no way out.
                    Button("retry".localized) {
                        appState.fetchMe(force: true)
                    }
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, AppSpacing.small)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .required:
                ScrollView {
                    AppEmptyState(
                        systemImage: "person.badge.shield.checkmark",
                        title: "auth_verify_with_myid".localized,
                        subtitle: "error_code_identity_verification_required".localized,
                        actionTitle: "verify".localized,
                        action: appState.requestIdentityVerification
                    )
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    .appScreenGutter(top: true)
                }

            // No Verify action: MyID completes for a suspended account and the
            // gate stays shut, because it reads `status` rather than
            // identification.
            case .accountRestricted:
                ScrollView {
                    AppEmptyState(
                        systemImage: "person.crop.circle.badge.exclamationmark",
                        title: "account_suspended_title".localized,
                        subtitle: "account_suspended_body".localized
                    )
                    .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
                    .appScreenGutter(top: true)
                }

            case .verified:
                ScrollView {
                    LazyVStack(spacing: AppSpacing.large) {
                        ForEach(chatLoadFailures) { failure in
                            AppErrorBanner(
                                message: failure.message,
                                onRetry: { Task { await refreshAllChats() } },
                                serverError: failure.payload
                            )
                        }

                        // The section covers pairs AND groups, so every state word
                        // is scope-neutral ("chats"), and the onboarding hint lives
                        // only in the empty card — never above a populated list.
                        ChatsConversationSection(
                            // One name for this screen: the large nav title, the tab,
                            // and this empty-state header all read "Chats". The header
                            // used to say "Money chats" while the bar said "Chats",
                            // which read as two different places.
                            title: "chats_title".localized,
                            loadingTitle: "loading_chats".localized,
                            emptyTitle: "no_chats_yet".localized,
                            emptySubtitle: "chats_empty_desc".localized,
                            emptyButtonTitle: "start_chat_button".localized,
                            emptySecondaryButtonTitle: "create_group_button".localized,
                            items: conversationItems,
                            isLoading: pairsViewModel.isLoading || groupsViewModel.isLoading,
                            hasLoadError: !chatLoadFailures.isEmpty,
                            onRetry: { Task { await refreshAllChats() } },
                            emptyAction: presentContacts,
                            emptySecondaryAction: presentCreateGroup
                        )
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
            }
        }
        .navigationTitle("chats_title".localized)
        .navigationBarTitleDisplayMode(.large)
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
                        .font(.body.bold())
                        .foregroundStyle(AppColors.textPrimary)
                }
                .accessibilityLabel("new_chat_accessibility".localized)
            }
        }
        // Every other "create X" in the app — expense, debt, bundle, borrow
        // request — is a modal sheet with Cancel and discard protection. As a
        // push, New group wore modal grammar (a Cancel where Back belongs) and
        // let the edge-swipe throw a typed draft away without asking.
        .sheet(isPresented: $showCreateGroup, onDismiss: handleCreateGroupDismiss) {
            NavigationStack {
                CreateGroupView(viewModel: groupsViewModel)
            }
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
        .onChange(of: appState.identityAccessState) { state in
            guard state == .verified else {
                appState.setUnsettledChatCount(0)
                return
            }
            Task { await ensureInitialLoad() }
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
        appState.performAfterIdentityVerification {
            showCreateGroup = true
        }
    }

    @MainActor
    private func ensureInitialLoad() async {
        guard shouldAutoLoad else { return }
        guard appState.identityAccessState == .verified else { return }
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

    /// A group created in the sheet has to be in the list the sheet uncovers.
    private func handleCreateGroupDismiss() {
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
        guard appState.identityAccessState == .verified else { return }
        guard !targets.isEmpty else { return }

        if isLoadingChats {
            queuedReloadTargets.formUnion(targets)
            queuedForceRefresh = queuedForceRefresh || forceRefresh
            return
        }

        var nextTargets = targets
        var nextForceRefresh = forceRefresh

        // Held for the whole pass, including the throttle wait below, so a
        // caller arriving mid-wait queues onto this one instead of starting a
        // second racing pass.
        isLoadingChats = true
        defer { isLoadingChats = false }

        repeat {
            queuedReloadTargets = []
            queuedForceRefresh = false

            // The throttle exists to COALESCE a burst of realtime events, not to
            // discard one. Settling a debt emits several scope events in a row;
            // dropping the second left the row — and the tab badge — showing the
            // pre-payment balance until the user left the tab and came back. So a
            // throttled pass waits out the remainder of the window with the
            // caller's targets still in hand and then loads them.
            if let remainingThrottle = remainingReloadThrottle(forceRefresh: nextForceRefresh) {
                do {
                    try await Task.sleep(nanoseconds: UInt64(remainingThrottle * 1_000_000_000))
                } catch {
                    return
                }
                nextTargets.formUnion(queuedReloadTargets)
                nextForceRefresh = nextForceRefresh || queuedForceRefresh
                continue
            }

            let loadTargets = nextTargets
            let loadForceRefresh = nextForceRefresh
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
            lastChatsLoadFinishedAt = Date()
            publishUnsettledChatCount()

            nextTargets = queuedReloadTargets
            nextForceRefresh = queuedForceRefresh
        } while !nextTargets.isEmpty
    }

    /// The Chats tab badge is the only shell-level cue that a conversation is
    /// waiting on the user, so every completed load republishes the count.
    @MainActor
    private func publishUnsettledChatCount() {
        appState.setUnsettledChatCount(
            ChatsListSupport.unsettledChatCount(
                pairs: pairsViewModel.pairs,
                groups: groupsViewModel.groups,
                pairBalances: pairsViewModel.balanceByPairId,
                groupBalances: groupsViewModel.balanceByGroupId
            )
        )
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

    /// How long a forced reload still has to wait before it may hit the network,
    /// or nil when it may run now. Returning the remainder rather than a Bool is
    /// what lets the caller defer the request instead of dropping it.
    private func remainingReloadThrottle(forceRefresh: Bool) -> TimeInterval? {
        guard forceRefresh,
              hasLoadedChats,
              let lastChatsLoadFinishedAt else {
            return nil
        }
        let elapsed = Date().timeIntervalSince(lastChatsLoadFinishedAt)
        guard elapsed < automaticReloadThrottle else { return nil }
        return automaticReloadThrottle - elapsed
    }

    private func handlePendingNavigation() {
        guard let pendingChatNavigation = appState.pendingChatNavigation else { return }
        guard appState.activePushRoutingContext != pendingChatNavigation.context else { return }
        guard appState.identityAccessState == .verified else {
            appState.performAfterIdentityVerification {
                handlePendingNavigation()
            }
            return
        }

        // One runloop later, never in the tap's own transaction. A chat push
        // flips `pendingChatNavigation` while the user is on ANOTHER tab, and
        // two observers fire on the same change: `MainTabView` switches the
        // selection to Chats, and this one pushes the destination — into a
        // stack that is still offscreen while the tab switch animates, toward
        // a screen that hides the tab bar (`MoneyChatScreenScaffold`). Asking
        // UIKit to hide the bar for a push that races the selection change is
        // how the bar's restore bookkeeping gets lost, so the push must start
        // only after the selection has committed.
        let target = ChatNavigationTarget(
            id: pendingChatNavigation.id,
            route: pendingChatNavigation.route
        )
        appState.consumePendingChatNavigation(id: pendingChatNavigation.id)
        Task { @MainActor in
            navigationTarget = target
        }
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

    /// One list's failure, sentence and status kept together. Carrying only the
    /// sentence left every banner here with a live Retry, which contract §1
    /// forbids on a 403 and during a 429's window — and the two lists can fail
    /// differently, so the status cannot be inferred from the screen.
    private struct ChatsLoadFailure: Identifiable {
        let message: String
        let payload: APIErrorPayload?
        /// The sentence is the identity, preserving the previous de-duplication:
        /// pairs and groups failing the same way still render one banner.
        var id: String { message }
    }

    private var chatLoadFailures: [ChatsLoadFailure] {
        var seenMessages = Set<String>()
        return [
            (pairsViewModel.errorMessage, pairsViewModel.errorPayload),
            (groupsViewModel.errorMessage, groupsViewModel.errorPayload)
        ]
        .compactMap { candidate -> ChatsLoadFailure? in
            guard let message = candidate.0?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !message.isEmpty,
                  seenMessages.insert(message).inserted else { return nil }
            return ChatsLoadFailure(message: message, payload: candidate.1)
        }
    }

}
