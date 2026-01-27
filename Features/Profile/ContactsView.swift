
import SwiftUI

struct ContactsView: View {
    @StateObject private var viewModel = ContactsViewModel()
    @State private var showInviteSheet = false
    @State private var invitePhone = ""
    
    var body: some View {
        List {
            Section {
                Button {
                    Task {
                        // In a real app we would pick contacts from CNContactStore
                        // For this demo, we'll just sync some dummy numbers
                        await viewModel.syncContacts(phones: ["+998901234567", "+998912345678"])
                    }
                } label: {
                    Label("Sync Phone Contacts", systemImage: "arrow.triangle.2.circlepath")
                }
            } footer: {
                Text("Scan your address book to find friends on Qarz-Qurs.")
            }
            
            Section("Friends on Qarz-Qurs") {
                if viewModel.isLoading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if viewModel.contacts.isEmpty {
                    Text("No contacts found yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(viewModel.contacts) { contact in
                        VStack(alignment: .leading) {
                            Text("\(contact.firstName ?? "") \(contact.lastName ?? "")")
                                .bold()
                            Text(contact.phone)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            
            Section {
                Button {
                    showInviteSheet = true
                } label: {
                    Label("Invite a Friend", systemImage: "person.badge.plus")
                }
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
    }
}
