
import SwiftUI

struct AddMembersView: View {
    let groupId: Int
    @ObservedObject var groupViewModel: GroupDetailViewModel
    @StateObject private var usersViewModel = UsersViewModel()
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme
    
    @State private var searchText = ""
    @State private var selectedUserIds: Set<Int> = []

    private var existingMemberIds: Set<Int> {
        Set(groupViewModel.members.map(\.userId))
    }

    private var addableSelectedUserIds: Set<Int> {
        selectedUserIds.subtracting(existingMemberIds)
    }

    var filteredUsers: [User] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty {
            return usersViewModel.users
        }
        return usersViewModel.users.filter { user in
            user.fullName.localizedCaseInsensitiveContains(query) ||
            user.phone?.localizedCaseInsensitiveContains(query) == true
        }
    }
    
    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            ChatBackground()
            
            if usersViewModel.isLoading {
                ProgressView()
                    .tint(.primary)
            } else {
                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)

                        TextField(
                            "",
                            text: $searchText,
                            prompt: Text("Search by name or phone").foregroundStyle(palette.textSecondary)
                        )
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.primary)

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                    .foregroundStyle(palette.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(palette.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(palette.border, lineWidth: 1)
                    )
                    .padding(.horizontal, 24)
                    .padding(.top, 24)
                    .padding(.bottom, 12)

                    if !existingMemberIds.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 12, weight: .bold))
                            Text("\(existingMemberIds.count) already in this group")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(palette.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 12)
                    }

                    if filteredUsers.isEmpty {
                        ContentUnavailableView {
                            Label("No Users Found", systemImage: "person.3")
                        } description: {
                            Text(searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "No users available" : "Try a different search")
                        }
                        .foregroundStyle(.primary)
                    } else {
                        HStack {
                            Text(searchText.isEmpty ? "SUGGESTED" : "RESULTS")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.5)
                                .foregroundStyle(palette.textSecondary)
                            Spacer()
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 8)
                        
                        ScrollView {
                            VStack(spacing: 4) {
                                ForEach(filteredUsers) { user in
                                    let isAlreadyMember = existingMemberIds.contains(user.id)
                                    let displayName = user.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                        ? "User #\(user.id)"
                                        : user.fullName
                                    MemberSelectRow(
                                        name: displayName,
                                        handle: user.phone ?? "No phone",
                                        isSelected: selectedUserIds.contains(user.id),
                                        isAlreadyMember: isAlreadyMember
                                    )
                                    .onTapGesture {
                                        guard !isAlreadyMember else { return }
                                        if selectedUserIds.contains(user.id) {
                                            selectedUserIds.remove(user.id)
                                        } else {
                                            selectedUserIds.insert(user.id)
                                        }
                                    }
                                }
                            }
                            .padding(.horizontal, 8)
                        }
                    }
                }
            }
        }
        .navigationTitle("Add Members")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    Task {
                        let newUserIds = Array(addableSelectedUserIds)
                        if !newUserIds.isEmpty {
                            _ = await groupViewModel.addMembers(userIds: newUserIds)
                            dismiss()
                        }
                    }
                }
                .disabled(addableSelectedUserIds.isEmpty)
                .foregroundStyle(.primary)
            }
        }
        .task {
            await usersViewModel.fetchUsers()
        }
    }
}

struct MemberSelectRow: View {
    let name: String
    let handle: String
    let isSelected: Bool
    let isAlreadyMember: Bool
    @Environment(\.colorScheme) private var colorScheme
    
    var initials: String {
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }
    
    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 16) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 50, height: 50)
                .overlay(
                    Text(initials)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.primary)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(handle)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.textSecondary)
            }
            
            Spacer()

            if isAlreadyMember {
                HStack(spacing: 6) {
                    Text("Included")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(palette.surfaceAlt)
                        .clipShape(Capsule())

                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                }
            } else {
                ZStack {
                    Circle()
                        .stroke(palette.border, lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 24, height: 24)

                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.black)
                    }
                }
            }
        }
        .padding(16)
        .background(
            isAlreadyMember
                ? palette.surfaceAlt.opacity(0.35)
                : (isSelected ? palette.surfaceAlt.opacity(0.6) : Color.clear)
        )
        .cornerRadius(12)
    }
}
