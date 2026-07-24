
import SwiftUI

struct EditNameView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var firstName: String = ""
    @State private var lastName: String = ""
    @State private var isLoading = false
    @State private var saveErrorMessage: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case first
        case last
    }

    private var trimmedFirstName: String {
        firstName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedLastName: String {
        lastName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSaveDisabled: Bool {
        // Only the first name is required. Plenty of people go by a single
        // name, and gating Save on a surname left them unable to correct even
        // their first name.
        isLoading || trimmedFirstName.isEmpty
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Form {
            Section {
                TextField("placeholder_first_name".localized, text: $firstName)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .first)
                    .submitLabel(.next)
                    .onSubmit { focusedField = .last }
                TextField("placeholder_last_name".localized, text: $lastName)
                    .textContentType(.familyName)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focusedField, equals: .last)
                    .submitLabel(.done)
                    .onSubmit(save)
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
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    save()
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
        .alert(
            "action_failed_title".localized,
            isPresented: Binding(
                get: { saveErrorMessage != nil },
                set: { if !$0 { saveErrorMessage = nil } }
            )
        ) {
            Button("ok".localized, role: .cancel) {}
        } message: {
            Text(saveErrorMessage ?? ErrorMessageResolver.fallbackMessage)
        }
        .onAppear {
            if firstName.isEmpty {
                firstName = appState.currentUser?.firstName ?? ""
            }
            if lastName.isEmpty {
                lastName = appState.currentUser?.lastName ?? ""
            }
            focusedField = .first
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func save() {
        guard !isSaveDisabled else { return }
        Task {
            isLoading = true
            let success = await appState.updateName(
                firstName: trimmedFirstName,
                lastName: trimmedLastName
            )
            isLoading = false
            if success {
                AppHaptics.success()
                dismiss()
            } else {
                // A stopped spinner is not an answer: the screen has
                // to say the name did not save, and stay open.
                AppHaptics.error()
                saveErrorMessage = ErrorMessageResolver.fallbackMessage
            }
        }
    }
}
