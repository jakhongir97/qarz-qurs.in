import SwiftUI

struct ChatsView: View {
    @Binding var hideBottomButtons: Bool
    @StateObject private var groupsViewModel = GroupsViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @State private var showContacts = false
    @State private var showCreateGroup = false
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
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
                                NavigationLink(
                                    destination: PairChatView(pairId: pair.id)
                                        .onAppear { hideBottomButtons = true }
                                        .onDisappear { hideBottomButtons = false }
                                ) {
                                    MoneyConversationListRow(
                                        avatar: initials(from: pairDisplayName(pair)),
                                        title: pairDisplayName(pair),
                                        subtitle: "Draft, finalize, and settle in chat",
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
                                NavigationLink(
                                    destination: GroupDetailChatView(groupId: group.id)
                                        .onAppear { hideBottomButtons = true }
                                        .onDisappear { hideBottomButtons = false }
                                ) {
                                    MoneyConversationListRow(
                                        avatar: initials(from: group.title),
                                        title: group.title,
                                        subtitle: group.description ?? "Draft, finalize, and settle in chat",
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
        .toolbarBackground(palette.background, for: .navigationBar)
        .toolbarBackground(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showContacts = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .foregroundStyle(.primary)
                }
            }
        }
        .sheet(isPresented: $showContacts) {
            NavigationStack {
                ContactsView()
            }
        }
        .sheet(isPresented: $showCreateGroup) {
            CreateGroupView(viewModel: groupsViewModel)
        }
        .task {
            await loadChats(forceRefresh: false)
        }
        .refreshable {
            await loadChats(forceRefresh: true)
        }
        .onAppear { hideBottomButtons = false }
    }

    private func loadChats(forceRefresh: Bool) async {
        async let groupsTask: Void = groupsViewModel.fetchGroups(forceRefresh: forceRefresh)
        async let pairsTask: Void = pairsViewModel.fetchPairs(forceRefresh: forceRefresh)
        _ = await (groupsTask, pairsTask)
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

private func pairDisplayName(_ pair: Pair) -> String {
    pair.other?.fullName ?? "Direct chat"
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
