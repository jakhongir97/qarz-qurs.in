import SwiftUI

/// The counterparty card of a 1:1 thread.
///
/// It used to sweep the whole user directory through `GET /users` and pick the
/// partner out of the result. That endpoint now validates
/// `'search' => ['required', 'string', 'min:3', …]`
/// (wepay app/Http/Controllers/Api/User/UsersListController.php:28-32) — an
/// unfiltered call is a 422, by design, because the directory must not be
/// enumerable. There is nothing to look up anyway: `ShowPairAction.php:77-86`
/// already embeds both members as `users: [{id, full_name}]`, which is the
/// whole of what the server will tell one member about the other. Phone and
/// account status are not part of that payload and are not fetchable from a
/// pair, so the card states the relationship instead of pretending to be a
/// contact record.
struct PairUserInfoView: View {
    let pair: Pair?
    let currentUserId: Int?
    let displayCurrencyCode: String?

    private var otherUserName: String {
        if let name = pair?.other?.fullName?.trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }

        if let currentUserId,
           let users = pair?.users,
           let name = users
                .first(where: { $0.id != currentUserId })?
                .fullName?
                .trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }

        // The screen title falls back to a plain word for a person, never the
        // internal "Direct User" entity label.
        return "user_default_name".localized
    }

    private var owesMinor: Int {
        max(pair?.currentUserOwesSum ?? 0, 0)
    }

    private var getsMinor: Int {
        max(pair?.currentUserTakesSum ?? 0, 0)
    }

    private var netMinor: Int {
        getsMinor - owesMinor
    }

    private var netByCurrency: [String: Int] {
        guard let pair else { return [:] }

        var net: [String: Int] = [:]
        for (code, amount) in pair.currentUserTakesByCurrency ?? [:] where amount != 0 {
            net[code, default: 0] += amount
        }
        for (code, amount) in pair.currentUserOwesByCurrency ?? [:] where amount != 0 {
            net[code, default: 0] -= amount
        }
        return net.filter { $0.value != 0 }
    }

    private var displayNetMinor: Int {
        // Whenever the pair has obligations in exactly one currency the honest
        // net is that currency's own bucket, not the converted sum: rounding in
        // `CurrencyConverter::convertMinor` can leave a couple of som behind on
        // a pair that is exactly settled in USD, which would read as an unpaid
        // balance the user cannot clear.
        if involvedCurrencyCodes.count == 1 {
            return netByCurrency[involvedCurrencyCodes[0]] ?? 0
        }
        if netByCurrency.count == 1, let single = netByCurrency.values.first {
            return single
        }
        return netMinor
    }

    // Minor units from different currencies must never be summed and shown
    // under one currency symbol; with several currencies in play the view
    // switches to per-currency rendering.
    private var involvedCurrencyCodes: [String] {
        var codes = Set<String>()
        for (code, amount) in pair?.currentUserTakesByCurrency ?? [:] where amount != 0 {
            codes.insert(code)
        }
        for (code, amount) in pair?.currentUserOwesByCurrency ?? [:] where amount != 0 {
            codes.insert(code)
        }
        return codes.sorted { CurrencyDisplaySupport.codeSort($0, $1) }
    }

    private var isMultiCurrency: Bool {
        involvedCurrencyCodes.count > 1
    }

    private var netTone: MoneyChatContextTone {
        if isMultiCurrency { return .neutral }
        if displayNetMinor > 0 { return .positive }
        if displayNetMinor < 0 { return .caution }
        return .neutral
    }

    private var netIcon: String {
        if isMultiCurrency { return "arrow.left.arrow.right.circle.fill" }
        if displayNetMinor > 0 { return "arrow.down.right.circle.fill" }
        if displayNetMinor < 0 { return "arrow.up.right.circle.fill" }
        return "checkmark.seal.fill"
    }

    private var netTitle: String {
        if isMultiCurrency { return "label_balance".localized }
        // The amount is rendered separately as the card's value, so this title
        // uses the placeholder-free key. Tearing "%@" out of the sentence
        // leaves a hole mid-phrase in Uzbek ("Sizga  qarz").
        if displayNetMinor > 0 { return "title_you_are_owed".localized }
        if displayNetMinor < 0 { return "you_need_to_pay".localized }
        return "you_are_settled".localized
    }

    private var balanceValueText: String {
        if isMultiCurrency,
           let summary = MoneyChatBalanceSupport.byCurrencySummaryText(netByCurrency: netByCurrency) {
            return summary
        }
        return displayNetMinor == 0 ? "settled".localized : formattedCurrency(abs(displayNetMinor))
    }

    /// The currency `current_user_owes_sum` / `current_user_takes_sum` are
    /// denominated in. `ShowPairAction.php:41-55,72` runs every obligation
    /// through `CurrencyConverter::convertMinor(…, config('currency.default_code'))`
    /// before summing, and emits that code beside them as
    /// `balances_currency_code` — so the sums are never in the obligation's own
    /// currency unless the two happen to coincide.
    private var convertedSumCurrencyCode: String {
        pair?.balancesCurrencyCode ?? displayCurrencyCode ?? "UZS"
    }

    /// Two different sources of money live on this screen and they must never
    /// be labelled with each other's code: the `*_by_currency` buckets are raw
    /// obligation minor units in their own currency, while the `*_sum` fields
    /// are those buckets already FX-converted into `balances_currency_code`.
    /// This used to label the converted sums with `involvedCurrencyCodes[0]`,
    /// which printed a UZS-converted figure behind a "$" on every USD pair —
    /// the rows disagreed with the hero above them by the exchange rate.
    private func formattedCurrency(_ amount: Int) -> String {
        MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: involvedCurrencyCodes.count == 1
                ? involvedCurrencyCodes[0]
                : convertedSumCurrencyCode
        )
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(spacing: AppSpacing.large) {
                    VStack(spacing: AppSpacing.small) {
                        AppAvatar(name: otherUserName, size: 84)

                        Text(otherUserName)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(AppSpacing.xLarge)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: AppRadius.medium)

                    MoneyChatContextCard(
                        icon: netIcon,
                        title: netTitle,
                        subtitle: "direct_profile_balance_subtitle".localized,
                        value: balanceValueText,
                        tone: netTone
                    )

                    // The phone/status card that used to sit here was fed by the
                    // directory sweep and is gone with it: a pair payload names
                    // the partner and nothing else, so those rows could only
                    // ever have shown "No phone" / "Unknown" — two dead rows
                    // that read as a broken screen.

                    // Ordinary balances stay monochrome — red is reserved for
                    // genuine failures; direction is carried by the labels and
                    // suffixes, matching the Home rows.
                    VStack(spacing: AppSpacing.small) {
                        if isMultiCurrency {
                            ForEach(Array(involvedCurrencyCodes.enumerated()), id: \.element) { index, code in
                                if index > 0 {
                                    Divider()
                                }
                                currencyMetricsSection(code)
                            }
                        } else if let code = involvedCurrencyCodes.first {
                            // A single-currency pair reads from the very same
                            // per-currency buckets the hero above uses. These
                            // rows used to render `current_user_*_sum` — the
                            // FX-converted totals — under this code's symbol,
                            // so a $100 loan showed a hero of "$100.00" over a
                            // row of "$1,260,000.00": the UZS conversion wearing
                            // a dollar sign. The header is dropped because the
                            // code is not in question when there is only one.
                            currencyMetricsSection(code, showsCode: false)
                        } else {
                            // No obligation buckets at all (an older payload, or
                            // a pair whose every bucket is zero): the converted
                            // sums are the only figures available, so they are
                            // labelled with the currency they are actually
                            // denominated in.
                            PairInfoMetricRow(
                                title: "label_you_owe".localized,
                                value: MoneyCodec.currencyString(
                                    fromMinorUnits: owesMinor,
                                    code: convertedSumCurrencyCode
                                ),
                                color: AppColors.textPrimary,
                                suffix: owesMinor == 0 ? nil : "suffix_pay".localized
                            )
                            PairInfoMetricRow(
                                title: "label_you_get".localized,
                                value: MoneyCodec.currencyString(
                                    fromMinorUnits: getsMinor,
                                    code: convertedSumCurrencyCode
                                ),
                                color: AppColors.textPrimary,
                                suffix: getsMinor == 0 ? nil : "suffix_receive".localized
                            )
                            PairInfoMetricRow(
                                title: "label_balance".localized,
                                value: MoneyCodec.currencyString(
                                    fromMinorUnits: abs(netMinor),
                                    code: convertedSumCurrencyCode
                                ),
                                color: AppColors.textPrimary,
                                suffix: netMinor == 0
                                    ? nil
                                    : (netMinor > 0 ? "suffix_receive".localized : "suffix_pay".localized)
                            )
                        }
                    }
                    .padding(AppSpacing.large)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: AppRadius.medium)
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xLarge)
            }
            .appBoundedScroll()
        }
        // The screen is about a person, so it carries the person's name; the
        // internal "Direct Profile" entity label never reaches the user.
        .navigationTitle(otherUserName)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func currencyMetricsSection(_ code: String, showsCode: Bool = true) -> some View {
        let owes = max(pair?.currentUserOwesByCurrency?[code] ?? 0, 0)
        let gets = max(pair?.currentUserTakesByCurrency?[code] ?? 0, 0)
        let net = gets - owes

        return VStack(alignment: .leading, spacing: AppSpacing.small) {
            if showsCode {
                Text(code)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            PairInfoMetricRow(
                title: "label_you_owe".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: owes, code: code),
                color: AppColors.textPrimary,
                suffix: owes == 0 ? nil : "suffix_pay".localized
            )
            PairInfoMetricRow(
                title: "label_you_get".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: gets, code: code),
                color: AppColors.textPrimary,
                suffix: gets == 0 ? nil : "suffix_receive".localized
            )
            PairInfoMetricRow(
                title: "label_balance".localized,
                value: MoneyCodec.currencyString(fromMinorUnits: abs(net), code: code),
                color: AppColors.textPrimary,
                suffix: net == 0
                    ? nil
                    : (net > 0 ? "suffix_receive".localized : "suffix_pay".localized)
            )
        }
    }
}

private struct PairInfoMetricRow: View {
    let title: String
    let value: String
    let color: Color
    var suffix: String? = nil

    var body: some View {
        // Three things on one line — label, figure, "to pay" — is one too many at
        // an accessibility size: the figure and its suffix are served first and
        // the 0.85 floor under the label runs out long before the label does, so
        // it truncated mid-word. Above that step the money moves under its label.
        AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                // A long localized label ("Balans" / "Sizga tegishli") yields
                // to the money it introduces instead of pushing it off the row.
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } trailing: { _ in
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                // Stacked money rows only align when the digits are tabular, and
                // roll when a refresh changes the balance. The amount keeps one
                // shrink-to-fit line so a big number never wraps or truncates.
                Text(value)
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .numericMoney(value)

                if let suffix {
                    Text(suffix)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
        }
    }
}
