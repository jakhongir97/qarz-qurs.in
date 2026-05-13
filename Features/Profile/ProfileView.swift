import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    @AppStorage(AppPreferenceKey.appAppearance) private var appAppearanceRaw = AppPreferenceDefaults.appAppearance
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @AppStorage("pref_privacy_mode") private var privacyMode = false
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var faceID = true
    @StateObject private var pushNotificationManager = PushNotificationManager.shared
    @State private var currencyOptions = ProfileCurrencySupport.defaultCurrencyCodes
    let showsBackButton: Bool

    init(showsBackButton: Bool = false) {
        self.showsBackButton = showsBackButton
    }

    private var versionString: String {
        ProfileVersionSupport.versionString()
    }

    private var accountPresentation: ProfileAccountPresentation {
        ProfileAccountPresentation(user: appState.currentUser)
    }

    private var languageBinding: Binding<LocalizationManager.Language> {
        Binding(
            get: { LocalizationManager.shared.language },
            set: { LocalizationManager.shared.language = $0 }
        )
    }

    private var appTheme: AppTheme {
        AppTheme(rawValue: appThemeRaw) ?? .classic
    }

    private var appThemeBinding: Binding<AppTheme> {
        Binding(
            get: { AppTheme(rawValue: appThemeRaw) ?? .classic },
            set: { appThemeRaw = $0.rawValue }
        )
    }

    private var appAppearance: AppAppearance {
        AppAppearance(rawValue: appAppearanceRaw) ?? .system
    }

    private var appAppearanceBinding: Binding<AppAppearance> {
        Binding(
            get: { AppAppearance(rawValue: appAppearanceRaw) ?? .system },
            set: { appAppearanceRaw = $0.rawValue }
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        List {
            ProfileAccountSection(presentation: accountPresentation)
            ProfileAppearanceSection(
                appTheme: appTheme,
                appThemeBinding: appThemeBinding,
                appAppearance: appAppearance,
                appAppearanceBinding: appAppearanceBinding,
                languageBinding: languageBinding
            )
            ProfilePaymentCurrencySection(
                currencyOptions: currencyOptions,
                preferredPayCurrencyCode: $preferredPayCurrencyCode
            )
            ProfilePreferencesSection(
                pushPreferenceEnabled: pushNotificationManager.isPushPreferenceEnabled,
                setPushPreference: setPushPreference,
                privacyMode: $privacyMode
            )
            ProfileSecuritySection(faceID: $faceID)

            ProfileActionsSection(logout: logout, deleteAccount: deleteAccount)
            ProfileVersionSection(versionString: versionString)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(palette.background)
        .listRowBackground(palette.surface)
        .listSectionSeparatorTint(palette.border)
        .listRowSeparatorTint(palette.border)
        .navigationTitle("profile_title".localized)
        .navigationBarTitleDisplayMode(.large)
        .navigationBarBackButtonHidden(showsBackButton)
        .overlay(alignment: .topLeading) {
            if showsBackButton {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                        .appToolbarGlassIconStyle()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("back".localized)
                .padding(.leading, 20)
                .padding(.top, 6)
                .offset(y: -114)
            }
        }
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbarColorScheme(colorScheme, for: .navigationBar)
        .task {
            applyStoredPreferences()
        }
    }

    private func applyStoredPreferences() {
        let parsedCurrencyOptions = ProfileCurrencySupport.currencyCodes(from: supportedCurrencyCodesStorage)
        currencyOptions = parsedCurrencyOptions
        pushNotificationManager.refreshAuthorizationStatus()
        preferredPayCurrencyCode = ProfileCurrencySupport.validatedPreferredPayCurrencyCode(
            preferredPayCurrencyCode,
            supportedCodes: parsedCurrencyOptions
        )
    }

    private func setPushPreference(_ enabled: Bool) {
        pushNotificationManager.setPushPreference(enabled, userInitiated: true)
    }

    private func logout() {
        Task { await appState.logout() }
    }

    private func deleteAccount() {
        Task { _ = await appState.deleteAccount() }
    }
}
