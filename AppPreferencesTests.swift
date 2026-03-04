import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("App Preferences Defaults")
struct AppPreferencesTests {
    @Test("bootstrap seeds defaults when values are missing")
    func testBootstrapSeedsMissingValues() {
        let defaults = makeIsolatedDefaults(prefix: "bootstrap-seed")

        AppPreferences.bootstrap(defaults: defaults)

        #expect(defaults.string(forKey: AppPreferenceKey.appTheme) == AppPreferenceDefaults.appTheme)
        #expect(
            defaults.string(forKey: AppPreferenceKey.preferredPayCurrencyCode)
                == AppPreferenceDefaults.preferredPayCurrencyCodeSeed
        )
        #expect(
            defaults.string(forKey: AppPreferenceKey.supportedCurrencyCodes)
                == AppPreferenceDefaults.supportedCurrencyCodes
        )
    }

    @Test("bootstrap preserves existing user values")
    func testBootstrapPreservesExistingValues() {
        let defaults = makeIsolatedDefaults(prefix: "bootstrap-preserve")
        defaults.set("light", forKey: AppPreferenceKey.appTheme)
        defaults.set("EUR", forKey: AppPreferenceKey.preferredPayCurrencyCode)
        defaults.set("EUR,USD", forKey: AppPreferenceKey.supportedCurrencyCodes)

        AppPreferences.bootstrap(defaults: defaults)

        #expect(defaults.string(forKey: AppPreferenceKey.appTheme) == "light")
        #expect(defaults.string(forKey: AppPreferenceKey.preferredPayCurrencyCode) == "EUR")
        #expect(defaults.string(forKey: AppPreferenceKey.supportedCurrencyCodes) == "EUR,USD")
    }

    @Test("currency preference helpers read from provided defaults")
    func testCurrencyPreferenceHelpersReadDefaults() {
        let defaults = makeIsolatedDefaults(prefix: "currency-helper")
        defaults.set("usd", forKey: AppPreferenceKey.preferredPayCurrencyCode)
        defaults.set("uzs,usd", forKey: AppPreferenceKey.supportedCurrencyCodes)

        #expect(CurrencyPreferences.preferredPayCurrencyCodeFromDefaults(defaults) == "USD")
        #expect(CurrencyPreferences.defaultSelectionFromDefaults(defaults) == "USD")
    }
}

private func makeIsolatedDefaults(prefix: String) -> UserDefaults {
    let suiteName = "AppPreferencesTests.\(prefix).\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}
