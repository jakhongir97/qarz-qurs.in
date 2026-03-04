
import SwiftUI

struct EditNameView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var isLoading = false

    private var isSaveDisabled: Bool {
        isLoading
            || firstName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || lastName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Form {
            Section {
                TextField("placeholder_first_name".localized, text: $firstName)
                    .textContentType(.givenName)
                TextField("placeholder_last_name".localized, text: $lastName)
                    .textContentType(.familyName)
            } header: {
                Text("edit_name_title".localized)
            } footer: {
                Text("edit_name_subtitle".localized)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("edit_name_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    Task {
                        isLoading = true
                        let success = await appState.updateName(firstName: firstName, lastName: lastName)
                        isLoading = false
                        if success {
                            dismiss()
                        }
                    }
                } label: {
                    if isLoading {
                        ProgressView()
                    } else {
                        Text("save".localized)
                    }
                }
                .disabled(isSaveDisabled)
            }
        }
        .onAppear {
            if firstName.isEmpty {
                firstName = appState.currentUser?.firstName ?? ""
            }
            if lastName.isEmpty {
                lastName = appState.currentUser?.lastName ?? ""
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .dismissKeyboardOnTap()
    }
}
