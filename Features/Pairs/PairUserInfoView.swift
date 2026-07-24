import SwiftUI

struct PairUserInfoView: View {
    let pair: Pair?
    let currentUserId: Int?
    let displayCurrencyCode: String?
    @StateObject private var usersViewModel = UsersViewModel()
    @Environment(\.colorScheme) private var colorScheme

    private var palette: ChatPalette { ChatPalette(colorScheme: colorScheme) }

    private var otherUserId: Int? {
        if let id = pair?.other?.id {
            return id
        }

        if let currentUserId,
           let users = pair?.users,
           let other = users.first(where: { $0.id != currentUserId }) {
            return other.id
        }

        return pair?.userMinId ?? pair?.userMaxId
    }

    private var otherUserName: String {
        if let resolved = resolvedUserName {
            return resolved
        }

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

        return "direct_user".localized
    }

    private var resolvedUser: User? {
        guard let otherUserId else { return nil }
        return usersViewModel.users.first(where: { $0.id == otherUserId })
    }

    private var resolvedUserName: String? {
        guard let resolvedUser else { return nil }
        let value = resolvedUser.fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private var phoneText: String {
        guard let value = resolvedUser?.phone?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return "no_phone".localized
        }
        return value
    }

    private var roleText: String {
        resolvedUser?.role?.capitalized ?? "member".localized
    }

    private var statusText: String {
        resolvedUser?.status?.title ?? "unknown".localized
    }

    private var initials: String {
        let words = otherUserName.split(separator: " ")
        if let first = words.first?.first {
            if words.count > 1, let second = words.last?.first {
                return "\(first)\(second)".uppercased()
            }
            return String(first).uppercased()
        }
        return "?"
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
        if isMultiCurrency { return "label_net_position".localized }
        if displayNetMinor > 0 { return "you_are_owed".localized.replacingOccurrences(of: "%@", with: "") }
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

    private func formattedCurrency(_ amount: Int) -> String {
        MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: involvedCurrencyCodes.count == 1
                ? involvedCurrencyCodes[0]
                : (displayCurrencyCode ?? "UZS")
        )
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(spacing: 10) {
                        Circle()
                            .fill(palette.surfaceAlt)
                            .frame(width: 84, height: 84)
                            .overlay(
                                Text(initials)
                                    .font(.title.weight(.bold))
                                    .foregroundStyle(.primary)
                            )

                        Text(otherUserName)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: 20)

                    MoneyChatContextCard(
                        icon: netIcon,
                        title: netTitle,
                        subtitle: "direct_profile_balance_subtitle".localized,
                        value: balanceValueText,
                        tone: netTone
                    )

                    VStack(spacing: 10) {
                        if usersViewModel.isLoading, resolvedUser == nil {
                            ProgressView()
                                .tint(.primary)
                                .frame(maxWidth: .infinity)
                        } else {
                            PairInfoDetailRow(title: "label_phone".localized, value: phoneText)
                            PairInfoDetailRow(title: "label_role".localized, value: roleText)
                            PairInfoDetailRow(title: "label_status".localized, value: statusText)

                            if let errorMessage = usersViewModel.errorMessage,
                               resolvedUser == nil {
                                Text(errorMessage)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(AppColors.error)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: 20)

                    // Ordinary balances stay monochrome — red is reserved for
                    // genuine failures; direction is carried by the labels and
                    // suffixes, matching the Home rows.
                    VStack(spacing: 10) {
                        if isMultiCurrency {
                            ForEach(Array(involvedCurrencyCodes.enumerated()), id: \.element) { index, code in
                                if index > 0 {
                                    Divider()
                                }
                                currencyMetricsSection(code)
                            }
                        } else {
                            PairInfoMetricRow(
                                title: "label_you_owe".localized,
                                value: formattedCurrency(owesMinor),
                                color: AppColors.textPrimary,
                                suffix: owesMinor == 0 ? nil : "suffix_pay".localized
                            )
                            PairInfoMetricRow(
                                title: "label_you_get".localized,
                                value: formattedCurrency(getsMinor),
                                color: AppColors.textPrimary,
                                suffix: getsMinor == 0 ? nil : "suffix_receive".localized
                            )
                            PairInfoMetricRow(
                                title: "label_net_position".localized,
                                value: formattedCurrency(abs(netMinor)),
                                color: AppColors.textPrimary,
                                suffix: netMinor == 0
                                    ? nil
                                    : (netMinor > 0 ? "suffix_receive".localized : "suffix_pay".localized)
                            )
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: 20)
                }
                .padding(16)
            }
        }
        .navigationTitle("direct_profile_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            guard otherUserId != nil else { return }
            await usersViewModel.fetchUsers()
        }
    }

    private func currencyMetricsSection(_ code: String) -> some View {
        let owes = max(pair?.currentUserOwesByCurrency?[code] ?? 0, 0)
        let gets = max(pair?.currentUserTakesByCurrency?[code] ?? 0, 0)
        let net = gets - owes

        return VStack(alignment: .leading, spacing: 10) {
            Text(code)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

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
                title: "label_net_position".localized,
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
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)

            if let suffix {
                Text(suffix)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PairInfoDetailRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.primary)
        }
    }
}
