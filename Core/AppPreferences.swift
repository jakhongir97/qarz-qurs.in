import Foundation
import SwiftUI

enum AppPreferenceKey {
    static let appAppearance = "app_appearance"
    static let preferredPayCurrencyCode = "preferred_pay_currency_code"
    static let supportedCurrencyCodes = "supported_currency_codes"
    static let faceIDEnabled = "pref_face_id"
    static let appLanguage = "app_language"
    static let textScale = "app_text_scale"
    /// Codes the user has actually picked, most recent first. Purely a UI
    /// affordance: with 76 supported currencies a flat list is a scroll-hunt, so
    /// the picker pins the handful this person really uses above it.
    static let recentCurrencyCodes = "recent_currency_codes"
    /// Review-prompt bookkeeping (`ReviewPromptCoordinator`): the marketing
    /// version last prompted on, and the Unix timestamps of the prompts inside
    /// the rolling 365-day window. Unset means never prompted — no bootstrap seed.
    static let reviewPromptLastVersion = "review_prompt_last_version"
    static let reviewPromptDates = "review_prompt_request_dates"
}

enum AppPreferenceDefaults {
    static let appAppearance = AppAppearance.system.rawValue
    static let textScale = AppTextScale.system.rawValue
    /// A new account's first debt or payment must default to the currency the
    /// Home hero already shows. Seeding USD in a soʻm-denominated market invited
    /// wrong-currency entries in real money flows.
    static let preferredPayCurrencyCodeSeed = "UZS"
    static let preferredPayCurrencyCodeFallback = "DEFAULT"
    /// THE bootstrap currency list — the only hardcoded pair left in the app.
    /// `GET /enums` widens this to the backend's full `CurrencyCodeEnum` (76 codes)
    /// on the first capabilities fetch and `AppState` persists that, but every
    /// screen has to render before the fetch lands. There used to be four
    /// independent `["UZS", "USD"]` literals covering that window (here, in
    /// `CurrencyPreferences`, in `PayFlowCurrencySupport`, in
    /// `ProfileCurrencySupport`); they could drift apart silently, so everything
    /// that needs a pre-network fallback now derives from this one array.
    static let supportedCurrencyCodeSeed = ["UZS", "USD"]
    /// The same list in the comma-separated shape `@AppStorage` persists.
    static let supportedCurrencyCodes = supportedCurrencyCodeSeed.joined(separator: ",")
}

/// An in-app Dynamic Type floor for readers who want the whole app bigger without
/// leaving the app to change the system setting — the market skews older. It only
/// ever RAISES the floor: a user who already runs an Accessibility text size keeps
/// it, and "System" opts out entirely. Profile presents the choice; the root
/// applies it through `.appTextScale`.
enum AppTextScale: String, CaseIterable, Identifiable {
    case system
    case large
    case extraLarge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "text_scale_system".localized
        case .large: return "text_scale_large".localized
        case .extraLarge: return "text_scale_extra_large".localized
        }
    }

    var subtitle: String {
        switch self {
        case .system: return "text_scale_system_subtitle".localized
        case .large: return "text_scale_large_subtitle".localized
        case .extraLarge: return "text_scale_extra_large_subtitle".localized
        }
    }

    /// The minimum Dynamic Type size this scale guarantees, or `nil` to defer wholly
    /// to the system. Used as the lower bound of an open-ended clamp so larger system
    /// settings are never shrunk.
    var dynamicTypeFloor: DynamicTypeSize? {
        switch self {
        case .system: return nil
        case .large: return .xLarge
        case .extraLarge: return .accessibility1
        }
    }
}

extension View {
    /// Raises the Dynamic Type floor to the chosen in-app text scale without ever
    /// capping it, so a bigger system/Accessibility size still wins. A no-op for
    /// `.system`.
    @ViewBuilder
    func appTextScale(_ scale: AppTextScale) -> some View {
        if let floor = scale.dynamicTypeFloor {
            self.dynamicTypeSize(floor...)
        } else {
            self
        }
    }
}

enum AppPreferences {
    private static let legacyPendingMyIDAuthSessionKey = "auth.pending_myid_session"

    static func bootstrap(defaults: UserDefaults = .standard) {
        // Pending MyID state contains identity data and SDK credentials. Restart verification after relaunch.
        defaults.removeObject(forKey: legacyPendingMyIDAuthSessionKey)

        if defaults.string(forKey: AppPreferenceKey.appAppearance) == nil {
            defaults.set(AppPreferenceDefaults.appAppearance, forKey: AppPreferenceKey.appAppearance)
        }
        if defaults.string(forKey: AppPreferenceKey.textScale) == nil {
            defaults.set(AppPreferenceDefaults.textScale, forKey: AppPreferenceKey.textScale)
        }
        if defaults.string(forKey: AppPreferenceKey.preferredPayCurrencyCode) == nil {
            defaults.set(
                AppPreferenceDefaults.preferredPayCurrencyCodeSeed,
                forKey: AppPreferenceKey.preferredPayCurrencyCode
            )
        }
        if defaults.string(forKey: AppPreferenceKey.supportedCurrencyCodes) == nil {
            defaults.set(
                AppPreferenceDefaults.supportedCurrencyCodes,
                forKey: AppPreferenceKey.supportedCurrencyCodes
            )
        }
        // App lock is off until somebody asks for it in Profile > Security. It only
        // ever existed as an `@AppStorage` default of `true`, which meant every
        // account was protected by a choice nobody made — and, before the gate was
        // moved to onboarding completion, locked people out of their own signup.
        if defaults.object(forKey: AppPreferenceKey.faceIDEnabled) == nil {
            defaults.set(false, forKey: AppPreferenceKey.faceIDEnabled)
        }
    }
}
