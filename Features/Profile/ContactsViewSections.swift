import SwiftUI

struct ContactsSyncReminderSection: View {
    let palette: ChatPalette
    let onSync: () -> Void
    let onSnooze: () -> Void

    var body: some View {
        Section("sync_contacts".localized) {
            VStack(alignment: .leading, spacing: 10) {
                Text("find_friends_message".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    Button(action: onSync) {
                        Text("button_sync_contacts".localized)
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(AppColors.onPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(AppColors.primary)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }

                    Button(action: onSnooze) {
                        Text("skip_for_now".localized)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(palette.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .stroke(palette.border, lineWidth: 1)
                            )
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct ContactsFriendsSection: View {
    let contacts: [Contact]
    let isLoadingContacts: Bool
    let isCreatingPair: Bool
    let onSync: () -> Void
    let onSelectContact: (Contact) -> Void

    var body: some View {
        Section("section_friends".localized) {
            Button(action: onSync) {
                HStack(spacing: 10) {
                    ContactsSettingsIcon(icon: "arrow.triangle.2.circlepath", color: AppColors.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("button_sync_contacts".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text("contacts_sync_desc".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if isLoadingContacts {
                        ProgressView()
                    }
                }
            }
            .disabled(isLoadingContacts)

            if isLoadingContacts && contacts.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("loading_contacts".localized)
                        .foregroundStyle(.secondary)
                }
            } else if contacts.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("no_contacts_title".localized)
                        .font(.body)
                        .foregroundStyle(.primary)
                    Text("no_contacts_desc".localized)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            } else {
                ForEach(contacts) { contact in
                    Button {
                        onSelectContact(contact)
                    } label: {
                        ContactSettingsRow(contact: contact, isLoading: isCreatingPair)
                    }
                    .disabled(isCreatingPair)
                }
            }
        }
    }
}

struct ContactsInvitesSection: View {
    let onInvite: () -> Void
    let onAcceptInvite: () -> Void

    var body: some View {
        Section("section_invites".localized) {
            Button(action: onInvite) {
                HStack(spacing: 10) {
                    ContactsSettingsIcon(icon: "person.badge.plus", color: AppColors.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("action_invite_friend".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text("subtitle_invite_friend".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }

            Button(action: onAcceptInvite) {
                HStack(spacing: 10) {
                    ContactsSettingsIcon(icon: "link.badge.plus", color: AppColors.primary)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("action_accept_token".localized)
                            .font(.body)
                            .foregroundStyle(.primary)
                        Text("subtitle_accept_token".localized)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}

struct ContactsStatusSection: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        Section {
            ContactsStatusRow(icon: icon, text: text, tint: tint)
        }
    }
}

struct InviteContactSheetView: View {
    @Binding var invitePhone: String
    let inviteLink: String?
    var errorMessage: String? = nil
    let autoFocus: Bool
    let palette: ChatPalette
    let colorScheme: ColorScheme
    let onClose: () -> Void
    let onSubmit: () async -> Void
    @FocusState private var isPhoneFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("label_phone_number".localized) {
                    TextField("placeholder_phone".localized, text: $invitePhone)
                        .keyboardType(.phonePad)
                        .focused($isPhoneFocused)
                }

                // Failures must surface inside the sheet; the list behind it
                // is invisible while this is presented.
                if let errorMessage, !errorMessage.isEmpty {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(AppColors.error)
                    }
                }

                if let inviteLink {
                    Section("section_invite_link".localized) {
                        ShareLink(item: inviteLink) {
                            Label("button_share_link".localized, systemImage: "square.and.arrow.up")
                        }

                        Text(inviteLink)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .listRowBackground(palette.surface)
            .listSectionSeparatorTint(palette.border)
            .listRowSeparatorTint(palette.border)
            .navigationTitle("title_invite_friend".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("button_get_link".localized) {
                        Task { await onSubmit() }
                    }
                    .disabled(invitePhone.isEmpty)
                }
            }
            .dismissKeyboardOnTap()
            .onAppear {
                guard autoFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isPhoneFocused = true
                }
            }
        }
    }
}

struct AcceptInviteSheetView: View {
    @Binding var inviteToken: String
    let isSubmitting: Bool
    var errorMessage: String? = nil
    let autoFocus: Bool
    let palette: ChatPalette
    let colorScheme: ColorScheme
    let onClose: () -> Void
    let onSubmit: () async -> Void
    @FocusState private var isTokenFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section("section_invite_token".localized) {
                    TextField("placeholder_token".localized, text: $inviteToken)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isTokenFocused)
                }

                if let errorMessage, !errorMessage.isEmpty {
                    Section {
                        Label(errorMessage, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(AppColors.error)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .listRowBackground(palette.surface)
            .listSectionSeparatorTint(palette.border)
            .listRowSeparatorTint(palette.border)
            .navigationTitle("title_accept_invite".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Task { await onSubmit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("button_accept".localized)
                        }
                    }
                    .disabled(inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isSubmitting)
                }
            }
            .dismissKeyboardOnTap()
            .onAppear {
                guard autoFocus else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    isTokenFocused = true
                }
            }
        }
    }
}

struct ContactsStatusRow: View {
    let icon: String
    let text: String
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(tint)

            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
    }
}

struct ContactSettingsRow: View {
    let contact: Contact
    let isLoading: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let presentation = ContactPresentation(contact: contact)

        HStack(spacing: 10) {
            Circle()
                .fill(palette.surfaceAlt)
                .frame(width: 36, height: 36)
                .overlay(
                    Circle()
                        .stroke(palette.border, lineWidth: 1)
                )
                .overlay {
                    Text(presentation.initials)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.primary)
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(presentation.displayName)
                    .font(.body)
                    .foregroundStyle(.primary)

                Text(contact.formattedPhone)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if isLoading {
                ProgressView()
            } else {
                Image(systemName: "message.fill")
                    .font(.subheadline)
                    .foregroundStyle(AppColors.primary)
            }
        }
    }
}

struct ContactsSettingsIcon: View {
    let icon: String
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(color)
            .frame(width: 28, height: 28)
            .overlay {
                Image(systemName: icon)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
            }
    }
}
