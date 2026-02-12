import SwiftUI

struct ContactsView: View {
    @StateObject private var viewModel = ContactsViewModel()
    @StateObject private var pairsViewModel = PairsViewModel()
    @EnvironmentObject private var appState: AppState
    @State private var showInviteSheet = false
    @State private var showAcceptInviteSheet = false
    @State private var invitePhone = ""
    @State private var inviteToken = ""
    @State private var isAcceptingInvite = false
    @State private var inviteStatusMessage: String?
    @State private var showPairChat = false
    @State private var selectedPairId: Int?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Find people from your phonebook who are already on Qarz-Qurs.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(palette.textSecondary)

                        Button {
                            Task {
                                await viewModel.syncDeviceContacts()
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 13, weight: .bold))
                                Text(viewModel.isLoading ? "Syncing..." : "Sync Phone Contacts")
                                    .font(.system(size: 15, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(
                                LinearGradient(
                                    colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .disabled(viewModel.isLoading)
                    }
                    .padding(16)
                    .chatCardStyle(cornerRadius: 20)

                    if let syncStatusMessage = viewModel.syncStatusMessage, !syncStatusMessage.isEmpty {
                        ContactsInfoCard(
                            icon: "checkmark.seal.fill",
                            text: syncStatusMessage,
                            color: AppColors.success
                        )
                    }

                    if let errorMessage = viewModel.errorMessage, !errorMessage.isEmpty {
                        ContactsInfoCard(
                            icon: "exclamationmark.triangle.fill",
                            text: errorMessage,
                            color: AppColors.error
                        )
                    }

                    ContactsSectionHeader(title: "Friends on Qarz-Qurs", subtitle: "Start a direct chat")

                    if viewModel.isLoading && viewModel.contacts.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                                .tint(.primary)
                            Text("Loading contacts...")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .chatCardStyle(cornerRadius: 20)
                    } else if viewModel.contacts.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "person.2.slash")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(palette.textSecondary)
                            Text("No contacts found yet")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.primary)
                            Text("Sync contacts or invite friends to start chatting.")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(palette.textSecondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 24)
                        .chatCardStyle(cornerRadius: 22)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(viewModel.contacts) { contact in
                                Button {
                                    Task {
                                        if let pair = await pairsViewModel.createPair(with: contact.id) {
                                            selectedPairId = pair.id
                                            showPairChat = true
                                        }
                                    }
                                } label: {
                                    ContactRow(contact: contact)
                                }
                                .buttonStyle(.plain)
                                .disabled(pairsViewModel.isLoading)
                            }
                        }
                    }

                    ContactsSectionHeader(title: "Invites", subtitle: "Bring new friends into chat")

                    VStack(spacing: 10) {
                        ContactsActionCard(
                            title: "Invite a Friend",
                            subtitle: "Generate an invite link by phone number",
                            icon: "person.badge.plus"
                        ) {
                            showInviteSheet = true
                        }

                        ContactsActionCard(
                            title: "Accept Invite Token",
                            subtitle: "Join with a shared token",
                            icon: "link.badge.plus"
                        ) {
                            showAcceptInviteSheet = true
                        }

                        if let inviteStatusMessage, !inviteStatusMessage.isEmpty {
                            ContactsInfoCard(
                                icon: "checkmark.circle.fill",
                                text: inviteStatusMessage,
                                color: Color(hex: "3B82F6")
                            )
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 24)
            }
        }
        .navigationTitle("Contacts")
        .task {
            await viewModel.fetchContacts()
        }
        .sheet(isPresented: $showInviteSheet) {
            NavigationStack {
                Form {
                    Section("Phone Number") {
                        TextField("Phone", text: $invitePhone)
                            .keyboardType(.phonePad)
                    }

                    if let link = viewModel.inviteLink {
                        Section("Invite Link") {
                            ShareLink(item: link) {
                                Label("Share Link", systemImage: "square.and.arrow.up")
                            }
                            Text(link).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .background(ChatBackground())
                .navigationTitle("Invite Friend")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showInviteSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Get Link") {
                            Task {
                                await viewModel.inviteContact(phone: invitePhone)
                            }
                        }
                        .disabled(invitePhone.isEmpty)
                    }
                }
                .dismissKeyboardOnTap()
            }
        }
        .sheet(isPresented: $showAcceptInviteSheet) {
            NavigationStack {
                Form {
                    Section("Invite Token") {
                        TextField("Token", text: $inviteToken)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                }
                .scrollContentBackground(.hidden)
                .background(ChatBackground())
                .navigationTitle("Accept Invite")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { showAcceptInviteSheet = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button {
                            Task { await acceptInvite() }
                        } label: {
                            if isAcceptingInvite {
                                ProgressView()
                            } else {
                                Text("Accept")
                            }
                        }
                        .disabled(inviteToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isAcceptingInvite)
                    }
                }
                .dismissKeyboardOnTap()
            }
        }
        .background(
            NavigationLink(
                destination: destinationPairChatView,
                isActive: $showPairChat,
                label: { EmptyView() }
            )
        )
    }

    @ViewBuilder
    private var destinationPairChatView: some View {
        if let pairId = selectedPairId {
            PairChatView(pairId: pairId)
        } else {
            EmptyView()
        }
    }

    private func acceptInvite() async {
        let trimmedToken = inviteToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedToken.isEmpty else { return }

        isAcceptingInvite = true
        let success = await appState.acceptInvite(token: trimmedToken)
        isAcceptingInvite = false

        if success {
            inviteStatusMessage = "Invite accepted successfully."
            inviteToken = ""
            showAcceptInviteSheet = false
            await viewModel.fetchContacts()
        } else {
            inviteStatusMessage = "Failed to accept invite token."
        }
    }
}

private struct ContactsSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(.primary)
            Text(subtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ContactsInfoCard: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(color)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .chatCardStyle(cornerRadius: 16)
    }
}

private struct ContactsActionCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Color(hex: "3B82F6").opacity(0.18))
                        .frame(width: 38, height: 38)
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color(hex: "3B82F6"))
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
            }
            .padding(14)
            .chatCardStyle(cornerRadius: 18)
        }
        .buttonStyle(.plain)
    }
}

private struct ContactRow: View {
    let contact: Contact
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 44, height: 44)
                Text(initials)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(contact.phone)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            }

            Spacer()

            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .padding(12)
        .chatCardStyle(cornerRadius: 16)
    }

    private var displayName: String {
        let name = [contact.firstName, contact.lastName].compactMap { $0 }.joined(separator: " ")
        return name.isEmpty ? "Contact" : name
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
