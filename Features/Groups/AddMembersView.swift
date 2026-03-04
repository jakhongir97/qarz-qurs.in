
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

            ScrollView(showsIndicators: false) {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)

                        TextField(
                            "",
                            text: $searchText,
                            prompt: Text("placeholder_search_members".localized).foregroundColor(palette.textSecondary)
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
                    .chatCardStyle(cornerRadius: 16)

                    HStack(spacing: 8) {
                        Image(systemName: "person.3.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppColors.primary)

                        Text(String(format: "label_already_in_group".localized, existingMemberIds.count))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)

                        Spacer()

                        Text(String(format: "label_selected_count".localized, addableSelectedUserIds.count))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(palette.surfaceAlt)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(palette.border, lineWidth: 1)
                            )
                    }
                    .padding(12)
                    .chatCardStyle(cornerRadius: 16)

                    if usersViewModel.isLoading {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(.primary)
                            Text("loading_users".localized)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .chatCardStyle(cornerRadius: 16)
                    } else if filteredUsers.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "person.2.slash")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundStyle(palette.textSecondary)
                            Text("label_no_users_found".localized)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.primary)
                            Text(searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "subtitle_no_users".localized : "subtitle_try_search".localized)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 22)
                        .chatCardStyle(cornerRadius: 18)
                    } else {
                        VStack(spacing: 10) {
                            ForEach(filteredUsers) { user in
                                let isAlreadyMember = existingMemberIds.contains(user.id)
                                let displayName = user.fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                    ? String(format: "user_id_format".localized, user.id)
                                    : user.fullName

                                MemberSelectRow(
                                    name: displayName,
                                    handle: user.phone ?? "label_no_phone".localized,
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
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 100)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button {
                Task {
                    let newUserIds = Array(addableSelectedUserIds)
                    if !newUserIds.isEmpty {
                        _ = await groupViewModel.addMembers(userIds: newUserIds)
                        dismiss()
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 14, weight: .bold))
                    Text(addableSelectedUserIds.isEmpty
                         ? "button_select_members".localized
                         : String(format: "button_add_members_count".localized, addableSelectedUserIds.count))
                        .font(.system(size: 15, weight: .bold))
                }
                .foregroundStyle(AppColors.background)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    LinearGradient(
                        colors: [AppColors.primary, AppColors.primary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .disabled(addableSelectedUserIds.isEmpty || groupViewModel.isLoading)
            .opacity(addableSelectedUserIds.isEmpty ? 0.55 : 1)
        }
        .navigationTitle("title_add_members".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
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
                    Text("label_included".localized)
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
                            .fill(AppColors.primary)
                            .frame(width: 24, height: 24)

                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(AppColors.background)
                    }
                }
            }
        }
        .padding(16)
        .background(
            isAlreadyMember
                ? palette.surfaceAlt.opacity(0.32)
                : (isSelected ? AppColors.primary.opacity(0.08) : Color.clear)
        )
        .chatCardStyle(cornerRadius: 16)
    }
}
