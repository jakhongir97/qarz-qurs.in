import SwiftUI

struct HomeHeroBalanceSection: View {
    let totalBalanceText: String
    let totalBalanceSecondaryText: String?
    let activityMetrics: HomeActivityMetrics
    let polarity: HomeBalancePolarity
    var isLoadingPlaceholder: Bool = false
    var inlineErrorMessage: String? = nil

    // Never assert "0 UZS" before the first stats result exists: render the ledger
    // numbers as monochrome placeholders while loading or when the first load failed.
    private var showsPlaceholder: Bool {
        isLoadingPlaceholder || inlineErrorMessage != nil
    }

    private var placeholderRedaction: RedactionReasons {
        showsPlaceholder ? .placeholder : []
    }

    private var receiveMetricText: String {
        if let count = activityMetrics.oweMeCount {
            return String(format: "home_receive_count".localized, count)
        }
        return "button_receive".localized
    }

    private var payMetricText: String {
        if let count = activityMetrics.iOweCount {
            return String(format: "home_pay_count".localized, count)
        }
        return "button_pay".localized
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            HStack {
                Label(polarity.title, systemImage: polarity.systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    .padding(.horizontal, AppSpacing.medium)
                    .frame(minHeight: AppIconSize.control)
                    .background(
                        AppColors.onPrimary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small)
                    )
                    .redacted(reason: placeholderRedaction)

                Spacer()

                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .background(AppColors.onPrimary, in: RoundedRectangle(cornerRadius: AppRadius.small))
                    .accessibilityHidden(true)
            }

            Text(totalBalanceText)
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                .redacted(reason: placeholderRedaction)
                .accessibilityLabel(
                    showsPlaceholder ? "loading".localized : totalBalanceText
                )

            if let totalBalanceSecondaryText, !totalBalanceSecondaryText.isEmpty, !showsPlaceholder {
                Text(totalBalanceSecondaryText)
                    .font(.body)
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))
            }

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            if let inlineErrorMessage {
                Label {
                    Text(inlineErrorMessage)
                        .font(.footnote)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.footnote.weight(.semibold))
                }
                .foregroundStyle(AppColors.onPrimary.opacity(0.85))
            } else {
                HStack(spacing: AppSpacing.medium) {
                    Label(receiveMetricText, systemImage: "arrow.down.left")
                    Spacer()
                    Label(payMetricText, systemImage: "arrow.up.right")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppColors.onPrimary.opacity(0.78))
                .redacted(reason: placeholderRedaction)
            }
        }
        .padding(AppSpacing.xLarge)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
        .accessibilityElement(children: .combine)
    }
}

struct HomePendingCashConfirmationsRow: View {
    let count: Int

    private var message: String {
        count == 1
            ? "home_pending_cash_one".localized
            : String(format: "home_pending_cash_other".localized, count)
    }

    var body: some View {
        NavigationLink(destination: ActivityView()) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: "banknote")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
                    .frame(width: AppIconSize.small, height: AppIconSize.small)
                    .background(
                        AppColors.primary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )
                    .accessibilityHidden(true)

                Text(message)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Spacer(minLength: AppSpacing.small)

                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(AppSpacing.medium)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

struct HomeBalanceBentoSection: View {
    let receiveSummaryText: String
    let paySummaryText: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: AppSpacing.medium) {
                balanceLink(type: .receive, icon: "arrow.down.left", title: "button_receive".localized, value: receiveSummaryText)
                balanceLink(type: .pay, icon: "arrow.up.right", title: "button_pay".localized, value: paySummaryText)
            }

            VStack(spacing: AppSpacing.medium) {
                balanceLink(type: .receive, icon: "arrow.down.left", title: "button_receive".localized, value: receiveSummaryText)
                balanceLink(type: .pay, icon: "arrow.up.right", title: "button_pay".localized, value: paySummaryText)
            }
        }
    }

    private func balanceLink(type: BalanceType, icon: String, title: String, value: String) -> some View {
        NavigationLink(destination: BalanceListView(type: type)) {
            HomeBalanceNavigationCard(icon: icon, title: title, value: value)
        }
        .buttonStyle(.plain)
    }
}

struct HomeFrequentContactsSection: View {
    let contacts: [HomeContactSummary]
    let isLoading: Bool
    let errorMessage: String?
    var onRetry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HomeSectionLabel(title: "section_direct_messages".localized)

            if isLoading && contacts.isEmpty {
                HStack(spacing: AppSpacing.medium) {
                    ProgressView()
                    Text("loading_direct_chats".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, AppSpacing.small)
            } else if let errorMessage, contacts.isEmpty {
                HomeStatusRow(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage,
                    actionTitle: onRetry != nil ? "retry".localized : nil,
                    action: onRetry
                )
            } else if contacts.isEmpty {
                Text("no_direct_chats".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, AppSpacing.small)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: AppSpacing.large) {
                        ForEach(contacts) { contact in
                            NavigationLink(destination: PairChatView(pairId: contact.pairId)) {
                                HomeContactItem(
                                    displayName: contact.displayName,
                                    initials: contact.initials,
                                    color: contact.color
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(contact.displayName)
                            .accessibilityHint("chat_open_hint".localized)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HomeRecentActivitiesSection: View {
    let items: [HomeRecentActivityEntry]
    let isLoading: Bool
    let errorMessage: String?
    let onPayNow: (HomeQuickPayRequest) -> Void
    var onRetry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .firstTextBaseline) {
                HomeSectionLabel(title: "recent_activity".localized)
                Spacer()

                NavigationLink(destination: ActivityView()) {
                    Text("view_all".localized)
                        .font(.subheadline)
                }
            }

            // Keep stale rows on screen during a refresh; only an empty list may
            // collapse to the loading indicator.
            if isLoading && items.isEmpty {
                ProgressView()
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppSpacing.xLarge)
            } else if let errorMessage, items.isEmpty {
                HomeStatusRow(
                    icon: "exclamationmark.triangle.fill",
                    tint: AppColors.error,
                    message: errorMessage,
                    actionTitle: onRetry != nil ? "retry".localized : nil,
                    action: onRetry
                )
            } else if items.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("no_activity".localized)
                        .font(.headline)
                    Text("no_activity_desc".localized)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, AppSpacing.medium)
            } else {
                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        activityRow(for: item)

                        if index < items.count - 1 {
                            Divider()
                                .padding(.leading, AppSpacing.medium + AppIconSize.control + AppSpacing.medium)
                        }
                    }
                }
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }
        }
    }

    @ViewBuilder
    private func activityRow(for entry: HomeRecentActivityEntry) -> some View {
        let row = HomeRecentActivityRow(
            obligation: entry.obligation,
            item: entry.item,
            onPayNow: entry.payRequest.map { request in
                { onPayNow(request) }
            }
        )

        // Rows drill into the source detail (or the scoped money chat) so a debt can be
        // reviewed from Home; Pay Now stays as the secondary in-row action.
        if let scope = HomeObligationDestinationSupport.scope(for: entry.item) {
            NavigationLink {
                HomeObligationDestinationSupport.destination(
                    sourceType: entry.item?.sourceType ?? entry.obligation.sourceType,
                    sourceId: entry.item?.sourceId
                        ?? (entry.obligation.sourceId > 0 ? entry.obligation.sourceId : nil),
                    scope: scope
                )
            } label: {
                row
            }
            .buttonStyle(HomeRowLinkButtonStyle())
        } else {
            row
        }
    }
}

private struct HomeBalanceNavigationCard: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.control, height: AppIconSize.control)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)

                Text(value)
                    .font(.title3.bold())
                    .monospacedDigit()
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.72)
            }
        }
        .padding(AppSpacing.xLarge)
        .frame(maxWidth: .infinity, minHeight: 152, alignment: .leading)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct HomeSectionLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.title2.bold())
            .foregroundStyle(.primary)
    }
}

private struct HomeStatusRow: View {
    let icon: String
    let tint: Color
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Label {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: icon)
                    .foregroundStyle(tint)
            }
            .accessibilityElement(children: .combine)

            // Every error must be recoverable in place, not via undiscoverable pull-to-refresh.
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .buttonStyle(.bordered)
                    .tint(AppColors.primary)
                    .frame(minHeight: 44)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AppSpacing.small)
    }
}

private struct HomeContactItem: View {
    let displayName: String
    let initials: String
    let color: Color

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            Circle()
                .fill(AppColors.surface)
                .frame(width: 64, height: 64)
                .overlay {
                    Text(initials)
                        .font(.headline.bold())
                        .foregroundStyle(AppColors.textPrimary)
                }
                .overlay(Circle().stroke(AppColors.border, lineWidth: 0.75))
                .shadow(color: .black.opacity(0.035), radius: 12, y: 5)

            Text(displayName)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .lineLimit(1)
        }
        .frame(width: 88)
        .frame(minHeight: 96)
        .contentShape(Rectangle())
    }
}

private struct HomeRecentActivityRow: View {
    let obligation: Obligation
    let item: MeBalanceItem?
    let onPayNow: (() -> Void)?

    var body: some View {
        let presentation = ActivityItemPresentationSupport.make(
            obligation: obligation,
            item: item
        )

        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .top, spacing: AppSpacing.medium) {
                // Same icon treatment as the Activity tab rows (ActivityRowCard): solid
                // near-black rounded square with a filled glyph, so the identical item
                // reads as the same object on both screens.
                Image(systemName: sourceIconName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .background(
                        AppColors.primary,
                        in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(presentation.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    Text(presentation.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)

                    if let detail = presentation.detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }

                    if let progress = presentation.progress {
                        Text(progress)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: AppSpacing.small)

                VStack(alignment: .trailing, spacing: 3) {
                    Label(formatAmountString(obligation.amount), systemImage: balanceSystemImage)
                        .font(.subheadline.bold())
                        .monospacedDigit()
                        .foregroundStyle(balanceColor)
                        .labelStyle(.titleAndIcon)
                        .accessibilityLabel(
                            "\(balanceAccessibilityTitle), \(formatAmountString(obligation.amount))"
                        )

                    Text(formatDate(obligation.createdAt))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let onPayNow {
                Button("button_pay_now".localized, systemImage: "creditcard", action: onPayNow)
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(AppSpacing.medium)
    }

    // Glyph set matches ActivityRowCard so Home and Activity render the same item alike.
    private var sourceIconName: String {
        switch obligation.sourceType {
        case .expense: return "bag.fill"
        case .debt: return "creditcard.fill"
        case .expenseBundle: return "square.stack.3d.up.fill"
        case .borrowRequest: return "arrow.down.left.circle.fill"
        case .consolidation: return "arrow.triangle.merge"
        }
    }

    private var amountMinorUnits: Int {
        if let amount = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return amount
        }
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(Double(obligation.amount) ?? 0))
    }

    private var balanceSystemImage: String {
        if amountMinorUnits > 0 { return "arrow.down.left" }
        if amountMinorUnits < 0 { return "arrow.up.right" }
        return "checkmark"
    }

    private var balanceColor: Color {
        if amountMinorUnits > 0 { return AppColors.moneyPositive }
        if amountMinorUnits < 0 { return AppColors.moneyNegative }
        return .secondary
    }

    private var balanceAccessibilityTitle: String {
        if amountMinorUnits > 0 { return "home_balance_receivable".localized }
        if amountMinorUnits < 0 { return "home_balance_payable".localized }
        return "home_balance_settled".localized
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
