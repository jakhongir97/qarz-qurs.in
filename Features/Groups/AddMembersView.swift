
import SwiftUI

struct AddMembersView: View {
    let groupId: Int
    @ObservedObject var groupViewModel: GroupDetailViewModel
    @StateObject private var usersViewModel = UsersViewModel()
    @Environment(\.dismiss) var dismiss
    @State private var addFailureMessage: String?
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
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)

                        TextField(
                            "",
                            text: $searchText,
                            prompt: Text("placeholder_search_members".localized).foregroundColor(palette.textSecondary)
                        )
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.headline.weight(.semibold))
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
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.primary)

                        Text(String(format: "label_already_in_group".localized, existingMemberIds.count))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)

                        Spacer()

                        Text(String(format: "label_selected_count".localized, addableSelectedUserIds.count))
                            .font(.caption.weight(.bold))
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
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .chatCardStyle(cornerRadius: 16)
                    } else if filteredUsers.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "person.2.slash")
                                .font(.title2.weight(.bold))
                                .foregroundStyle(palette.textSecondary)
                            Text("label_no_users_found".localized)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.primary)
                            Text(searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "subtitle_no_users".localized : "subtitle_try_search".localized)
                                .font(.caption.weight(.medium))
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
                                    ? "user_default_name".localized
                                    : user.fullName

                                let isSelected = selectedUserIds.contains(user.id)

                                // A real Button gives VoiceOver the button
                                // trait and announces select/deselect; a bare
                                // tap gesture exposes neither, which is a
                                // money-correctness risk when this selection
                                // feeds a split.
                                Button {
                                    if isSelected {
                                        selectedUserIds.remove(user.id)
                                    } else {
                                        selectedUserIds.insert(user.id)
                                    }
                                } label: {
                                    MemberSelectRow(
                                        name: displayName,
                                        handle: user.phone ?? "label_no_phone".localized,
                                        isSelected: isSelected,
                                        isAlreadyMember: isAlreadyMember
                                    )
                                }
                                .buttonStyle(.plain)
                                .disabled(isAlreadyMember)
                                .accessibilityElement(children: .combine)
                                .accessibilityAddTraits(isSelected ? .isSelected : [])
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
                        // Keep the sheet and its selections when the request
                        // fails; a silent dismiss reads as success.
                        if await groupViewModel.addMembers(userIds: newUserIds) {
                            AppHaptics.success()
                            dismiss()
                        } else {
                            AppHaptics.error()
                            addFailureMessage = groupViewModel.errorMessage
                                ?? ErrorMessageResolver.fallbackMessage
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    if groupViewModel.isLoading {
                        ProgressView()
                    } else {
                        Image(systemName: "person.badge.plus")
                            .font(.footnote.weight(.bold))
                        Text(addableSelectedUserIds.isEmpty
                             ? "button_select_members".localized
                             : String(format: "button_add_members_count".localized, addableSelectedUserIds.count))
                            .font(.subheadline.weight(.bold))
                    }
                }
            }
            .buttonStyle(.appPrimary(isLoading: groupViewModel.isLoading))
            .padding(.horizontal, AppSpacing.large)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.background)
            .disabled(addableSelectedUserIds.isEmpty || groupViewModel.isLoading)
        }
        .navigationTitle("title_add_members".localized)
        .navigationBarTitleDisplayMode(.inline)
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { addFailureMessage != nil },
                set: { if !$0 { addFailureMessage = nil } }
            )
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(addFailureMessage ?? "")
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
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                )
            
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(handle)
                    .font(.footnote)
                    .foregroundStyle(palette.textSecondary)
            }
            
            Spacer()

            if isAlreadyMember {
                HStack(spacing: 6) {
                    Text("label_included".localized)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(palette.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(palette.surfaceAlt)
                        .clipShape(Capsule())

                    Image(systemName: "checkmark.circle.fill")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(palette.textSecondary)
                        .accessibilityHidden(true)
                }
            } else {
                // Selection state is announced via the row's .isSelected
                // trait; the drawn indicator is purely decorative.
                ZStack {
                    Circle()
                        .stroke(palette.border, lineWidth: 2)
                        .frame(width: 24, height: 24)

                    if isSelected {
                        Circle()
                            .fill(AppColors.primary)
                            .frame(width: 24, height: 24)

                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                    }
                }
                .accessibilityHidden(true)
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
