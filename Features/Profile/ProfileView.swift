import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("app_theme") private var appThemeRaw = AppTheme.dark.rawValue

    @AppStorage("pref_push_notifications") private var pushNotifications = true
    @AppStorage("pref_privacy_mode") private var privacyMode = false
    @AppStorage("pref_face_id") private var faceID = true

    private var appTheme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .dark
    }

    private var appVersionText: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        if build.isEmpty || build == short {
            return "Qarz-Qurs v\(short)"
        }
        return "Qarz-Qurs v\(short) (\(build))"
    }

    private var backgroundGradient: LinearGradient {
        let top = colorScheme == .dark ? Color(hex: "0B0B0B") : Color(UIColor.systemGroupedBackground)
        let bottom = colorScheme == .dark ? Color.black : Color(UIColor.systemBackground)
        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private var cardBackground: Color {
        colorScheme == .dark ? AppColors.surface : Color(UIColor.secondarySystemBackground)
    }

    private var cardBorder: Color {
        colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.06)
    }

    private var mutedText: Color {
        colorScheme == .dark ? Color(hex: "8E8E93") : Color(UIColor.secondaryLabel)
    }

    private var initials: String {
        let name = appState.currentUser?.fullName.isEmpty == false
            ? appState.currentUser?.fullName ?? "User"
            : "User"
        let words = name.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
    }

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    profileHero

                    quickActions

                    appearanceSection

                    preferencesSection

                    securitySection

                    actionButtons

                    Text(appVersionText)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(mutedText)
                        .padding(.top, 10)
                        .padding(.bottom, 30)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.large)
    }

    private var profileHero: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                ZStack {
                    Circle()
                        .fill(colorScheme == .dark ? Color.white : Color.black)
                        .frame(width: 64, height: 64)

                    Text(initials)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(colorScheme == .dark ? .black : .white)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(appState.currentUser?.fullName.isEmpty == false
                         ? appState.currentUser?.fullName ?? "User"
                         : "User")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.primary)

                    Text(appState.currentUser?.phone ?? "No phone")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(mutedText)
                }

                Spacer()

                NavigationLink(destination: EditNameView()) {
                    Image(systemName: "pencil")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(.primary)
                        .frame(width: 38, height: 38)
                        .background(Color.white.opacity(colorScheme == .dark ? 0.1 : 0.6))
                        .clipShape(Circle())
                }
            }

            HStack(spacing: 8) {
                ProfilePill(icon: "person.fill", title: appState.currentUser?.role?.capitalized ?? "Member")
                if let status = appState.currentUser?.status?.title {
                    ProfilePill(icon: "checkmark.seal.fill", title: status)
                } else {
                    ProfilePill(icon: "checkmark.seal.fill", title: "Active")
                }
            }
        }
        .padding(20)
        .background(
            LinearGradient(
                colors: [cardBackground, cardBackground.opacity(colorScheme == .dark ? 0.7 : 0.9)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(
            RoundedRectangle(cornerRadius: 24)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var quickActions: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            NavigationLink(destination: EditNameView()) {
                ProfileActionTile(
                    icon: "person.text.rectangle",
                    title: "Edit Name",
                    subtitle: "Update display"
                )
            }

            NavigationLink(destination: ContactsView()) {
                ProfileActionTile(
                    icon: "person.2.fill",
                    title: "Contacts",
                    subtitle: "Find friends"
                )
            }
        }
    }

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "Appearance", subtitle: "Choose your theme")

            HStack(spacing: 12) {
                ForEach(AppTheme.allCases) { theme in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            appThemeRaw = theme.rawValue
                        }
                    } label: {
                        ThemeOptionCard(
                            theme: theme,
                            isSelected: theme == appTheme
                        )
                    }
                }
            }
        }
        .padding(18)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var preferencesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Preferences", subtitle: "Personalize your experience")

            ProfileToggleRow(
                icon: "bell.fill",
                title: "Push Notifications",
                subtitle: "Important updates",
                isOn: $pushNotifications
            )

            ProfileToggleRow(
                icon: "eye.slash.fill",
                title: "Privacy Mode",
                subtitle: "Hide balances",
                isOn: $privacyMode
            )
        }
        .padding(18)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var securitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Security", subtitle: "Protect your account")

            ProfileToggleRow(
                icon: "faceid",
                title: "Face ID",
                subtitle: "Quick unlock",
                isOn: $faceID
            )
        }
        .padding(18)
        .background(cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(cardBorder, lineWidth: 1)
        )
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                Task {
                    await appState.logout()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "rectangle.portrait.and.arrow.right")
                        .font(.system(size: 16, weight: .bold))
                    Text("Logout")
                        .font(.system(size: 16, weight: .bold))
                }
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(Color.white.opacity(colorScheme == .dark ? 0.08 : 0.8))
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            Button {
                Task {
                    _ = await appState.deleteAccount()
                }
            } label: {
                Text("Delete Account")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color.red.opacity(0.85))
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
            }
        }
    }
}

private struct SectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.6)
                .foregroundStyle(Color(hex: "8E8E93"))

            Text(subtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary.opacity(0.7))
        }
    }
}

private struct ProfilePill: View {
    let icon: String
    let title: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .bold))

            Text(title)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(.primary.opacity(0.8))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.08))
        .clipShape(Capsule())
    }
}

private struct ProfileActionTile: View {
    let icon: String
    let title: String
    let subtitle: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let iconBackground = colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.08)
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(iconBackground)
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(colorScheme == .dark ? AppColors.surface : Color(UIColor.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct ThemeOptionCard: View {
    let theme: AppTheme
    let isSelected: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let selectedBackground = colorScheme == .dark ? Color.white : Color.black
        let selectedForeground = colorScheme == .dark ? Color.black : Color.white
        let unselectedBackground = colorScheme == .dark ? Color.white.opacity(0.05) : Color.black.opacity(0.06)
        let iconBackground = isSelected
            ? selectedBackground
            : (colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.12))
        let borderColor = isSelected
            ? selectedForeground.opacity(0.4)
            : (colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.16))

        VStack(spacing: 10) {
            Image(systemName: theme.iconName)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(isSelected ? selectedForeground : .primary)
                .frame(width: 36, height: 36)
                .background(iconBackground)
                .clipShape(Circle())

            Text(theme.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? selectedForeground : .primary)

            Text(theme.subtitle)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(isSelected ? selectedForeground.opacity(0.6) : Color(hex: "8E8E93"))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(isSelected ? selectedBackground : unselectedBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(borderColor, lineWidth: 1)
        )
    }
}

private struct ProfileToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    @Binding var isOn: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(colorScheme == .dark ? Color.white.opacity(0.08) : Color.black.opacity(0.08))
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(hex: "8E8E93"))
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: colorScheme == .dark ? .white : .black))
        }
        .padding(14)
        .background(colorScheme == .dark ? Color.white.opacity(0.04) : Color.black.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}
