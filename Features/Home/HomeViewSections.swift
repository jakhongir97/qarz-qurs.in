import SwiftUI

struct HomeHeroBalanceSection: View {
    let totalBalanceText: String
    let totalBalanceSecondaryText: String?
    let activityMetrics: HomeActivityMetrics
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 14) {
            Text("total_balance".localized.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(2)
                .foregroundStyle(palette.textSecondary)

            Text(totalBalanceText)
                .font(.system(size: 50, weight: .heavy, design: .rounded))
                .foregroundStyle(.primary)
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
        .padding(.vertical, 26)
        .padding(.horizontal, 18)
        .background(palette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 34, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .stroke(palette.border, lineWidth: 1)
        )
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
                    value: receiveSummaryText
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: BalanceListView(type: .pay)) {
                HomeBentoCard(
                    icon: "arrow.up.right",
                    title: "button_pay".localized,
                    value: paySummaryText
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
                    .fill(color)
                    .frame(width: 54, height: 54)

                Text(initials)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(AppColors.primary)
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
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(palette.surfaceAlt)
                    .frame(width: 40, height: 40)

                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 150, alignment: .leading)
        .padding(16)
        .chatCardStyle(cornerRadius: 28)
    }
}

private struct HomeRecentActivityRow: View {
    let obligation: Obligation
    let onPayNow: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(palette.surfaceAlt)
                        .frame(width: 46, height: 46)

                    Image(systemName: iconName)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(obligation.sourceType.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)

                    Text(obligation.status.title)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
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

            if let onPayNow {
                Button(action: onPayNow) {
                    HStack(spacing: 8) {
                        Image(systemName: "creditcard.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text("button_pay_now".localized)
                            .font(.system(size: 13, weight: .bold))
                        Spacer()
                    }
                    .foregroundStyle(AppColors.background)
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
