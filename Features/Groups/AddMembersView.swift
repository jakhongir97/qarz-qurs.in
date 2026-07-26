
import SwiftUI

struct AddMembersView: View {
    let groupId: Int
    @StateObject private var groupViewModel: GroupDetailViewModel
    @StateObject private var usersViewModel = UsersViewModel()
    @Environment(\.dismiss) var dismiss
    @State private var addFailureMessage: String?
    @Environment(\.colorScheme) private var colorScheme

    /// Set when this screen continues another flow (creating a group). Going
    /// "back" would return to a form whose group already exists, so the
    /// continuation owns the exit instead.
    private let onFinish: (() -> Void)?

    @State private var searchText = ""
    @State private var selectedUserIds: Set<Int> = []

    @MainActor
    init(groupId: Int, groupViewModel: GroupDetailViewModel) {
        self.groupId = groupId
        _groupViewModel = StateObject(wrappedValue: groupViewModel)
        self.onFinish = nil
    }

    /// Standalone entry, straight after the group was created: the screen
    /// loads the freshly created group itself.
    init(groupId: Int, onFinish: @escaping () -> Void) {
        self.groupId = groupId
        _groupViewModel = StateObject(wrappedValue: GroupDetailViewModel(groupId: groupId))
        self.onFinish = onFinish
    }

    /// Only people who are actually in the group. Someone who left is addable
    /// again — dimming them behind an "in group" pill states the opposite of
    /// their real state and dead-ends the re-invite.
    private var existingMemberIds: Set<Int> {
        Set(
            groupViewModel.members
                .filter { $0.status == .active || $0.status == .invited }
                .map(\.userId)
        )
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

            ScrollView {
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
                        .submitLabel(.search)
                        .autocorrectionDisabled()
                        // A search box narrows a list; it must never mutate the
                        // query with autocapitalization the way a name field would.
                        .textInputAutocapitalization(.never)

                        if !searchText.isEmpty {
                            Button {
                                searchText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.headline.weight(.semibold))
                                    .foregroundStyle(palette.textSecondary)
                                    // A ~20pt glyph is a mis-tap into the text
                                    // field; the clear control gets the full
                                    // minimum target like every other button.
                                    .appMinimumHitTarget(44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("accessibility_clear_search".localized)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .chatCardStyle(cornerRadius: AppRadius.small)

                    HStack(spacing: 8) {
                        Image(systemName: "person.3.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.primary)

                        Text(String(format: "label_already_in_group".localized, existingMemberIds.count))
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(palette.textSecondary)
                            // The contextual count yields first: it truncates so
                            // the selection pill keeps its full text on one line.
                            .lineLimit(1)

                        Spacer(minLength: AppSpacing.small)

                        Text(String(format: "label_selected_count".localized, addableSelectedUserIds.count))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.primary)
                            .numericMoney(addableSelectedUserIds.count)
                            // The pill never letter-stacks inside its capsule
                            // when both localized counts fight for a narrow row.
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .layoutPriority(1)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(palette.surfaceAlt)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule()
                                    .stroke(palette.border, lineWidth: AppHairline.width(for: colorScheme))
                            )
                    }
                    .padding(12)
                    .chatCardStyle(cornerRadius: AppRadius.small)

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
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    } else if let loadError = usersViewModel.errorMessage, !loadError.isEmpty {
                        // A failed /users request must never read as "you have
                        // nobody to add"; recovery is offered in place.
                        AppErrorBanner(
                            message: loadError,
                            onRetry: { Task { await usersViewModel.fetchUsers() } },
                            serverError: usersViewModel.errorPayload
                        )
                    } else if filteredUsers.isEmpty {
                        AppEmptyState(
                            systemImage: "person.2.slash",
                            title: "label_no_users_found".localized,
                            subtitle: searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? "subtitle_no_users".localized
                                : "subtitle_try_search".localized
                        )
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    } else {
                        // One card, one divider inset: the picker reads as a
                        // single list, like the expense participant picker,
                        // instead of a stack of per-person cards.
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filteredUsers.enumerated()), id: \.element.id) { index, user in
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
                                    // Selecting a person here feeds a money
                                    // split; a light tick confirms the toggle
                                    // the way the participant picker does.
                                    AppHaptics.selection()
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

                                if index < filteredUsers.count - 1 {
                                    AppRowSeparator(
                                        leadingInset: AppRowSeparator.textColumnInset(glyphSize: AppIconSize.medium)
                                    )
                                }
                            }
                        }
                        .padding(.vertical, AppSpacing.xSmall)
                        .chatCardStyle(cornerRadius: AppRadius.small)
                    }
                }
                .appScreenGutter(top: true)
                // `safeAreaInset` below already reserves room for the pinned
                // button; a second hardcoded 100pt left a dead void under the
                // last row.
                .padding(.bottom, AppSpacing.xxLarge)
            }
            .scrollIndicators(.hidden)
            // Scrolling the picker should let go of the keyboard immediately, so
            // the search field never covers the very rows the query surfaced.
            .scrollDismissesKeyboard(.immediately)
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
                            finish()
                        } else {
                            AppHaptics.error()
                            addFailureMessage = groupViewModel.errorMessage
                                ?? ErrorMessageResolver.fallbackMessage
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    // A bare spinner on the inverse pill reads as a blank, dead
                    // button; the label stays beside it so the pending state
                    // still describes itself, matching Create Group/Bundle.
                    if groupViewModel.isLoading {
                        ProgressView()
                            .tint(AppColors.onPrimary)
                    }
                    // The primary CTA carries a label only — no decorative
                    // glyph — like every other screen's primary action.
                    Text(addableSelectedUserIds.isEmpty
                         ? "button_select_members".localized
                         : GroupCountCopy.addMembers(addableSelectedUserIds.count))
                        .font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(.appPrimary(isLoading: groupViewModel.isLoading))
            .padding(.horizontal, AppSpacing.screenGutter)
            .padding(.vertical, AppSpacing.small)
            .background(AppColors.background)
            .disabled(addableSelectedUserIds.isEmpty || groupViewModel.isLoading)
        }
        .navigationTitle("title_add_members".localized)
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(onFinish != nil)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                // The continuation from group creation owns the only exit:
                // "back" would return to a form whose group already exists.
                if onFinish != nil {
                    Button("button_skip_for_now".localized) { finish() }
                        .foregroundStyle(.secondary)
                }
            }
        }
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
        .task {
            // A standalone entry arrives without a member list; without it
            // everyone looks addable, including people already in the group.
            guard groupViewModel.members.isEmpty else { return }
            await groupViewModel.fetchGroupDetails()
        }
    }

    private func finish() {
        if let onFinish {
            onFinish()
        } else {
            dismiss()
        }
    }
}

struct MemberSelectRow: View {
    let name: String
    let handle: String
    let isSelected: Bool
    let isAlreadyMember: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        // Same anatomy as the expense participant picker — 44pt avatar, 22pt
        // indicator, Dynamic Type — so picking people looks the same wherever
        // the app asks for it.
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: name)

            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(handle)
                    .font(.subheadline)
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
            }
            // The person's identity holds the width; the trailing pill
            // truncates instead of squeezing a long name into stacked letters.
            .layoutPriority(1)

            Spacer(minLength: AppSpacing.small)

            if isAlreadyMember {
                Text("label_included".localized)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(palette.textSecondary)
                    // The status pill stays on one line inside its capsule.
                    .lineLimit(1)
                    .padding(.horizontal, AppSpacing.small)
                    .padding(.vertical, 5)
                    .background(palette.surfaceAlt, in: Capsule())
            } else {
                // Selection state is announced via the row's .isSelected
                // trait; the drawn indicator is purely decorative.
                ZStack {
                    // The unselected ring must clear the 3:1 non-text contrast
                    // minimum; the hairline border token all but vanishes.
                    Circle()
                        .stroke(Color.primary.opacity(0.45), lineWidth: 2)
                        .frame(width: 22, height: 22)

                    if isSelected {
                        Circle()
                            .fill(AppColors.primary)
                            .frame(width: 22, height: 22)

                        Image(systemName: "checkmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, AppSpacing.medium)
        .padding(.vertical, AppSpacing.small)
        .frame(minHeight: 44)
        // A tinted fill alone is a weak signal for a choice that changes who
        // owes money; the selected row is also outlined in the accent.
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                            .stroke(AppColors.primary, lineWidth: 2)
                    )
                    .padding(.horizontal, AppSpacing.xSmall)
            }
        }
        .opacity(isAlreadyMember ? 0.55 : 1)
        .contentShape(Rectangle())
    }
}
