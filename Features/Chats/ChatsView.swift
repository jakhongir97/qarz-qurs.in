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
    @EnvironmentObject private var appState: AppState
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    ChatsSectionHeader(title: "Direct Conversations", subtitle: "1:1 money chat")

                    if pairsViewModel.isLoading && pairsViewModel.pairs.isEmpty {
                        ChatsLoadingCard(title: "Loading direct chats...")
                    } else if pairsViewModel.pairs.isEmpty {
                        ChatsEmptyCard(
                            title: "No direct chats yet",
                            subtitle: "Start a money conversation with a contact.",
                            buttonTitle: "Start Chat",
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
                                        typeLabel: "PAIR",
                                        typeColor: Color(hex: "3B82F6")
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    ChatsSectionHeader(title: "Group Conversations", subtitle: "Shared money threads")

                    if groupsViewModel.isLoading && groupsViewModel.groups.isEmpty {
                        ChatsLoadingCard(title: "Loading group chats...")
                    } else if groupsViewModel.groups.isEmpty {
                        ChatsEmptyCard(
                            title: "No groups yet",
                            subtitle: "Create a group to start money conversations.",
                            buttonTitle: "Create Group",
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
                                        typeLabel: "GROUP",
                                        typeColor: Color(hex: "10B981")
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Chats")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        showContacts = true
                    } label: {
                        Label("New Direct Chat", systemImage: "person.crop.circle.badge.plus")
                    }

                    Button {
                        showCreateGroup = true
                    } label: {
                        Label("New Group Chat", systemImage: "person.3.fill")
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
            Task {
                await loadChats(forceRefresh: true)
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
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
                return "User #\(otherId)"
            }
        }

        if let knownId = pair.userMinId ?? pair.userMaxId {
            return "User #\(knownId)"
        }

        return "User"
    }

    private func cleanedName(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func pairSummary(for pair: Pair) -> ChatListSummary {
        let fallback = ChatListSummary(
            text: "Draft, finalize, and settle in chat",
            color: .secondary
        )
        guard let balance = pairBalance(for: pair) else { return fallback }
        return summaryFromBalance(balance)
    }

    private func groupSummary(for group: AppGroup) -> ChatListSummary {
        let fallback = ChatListSummary(
            text: group.description ?? "Draft, finalize, and settle in chat",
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
                text: "You get \(formatMinorCurrency(net))",
                color: AppColors.success
            )
        }
        if net < 0 {
            return ChatListSummary(
                text: "You owe \(formatMinorCurrency(-net))",
                color: AppColors.error
            )
        }
        return ChatListSummary(text: "Settled", color: .secondary)
    }

    private func formatMinorCurrency(_ minorAmount: Int) -> String {
        MoneyCodec.currencyString(fromMinorUnits: minorAmount)
    }
}

private struct ChatsSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(.secondary)
            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 6)
    }
}

private struct ChatsEmptyCard: View {
    let title: String
    let subtitle: String
    let buttonTitle: String
    let action: () -> Void

    var body: some View {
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
                .foregroundStyle(.black)
                .frame(height: 40)
                .padding(.horizontal, 16)
                .background(.white)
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

    var body: some View {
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
        .chatCardStyle(cornerRadius: 20)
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
