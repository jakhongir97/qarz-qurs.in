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
        List {
            Section {
                Button {
                    Task {
                        await viewModel.syncDeviceContacts()
                    }
                } label: {
                    Label("Sync Phone Contacts", systemImage: "arrow.triangle.2.circlepath")
                        .foregroundStyle(.primary)
                }
                .disabled(viewModel.isLoading)
                .listRowBackground(palette.surface)
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Scan your address book to find friends on Qarz-Qurs.")

                    if let syncStatusMessage = viewModel.syncStatusMessage {
                        Text(syncStatusMessage)
                            .foregroundStyle(.secondary)
                    }

                    if let errorMessage = viewModel.errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                }
            }

            Section("Friends on Qarz-Qurs") {
                if viewModel.isLoading {
                    ProgressView().frame(maxWidth: .infinity)
                        .listRowBackground(palette.surface)
                } else if viewModel.contacts.isEmpty {
                    Text("No contacts found yet.")
                        .foregroundStyle(.secondary)
                        .listRowBackground(palette.surface)
                } else {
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
                        .listRowBackground(palette.surface)
                    }
                }
            }

            Section {
                Button {
                    showInviteSheet = true
                } label: {
                    Label("Invite a Friend", systemImage: "person.badge.plus")
                        .foregroundStyle(.primary)
                }
                .listRowBackground(palette.surface)

                Button {
                    showAcceptInviteSheet = true
                } label: {
                    Label("Accept Invite Token", systemImage: "link.badge.plus")
                        .foregroundStyle(.primary)
                }
                .listRowBackground(palette.surface)

                if let inviteStatusMessage {
                    Text(inviteStatusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .listRowBackground(palette.surface)
                }
            }
        }
        .tint(.primary)
        .scrollContentBackground(.hidden)
        .background(ChatBackground())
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
