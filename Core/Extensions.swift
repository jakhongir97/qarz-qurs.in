
import Foundation
import SwiftUI

private struct AuthLaunchAnimationActiveKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var authLaunchAnimationActive: Bool {
        get { self[AuthLaunchAnimationActiveKey.self] }
        set { self[AuthLaunchAnimationActiveKey.self] = newValue }
    }
}

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 1, 1, 0)
        }

        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

extension View {
    func keyboardToolbar() -> some View {
        #if targetEnvironment(simulator)
        self
        #else
        self.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("button_done".localized) {
                    dismissKeyboard()
                }
            }
        }
        #endif
    }

    /// A destructive decision needs unambiguous modality. The confirmation
    /// dialog floated over the form with no scrim, leaving the commit CTA lit
    /// underneath; a centered alert dims and blocks everything behind it.
    func discardChangesDialog(
        isPresented: Binding<Bool>,
        onDiscard: @escaping () -> Void
    ) -> some View {
        alert(
            "discard_changes_title".localized,
            isPresented: isPresented
        ) {
            Button("discard_changes_action".localized, role: .destructive) {
                // Throwing away entered work carries the same physical weight as
                // cancelling a payment request, which already buzzes on discard.
                AppHaptics.warning()
                onDiscard()
            }
            Button("keep_editing_action".localized, role: .cancel) {}
        } message: {
            Text("discard_changes_message".localized)
        }
    }
}

func dismissKeyboard() {
    UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
}

struct AvailableHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

extension View {
    func readAvailableHeight(_ height: Binding<CGFloat>) -> some View {
        background(
            GeometryReader { proxy in
                Color.clear.preference(key: AvailableHeightKey.self, value: proxy.size.height)
            }
        )
        .onPreferenceChange(AvailableHeightKey.self) { height.wrappedValue = $0 }
    }
}

extension Sequence where Element: Hashable {
    func uniquedPreservingOrder() -> [Element] {
        var seen: Set<Element> = []
        return filter { seen.insert($0).inserted }
    }
}

enum MoneyCodec {
    private static let parserLocale = Locale(identifier: "en_US_POSIX")
    private static let centsPerUnit = Decimal(100)
    private static let roundingBehavior = NSDecimalNumberHandler(
        roundingMode: .plain,
        scale: 0,
        raiseOnExactness: false,
        raiseOnOverflow: true,
        raiseOnUnderflow: true,
        raiseOnDivideByZero: true
    )

    static func normalizedCurrencyCode(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return normalized.isEmpty ? nil : normalized
    }

    static func minorUnits(fromMajorString raw: String) -> Int? {
        guard let sanitized = normalizedMajorDecimalString(raw) else {
            return nil
        }
        guard let decimal = Decimal(string: sanitized, locale: parserLocale) else {
            return nil
        }
        return minorUnits(fromMajorDecimal: decimal)
    }

    static func minorUnits(fromMajorDecimal value: Decimal) -> Int {
        let scaled = NSDecimalNumber(decimal: value * centsPerUnit)
            .rounding(accordingToBehavior: roundingBehavior)
        return scaled.intValue
    }

    static func decimalString(fromMinorUnits minorUnits: Int) -> String {
        let sign = minorUnits < 0 ? "-" : ""
        let absolute = Swift.abs(minorUnits)
        let major = absolute / 100
        let fraction = absolute % 100
        return "\(sign)\(major).\(String(format: "%02d", fraction))"
    }

    static func inputString(fromMinorUnits minorUnits: Int) -> String {
        let sign = minorUnits < 0 ? "-" : ""
        let absolute = Swift.abs(minorUnits)
        let major = absolute / 100
        let fraction = absolute % 100
        if fraction == 0 {
            return "\(sign)\(major)"
        }
        return "\(sign)\(major).\(String(format: "%02d", fraction))"
    }

    /// Currencies whose minor unit is dead in practice. UZS tiyin cannot be paid
    /// in cash, so an 8 200 / 3 split must not render "2 733,33" beside the
    /// whole-number amounts filling the rest of the screen.
    private static let zeroDecimalDisplayCodes: Set<String> = ["UZS", "JPY", "KRW", "VND"]

    /// Whether the currency has a dead minor unit in practice, so amount entry must
    /// forbid a decimal separator and formatting must not print a fraction.
    static func isZeroDecimal(_ code: String?) -> Bool {
        let normalized = normalizedCurrencyCode(code) ?? "UZS"
        return zeroDecimalDisplayCodes.contains(normalized)
    }

    static func currencyString(fromMinorUnits minorUnits: Int, code: String = "UZS") -> String {
        // The visible string keeps its ASCII-space grouping so the whole app shares
        // one numeric style regardless of the in-app language.
        formattedCurrency(fromMinorUnits: minorUnits, code: code, groupingSeparator: " ")
    }

    /// Same figure as `currencyString`, but grouped with the locale's own
    /// (non-breaking) separator instead of an ASCII space. VoiceOver reads "12 000"
    /// with a plain space as two separate numbers; the locale default keeps it a
    /// single spoken value. For `accessibilityLabel`s only — the visible label must
    /// stay `currencyString`.
    static func voiceOverAmountString(fromMinorUnits minorUnits: Int, code: String = "UZS") -> String {
        formattedCurrency(fromMinorUnits: minorUnits, code: code, groupingSeparator: nil)
    }

    /// - Parameter groupingSeparator: `" "` pins the visible ASCII-space style;
    ///   `nil` leaves the locale's own grouping separator, which VoiceOver treats as
    ///   part of one number.
    private static func formattedCurrency(
        fromMinorUnits minorUnits: Int,
        code: String,
        groupingSeparator: String?
    ) -> String {
        let normalizedCode = normalizedCurrencyCode(code) ?? "UZS"
        let sign = minorUnits < 0 ? "-" : ""
        let absolute = Swift.abs(minorUnits)
        let majorDecimal = NSDecimalNumber(value: absolute)
            .dividing(by: NSDecimalNumber(value: 100))
        // Minor units are a property of the currency, not of the amount. Deciding
        // per value printed "$45" one row above "$18.50" in the same list, which
        // reads as two different conventions rather than one system.
        let showsFraction = !zeroDecimalDisplayCodes.contains(normalizedCode)

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        // One locale decides the decimal separator: an unpinned formatter mixed
        // a comma decimal into the English UI.
        formatter.locale = LocalizationManager.shared.locale
        formatter.usesGroupingSeparator = true
        if let groupingSeparator {
            formatter.groupingSeparator = groupingSeparator
        }
        formatter.minimumFractionDigits = showsFraction ? 2 : 0
        formatter.maximumFractionDigits = showsFraction ? 2 : 0

        let formattedNumber = formatter.string(from: majorDecimal) ?? "\(majorDecimal)"
        let symbol = currencySymbol(for: normalizedCode)
        let isPrefixSymbol = symbol.trimmingCharacters(in: .whitespaces).rangeOfCharacter(from: CharacterSet.letters.union(.decimalDigits)) == nil

        if symbol.isEmpty {
            return "\(sign)\(formattedNumber) \(normalizedCode)"
        }

        if isPrefixSymbol {
            return "\(sign)\(symbol)\(formattedNumber)"
        }

        // Textual symbols (e.g., "UZS", "soʻm") look better after the amount.
        return "\(sign)\(formattedNumber) \(symbol)"
    }

    /// The one currency unit label for pickers and field suffixes. `currencyString`
    /// already prints "soʻm" for UZS, but bare `Text(code)` suffixes still showed
    /// "UZS" beside it on the same screen. This keeps UZS as "soʻm" everywhere while
    /// leaving other codes as their ISO code (a picker wants "USD", not "$").
    static func currencyLabel(for code: String) -> String {
        let normalized = normalizedCurrencyCode(code) ?? "UZS"
        return normalized == "UZS" ? currencySymbol(for: "UZS") : normalized
    }

    static func currencySymbol(for code: String) -> String {
        let normalized = normalizedCurrencyCode(code) ?? "UZS"

        if normalized == "UZS" {
            // The most-repeated word in the app follows the in-app language,
            // so a Cyrillic screen never reads "0 soʻm". A missing catalog
            // entry degrades to the key, which must never sit next to money.
            let localizedSymbol = "currency_symbol_uzs".localized
            return localizedSymbol == "currency_symbol_uzs" ? "soʻm" : localizedSymbol
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = normalized

        // Use a neutral locale so we do not accidentally localize into something unexpected.
        formatter.locale = Locale(identifier: "en_US_POSIX")
        let symbol = formatter.currencySymbol ?? normalized

        return symbol.isEmpty ? normalized : symbol
    }

    private static func normalizedMajorDecimalString(_ raw: String) -> String? {
        var sanitized = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !sanitized.isEmpty else { return nil }

        sanitized = sanitized.replacingOccurrences(of: " ", with: "")

        if let lastComma = sanitized.lastIndex(of: ","),
           let lastDot = sanitized.lastIndex(of: ".") {
            if lastComma > lastDot {
                // Locale variant like "1.234,56" -> "1234.56"
                sanitized = sanitized.replacingOccurrences(of: ".", with: "")
                sanitized = sanitized.replacingOccurrences(of: ",", with: ".")
            } else {
                // Locale variant like "1,234.56" -> "1234.56"
                sanitized = sanitized.replacingOccurrences(of: ",", with: "")
            }
        } else if sanitized.contains(",") {
            sanitized = sanitized.replacingOccurrences(of: ",", with: ".")
        }

        let decimalPattern = "^-?\\d+(?:\\.\\d{1,2})?$"
        guard sanitized.range(of: decimalPattern, options: .regularExpression) != nil else {
            return nil
        }

        return sanitized
    }
}

/// Amount-field input rules shared by every money entry flow, so the keyboard a
/// user is given and the value they can commit agree with the currency.
enum MoneyInput {
    /// Enforces the currency's fraction rule as the user types. For a zero-decimal
    /// currency (UZS, JPY, …) any decimal separator and the digits behind it are
    /// dropped — the field's regex used to accept "12.34" soʻm, an amount that
    /// cannot be paid. For a two-decimal currency a single separator and at most two
    /// fraction digits survive. Grouping spaces already in the text are preserved so
    /// a feature's live grouping is not fought.
    static func sanitize(_ text: String, currencyCode: String) -> String {
        let zeroDecimal = MoneyCodec.isZeroDecimal(currencyCode)
        var result = ""
        var separatorSeen = false
        var fractionDigits = 0

        for character in text {
            switch character {
            case " ":
                result.append(character) // keep grouping spaces intact
            case "-":
                if result.isEmpty { result.append(character) } // one leading minus only
            case ".", ",":
                guard !separatorSeen else { continue }
                // Remember the separator even when it is not emitted: a
                // zero-decimal currency must DROP the digits behind it, and
                // skipping the character alone silently promoted them to integer
                // digits ("12.34" soʻm became 1234 — a hundredfold overstatement).
                separatorSeen = true
                guard !zeroDecimal else { continue }
                result.append(character)
            default:
                guard character.isNumber else { continue }
                if separatorSeen {
                    guard !zeroDecimal else { continue }
                    guard fractionDigits < 2 else { continue }
                    fractionDigits += 1
                }
                result.append(character)
            }
        }
        return result
    }

    /// Caps an entered amount at `maxMinor` minor units (e.g. the outstanding
    /// balance) so an overpayment can't be typed. Text that is still partial
    /// ("12."), unparseable, or already at/below the cap is returned untouched; only
    /// a value strictly above the cap is rewritten to the cap.
    static func clamp(_ text: String, maxMinor: Int) -> String {
        guard maxMinor >= 0 else { return text }
        guard let minor = MoneyCodec.minorUnits(fromMajorString: text) else { return text }
        guard minor > maxMinor else { return text }
        return MoneyCodec.inputString(fromMinorUnits: maxMinor)
    }
}

/// Centralized helpers for currency defaults and parsing so all flows stay consistent.
enum CurrencyPreferences {
    private static let fallbackStorage = AppPreferenceDefaults.supportedCurrencyCodes

    /// Turns a comma-separated list from storage into normalized currency codes,
    /// ordered by the app's currency ranking rather than alphabetically — the
    /// first element seeds every picker, and in a soʻm-denominated app that must
    /// not be USD just because "U-S" sorts before "U-Z".
    static func parseSupportedCodes(_ storage: String?) -> [String] {
        let raw = storage ?? fallbackStorage
        let parsed = raw
            .split(separator: ",")
            .compactMap { MoneyCodec.normalizedCurrencyCode(String($0)) }
        let unique = parsed.uniquedPreservingOrder().sorted(by: CurrencyDisplaySupport.codeSort)
        return unique.isEmpty ? ["UZS", "USD"] : unique
    }

    /// Returns preferred code if it is set and not "DEFAULT".
    static func preferredCode(_ raw: String?) -> String? {
        guard let normalized = MoneyCodec.normalizedCurrencyCode(raw),
              normalized != "DEFAULT" else {
            return nil
        }
        return normalized
    }

    /// Safe default selection used to seed pickers.
    static func defaultSelection(preferredRaw: String?, supportedRaw: String?) -> String {
        let options = parseSupportedCodes(supportedRaw)
        if let preferred = preferredCode(preferredRaw), options.contains(preferred) {
            return preferred
        }
        return options.first ?? "UZS"
    }

    static func defaultSelectionFromDefaults(_ defaults: UserDefaults = .standard) -> String {
        defaultSelection(
            preferredRaw: defaults.string(forKey: AppPreferenceKey.preferredPayCurrencyCode),
            supportedRaw: defaults.string(forKey: AppPreferenceKey.supportedCurrencyCodes)
        )
    }

    static func preferredPayCurrencyCodeFromDefaults(_ defaults: UserDefaults = .standard) -> String? {
        preferredCode(defaults.string(forKey: AppPreferenceKey.preferredPayCurrencyCode))
    }
}

extension KeyedDecodingContainer {
    func decodeMinorUnits(forKey key: Key) throws -> Int {
        if let intValue = try? decode(Int.self, forKey: key) {
            return intValue
        }

        if let stringValue = try? decode(String.self, forKey: key),
           let minorUnits = MoneyCodec.minorUnits(fromMajorString: stringValue) {
            return minorUnits
        }

        if let doubleValue = try? decode(Double.self, forKey: key) {
            return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue))
        }

        throw DecodingError.typeMismatch(
            Int.self,
            DecodingError.Context(
                codingPath: codingPath + [key],
                debugDescription: "Expected money value as Int/Double/String."
            )
        )
    }

    func decodeMinorUnitsIfPresent(forKey key: Key) throws -> Int? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return nil }
        return try decodeMinorUnits(forKey: key)
    }
}

extension KeyedEncodingContainer {
    mutating func encodeMinorUnits(_ value: Int, forKey key: Key) throws {
        try encode(MoneyCodec.decimalString(fromMinorUnits: value), forKey: key)
    }

    mutating func encodeMinorUnitsIfPresent(_ value: Int?, forKey key: Key) throws {
        guard let value else { return }
        try encodeMinorUnits(value, forKey: key)
    }
}

enum DateParser {
    private static let internetWithFractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let internet: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let fullDateAndTime: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [
            .withFullDate,
            .withTime,
            .withTimeZone,
            .withDashSeparatorInDate,
            .withColonSeparatorInTime
        ]
        return formatter
    }()

    private static let fullDateAndTimeWithoutTimezone: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [
            .withFullDate,
            .withTime,
            .withDashSeparatorInDate,
            .withColonSeparatorInTime
        ]
        return formatter
    }()

    private static let fullDateOnly: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate]
        return formatter
    }()

    static func parse(_ rawValue: String?) -> Date? {
        guard let rawValue else { return nil }
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return nil }

        let parsers = [
            internetWithFractional,
            internet,
            fullDateAndTime,
            fullDateAndTimeWithoutTimezone,
            fullDateOnly
        ]
        for parser in parsers {
            if let date = parser.date(from: value) {
                return date
            }
        }

        if let epoch = Double(value) {
            if epoch > 1_000_000_000_000 {
                return Date(timeIntervalSince1970: epoch / 1000)
            }
            if epoch > 0 {
                return Date(timeIntervalSince1970: epoch)
            }
        }

        return nil
    }

    static func shortDateLabel(from rawValue: String?) -> String? {
        guard let date = parse(rawValue) else { return nil }
        return shortDateLabel(from: date)
    }

    static func shortDateLabel(from date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today".localized }
        if calendar.isDateInYesterday(date) { return "yesterday".localized }
        return AppDateFormat.day(date)
    }
}

/// Optional due-date input backed by a real date picker; hand-typing
/// "YYYY-MM-DD" invites format errors a picker can't produce. The bound
/// string stays in the wire format ("yyyy-MM-dd", empty = no due date).
struct AppDueDateField: View {
    let title: String
    @Binding var isoDate: String
    var titleColor: Color = AppColors.textSecondary

    private static let wireFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    private var hasDueDate: Binding<Bool> {
        Binding(
            get: { !isoDate.isEmpty },
            set: { enabled in
                isoDate = enabled ? Self.wireFormatter.string(from: Date()) : ""
            }
        )
    }

    private var dateBinding: Binding<Date> {
        Binding(
            get: { Self.wireFormatter.date(from: isoDate) ?? Date() },
            set: { isoDate = Self.wireFormatter.string(from: $0) }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: hasDueDate) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(titleColor)
            }
            .toggleStyle(.appSwitch)

            if !isoDate.isEmpty {
                DatePicker(
                    title,
                    selection: dateBinding,
                    in: Date()...,
                    displayedComponents: .date
                )
                .datePickerStyle(.compact)
                .labelsHidden()
                .environment(\.locale, LocalizationManager.shared.locale)
                .tint(AppColors.primary)
            }
        }
    }
}

/// Locale-aware date rendering that follows the in-app language.
/// Hardcoded "MMM d" patterns render US-order dates for ru/uz users;
/// localized templates let the locale decide order and separators.
enum AppDateFormat {
    private static var cache: [String: DateFormatter] = [:]

    private static func formatter(template: String) -> DateFormatter {
        let locale = LocalizationManager.shared.locale
        let key = template + "|" + locale.identifier
        if let cached = cache[key] { return cached }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.setLocalizedDateFormatFromTemplate(template)
        cache[key] = formatter
        return formatter
    }

    /// e.g. en "Mar 9", ru "9 мар.", uz "9-mar"
    static func day(_ date: Date) -> String {
        formatter(template: "MMMd").string(from: date)
    }

    /// e.g. en "Mar 9, 2026", ru "9 мар. 2026 г."
    static func date(_ date: Date) -> String {
        formatter(template: "yMMMd").string(from: date)
    }

    /// A proof/receipt timestamp for payment and activity detail rows: date + time +
    /// timezone abbreviation, so "when did this settle" is answerable and
    /// unambiguous across zones. The year is dropped only for dates in the current
    /// year (like `day`); any other year always carries its year, so a receipt from
    /// last December never reads as this December. `j` follows the locale's 12/24h
    /// preference; `z` is the zone abbreviation (e.g. "GMT+5").
    static func receipt(_ date: Date) -> String {
        let calendar = Calendar.current
        let sameYear = calendar.component(.year, from: date)
            == calendar.component(.year, from: Date())
        let template = sameYear ? "MMMdjmmz" : "yMMMdjmmz"
        return formatter(template: template).string(from: date)
    }
}

enum Analytics {
    static func track(_ event: String, properties: [String: String] = [:]) {
#if DEBUG
        let payload = properties
            .sorted { $0.key < $1.key }
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: ", ")

        if payload.isEmpty {
            print("[Analytics] \(event)")
        } else {
            print("[Analytics] \(event) { \(payload) }")
        }
#endif
    }
}
