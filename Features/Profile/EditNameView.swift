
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

    /// The display name as the account currently carries it, which is what decides
    /// whether there is anything to remove.
    private var storedDisplayName: String {
        appState.currentUser?.displayName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    /// The MyID name the profile falls back to once `display_name` is null
    /// (`User.resolvedDisplayName`).
    private var legalName: String {
        appState.currentUser?.fullName.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    /// Removing the display name is offered only when there is one to remove AND a
    /// legal name to fall back to. Without the second half `resolvedDisplayName`
    /// lands on the generic "user_default_name" placeholder, which is not "my real
    /// name" by any reading — an unverified account would be clearing its way to
    /// being anonymous.
    private var canRestoreLegalName: Bool {
        !storedDisplayName.isEmpty && !legalName.isEmpty
    }

    private var isSaveDisabled: Bool {
        if isLoading { return true }
        // An empty field is a request to REMOVE the display name, not an
        // incomplete form: `display_name` is `nullable` server-side and an empty
        // string is stored as NULL (wepay dev
        // `UpdateUserNameController.php:61-64`), after which the profile shows the
        // MyID name again. Blocking the empty save is what made a nickname
        // permanent — the only way back was retyping the passport name as a
        // *display* name, which then overrides the verified one forever.
        if trimmedDisplayName.isEmpty { return !canRestoreLegalName }
        return false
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

            // The removal has to be a row of its own. An empty field that silently
            // re-enables Save is not an affordance anybody finds, and a footer
            // explaining it would contradict the disabled Save button a user with
            // no display name still sees.
            if canRestoreLegalName {
                Section {
                    Button(role: .destructive) {
                        guard !isLoading else { return }
                        // CLEARS `display_name` rather than writing the legal name
                        // into it. Handoff §5.5: "Sending `display_name: null` or
                        // `\"\"` clears it." That is what this button promises —
                        // "use my legal name" is §4's fallback, which only applies
                        // while `display_name` is unset. Writing the passport name
                        // in as a display name looked identical on this screen and
                        // then froze it: the account stopped following its own legal
                        // name for good.
                        displayName = ""
                        submit("")
                    } label: {
                        Text("action_use_legal_name".localized)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .disabled(isLoading)
                } footer: {
                    // Name the name they would go back to, so this is not a leap.
                    Text(String(format: "member_picker_legal_name".localized, legalName))
                }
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
        // The swipe-back twin of the guard in `submit`: popping this screen
        // while its field holds first responder is the known way the tab bar's
        // restore bookkeeping is lost for good (TabView > NavigationStack).
        .onDisappear {
            isNameFocused = false
            dismissKeyboard()
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func save() {
        guard !isSaveDisabled else { return }
        submit(trimmedDisplayName)
    }

    /// The single write path, so the removal row cannot depend on `isSaveDisabled`
    /// having already observed the field it just cleared.
    ///
    /// Only `display_name` is ever sent: `AppState.updateName` posts that key alone,
    /// and adding the legal first/last fields is answered with 409
    /// `identity.name_locked` for a MyID-verified user.
    private func submit(_ value: String) {
        // An emptied field means "show my passport name again", and it is sent as
        // the empty string, which is what actually clears the column. Handoff §5.5:
        // "Sending `display_name: null` or `\"\"` clears it."
        //
        // It used to be sent as the legal name instead, on the belief that
        // `ConvertEmptyStringsToNull` plus `first_name`'s `required_without` would
        // answer 422. The new contract says otherwise, and the substitution had a
        // real cost: it left `display_name` permanently non-null holding a frozen
        // copy of the MyID name, so §4's fallback ("render `display_name` when set,
        // otherwise the legal name") became unreachable for that account and a
        // later legal-name change never propagated to what contacts see.
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        let outgoing = trimmed.isEmpty ? "" : value

        Task {
            isLoading = true
            let failureMessage = await appState.updateName(displayName: outgoing)
            isLoading = false
            guard let failureMessage else {
                AppHaptics.success()
                // Resign first responder BEFORE the pop, and pop on the next
                // runloop so the resignation commits first. This screen is
                // pushed inside the Profile tab's NavigationStack and its field
                // auto-focuses, so every successful save otherwise popped under
                // a live keyboard — the exact bug that leaves the tab bar
                // hidden until relaunch.
                isNameFocused = false
                dismissKeyboard()
                Task { @MainActor in dismiss() }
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
