
import SwiftUI

struct EditNameView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var displayName: String = ""
    @State private var isLoading = false
    @State private var saveErrorMessage: String?
    @FocusState private var isNameFocused: Bool

    private var trimmedDisplayName: String {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSaveDisabled: Bool {
        // One field, one requirement. The legal first/last name is owned by MyID and
        // cannot be edited here at all, so there is nothing else to gate on.
        isLoading || trimmedDisplayName.isEmpty
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Form {
            Section {
                TextField("placeholder_display_name".localized, text: $displayName)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($isNameFocused)
                    .submitLabel(.done)
                    .onSubmit(save)
            } header: {
                Text("edit_name_title".localized)
            } footer: {
                Text("edit_display_name_subtitle".localized)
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
            if displayName.isEmpty {
                // Prefill from the name being edited, not the legal one: seeding the
                // passport name here is what made a successful save look like it had
                // reverted the moment the screen came back.
                displayName = appState.currentUser?.displayName ?? ""
            }
            isNameFocused = true
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func save() {
        guard !isSaveDisabled else { return }
        Task {
            isLoading = true
            let failureMessage = await appState.updateName(displayName: trimmedDisplayName)
            isLoading = false
            guard let failureMessage else {
                AppHaptics.success()
                dismiss()
                return
            }
            // A stopped spinner is not an answer: the screen has to say the name did
            // not save — and say why, since the server names the reason (a locked
            // legal name reads very differently from a dropped connection).
            AppHaptics.error()
            saveErrorMessage = failureMessage
        }
    }
}
