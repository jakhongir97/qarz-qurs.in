import SwiftUI
import UIKit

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
    var loadError: String? = nil
    var onRetry: () -> Void = {}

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
            } else if let loadError, !loadError.isEmpty {
                // A load failure must replace the neutral empty state — never
                // tell the user "you have no contacts" when the truth is
                // "loading failed". Contacts that did load stay visible below.
                ContactsLoadErrorRow(
                    message: loadError,
                    // The permissions failure is the one recoverable outside
                    // the app; it carries this exact localized message.
                    showsOpenSettings: loadError == "error_contacts_access".localized,
                    onRetry: onRetry
                )

                ForEach(contacts) { contact in
                    Button {
                        onSelectContact(contact)
                    } label: {
                        ContactSettingsRow(contact: contact, isLoading: isCreatingPair)
                    }
                    .disabled(isCreatingPair)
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

struct ContactsLoadErrorRow: View {
    let message: String
    let showsOpenSettings: Bool
    let onRetry: () -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(AppColors.error)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("contacts_load_failed_title".localized)
                        .font(.body)
                        .foregroundStyle(.primary)

                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: AppSpacing.medium) {
                Button(action: onRetry) {
                    Text("retry".localized)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .padding(.horizontal, AppSpacing.large)
                        .frame(height: 40)
                        .background(AppColors.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.borderless)

                if showsOpenSettings {
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            openURL(url)
                        }
                    } label: {
                        Text("action_open_settings".localized)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.primary)
                            .frame(height: 40)
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 4)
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
    var isSubmitting: Bool = false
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
                // One dominant surface per sheet: the confirming action is the
                // inverse pill pinned below; Close stays a quiet text button.
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                        .tint(AppColors.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                SheetPrimaryActionButton(
                    title: "button_get_link".localized,
                    isSubmitting: isSubmitting,
                    isDisabled: invitePhone.isEmpty,
                    action: { Task { await onSubmit() } }
                )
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
                // One dominant surface per sheet: the confirming action is the
                // inverse pill pinned below; Close stays a quiet text button.
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized, action: onClose)
                        .tint(AppColors.textSecondary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                SheetPrimaryActionButton(
                    title: "button_accept".localized,
                    isSubmitting: isSubmitting,
                    isDisabled: inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    action: { Task { await onSubmit() } }
                )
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

/// The single hero surface of a sheet: an inverse near-black pill (white in
/// dark mode) pinned above the keyboard/home indicator, with a spinner while
/// the action is in flight.
struct SheetPrimaryActionButton: View {
    let title: String
    let isSubmitting: Bool
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                if isSubmitting {
                    ProgressView()
                        .tint(AppColors.onPrimary)
                } else {
                    Text(title)
                        .font(.headline)
                }
            }
            .foregroundStyle(AppColors.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 50)
        }
        .buttonStyle(.borderedProminent)
        .tint(AppColors.primary)
        .disabled(isDisabled || isSubmitting)
        .accessibilityLabel(title)
        .padding(AppSpacing.large)
        .background(.bar)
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
