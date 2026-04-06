import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @AppStorage(AppPreferenceKey.appTheme) private var appThemeRaw = AppPreferenceDefaults.appTheme
    @AppStorage(AppPreferenceKey.preferredPayCurrencyCode)
    private var preferredPayCurrencyCode = AppPreferenceDefaults.preferredPayCurrencyCodeFallback
    @AppStorage(AppPreferenceKey.supportedCurrencyCodes)
    private var supportedCurrencyCodesStorage = AppPreferenceDefaults.supportedCurrencyCodes

    @AppStorage("pref_privacy_mode") private var privacyMode = false
    @AppStorage(AppPreferenceKey.faceIDEnabled) private var faceID = true
    @StateObject private var pushNotificationManager = PushNotificationManager.shared
    @State private var currencyOptions = ProfileCurrencySupport.defaultCurrencyCodes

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
        AppTheme(rawValue: appThemeRaw) ?? .system
    }

    private var appThemeBinding: Binding<AppTheme> {
        Binding(
            get: { AppTheme(rawValue: appThemeRaw) ?? .system },
            set: { appThemeRaw = $0.rawValue }
        )
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        List {
            ProfileAccountSection(presentation: accountPresentation)
            ProfileAppearanceSection(
                appTheme: appTheme,
                appThemeBinding: appThemeBinding,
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

#if DEBUG
            ProfileDebugToolsSection()
#endif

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
