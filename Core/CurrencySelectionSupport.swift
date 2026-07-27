import Foundation
import SwiftUI

/// The currency rule every money-splitting path needs, kept beside the rest of the
/// currency support.
///
/// It belongs next to `MoneyCodec.isZeroDecimal` in `Core/Extensions.swift`; it
/// lives here because `Qarz-Qurs.xcodeproj/project.pbxproj` lists its sources
/// explicitly (objectVersion 77, no synchronized groups), so a new file would
/// silently fail to compile in. Same enum, same module — callers read
/// `MoneyCodec.minorStep(for:)` either way.
extension MoneyCodec {
    /// The smallest number of *storage* minor units the currency can actually
    /// express: 1 for a two-decimal currency, 100 for a zero-decimal one
    /// (UZS/ISK/JPY/KRW/VND).
    ///
    /// Mirrors `Money::minorStep()` — `app/Domain/Shared/Support/Money.php:99-106`,
    /// `(int) (10 ** (2 - $currency->decimals()))` — and its input,
    /// `CurrencyCodeEnum::decimals()` (`CurrencyCodeEnum.php:109-115`), which
    /// returns 0 for exactly those five codes.
    ///
    /// The distinction matters because the server stores *every* amount as
    /// `major * 100` regardless of currency (`Money::SCALE`, `Money.php:27`; the
    /// point is spelled out at `CurrencyCodeEnum.php:96-97`), so a legal UZS
    /// amount is one that lands on a multiple of 100 minor units. Anything else
    /// is `422 amount.sub_unit_not_allowed`
    /// (`Money::assertUnitIsRepresentable`, `Money.php:154-171`). Dividing a total
    /// in raw minor units is what produced "33333.34 soʻm" for a 100 000 / 3
    /// equal split: every split has to divide, floor and carry in `minorStep`
    /// units instead.
    static func minorStep(for code: String?) -> Int {
        isZeroDecimal(code) ? 100 : 1
    }
}

enum CurrencySelectionSupport {
    static func options(from supportedRaw: String) -> [String] {
        CurrencyPreferences.parseSupportedCodes(supportedRaw)
    }

    /// Reconciles the currency an open form is holding against the supported list.
    ///
    /// Every create form re-runs this from `.onChange(of: supportedCurrencyCodesStorage)`,
    /// which now fires MID-SESSION: `/enums` replaces the two-code bootstrap seed
    /// with the backend's 76 while a half-filled sheet is on screen. That must not
    /// silently rewrite what the user chose — a flipped code re-sanitizes the amount
    /// field behind them (a zero-decimal target truncates the tiyin they typed) and
    /// submits a debt in a currency they never picked.
    ///
    /// It cannot, and the reason is structural rather than lucky:
    ///  - the only codes a form can be holding before the widening are the ones the
    ///    seed offered, `AppPreferenceDefaults.supportedCurrencyCodeSeed` = UZS + USD;
    ///  - both are cases of the backend's `CurrencyCodeEnum`, so the widened list is
    ///    a strict superset of the seed;
    ///  - the guard below returns `current` untouched whenever the options contain
    ///    it, and only an option list that DROPS the held code reaches the fallback.
    ///
    /// So the re-default is reachable only by a narrowing — a backend that stops
    /// offering a code the form is already using — where keeping it would guarantee
    /// a `422 currency_code` on submit. That trade is deliberate.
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

/// The codes this person actually uses, most recent first.
///
/// A purely local affordance, never sent anywhere: at 76 supported currencies the
/// list a soʻm-and-dollar user needs is two rows long, and making them scroll past
/// AED/AFN/AMD to reach it is the whole difference between "we support 76
/// currencies" and "the currency picker got worse".
enum CurrencyRecents {
    /// Four fits above the fold on the smallest supported screen with the search
    /// field showing, and a "recent" group long enough to need its own scrolling
    /// defeats the point.
    static let limit = 4

    static func codes(
        supported: [String],
        defaults: UserDefaults = .standard
    ) -> [String] {
        let stored = defaults.string(forKey: AppPreferenceKey.recentCurrencyCodes) ?? ""
        let parsed = stored
            .split(separator: ",")
            .compactMap { MoneyCodec.normalizedCurrencyCode(String($0)) }
            .uniquedPreservingOrder()
            // A code the backend has stopped offering must not stay pinned at the
            // top of a picker that cannot select it.
            .filter { supported.contains($0) }
        return Array(parsed.prefix(limit))
    }

    static func record(_ code: String, defaults: UserDefaults = .standard) {
        guard let normalized = MoneyCodec.normalizedCurrencyCode(code) else { return }
        let stored = defaults.string(forKey: AppPreferenceKey.recentCurrencyCodes) ?? ""
        let previous = stored
            .split(separator: ",")
            .compactMap { MoneyCodec.normalizedCurrencyCode(String($0)) }
        let merged = ([normalized] + previous).uniquedPreservingOrder().prefix(limit)
        defaults.set(merged.joined(separator: ","), forKey: AppPreferenceKey.recentCurrencyCodes)
    }
}

/// Which control a currency choice deserves at a given size. Split out from the
/// views so the thresholds are one decision instead of four copies of
/// `if options.count <= 3`.
enum CurrencyPickerPresentation: Equatable {
    /// Two or three codes side by side — the shape the forms shipped with.
    case segmented
    /// A native pull-down. Comfortable while the whole list fits on screen.
    case menu
    /// A searchable sheet. Past `menuLimit` a pull-down is a blind scroll-hunt:
    /// 76 rows in a menu has no search field, no grouping and no way to jump.
    case searchSheet

    /// Above three the segments are too narrow to read a three-letter code.
    static let segmentedLimit = 3
    /// A pull-down that needs scrolling is already worse than a list; this is
    /// roughly what fits without one.
    static let menuLimit = 8

    /// - Parameters:
    ///   - rowCount: total selectable rows, including any non-currency leading
    ///     rows ("Default", "Automatic") — those take menu space too.
    ///   - allowsSegmented: false for the compact trailing slots (a settings row),
    ///     where a segmented control has no width to live in.
    static func resolve(rowCount: Int, allowsSegmented: Bool) -> CurrencyPickerPresentation {
        if allowsSegmented, rowCount <= segmentedLimit {
            return .segmented
        }
        return rowCount <= menuLimit ? .menu : .searchSheet
    }
}

/// A selectable row in a currency picker that is not itself a currency —
/// "Default (UZS)" on the pay currency, "Automatic" on the debt currency. They
/// are real tags the flow depends on, so they have to survive the switch from a
/// pull-down to the sheet rather than being dropped as decoration.
struct CurrencyPickerLeadingOption: Identifiable, Equatable {
    let tag: String
    let title: String

    var id: String { tag }
}

enum CurrencyPickerCatalog {
    /// The currency's name in the app's language, or `nil` when the platform has
    /// nothing better than the code itself. Names are what make search usable:
    /// "dollar", "рубль", "yevro" all reach the right row without knowing ISO codes.
    static func displayName(for code: String, locale: Locale) -> String? {
        guard let name = locale.localizedString(forCurrencyCode: code),
              name.caseInsensitiveCompare(code) != .orderedSame else {
            return nil
        }
        return name
    }

    /// Diacritic- and case-insensitive match on either the code or the name, so
    /// "so" finds soʻm and "USD" finds it by code.
    static func matches(code: String, name: String?, query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        if code.range(of: trimmed, options: options) != nil { return true }
        guard let name else { return false }
        return name.range(of: trimmed, options: options) != nil
    }

    static func filtered(_ codes: [String], query: String, locale: Locale) -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return codes }
        return codes.filter { matches(code: $0, name: displayName(for: $0, locale: locale), query: trimmed) }
    }
}

/// The one currency control. Renders whatever the option count deserves and, past
/// the pull-down limit, opens a searchable sheet with the user's recent codes
/// pinned above the full list.
///
/// Callers keep passing the same `selection` binding and `options` array they
/// passed a `Picker`; nothing about the values changes, only the affordance.
struct CurrencyPickerControl: View {
    @Binding var selection: String
    let options: [String]
    /// Accessibility/navigation title — the same string the caller used as the
    /// `Picker` label.
    let title: String
    /// Non-currency rows pinned above the codes, in order.
    var leadingOptions: [CurrencyPickerLeadingOption] = []
    /// `false` in a compact trailing slot, where segments have no room.
    var allowsSegmented: Bool = true

    @State private var isSheetPresented = false
    @Environment(\.colorScheme) private var colorScheme

    private var presentation: CurrencyPickerPresentation {
        CurrencyPickerPresentation.resolve(
            rowCount: options.count + leadingOptions.count,
            allowsSegmented: allowsSegmented
        )
    }

    private var selectedTitle: String {
        if let leading = leadingOptions.first(where: { $0.tag == selection }) {
            return leading.title
        }
        return selection
    }

    var body: some View {
        switch presentation {
        case .segmented:
            picker
                .pickerStyle(.segmented)
        case .menu:
            picker
                .pickerStyle(.menu)
        case .searchSheet:
            Button {
                isSheetPresented = true
            } label: {
                CurrencyPickerTriggerLabel(
                    valueText: selectedTitle,
                    isCompact: !allowsSegmented,
                    palette: ChatPalette(colorScheme: colorScheme)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(selectedTitle)
            .accessibilityHint("currency_picker_open_hint".localized)
            .sheet(isPresented: $isSheetPresented) {
                CurrencyPickerSheet(
                    selection: $selection,
                    options: options,
                    leadingOptions: leadingOptions,
                    title: title
                )
            }
        }
    }

    private var picker: some View {
        Picker(title, selection: $selection) {
            ForEach(leadingOptions) { option in
                Text(option.title).tag(option.tag)
            }
            ForEach(options, id: \.self) { code in
                Text(code).tag(code)
            }
        }
    }
}

/// The tappable stand-in for the pull-down: current value plus a disclosure, so
/// it still reads as "a choice lives here" rather than a button that does something.
private struct CurrencyPickerTriggerLabel: View {
    let valueText: String
    let isCompact: Bool
    let palette: ChatPalette

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            Text(valueText)
                .font(isCompact ? .footnote.weight(.semibold) : .body.weight(.medium))
                .foregroundStyle(isCompact ? AppColors.primary : Color.primary)
                .lineLimit(1)

            if !isCompact {
                Spacer(minLength: 0)
            }

            Image(systemName: "chevron.up.chevron.down")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(isCompact ? AppColors.primary : palette.textSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, isCompact ? 0 : AppSpacing.medium)
        .frame(minHeight: isCompact ? AppIconSize.medium : AppIconSize.control)
        .background(isCompact ? Color.clear : palette.surfaceAlt)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        .overlay {
            if !isCompact {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .stroke(palette.border, lineWidth: AppHairline.width(for: palette.colorScheme))
            }
        }
        // The compact trigger used to be 36pt tall with no horizontal padding, so
        // it was a footnote-sized "UZS" wide as well as short — under the 44pt
        // minimum on both axes. In the pay sheet the pay-currency and
        // source-currency rows sit one divider apart and set different things
        // (what the payer types in vs. what the obligation is denominated in), so
        // a low press changed the wrong one. Height alone would not have fixed it;
        // `appMinimumHitTarget` also widens the tappable box — and it carries the
        // `contentShape(Rectangle())` this view used to apply on its own.
        .appMinimumHitTarget(AppIconSize.medium)
    }
}

private struct CurrencyPickerSheet: View {
    @Binding var selection: String
    let options: [String]
    let leadingOptions: [CurrencyPickerLeadingOption]
    let title: String

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var localization = LocalizationManager.shared
    @State private var searchText = ""

    private var locale: Locale { localization.locale }

    private var recentCodes: [String] {
        CurrencyRecents.codes(supported: options)
    }

    private var filteredCodes: [String] {
        CurrencyPickerCatalog.filtered(options, query: searchText, locale: locale)
    }

    private var isSearching: Bool {
        !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        NavigationStack {
            List {
                // Search narrows one flat result list. Keeping "recent" pinned
                // while filtering would show the same code twice and make the
                // first result the wrong one.
                if !isSearching {
                    if !leadingOptions.isEmpty {
                        Section {
                            ForEach(leadingOptions) { option in
                                row(tag: option.tag, primary: option.title, secondary: nil)
                            }
                        }
                    }

                    if !recentCodes.isEmpty {
                        Section("currency_picker_recent".localized) {
                            ForEach(recentCodes, id: \.self) { code in
                                currencyRow(code)
                            }
                        }
                    }
                }

                Section(
                    isSearching
                        ? "currency_picker_results".localized
                        : "currency_picker_all".localized
                ) {
                    if filteredCodes.isEmpty {
                        Text("currency_picker_no_results".localized)
                            .font(.footnote)
                            .foregroundStyle(palette.textSecondary)
                    } else {
                        ForEach(filteredCodes, id: \.self) { code in
                            currencyRow(code)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(palette.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("currency_picker_search_prompt".localized)
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("close".localized) { dismiss() }
                }
            }
        }
    }

    private func currencyRow(_ code: String) -> some View {
        row(
            tag: code,
            primary: code,
            secondary: CurrencyPickerCatalog.displayName(for: code, locale: locale)
        )
    }

    private func row(tag: String, primary: String, secondary: String?) -> some View {
        Button {
            select(tag)
        } label: {
            HStack(spacing: AppSpacing.medium) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(primary)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    if let secondary {
                        Text(secondary)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: AppSpacing.small)

                if selection == tag {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(AppColors.primary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == tag ? [.isButton, .isSelected] : [.isButton])
    }

    private func select(_ tag: String) {
        selection = tag
        // Only real currency codes become recents; "Default"/"Automatic" are
        // routing tags, not currencies.
        if !leadingOptions.contains(where: { $0.tag == tag }) {
            CurrencyRecents.record(tag)
        }
        // No haptic here: every call site already wraps the control in its
        // feature's `…SelectionFeedback` modifier, which fires on the binding
        // change. Ticking twice for one tap is worse than not ticking at all.
        dismiss()
    }
}
