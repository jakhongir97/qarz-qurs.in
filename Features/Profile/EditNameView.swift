
import SwiftUI

struct EditNameView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss
    @Environment(\.colorScheme) private var colorScheme

    @State private var displayName: String = ""
    @State private var isLoading = false
    @State private var saveErrorMessage: String?
    @FocusState private var isNameFocused: Bool

    /// The server's ceiling on `display_name`: `['nullable', 'string', 'max:100']` in
    /// wepay dev `app/Http/Controllers/Api/User/UpdateUserNameController.php:27`, with
    /// the column agreeing (`$table->string('display_name', 100)` in
    /// `database/migrations/2026_07_26_1000_auth_security_hardening.php:15`).
    ///
    /// Both count UTF-8 code points — Laravel's `max` on a string is `mb_strlen`, and
    /// `varchar(100)` is 100 utf8mb4 characters — so the budget is unicode scalars, not
    /// Swift `Character`s: "👨‍👩‍👧" is one Character but eight scalars.
    ///
    /// Inlined rather than reached for from `AuthViewModel.clampedDisplayName`, which
    /// caps the same field on the onboarding step: Profile does not reach into the Auth
    /// feature for a constant (same reasoning as `AuthWelcomeView`'s privacy-policy URL).
    private static let displayNameMaxScalars = 100

    private var trimmedDisplayName: String {
        displayName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Whole characters are dropped, never scalars, so a flag or a ZWJ sequence cannot
    /// truncate into a fragment.
    private static func clampedDisplayName(_ rawValue: String) -> String {
        var clamped = rawValue
        while clamped.unicodeScalars.count > displayNameMaxScalars, !clamped.isEmpty {
            clamped.removeLast()
        }
        return clamped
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
                // The cap is applied as the person types, not checked at save: the
                // server's refusal is a bare Laravel validation 422 — an `errors` map
                // with no `code` — so it resolves to the generic "that didn't go
                // through" and never names the length. A field that cannot overrun
                // makes that answer unreachable.
                TextField(
                    "placeholder_display_name".localized,
                    text: Binding(
                        get: { displayName },
                        set: { displayName = Self.clampedDisplayName($0) }
                    )
                )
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
