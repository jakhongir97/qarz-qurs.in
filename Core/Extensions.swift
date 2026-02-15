
import Foundation
import SwiftUI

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
        self.toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("button_done".localized) {
                    dismissKeyboard()
                }
            }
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

    static func currencyString(fromMinorUnits minorUnits: Int, code: String = "UZS") -> String {
        let sign = minorUnits < 0 ? "-" : ""
        let absolute = Swift.abs(minorUnits)
        let major = absolute / 100
        let fraction = absolute % 100

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "

        let majorText = formatter.string(from: NSNumber(value: major)) ?? "\(major)"
        let valueText = fraction == 0
            ? "\(sign)\(majorText)"
            : "\(sign)\(majorText).\(String(format: "%02d", fraction))"
        return "\(valueText) \(code)"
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
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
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
