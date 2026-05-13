import SwiftUI
import UIKit

struct ActivityHeaderSection: View {
    @Binding var selectedFilter: ActivityFilter
    let summaryCounts: ActivitySummaryCounts
    let errorMessage: String?
    let exportErrorMessage: String?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(AppColors.primarySoft)
                        .frame(width: 46, height: 46)

                    Image(systemName: "waveform.path.ecg")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(AppColors.primary)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("activity_title".localized)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.primary)

                    Text("activity_header_subtitle".localized)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(palette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }

            ActivityFilterBar(
                selectedFilter: $selectedFilter,
                summaryCounts: summaryCounts
            )

            if let errorMessage, !errorMessage.isEmpty {
                ActivityStatusBanner(
                    systemImage: "exclamationmark.triangle.fill",
                    message: errorMessage
                )
            }

            if let exportErrorMessage, !exportErrorMessage.isEmpty {
                ActivityStatusBanner(
                    systemImage: "arrow.down.doc.fill",
                    message: exportErrorMessage
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .chatCardStyle(cornerRadius: 26)
    }
}

struct ActivityContentSection: View {
    let isLoading: Bool
    let filteredSections: [ActivityViewModel.ActivitySection]
    let isLoadingMore: Bool
    let itemForObligation: (Obligation) -> MeBalanceItem?
    let makePayRequest: (Obligation) -> ActivityQuickPayRequest?
    let onSelectPayRequest: (ActivityQuickPayRequest) -> Void
    let onItemVisible: (Int) -> Void

    @ViewBuilder
    var body: some View {
        if isLoading {
            ProgressView()
                .tint(.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
        } else if filteredSections.isEmpty {
            ActivityEmptyState()
        } else {
            ActivityListSection(
                filteredSections: filteredSections,
                isLoadingMore: isLoadingMore,
                itemForObligation: itemForObligation,
                makePayRequest: makePayRequest,
                onSelectPayRequest: onSelectPayRequest,
                onItemVisible: onItemVisible
            )
        }
    }
}

struct ActivityExportToolbarButton: View {
    let isExporting: Bool
    let onExportCSV: () -> Void
    let onExportPDF: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Menu {
            Button(action: onExportCSV) {
                Label("button_export_csv".localized, systemImage: "tablecells")
            }

            Button(action: onExportPDF) {
                Label("button_export_pdf".localized, systemImage: "doc.richtext")
            }
        } label: {
            Group {
                if isExporting {
                    ProgressView()
                        .tint(.primary)
                } else {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
            .appToolbarGlassIconStyle()
        }
        .buttonStyle(.plain)
        .disabled(isExporting)
    }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct ActivityFilterBar: View {
    @Binding var selectedFilter: ActivityFilter
    let summaryCounts: ActivitySummaryCounts

    var body: some View {
        Picker("activity_title".localized, selection: $selectedFilter) {
            ForEach(ActivityFilter.allCases) { filter in
                Text("\(filter.title) \(count(for: filter))")
                    .tag(filter)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private func count(for filter: ActivityFilter) -> Int {
        switch filter {
        case .all:
            return summaryCounts.total
        case .open:
            return summaryCounts.open
        case .settled:
            return summaryCounts.settled
        }
    }
}

private struct ActivityStatusBanner: View {
    let systemImage: String
    let message: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
            Text(message)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(2)
        }
        .foregroundStyle(AppColors.error)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(AppColors.errorSoft)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

private struct ActivityListSection: View {
    let filteredSections: [ActivityViewModel.ActivitySection]
    let isLoadingMore: Bool
    let itemForObligation: (Obligation) -> MeBalanceItem?
    let makePayRequest: (Obligation) -> ActivityQuickPayRequest?
    let onSelectPayRequest: (ActivityQuickPayRequest) -> Void
    let onItemVisible: (Int) -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        LazyVStack(alignment: .leading, spacing: 16) {
            ForEach(filteredSections) { section in
                VStack(alignment: .leading, spacing: 10) {
                    Text(section.title.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.4)
                        .foregroundStyle(palette.textSecondary)

                    LazyVStack(spacing: 10) {
                        ForEach(section.items) { obligation in
                            let balanceItem = itemForObligation(obligation)
                            let payRequest = makePayRequest(obligation)
                            ActivityRowCard(
                                obligation: obligation,
                                item: balanceItem,
                                onPayNow: payRequest.map { request in
                                    { onSelectPayRequest(request) }
                                }
                            )
                            .onAppear {
                                onItemVisible(obligation.id)
                            }
                        }
                    }
                }
            }

            if isLoadingMore {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading".localized)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(palette.textSecondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }
}

private struct ActivityEmptyState: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(AppColors.primarySoft)
                    .frame(width: 72, height: 72)

                Image(systemName: "clock.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(AppColors.primary)
            }

            Text("no_activity".localized)
                .font(.headline)
                .foregroundStyle(.primary)

            Text("no_activity_desc".localized)
                .font(.subheadline)
                .foregroundStyle(palette.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 30)
        .chatCardStyle(cornerRadius: 22)
    }
}

private struct ActivityRowCard: View {
    let obligation: Obligation
    let item: MeBalanceItem?
    let onPayNow: (() -> Void)?
    @Environment(\.colorScheme) private var colorScheme
    private static let fallbackAmountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter
    }()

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
                        .fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12))
                        .frame(width: 44, height: 44)

                    Image(systemName: iconName)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(accentColor)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(presentation.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    Text(presentation.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    Text(formatAmountString(obligation.amount))
                        .font(.headline)
                        .monospacedDigit()
                        .foregroundStyle(accentColor)

                    Text(formatHeaderDate(obligation.createdAt))
                        .font(.caption)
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
        .chatCardStyle(cornerRadius: 18)
    }

    private var iconName: String {
        switch obligation.sourceType {
        case .expense:
            return "bag.fill"
        case .debt:
            return "creditcard.fill"
        case .expenseBundle:
            return "square.stack.3d.up.fill"
        case .consolidation:
            return "arrow.triangle.merge"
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

    private func formatHeaderDate(_ isoString: String) -> String {
        DateParser.shortDateLabel(from: isoString) ?? "—"
    }

    private func formatAmountString(_ amount: String) -> String {
        if let minorUnits = MoneyCodec.minorUnits(fromMajorString: amount) {
            return MoneyCodec.currencyString(
                fromMinorUnits: minorUnits,
                code: obligation.currencyCode ?? "UZS"
            )
        }

        let value = Double(amount) ?? 0
        let text = Self.fallbackAmountFormatter.string(from: NSNumber(value: value)) ?? amount
        return "\(text) \(obligation.currencyCode ?? "UZS")"
    }
}
