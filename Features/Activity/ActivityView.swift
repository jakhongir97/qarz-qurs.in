import SwiftUI
import UIKit

struct ActivityView: View {
    @StateObject private var viewModel = ActivityViewModel()
    @Environment(\.colorScheme) private var colorScheme

    private var backgroundGradient: LinearGradient {
        let top = colorScheme == .dark ? Color(hex: "0B0B0B") : Color(UIColor.systemGroupedBackground)
        let bottom = colorScheme == .dark ? Color(UIColor.systemBackground) : Color(UIColor.systemBackground)
        return LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    summaryCard

                    if viewModel.isLoading {
                        ProgressView()
                            .tint(.primary)
                            .padding(.top, 20)
                    } else if viewModel.obligations.isEmpty {
                        emptyState
                    } else {
                        activityList
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 120)
            }
        }
        .navigationTitle("activity_title".localized)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await viewModel.fetchObligations()
        }
        .refreshable {
            await viewModel.fetchObligations()
        }
    }

    private var summaryCard: some View {
        let total = viewModel.obligations.count
        let open = viewModel.obligations.filter { $0.status == .open }.count

        return VStack(alignment: .leading, spacing: 12) {
            Text("activity_overview".localized)
                .font(.headline)
                .padding(.horizontal)

            HStack(spacing: 12) {
                ActivityStatPill(title: "total".localized, value: "\(total)")
                ActivityStatPill(title: "open".localized, value: "\(open)")
                ActivityStatPill(title: "settled".localized, value: "\(max(total - open, 0))")
                Spacer()
            }
        }
        .padding(18)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(colorScheme == .dark ? Color.white.opacity(0.06) : Color.black.opacity(0.06), lineWidth: 1)
        )
    }

    private var activityList: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(viewModel.sections) { section in
                VStack(alignment: .leading, spacing: 12) {
                    Text(section.title.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.6)
                        .foregroundStyle(.secondary)

                    VStack(spacing: 10) {
                        ForEach(section.items) { item in
                            ActivityRowCard(obligation: item)
                        }
                    }
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(AppColors.surfaceHighlight)
                    .frame(width: 72, height: 72)

                Image(systemName: "clock.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.primary)
            }

            Text("no_activity".localized)
                .font(.headline)
                .foregroundStyle(.secondary)

            Text("no_activity_desc".localized)
                .font(.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
        .background(AppColors.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }
}

private struct ActivityStatPill: View {
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(AppColors.surfaceHighlight)
        .clipShape(Capsule())
    }
}

private struct ActivityRowCard: View {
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

                Text(formatHeaderDate(obligation.createdAt))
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

    private func formatHeaderDate(_ isoString: String) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: isoString) else { return "—" }
        
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today".localized }
        if calendar.isDateInYesterday(date) { return "yesterday".localized }
        
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df.string(from: date)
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
