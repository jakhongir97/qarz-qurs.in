import Foundation
import Testing
@testable import Qarz_Qurs

@Suite("Localization Manager Behavior")
struct LocalizationManagerTests {
    @Test("uses saved language from injected defaults and persists changes back")
    func testLanguagePersistenceWithInjectedDefaults() {
        let defaults = makeLocalizationDefaults(prefix: "persistence")
        defaults.set("uz", forKey: AppPreferenceKey.appLanguage)

        let manager = LocalizationManager(defaults: defaults, bundle: .main)
        #expect(manager.language == .uzbek)

        manager.language = .english
        #expect(defaults.string(forKey: AppPreferenceKey.appLanguage) == "en")
    }

    @Test("defaults to english when no saved language exists")
    func testDefaultsToEnglish() {
        let defaults = makeLocalizationDefaults(prefix: "default-english")

        let manager = LocalizationManager(defaults: defaults, bundle: .main)

        #expect(manager.language == .english)
    }

    @Test("resolves localized strings from the selected bundled language")
    func testLocalizedStringFromSelectedLanguage() {
        let defaults = makeLocalizationDefaults(prefix: "bundle-lookup")
        let manager = LocalizationManager(defaults: defaults, bundle: .main)
        manager.language = .uzbek

        #expect(manager.localized("enter_phone") == "Telefon raqamingizni kiriting")
    }

    @Test("falls back to english and then to key when selected bundle is missing entries")
    func testEnglishAndKeyFallback() throws {
        let bundleURL = try makeLocalizationTestBundle(translationsByLanguage: [
            "en": [
                "greeting": "Hello"
            ],
            "uz": [:]
        ])
        defer { try? FileManager.default.removeItem(at: bundleURL) }

        let bundle = try #require(Bundle(path: bundleURL.path))
        let defaults = makeLocalizationDefaults(prefix: "fallbacks")
        let manager = LocalizationManager(defaults: defaults, bundle: bundle)
        manager.language = .uzbek

        #expect(manager.localized("greeting") == "Hello")
        #expect(manager.localized("unknown_key") == "unknown_key")
    }
}

private func makeLocalizationDefaults(prefix: String) -> UserDefaults {
    let suiteName = "LocalizationManagerTests.\(prefix).\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    return defaults
}

private func makeLocalizationTestBundle(
    translationsByLanguage: [String: [String: String]]
) throws -> URL {
    let fileManager = FileManager.default
    let bundleURL = fileManager.temporaryDirectory
        .appendingPathComponent("LocalizationManagerTests-\(UUID().uuidString).bundle")
    try fileManager.createDirectory(at: bundleURL, withIntermediateDirectories: true)

    let infoPlistURL = bundleURL.appendingPathComponent("Info.plist")
    let infoPlist: NSDictionary = [
        "CFBundleIdentifier": "LocalizationManagerTests.\(UUID().uuidString)",
        "CFBundleName": "LocalizationManagerTests",
        "CFBundlePackageType": "BNDL"
    ]
    guard infoPlist.write(to: infoPlistURL, atomically: true) else {
        throw TestBundleError.failedToWriteInfoPlist
    }

    for (language, translations) in translationsByLanguage {
        let languageDirectoryURL = bundleURL.appendingPathComponent("\(language).lproj")
        try fileManager.createDirectory(at: languageDirectoryURL, withIntermediateDirectories: true)

        let stringsURL = languageDirectoryURL.appendingPathComponent("Localizable.strings")
        let contents = translations
            .sorted { $0.key < $1.key }
            .map { key, value in
                "\"\(key)\" = \"\(value)\";"
            }
            .joined(separator: "\n")
        let fileContents = contents.isEmpty ? "/* empty test strings */\n" : contents
        try fileContents.write(to: stringsURL, atomically: true, encoding: .utf8)
    }

    return bundleURL
}

private enum TestBundleError: Error {
    case failedToWriteInfoPlist
}
