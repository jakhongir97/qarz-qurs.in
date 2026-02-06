import SwiftUI

struct ChatsView: View {
    @StateObject private var groupsViewModel = GroupsViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @State private var showContacts = false
    @State private var showCreateGroup = false

    var body: some View {
        ZStack {
            AppColors.backgroundDark.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    ChatsSectionHeader(title: "Direct Chats")

                    if pairsViewModel.pairs.isEmpty {
                        ChatsEmptyCard(
                            title: "No direct chats yet",
                            subtitle: "Start a chat with a contact to split expenses.",
                            buttonTitle: "Start Chat",
                            action: { showContacts = true }
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(pairsViewModel.pairs) { pair in
                                NavigationLink(destination: PairChatView(pairId: pair.id)) {
                                    PairRow(pair: pair)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    ChatsSectionHeader(title: "Groups")

                    if groupsViewModel.groups.isEmpty {
                        ChatsEmptyCard(
                            title: "No groups yet",
                            subtitle: "Create a group to start sharing expenses.",
                            buttonTitle: "Create Group",
                            action: { showCreateGroup = true }
                        )
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(groupsViewModel.groups) { group in
                                NavigationLink(destination: GroupDetailChatView(groupId: group.id)) {
                                    ChatGroupRow(group: group)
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

            if groupsViewModel.isLoading || pairsViewModel.isLoading {
                ProgressView()
                    .tint(.white)
            }
        }
        .navigationTitle("Chats")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showContacts = true
                } label: {
                    Image(systemName: "square.and.pencil")
                        .foregroundStyle(.white)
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
            await groupsViewModel.fetchGroups()
            await pairsViewModel.fetchPairs()
        }
        .refreshable {
            await groupsViewModel.fetchGroups()
            await pairsViewModel.fetchPairs()
        }
    }
}

private struct PairRow: View {
    let pair: Pair

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 52, height: 52)
                Text(initials)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.black)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text("Direct chat")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var displayName: String {
        pair.other?.fullName ?? "Chat"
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
}

private struct ChatGroupRow: View {
    let group: AppGroup

    private var initials: String {
        let words = group.title.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.white)
                    .frame(width: 52, height: 52)
                Text(initials)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.black)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(group.title)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(group.description ?? "No description")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
                    .lineLimit(1)
            }

            Spacer()
        }
        .padding(16)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct ChatsSectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 12, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(Color(hex: "8E8E93"))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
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
                .foregroundStyle(.white)

            Text(subtitle)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color(hex: "8E8E93"))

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
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}
