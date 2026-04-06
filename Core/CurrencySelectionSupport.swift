import Foundation

enum CurrencySelectionSupport {
    static func options(from supportedRaw: String) -> [String] {
        CurrencyPreferences.parseSupportedCodes(supportedRaw)
    }

    static func validatedSelection(
        current: String,
        preferredRaw: String,
        supportedRaw: String
    ) -> String {
        let options = options(from: supportedRaw)
        let normalizedCurrent = MoneyCodec.normalizedCurrencyCode(current)
            ?? current.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        guard options.contains(normalizedCurrent) else {
            return CurrencyPreferences.defaultSelection(
                preferredRaw: preferredRaw,
                supportedRaw: supportedRaw
            )
        }

        return normalizedCurrent
    }
}
