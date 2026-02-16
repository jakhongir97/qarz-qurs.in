import SwiftUI
import UIKit

struct ToolbarLogoFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil

    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() {
            value = next
        }
    }
}

struct HomeView: View {
    @Binding var hideBottomButtons: Bool
    let onHomeVisibilityChanged: (Bool) -> Void
    @StateObject private var viewModel = HomeViewModel()
    @StateObject private var groupsViewModel = GroupsViewModel()
    @EnvironmentObject private var appState: AppState
    @Environment(\.colorScheme) private var colorScheme
    @State private var cardDragOffset: CGSize = .zero
    @State private var isDraggingBalanceCard = false
    @State private var showContacts = false
    @State private var showCreateGroup = false

    private var backgroundGradient: LinearGradient {
        let top = colorScheme == .dark ? Color(hex: "0B0B0B") : Color(UIColor.systemGroupedBackground)
        let bottom = colorScheme == .dark ? Color(UIColor.systemBackground) : Color(UIColor.systemBackground)
        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                balanceCard
                    .offset(cardDragOffset)
                    .rotationEffect(.degrees(Double(cardDragOffset.width) / 18))
                    .scaleEffect(isDraggingBalanceCard ? 1.03 : 1)
                    .shadow(
                        color: Color.black.opacity(isDraggingBalanceCard ? 0.16 : 0.08),
                        radius: isDraggingBalanceCard ? 22 : 10,
                        x: 0,
                        y: isDraggingBalanceCard ? 16 : 8
                    )
                    .animation(.spring(response: 0.42, dampingFraction: 0.76), value: cardDragOffset)
                    .animation(.spring(response: 0.24, dampingFraction: 0.82), value: isDraggingBalanceCard)
                    .simultaneousGesture(balanceCardDragGesture)

                    quickActionsSection

                    if appState.shouldShowContactsSyncReminder {
                        contactsReminderCard
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 120)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                QarzQursLogo(size: 28, variant: .icon, animateWordmark: false)
                    .foregroundStyle(.primary)
                    .background(
                        GeometryReader { proxy in
                            Color.clear
                                .preference(
                                    key: ToolbarLogoFrameKey.self,
                                    value: proxy.frame(in: .global)
                                )
                        }
                    )
                    .opacity(appState.isLaunchHeroActive ? 0 : 1)
            }



            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(
                    destination: ProfileView()
                        .onAppear { hideBottomButtons = true }
                ) {
                    Image(systemName: "person.crop.circle")
                        .foregroundStyle(.primary)
                }
            }
        }
        .onAppear {
            hideBottomButtons = false
            onHomeVisibilityChanged(true)
            viewModel.updateStats(currentUser: appState.currentUser)
            appState.fetchMe(force: true)
        }
        .onDisappear {
            hideBottomButtons = true
            onHomeVisibilityChanged(false)
        }
        .onChange(of: appState.currentUser) {
            viewModel.updateStats(currentUser: appState.currentUser)
        }
        .navigationDestination(isPresented: $showCreateGroup) {
            CreateGroupView(viewModel: groupsViewModel)
                .onAppear { hideBottomButtons = true }
                .onDisappear { hideBottomButtons = false }
        }
        .navigationDestination(isPresented: $showContacts) {
            ContactsView()
                .onAppear { hideBottomButtons = true }
                .onDisappear { hideBottomButtons = false }
        }
    }

    private var balanceCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("total_balance".localized)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(Color.secondary)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(formatAmount(viewModel.stats.totalBalanceDisplayMinorUnits))
                    .font(.system(size: 36, weight: .bold))
                    .foregroundStyle(.primary)

                Text(viewModel.stats.totalBalanceCurrencyCode)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(Color.secondary)
            }

            if let netByCurrency = viewModel.stats.netByCurrencySummaryText {
                Text(String(format: "home_balance_by_currency".localized, netByCurrency))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if let overallByView = viewModel.stats.overallByViewSummaryText {
                Text(String(format: "home_balance_overall_converted".localized, overallByView))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary.opacity(0.9))
                    .lineLimit(2)
            }

            HStack(spacing: 10) {
                NavigationLink(destination: BalanceListView(type: .receive)) {
                    HomeBalanceShortcutCard(
                        title: "button_receive".localized,
                        value: viewModel.stats.receiveSummaryText,
                        icon: "arrow.down.left",
                        accent: AppColors.success
                    )
                }
                .buttonStyle(.plain)
                .disabled(isDraggingBalanceCard)

                NavigationLink(destination: BalanceListView(type: .pay)) {
                    HomeBalanceShortcutCard(
                        title: "button_pay".localized,
                        value: viewModel.stats.paySummaryText,
                        icon: "arrow.up.right",
                        accent: AppColors.warning
                    )
                }
                .buttonStyle(.plain)
                .disabled(isDraggingBalanceCard)
            }
        }
        .padding(18)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .overlay(
            RoundedRectangle(cornerRadius: 22)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.06), lineWidth: 1)
        )
    }

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("section_quick_actions".localized.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(.secondary)

            Button {
                showContacts = true
                Analytics.track("home_quick_action_contacts")
            } label: {
                ActionRow(
                    title: "start_chat_button".localized,
                    subtitle: "start_chat_hint".localized,
                    icon: "person.crop.circle.badge.plus"
                )
            }
            .buttonStyle(.plain)

            Button {
                showCreateGroup = true
                Analytics.track("home_quick_action_group")
            } label: {
                ActionRow(
                    title: "create_group_button".localized,
                    subtitle: "create_group_desc".localized,
                    icon: "person.3.fill"
                )
            }
            .buttonStyle(.plain)

            NavigationLink(destination: ActivityView()) {
                ActionRow(
                    title: "recent_activity".localized,
                    subtitle: "latest_obligations".localized,
                    icon: "clock.arrow.circlepath"
                )
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var contactsReminderCard: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        return VStack(alignment: .leading, spacing: 10) {
            Text("sync_contacts".localized)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)

            Text("find_friends_message".localized)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(palette.textSecondary)

            Button {
                showContacts = true
                Analytics.track("home_contacts_reminder_opened")
            } label: {
                Text("button_sync_contacts".localized)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        LinearGradient(
                            colors: [Color(hex: "3B82F6"), Color(hex: "2563EB")],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .chatCardStyle(cornerRadius: 18)
    }

    private var balanceCardDragGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                cardDragOffset = value.translation

                if !isDraggingBalanceCard {
                    isDraggingBalanceCard = true
                }
            }
            .onEnded { _ in
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                withAnimation(.spring(response: 0.48, dampingFraction: 0.68)) {
                    cardDragOffset = .zero
                    isDraggingBalanceCard = false
                }
            }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("welcome_back".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(appState.currentUser?.firstName ?? appState.currentUser?.fullName ?? "welcome_fallback_name".localized)
                .font(.headline)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var recentActivity: some View {
        Group {
            if !viewModel.obligations.isEmpty {
                VStack(spacing: 16) {
                    HStack {
                        SectionHeader(title: "recent_activity".localized, subtitle: "latest_obligations".localized)
                        Spacer()
                        NavigationLink(destination: ActivityView()) {
                            HStack(spacing: 4) {
                                Text("view_all".localized)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Image(systemName: "chevron.right")
                                    .font(.caption)
                            }
                            .foregroundStyle(.blue)
                        }
                    }

                    VStack(spacing: 10) {
                        ForEach(Array(viewModel.obligations.prefix(4))) { obligation in
                            HomeActivityRow(obligation: obligation)
                        }
                    }
                }
            }
        }
    }

    private func formatAmount(_ minorUnits: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        let sign = minorUnits < 0 ? "-" : ""
        let absolute = Swift.abs(minorUnits)
        let major = absolute / 100
        let fraction = absolute % 100
        let majorText = formatter.string(from: NSNumber(value: major)) ?? "\(major)"
        if fraction == 0 {
            return "\(sign)\(majorText)"
        }
        return "\(sign)\(majorText).\(String(format: "%02d", fraction))"
    }
}

private struct SectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .bold))
                .tracking(1.6)
                .foregroundStyle(Color.secondary)

            Text(subtitle)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.primary.opacity(0.75))
        }
    }
}

private struct HomeBalanceShortcutCard: View {
    let title: String
    let value: String
    let icon: String
    let accent: Color
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(accent)

                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)

                Spacer(minLength: 6)

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
            }

            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    accent.opacity(colorScheme == .dark ? 0.16 : 0.12),
                    palette.surfaceAlt
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accent.opacity(colorScheme == .dark ? 0.35 : 0.22), lineWidth: 1)
        )
    }
}

private struct MiniStatRow: View {
    let title: String
    let value: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.surfaceHighlight)
                    .frame(width: 40, height: 40)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(value)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct ActionRow: View {
    let title: String
    let subtitle: String
    let icon: String

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(AppColors.surfaceHighlight)
                    .frame(width: 44, height: 44)
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }
}

private struct HomeActivityRow: View {
    let obligation: Obligation

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(accentColor.opacity(0.2))
                    .frame(width: 44, height: 44)

                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accentColor)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(obligation.sourceType.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)

                Text(obligation.status.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text(formatAmountString(obligation.amount))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)

                Text(formatDate(obligation.createdAt))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .liquidCardStyle(accent: accentColor, cornerRadius: 18)
    }

    private var iconName: String {
        switch obligation.sourceType {
        case .expense: return "cart.fill"
        case .debt: return "creditcard.fill"
        case .expenseBundle: return "square.stack.3d.up.fill"
        }
    }

    private var accentColor: Color {
        switch obligation.sourceType {
        case .expense: return .orange
        case .debt: return .blue
        case .expenseBundle: return .mint
        }
    }

    private func formatDate(_ isoString: String) -> String {
        DateParser.shortDateLabel(from: isoString) ?? "—"
    }

    private func formatAmountString(_ amount: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        let value = Double(amount) ?? 0
        let text = formatter.string(from: NSNumber(value: value)) ?? amount
        return "\(text) UZS"
    }
}
