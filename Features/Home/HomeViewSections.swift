import SwiftUI

struct HomeHeroBalanceSection: View {
    let totalBalanceText: String
    let totalBalanceSecondaryText: String?
    let activityMetrics: HomeActivityMetrics
    @Environment(\.colorScheme) private var colorScheme

    private var balanceAccent: Color {
        let normalizedBalance = totalBalanceText.trimmingCharacters(in: .whitespacesAndNewlines)
        if normalizedBalance.hasPrefix("-") {
            return AppColors.moneyNegative
        }
        if normalizedBalance.hasPrefix("0") && activityMetrics.oweMeCount == 0 && activityMetrics.iOweCount == 0 {
            return AppColors.primary
        }
        return AppColors.moneyPositive
    }

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 16) {
            HStack {
                Label {
                    Text("total_balance".localized.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(palette.textSecondary)
                } icon: {
                    Image(systemName: "wallet.pass.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(balanceAccent)
                }

                Spacer(minLength: 0)

                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(balanceAccent)
                    .frame(width: 34, height: 34)
                    .background(balanceAccent.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    .clipShape(Circle())
            }

            Text(totalBalanceText)
                .font(.system(size: 50, weight: .heavy, design: .rounded))
                .foregroundStyle(balanceAccent)
                .lineLimit(1)
                .minimumScaleFactor(0.72)

            if let totalBalanceSecondaryText, !totalBalanceSecondaryText.isEmpty {
                Text(totalBalanceSecondaryText)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }

            HStack(spacing: 8) {
                HomeBalanceChip(
                    title: String(format: "home_receive_count".localized, activityMetrics.oweMeCount),
                    foreground: palette.textSecondary
                )

                HomeBalanceChip(
                    title: String(format: "home_pay_count".localized, activityMetrics.iOweCount),
                    foreground: palette.textSecondary
                )
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 18)
        .background(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(palette.surface)
                .overlay {
                    if !AppColors.usesFlatSurfaces {
                        RoundedRectangle(cornerRadius: 34, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        balanceAccent.opacity(colorScheme == .dark ? 0.15 : 0.08)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
        )
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .overlay(alignment: .top) {
            Capsule()
                .fill(balanceAccent)
                .frame(width: 82, height: 4)
                .padding(.top, 0)
        }
    }
}

struct HomeFrequentContactsSection: View {
    let contacts: [HomeContactSummary]
    let isLoading: Bool
    let errorMessage: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            HomeSectionLabel(title: "section_direct_messages".localized)

            if isLoading && contacts.isEmpty {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading_direct_chats".localized)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .chatCardStyle(cornerRadius: 22)
            } else if let errorMessage, contacts.isEmpty {
                HomeStatusCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage
                )
            } else if contacts.isEmpty {
                Text("no_direct_chats".localized)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .chatCardStyle(cornerRadius: 22)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(spacing: 12) {
                        ForEach(contacts) { contact in
                            NavigationLink(destination: PairChatView(pairId: contact.pairId)) {
                                HomeContactBubble(
                                    displayName: contact.displayName,
                                    initials: contact.initials,
                                    color: contact.color
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(contact.displayName)
                            .accessibilityHint("start_chat_button".localized)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HomeBalanceBentoSection: View {
    let receiveSummaryText: String
    let paySummaryText: String

    var body: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

        return LazyVGrid(columns: columns, spacing: 12) {
            NavigationLink(destination: BalanceListView(type: .receive)) {
                HomeBentoCard(
                    icon: "arrow.down.left",
                    title: "button_receive".localized,
                    value: receiveSummaryText,
                    accentColor: AppColors.moneyPositive
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: BalanceListView(type: .pay)) {
                HomeBentoCard(
                    icon: "arrow.up.right",
                    title: "button_pay".localized,
                    value: paySummaryText,
                    accentColor: AppColors.moneyNegative
                )
            }
            .buttonStyle(.plain)
        }
    }
}

struct HomeRecentActivitiesSection: View {
    let items: [HomeRecentActivityEntry]
    let isLoading: Bool
    let errorMessage: String?
    let onPayNow: (HomeQuickPayRequest) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 12) {
            HStack {
                HomeSectionLabel(title: "recent_activity".localized)
                Spacer()

                NavigationLink(destination: ActivityView()) {
                    Text("view_all".localized.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(1.1)
                        .foregroundStyle(palette.textSecondary)
                }
            }

            if isLoading {
                ProgressView()
                    .tint(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)
                    .chatCardStyle(cornerRadius: 22)
            } else if let errorMessage, items.isEmpty {
                HomeStatusCard(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage
                )
            } else if items.isEmpty {
                VStack(spacing: 8) {
                    Text("no_activity".localized)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                    Text("no_activity_desc".localized)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 22)
                .padding(.horizontal, 14)
                .chatCardStyle(cornerRadius: 22)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(items) { item in
                        HomeRecentActivityRow(
                            obligation: item.obligation,
                            item: item.item,
                            onPayNow: item.payRequest.map { request in
                                { onPayNow(request) }
                            }
                        )
                    }
                }
            }
        }
    }
}

private struct HomeStatusCard: View {
    let icon: String
    let tint: Color
    let message: String
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(tint)

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.surfaceAlt)
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct HomeSectionLabel: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(1.4)
            .foregroundStyle(.secondary)
    }
}

private struct HomeBalanceChip: View {
    let title: String
    let foreground: Color

    var body: some View {
        Text(title.uppercased())
            .font(.system(size: 10, weight: .bold))
            .tracking(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppColors.surfaceHighlight)
            .clipShape(Capsule())
    }
}

private struct HomeContactBubble: View {
    let displayName: String
    let initials: String
    let color: Color

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(color.opacity(0.16))
                    .frame(width: 54, height: 54)
                    .overlay(
                        Circle()
                            .stroke(color.opacity(0.36), lineWidth: 1)
                    )

                Text(initials)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(color)
            }

            Text(displayName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(width: 64)
        }
    }
}

private struct HomeBentoCard: View {
    let icon: String
    let title: String
    let value: String
    let accentColor: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(accentColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(palette.surface)
                .overlay {
                    if !AppColors.usesFlatSurfaces {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.clear,
                                        accentColor.opacity(colorScheme == .dark ? 0.13 : 0.07)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(palette.border, lineWidth: 1)
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.07),
            radius: colorScheme == .dark ? 12 : 8,
            x: 0,
            y: 5
        )
    }
}

private struct HomeRecentActivityRow: View {
    let obligation: Obligation
    let item: MeBalanceItem?
    let onPayNow: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        let presentation = ActivityItemPresentationSupport.make(
            obligation: obligation,
            item: item
        )

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(palette.surfaceAlt)
                        .frame(width: 46, height: 46)

                    Image(systemName: iconName)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(presentation.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    Text(presentation.subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 10)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(formatAmountString(obligation.amount))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.primary)

                    Text(formatDate(obligation.createdAt).uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(palette.textSecondary)
                }
            }

            if presentation.detail != nil || presentation.progress != nil {
                VStack(alignment: .leading, spacing: 6) {
                    if let detail = presentation.detail {
                        Text(detail)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                    }

                    if let progress = presentation.progress {
                        Text(progress)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(palette.textSecondary)
                            .lineLimit(2)
                    }
                }
            }

            if let onPayNow {
                Button(action: onPayNow) {
                    HStack(spacing: 8) {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("button_pay_now".localized)
                            .font(.system(size: 13, weight: .bold))
                        Spacer()
                    }
                    .foregroundStyle(AppColors.onPrimary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(AppColors.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .chatCardStyle(cornerRadius: 22)
    }

    private var iconName: String {
        switch obligation.sourceType {
        case .expense: return "bag.fill"
        case .debt: return "creditcard.fill"
        case .expenseBundle: return "square.stack.3d.up.fill"
        case .consolidation: return "arrow.triangle.merge"
        }
    }

    private var accentColor: Color {
        switch obligation.sourceType {
        case .expense:
            return AppColors.expenseAccent
        case .debt:
            return AppColors.debtAccent
        case .expenseBundle:
            return AppColors.bundleAccent
        case .consolidation:
            return AppColors.consolidationAccent
        }
    }

    private func formatDate(_ isoString: String) -> String {
        DateParser.shortDateLabel(from: isoString) ?? "-"
    }

    private func formatAmountString(_ amount: String) -> String {
        if let minorUnits = MoneyCodec.minorUnits(fromMajorString: amount) {
            return MoneyCodec.currencyString(fromMinorUnits: minorUnits, code: obligation.currencyCode ?? "UZS")
        }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        let value = Double(amount) ?? 0
        let text = formatter.string(from: NSNumber(value: value)) ?? amount
        return "\(text) \(obligation.currencyCode ?? "UZS")"
    }
}
