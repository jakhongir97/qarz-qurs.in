import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @AppStorage("app_theme") private var appThemeRaw = AppTheme.dark.rawValue

    @AppStorage("pref_push_notifications") private var pushNotifications = true
    @AppStorage("pref_privacy_mode") private var privacyMode = false
    @AppStorage("pref_face_id") private var faceID = true

    private var appVersionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        if build.isEmpty || build == short {
            return "Qarz-Qurs v\(short)"
        }
        return "Qarz-Qurs v\(short) (\(build))"
    }

    private var displayName: String {
        let name = appState.currentUser?.fullName ?? ""
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "User" : trimmed
    }

    private var displayPhone: String {
        appState.currentUser?.phone ?? "No phone"
    }

    private var roleText: String {
        appState.currentUser?.role?.capitalized ?? "Member"
    }

    private var statusText: String {
        appState.currentUser?.status?.title ?? "Active"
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

    var body: some View {
        List {
            Section {
                NavigationLink(destination: EditNameView()) {
                    profileHeaderRow
                }
            }

            Section("Quick Actions") {
                NavigationLink(destination: EditNameView()) {
                    ProfileNavigationRow(
                        icon: "person.text.rectangle",
                        title: "Edit Name",
                        subtitle: "Update display",
                        tint: .primary
                    )
                }

                NavigationLink(destination: ContactsView()) {
                    ProfileNavigationRow(
                        icon: "person.2.fill",
                        title: "Contacts",
                        subtitle: "Find friends",
                        tint: .primary
                    )
                }

                NavigationLink(destination: APIToolsView()) {
                    ProfileNavigationRow(
                        icon: "network",
                        title: "API Tools",
                        subtitle: "Endpoints check",
                        tint: .primary
                    )
                }
            }

            Section("Appearance") {
                appearanceRow
            }

            Section("Preferences") {
                ProfileToggleRow(
                    icon: "bell.fill",
                    title: "Push Notifications",
                    subtitle: "Important updates",
                    tint: .primary,
                    isOn: $pushNotifications
                )

                ProfileToggleRow(
                    icon: "eye.slash.fill",
                    title: "Privacy Mode",
                    subtitle: "Hide balances",
                    tint: .primary,
                    isOn: $privacyMode
                )
            }

            Section("Security") {
                ProfileToggleRow(
                    icon: "faceid",
                    title: "Face ID",
                    subtitle: "Quick unlock",
                    tint: .primary,
                    isOn: $faceID
                )
            }

            Section {
                Button {
                    Task {
                        await appState.logout()
                    }
                } label: {
                    Text("Logout")
                        .foregroundStyle(.primary)
                }

                Button(role: .destructive) {
                    Task {
                        _ = await appState.deleteAccount()
                    }
                } label: {
                    Text("Delete Account")
                }
            }

            Text(appVersionText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .center)
                .listRowBackground(Color.clear)
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.large)
    }

    private var profileHeaderRow: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor.opacity(0.9), Color.accentColor.opacity(0.5)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 64, height: 64)

                Text(initials)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(displayName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(displayPhone)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 6) {
                    ProfilePill(icon: "person.fill", title: roleText)
                    ProfilePill(icon: "checkmark.seal.fill", title: statusText)
                }
            }

            Spacer()
        }
        .padding(.vertical, 6)
    }

    private var appearanceRow: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Theme")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)

            Picker("Theme", selection: $appThemeRaw) {
                ForEach(AppTheme.allCases) { theme in
                    Text(theme.title)
                        .tag(theme.rawValue)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
        }
        .padding(.vertical, 4)
    }
}

private struct ProfilePill: View {
    let icon: String
    let title: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))

            Text(title)
                .font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color(UIColor.tertiarySystemFill))
        .clipShape(Capsule())
    }
}

private struct ProfileNavigationRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(tint.opacity(0.18))
                    .frame(width: 32, height: 32)

                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private struct ProfileToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(tint.opacity(0.18))
                        .frame(width: 32, height: 32)

                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }
}
