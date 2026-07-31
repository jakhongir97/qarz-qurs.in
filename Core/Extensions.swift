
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

    /// The backend's hard domain ceiling in storage minor units
    /// (`Money::MAX_MINOR`, i.e. `Money::MAX_MAJOR` = "9999999999.99"). It is the
    /// tightest money column in the schema — `debts.finalized_amount` and
    /// `debt_participants.planned_amount` are DECIMAL(12,2) — so anything above it
    /// cannot be persisted and comes back as `422 amount.exceeds_max`.
    static let maxMinorUnits = 999_999_999_999

    /// The same ceiling narrowed to what the currency can actually express. The
    /// backend's ceiling is currency-agnostic, but a zero-decimal currency cannot
    /// carry the trailing "99": sending 9999999999.99 as UZS is a
    /// `422 amount.sub_unit_not_allowed`, not a legal maximum.
    static func ceilingMinorUnits(for code: String?) -> Int {
        isZeroDecimal(code) ? maxMinorUnits - (maxMinorUnits % 100) : maxMinorUnits
    }

    /// Why an entered amount could not become minor units. A live amount field has
    /// to tell "the user is mid-keystroke" apart from "this is past the domain
    /// ceiling": the first must be left alone, the second must snap back — a plain
    /// `nil` collapsed both into "leave the text as typed".
    enum MajorAmountParse: Equatable {
        case value(Int)
        case exceedsCeiling
        case unparseable
    }

    static func parse(majorString raw: String) -> MajorAmountParse {
        guard let sanitized = normalizedMajorDecimalString(raw),
              let decimal = Decimal(string: sanitized, locale: parserLocale) else {
            return .unparseable
        }
        guard let minor = minorUnits(fromMajorDecimal: decimal) else {
            return .exceedsCeiling
        }
        return .value(minor)
    }

    static func minorUnits(fromMajorString raw: String) -> Int? {
        guard case .value(let minor) = parse(majorString: raw) else {
            return nil
        }
        return minor
    }

    /// - Returns: `nil` past the domain ceiling, because up there no honest figure
    ///   exists to return.
    static func minorUnits(fromMajorDecimal value: Decimal) -> Int? {
        // Bound BEFORE `.intValue` — and before the ×100 — because `.intValue`
        // truncates silently: "99999999999999999999" used to land as a fabricated
        // figure and ~24 digits went NEGATIVE, and the split preview rendered that
        // number back to the user before anything was ever submitted. The server
        // rejects this whole range with `amount.exceeds_max`, so there is no legal
        // value up here worth clamping to instead.
        guard !value.isNaN,
              value <= maxMajorDecimal,
              value >= -maxMajorDecimal else {
            return nil
        }
        let scaled = NSDecimalNumber(decimal: value * centsPerUnit)
            .rounding(accordingToBehavior: roundingBehavior)
        return scaled.intValue
    }

    /// `Money::MAX_MAJOR` ("9999999999.99") as a Decimal. Signed on the way in:
    /// balances read back from the DECIMAL columns carry a leading minus.
    private static let maxMajorDecimal = Decimal(maxMinorUnits) / centsPerUnit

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
    ///
    /// This set must stay identical to `CurrencyCodeEnum::decimals()` on the server
    /// (UZS plus the four ISO-4217 exponent-0 codes). ISK was missing here, so an
    /// ISK field offered a decimal separator and the amount behind it came back as
    /// `422 amount.sub_unit_not_allowed`.
    private static let zeroDecimalDisplayCodes: Set<String> = ["UZS", "ISK", "JPY", "KRW", "VND"]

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

    /// The same spoken form, for callers that hold only the display string.
    /// The grouping separator is the ONLY thing `currencyString` overrides, so
    /// putting the locale's own separator back reproduces `voiceOverAmountString`
    /// exactly — including a summary string that joins several currencies.
    /// For `accessibilityLabel`s only.
    static func voiceOverAmountString(fromDisplayString displayString: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = LocalizationManager.shared.locale
        let separator: String = formatter.groupingSeparator ?? ""
        guard separator != " " else { return displayString }

        let characters = Array(displayString)
        var spoken = ""
        for (index, character) in characters.enumerated() {
            // Only a space BETWEEN two digits groups a number. The space before
            // "so\u{2018}m" and the one around a "+" join must survive as a pause.
            let groupsDigits = character == " "
                && index > 0
                && characters[index - 1].isNumber
                && index + 1 < characters.count
                && characters[index + 1].isNumber
            spoken.append(groupsDigits ? separator : String(character))
        }
        return spoken
    }

    /// - Parameter groupingSeparator: `" "` pins the visible ASCII-space style;
    ///   `nil` leaves the locale's own grouping separator, which VoiceOver treats as
    ///   part of one number.
    /// The figure someone is asked to swear to, or warned about, stated exactly.
    ///
    /// `currencyString` prints a zero-decimal currency in whole units, which is
    /// right for a balance and wrong for an attested amount. UZS obligations
    /// really can carry tiyin — the server splits raw minor units with no
    /// rounding (`FinalizeExpenseCoreAction.php:125-130`) — so a 34-tiyin
    /// shortfall rendered "0 soʻm", a warning that denied itself, and a cash
    /// request rendered a figure that was not the amount being applied.
    ///
    /// Only the remainder-bearing case differs; a whole amount formats exactly
    /// as `currencyString`, so nothing changes for the overwhelming majority.
    /// This is for receipts, sworn confirmations and shortfall notices — not for
    /// list rows, where mixed precision would read as two conventions.
    static func exactCurrencyString(fromMinorUnits minorUnits: Int, code: String = "UZS") -> String {
        let normalizedCode = normalizedCurrencyCode(code) ?? "UZS"
        let step = minorStep(for: normalizedCode)
        guard step > 1, minorUnits % step != 0 else {
            return currencyString(fromMinorUnits: minorUnits, code: normalizedCode)
        }
        return formattedCurrency(
            fromMinorUnits: minorUnits,
            code: normalizedCode,
            groupingSeparator: " ",
            forcesFraction: true
        )
    }

    private static func formattedCurrency(
        fromMinorUnits minorUnits: Int,
        code: String,
        groupingSeparator: String?,
        forcesFraction: Bool = false
    ) -> String {
        let normalizedCode = normalizedCurrencyCode(code) ?? "UZS"
        let sign = minorUnits < 0 ? "-" : ""
        let absolute = Swift.abs(minorUnits)
        let majorDecimal = NSDecimalNumber(value: absolute)
            .dividing(by: NSDecimalNumber(value: 100))
        // Minor units are a property of the currency, not of the amount. Deciding
        // per value printed "$45" one row above "$18.50" in the same list, which
        // reads as two different conventions rather than one system.
        let showsFraction = forcesFraction || !zeroDecimalDisplayCodes.contains(normalizedCode)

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
        // NumberFormatter defaults to .halfEven, which rounds a .50 tail UP — so a
        // zero-decimal currency displayed more owed than was owed (3.50 soʻm read
        // as "4 soʻm"). Never overstate a debt: floor it, matching the previews.
        // Display-only; the underlying residual is MON-1/NEW-MON-C's job.
        formatter.roundingMode = .down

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
    /// ("12.") or unparseable, or already at/below the cap, is returned untouched;
    /// only a value strictly above the cap is rewritten to the cap.
    static func clamp(_ text: String, maxMinor: Int) -> String {
        guard maxMinor >= 0 else { return text }
        switch MoneyCodec.parse(majorString: text) {
        case .value(let minor):
            guard minor > maxMinor else { return text }
            return MoneyCodec.inputString(fromMinorUnits: maxMinor)
        case .exceedsCeiling:
            // Past the domain ceiling the parser has no figure to compare, and
            // returning the text untouched is what let a 20-digit entry survive
            // into the split preview as a wrapped (sometimes negative) amount.
            return MoneyCodec.inputString(fromMinorUnits: maxMinor)
        case .unparseable:
            // Mid-keystroke ("12.", "-") — never fight the user's typing.
            return text
        }
    }

    /// Live thousands grouping in the same ASCII-space style `MoneyCodec` renders,
    /// so the field and the labels around it share one numeric style. The parser
    /// strips spaces, so grouped text round-trips losslessly back through
    /// `minorUnits(fromMajorString:)`.
    static func grouped(_ raw: String) -> String {
        let text = raw.replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return "" }

        var integerPart = text
        var decimalTail = ""
        if let separatorIndex = text.lastIndex(where: { $0 == "." || $0 == "," }) {
            integerPart = String(text[text.startIndex..<separatorIndex])
            decimalTail = String(text[separatorIndex...])
        }

        let digits = integerPart.filter(\.isNumber)
        guard !digits.isEmpty else { return text }

        var groupedReversed: [Character] = []
        for (offset, character) in digits.reversed().enumerated() {
            if offset != 0, offset.isMultiple(of: 3) {
                groupedReversed.append(" ")
            }
            groupedReversed.append(character)
        }
        let sign = integerPart.hasPrefix("-") ? "-" : ""
        return sign + String(groupedReversed.reversed()) + decimalTail
    }

    /// The one pass every amount field runs, in order: enforce the currency's
    /// fraction rule, clamp to the backend's domain ceiling, apply the caller's own
    /// cap, then re-group for display.
    ///
    /// Attach it to `.onChange` of BOTH the text and the currency code. The second
    /// is the point: the sanitizer only ever saw keystrokes, so typing "12.34"
    /// under USD and then switching to UZS left the stale tiyin in the field and
    /// submitted it (`422 amount.sub_unit_not_allowed`). Feeding the current text
    /// back through with the new code rewrites it to "12" — the function is
    /// idempotent, so re-running it on unchanged text is free.
    ///
    /// - Parameter capMinor: an optional per-field cap in minor units (an
    ///   outstanding balance, a remaining share). `nil` leaves only the ceiling.
    static func normalizedForDisplay(
        _ text: String,
        currencyCode: String,
        capMinor: Int? = nil
    ) -> String {
        var normalized = sanitize(text, currencyCode: currencyCode)
        normalized = clamp(normalized, maxMinor: MoneyCodec.ceilingMinorUnits(for: currencyCode))
        if let capMinor {
            // A caller's cap is a raw minor figure (a balance, a remaining share) and
            // is not guaranteed to land on the currency's own unit, so re-run the
            // fraction rule over the rewritten text rather than trusting the cap.
            normalized = sanitize(clamp(normalized, maxMinor: capMinor), currencyCode: currencyCode)
        }
        return grouped(normalized)
    }
}

/// Centralized helpers for currency defaults and parsing so all flows stay consistent.
enum CurrencyPreferences {
    private static let fallbackStorage = AppPreferenceDefaults.supportedCurrencyCodes

    /// Last parse, keyed by the exact raw storage string.
    ///
    /// `parseSupportedCodes` is reached from computed properties that run inside
    /// `body` (e.g. `CreateDebtView.currencyOptions`). At two codes the work was
    /// invisible; at the backend's 76 it is ~480 comparisons per call and
    /// `CurrencyDisplaySupport.codeSort` trims + uppercases both sides of every
    /// one of them, so a scrolling form re-allocated ~1000 strings a frame. The
    /// storage string changes at most once per session, so a one-entry memo makes
    /// the widening free. Guarded by a lock because `body` is main-actor but the
    /// helper is a plain `static func` any caller may reach.
    private static let cacheLock = NSLock()
    private static var cachedRaw: String?
    private static var cachedCodes: [String] = []

    /// Turns a comma-separated list from storage into normalized currency codes,
    /// ordered by the app's currency ranking rather than alphabetically — the
    /// first element seeds every picker, and in a soʻm-denominated app that must
    /// not be USD just because "U-S" sorts before "U-Z".
    static func parseSupportedCodes(_ storage: String?) -> [String] {
        let raw = storage ?? fallbackStorage

        cacheLock.lock()
        if cachedRaw == raw {
            let hit = cachedCodes
            cacheLock.unlock()
            return hit
        }
        cacheLock.unlock()

        let parsed = raw
            .split(separator: ",")
            .compactMap { MoneyCodec.normalizedCurrencyCode(String($0)) }
        let unique = parsed.uniquedPreservingOrder().sorted(by: CurrencyDisplaySupport.codeSort)
        let resolved = unique.isEmpty ? AppPreferenceDefaults.supportedCurrencyCodeSeed : unique

        cacheLock.lock()
        cachedRaw = raw
        cachedCodes = resolved
        cacheLock.unlock()

        return resolved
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
    ///
    /// `options.first` is load-bearing and must stay rank-ordered, not alphabetical:
    /// once `/enums` widens the list to 76 codes an alphabetical first element would
    /// be AED, so every fresh draft in a soʻm-denominated app would open in dirhams.
    /// `parseSupportedCodes` sorts through `CurrencyDisplaySupport.codeSort`, which
    /// pins UZS at rank 0, so widening cannot move the head of the list.
    static func defaultSelection(preferredRaw: String?, supportedRaw: String?) -> String {
        let options = parseSupportedCodes(supportedRaw)
        if let preferred = preferredCode(preferredRaw), options.contains(preferred) {
            return preferred
        }
        return options.first ?? AppPreferenceDefaults.preferredPayCurrencyCodeSeed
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
        // Contract §1: money is a decimal string in MAJOR units in both directions
        // ("50000.00"), never a float and never an integer — every response builds
        // its amounts through `Money::fromMinor()`, which always emits that string.
        // So the String branch has to win outright.
        if let stringValue = try? decode(String.self, forKey: key),
           let minorUnits = MoneyCodec.minorUnits(fromMajorString: stringValue) {
            return minorUnits
        }

        // A bare JSON number is off-contract, so the only safe reading is the one
        // the contract gives every other shape: MAJOR units. This branch used to
        // return the integer as-is, i.e. as minor units, which turned an
        // off-contract `50000` into 500,00 soʻm — a silent 100x understatement,
        // and one that disagreed with the Double branch right below it.
        if let intValue = try? decode(Int.self, forKey: key),
           let minorUnits = MoneyCodec.minorUnits(fromMajorDecimal: Decimal(intValue)) {
            return minorUnits
        }

        if let doubleValue = try? decode(Double.self, forKey: key),
           let minorUnits = MoneyCodec.minorUnits(fromMajorDecimal: Decimal(doubleValue)) {
            return minorUnits
        }

        throw DecodingError.typeMismatch(
            Int.self,
            DecodingError.Context(
                codingPath: codingPath + [key],
                debugDescription: "Expected money as a major-unit decimal string (e.g. \"50000.00\") within the domain ceiling."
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
    /// One line saying what this date is for. It sits beside a free-text "Period"
    /// on every create form, and the two were indistinguishable without it.
    var caption: String? = nil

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

            if let caption {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(titleColor)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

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
    /// Guarded by a lock rather than by `@MainActor`: the callers are plain
    /// `static func`s on nonisolated helpers (`DateParser.shortDateLabel`, the
    /// presentation and snapshot builders), so isolating this enum would cascade
    /// through all of them. `DateFormatter` is itself thread-safe for formatting.
    private static let cacheLock = NSLock()
    private static var cache: [String: DateFormatter] = [:]

    private static func formatter(template: String) -> DateFormatter {
        let locale = LocalizationManager.shared.locale
        let key = template + "|" + locale.identifier
        cacheLock.lock()
        defer { cacheLock.unlock() }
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
