import SwiftUI
import UIKit

struct ActivityHeaderSection: View {
    @Binding var selectedFilter: ActivityFilter
    let summaryCounts: ActivitySummaryCounts
    let errorMessage: String?
    let exportErrorMessage: String?
    var onRetryLoad: (() -> Void)? = nil
    var onRetryExport: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            Text("activity_header_subtitle".localized)
                .font(.body)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            ActivityFilterBar(
                selectedFilter: $selectedFilter,
                summaryCounts: summaryCounts
            )

            if let errorMessage, !errorMessage.isEmpty {
                ActivityStatusBanner(
                    systemImage: "exclamationmark.triangle.fill",
                    message: errorMessage,
                    actionTitle: onRetryLoad == nil ? nil : "retry".localized,
                    action: onRetryLoad
                )
            }

            if let exportErrorMessage, !exportErrorMessage.isEmpty {
                ActivityStatusBanner(
                    systemImage: "arrow.down.doc.fill",
                    message: exportErrorMessage,
                    actionTitle: onRetryExport == nil ? nil : "retry".localized,
                    action: onRetryExport
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ActivityPendingCashSection: View {
    let requests: [CashPaymentRequest]
    let currentUserId: Int?
    var counterpartyNames: [Int: String] = [:]
    let actionRequestID: Int?
    let isBusy: Bool
    let errorMessage: String?
    let onAction: (CashPaymentRequestUserAction, CashPaymentRequest) -> Void
    @State private var pendingAction: CashPaymentRequestUserAction?
    @State private var pendingRequest: CashPaymentRequest?
    @Environment(\.colorScheme) private var colorScheme

    @ViewBuilder
    var body: some View {
        if !requests.isEmpty || errorMessage?.isEmpty == false {
            let palette = ChatPalette(colorScheme: colorScheme)

            VStack(alignment: .leading, spacing: 0) {
                if !requests.isEmpty {
                    HStack(alignment: .top) {
                        Image(systemName: "banknote.fill")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(AppColors.primary)
                            .frame(width: 52, height: 52)
                            .background(AppColors.onPrimary)
                            .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))

                        Spacer(minLength: AppSpacing.large)

                        Text("\(requests.count)")
                            .font(.subheadline.bold())
                            .monospacedDigit()
                            .foregroundStyle(AppColors.primary)
                            .frame(minWidth: 34, minHeight: 34)
                            .background(AppColors.onPrimary, in: Capsule())
                    }

                    Text("pay_cash_confirmation_pending".localized)
                        .font(.title2.bold())
                        .foregroundStyle(AppColors.onPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, AppSpacing.large)

                    Text("pay_cash_confirmation_desc".localized)
                        .font(.subheadline)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.68))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, AppSpacing.xSmall)
                        .padding(.bottom, AppSpacing.large)

                    VStack(spacing: 0) {
                        ForEach(Array(requests.enumerated()), id: \.element.id) { index, request in
                            ActivityPendingCashRow(
                                request: request,
                                currentUserId: currentUserId,
                                counterpartyName: counterpartyNames[request.id],
                                isPerforming: actionRequestID == request.id,
                                actionsDisabled: isBusy || actionRequestID != nil,
                                usesInverseStyle: true,
                                onSelectAction: { action in
                                    pendingAction = action
                                    pendingRequest = request
                                }
                            )

                            if index < requests.count - 1 {
                                Divider()
                                    .overlay(AppColors.onPrimary.opacity(0.16))
                            }
                        }
                    }
                }

                if let errorMessage, !errorMessage.isEmpty {
                    if !requests.isEmpty {
                        Divider()
                            .overlay(AppColors.onPrimary.opacity(0.16))
                            .padding(.vertical, AppSpacing.medium)
                    }
                    ActivityStatusBanner(
                        systemImage: "exclamationmark.triangle.fill",
                        message: errorMessage
                    )
                }
            }
            .padding(AppSpacing.xLarge)
            .appSurface(
                cornerRadius: AppRadius.large,
                shadow: .raised,
                fill: requests.isEmpty ? palette.surface : AppColors.primary,
                border: requests.isEmpty ? palette.border : AppColors.primary
            )
            .frame(maxWidth: .infinity, alignment: .leading)
            .confirmationDialog(
                pendingAction?.confirmationTitle ?? "",
                isPresented: confirmationPresented,
                titleVisibility: .visible
            ) {
                if let action = pendingAction {
                    Button(action.title, role: action == .confirm ? nil : .destructive) {
                        performConfirmedAction(action)
                    }
                }
                Button("cancel".localized, role: .cancel) {}
            } message: {
                Text(confirmationMessageText)
            }
        }
    }

    /// "Confirm cash received?" with no name or amount invites confirming the
    /// wrong handover; spell out both whenever they are known.
    private var confirmationMessageText: String {
        guard let action = pendingAction else { return "" }
        guard action == .confirm, let request = pendingRequest else {
            return action.confirmationMessage
        }

        let amountText = PayFlowComponentSupport.cashRequestAmountText(
            request,
            fallbackCurrencyCode: request.currencyCode ?? "UZS"
        )
        let counterpartyName = counterpartyNames[request.id]

        switch (amountText, counterpartyName) {
        case let (amount?, name?):
            return String(format: "cash_request_confirm_message_detail".localized, amount, name)
        case let (amount?, nil):
            return String(format: "cash_request_confirm_message_amount".localized, amount)
        default:
            return action.confirmationMessage
        }
    }

    private var confirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingAction != nil && pendingRequest != nil },
            set: { presented in
                if !presented {
                    pendingAction = nil
                    pendingRequest = nil
                }
            }
        )
    }

    private func performConfirmedAction(_ action: CashPaymentRequestUserAction) {
        guard let request = pendingRequest else { return }
        pendingAction = nil
        pendingRequest = nil
        onAction(action, request)
    }
}

struct ActivityContentSection: View {
    let isLoading: Bool
    let filteredSections: [ActivityViewModel.ActivitySection]
    let isLoadingMore: Bool
    let showsEmptyState: Bool
    var hasLoadError: Bool = false
    var activeFilter: ActivityFilter = .all
    var hasMorePages: Bool = false
    var loadedItemCount: Int = 0
    var onRetry: (() -> Void)? = nil
    var onLoadMore: (() -> Void)? = nil
    let itemForObligation: (Obligation) -> MeBalanceItem?
    let makePayRequest: (Obligation) -> ActivityQuickPayRequest?
    let onSelectPayRequest: (ActivityQuickPayRequest) -> Void
    let onItemVisible: (Int) -> Void

    @ViewBuilder
    var body: some View {
        // Refreshing must not collapse an already-loaded timeline.
        if isLoading, filteredSections.isEmpty {
            HStack(spacing: AppSpacing.small) {
                ProgressView()
                    .tint(.primary)
                Text("loading".localized)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppSpacing.xLarge)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        } else if filteredSections.isEmpty, hasLoadError {
            // A failed load is not an empty ledger; never claim "no activity"
            // while an error banner is on screen.
            VStack(spacing: AppSpacing.medium) {
                Text("activity_load_failed".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if let onRetry {
                    Button("retry".localized, action: onRetry)
                        .font(.headline)
                        .foregroundStyle(AppColors.primary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, AppSpacing.xLarge)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        } else if filteredSections.isEmpty, activeFilter != .all, hasMorePages {
            // The loaded pages have no match for this filter, but deeper pages
            // may. Without a visible last row nothing drives pagination, so
            // keep fetching from here instead of claiming "no activity yet".
            ActivityFilteredGapCard(
                activeFilter: activeFilter,
                isLoadingMore: isLoadingMore,
                onLoadMore: onLoadMore
            )
            .task(id: loadedItemCount) {
                onLoadMore?()
            }
        } else if filteredSections.isEmpty, activeFilter != .all {
            // Every page is loaded and nothing matches: say so per filter;
            // the generic "no activity yet" would contradict the Total chip.
            Text(activeFilter == .open
                ? "activity_filter_empty_open".localized
                : "activity_filter_empty_settled".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.vertical, AppSpacing.xLarge)
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        } else if filteredSections.isEmpty, showsEmptyState {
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

private struct ActivityPendingCashRow: View {
    let request: CashPaymentRequest
    let currentUserId: Int?
    var counterpartyName: String? = nil
    let isPerforming: Bool
    let actionsDisabled: Bool
    let usesInverseStyle: Bool
    let onSelectAction: (CashPaymentRequestUserAction) -> Void

    private var primaryTextColor: Color {
        usesInverseStyle ? AppColors.onPrimary : AppColors.textPrimary
    }

    private var secondaryTextColor: Color {
        usesInverseStyle ? AppColors.onPrimary.opacity(0.68) : AppColors.textSecondary
    }

    private var actions: [CashPaymentRequestUserAction] {
        CashPaymentRequestActionSupport.availableActions(
            for: request,
            currentUserId: currentUserId
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                VStack(alignment: .leading, spacing: 3) {
                    // The counterparty is the fact the receiver is swearing to;
                    // "Cash payment" alone cannot distinguish two handovers.
                    Text(headlineText)
                        .font(.headline)
                        .foregroundStyle(primaryTextColor)

                    if counterpartyName != nil {
                        Text("type_cash_payment".localized)
                            .font(.caption)
                            .foregroundStyle(secondaryTextColor)
                    }

                    HStack(spacing: AppSpacing.xSmall) {
                        if let scopeText {
                            Text(scopeText)
                                .font(.caption.bold())
                                .foregroundStyle(usesInverseStyle ? AppColors.primary : AppColors.textSecondary)
                                .padding(.horizontal, AppSpacing.small)
                                .padding(.vertical, AppSpacing.xSmall)
                                .background(usesInverseStyle ? AppColors.onPrimary : AppColors.secondaryBackground)
                                .clipShape(Capsule())
                        }

                        if let createdAtLabel {
                            Text(createdAtLabel)
                                .font(.caption)
                                .foregroundStyle(secondaryTextColor)
                        }
                    }
                }

                Spacer(minLength: AppSpacing.small)

                if isPerforming {
                    ProgressView().controlSize(.small)
                } else if let amountText {
                    Text(amountText)
                        .font(.title3.bold())
                        .monospacedDigit()
                        .foregroundStyle(primaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            if let roleHint {
                Text(roleHint)
                    .font(.subheadline)
                    .foregroundStyle(secondaryTextColor)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !actions.isEmpty {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.small) {
                        actionButtons(expand: false)
                    }

                    VStack(spacing: AppSpacing.small) {
                        actionButtons(expand: true)
                    }
                }
            }
        }
        .padding(.vertical, AppSpacing.large)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private func actionButtons(expand: Bool) -> some View {
        ForEach(actions) { action in
            Button {
                onSelectAction(action)
            } label: {
                Text(action.title)
                    .font(.subheadline.bold())
                    .foregroundStyle(action == .confirm ? AppColors.primary : primaryTextColor)
                    .frame(maxWidth: expand ? .infinity : nil)
                    .frame(minHeight: 44)
                    .padding(.horizontal, AppSpacing.large)
                    .background(
                        action == .confirm
                            ? AppColors.onPrimary
                            : (usesInverseStyle ? AppColors.onPrimary.opacity(0.14) : AppColors.secondaryBackground)
                    )
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(actionsDisabled)
        }
    }

    private var amountText: String? {
        PayFlowComponentSupport.cashRequestAmountText(
            request,
            fallbackCurrencyCode: request.currencyCode ?? "UZS"
        )
    }

    private var scopeText: String? {
        guard let scopeType = request.scopeType else { return nil }
        return scopeType == .group ? "scope_group".localized : "scope_pair".localized
    }

    private var headlineText: String {
        guard let counterpartyName else { return "type_cash_payment".localized }
        if request.receiverId == currentUserId {
            return String(format: "activity_cash_from_named".localized, counterpartyName)
        }
        if request.payerId == currentUserId {
            return String(format: "activity_cash_to_named".localized, counterpartyName)
        }
        return counterpartyName
    }

    private var createdAtLabel: String? {
        DateParser.shortDateLabel(from: request.createdAt)
    }

    private var roleHint: String? {
        if request.receiverId == currentUserId {
            return "activity_cash_receiver_hint".localized
        }
        if request.payerId == currentUserId {
            return "activity_cash_payer_hint".localized
        }
        return nil
    }
}

struct ActivityExportToolbarButton: View {
    let isExporting: Bool
    let onExport: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        Button(action: onExport) {
            Group {
                if isExporting {
                    ProgressView()
                        .tint(.primary)
                } else {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(palette.textSecondary)
                }
            }
        }
        .disabled(isExporting)
        .accessibilityLabel("button_export_csv".localized)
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
        HStack(spacing: AppSpacing.xSmall) {
            ForEach(ActivityFilter.allCases) { filter in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedFilter = filter
                    }
                } label: {
                    VStack(spacing: 2) {
                        Text("\(count(for: filter))")
                            .font(.headline)
                            .monospacedDigit()
                        Text(filter.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(selectedFilter == filter ? AppColors.onPrimary : AppColors.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 54)
                    .background {
                        if selectedFilter == filter {
                            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                .fill(AppColors.primary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selectedFilter == filter ? .isSelected : [])
            }
        }
        .padding(AppSpacing.xSmall)
        .background(AppColors.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
        .accessibilityElement(children: .contain)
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
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: AppSpacing.small) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.semibold))
                Text(message)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(AppColors.error)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            // Error copy stays red; the recovery action stays neutral and
            // matches the Pay-now pill so "try again" is actually tappable.
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.caption.bold())
                        .foregroundStyle(AppColors.onPrimary)
                        .padding(.horizontal, AppSpacing.medium)
                        .frame(minHeight: 36)
                        .background(AppColors.primary, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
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
        LazyVStack(alignment: .leading, spacing: AppSpacing.xxLarge) {
            ForEach(filteredSections) { section in
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    Text(section.title)
                        .font(.title3.bold())
                        .foregroundStyle(.primary)

                    LazyVStack(spacing: 0) {
                        ForEach(Array(section.items.enumerated()), id: \.element.id) { index, obligation in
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

                            if index < section.items.count - 1 {
                                Divider()
                                    .padding(.leading, 72)
                            }
                        }
                    }
                    .padding(.horizontal, AppSpacing.large)
                    .appSurface(
                        cornerRadius: AppRadius.large,
                        shadow: .subtle,
                        fill: ChatPalette(colorScheme: colorScheme).surface,
                        border: ChatPalette(colorScheme: colorScheme).border
                    )
                }
            }

            if isLoadingMore {
                HStack(spacing: 10) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading".localized)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
        }
    }
}

private struct ActivityEmptyState: View {
    var body: some View {
        VStack(spacing: AppSpacing.large) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.title.weight(.bold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: 60, height: 60)
                .background(AppColors.primary)
                .clipShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))

            Text("no_activity".localized)
                .font(.title2.bold())
                .foregroundStyle(.primary)

            Text("no_activity_desc".localized)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
        }
        .frame(maxWidth: .infinity)
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .accessibilityElement(children: .combine)
    }
}

private struct ActivityFilteredGapCard: View {
    let activeFilter: ActivityFilter
    let isLoadingMore: Bool
    let onLoadMore: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if isLoadingMore {
                HStack(spacing: AppSpacing.small) {
                    ProgressView()
                        .tint(.primary)
                    Text("loading".localized)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } else if let onLoadMore {
                Button(action: onLoadMore) {
                    Text("activity_load_more".localized)
                        .font(.headline)
                        .foregroundStyle(AppColors.primary)
                        .frame(minHeight: 44)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private var title: String {
        activeFilter == .open
            ? "activity_filter_gap_open".localized
            : "activity_filter_gap_settled".localized
    }
}

private struct ActivityRowCard: View {
    let obligation: Obligation
    let item: MeBalanceItem?
    let onPayNow: (() -> Void)?
    private static let fallbackAmountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter
    }()

    var body: some View {
        let presentation = ActivityItemPresentationSupport.make(
            obligation: obligation,
            item: item
        )

        HStack(alignment: .top, spacing: AppSpacing.medium) {
            ZStack {
                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                    .fill(AppColors.primary)
                    .frame(width: 48, height: 48)

                Image(systemName: iconName)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
            }

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(presentation.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                Text(presentation.subtitle)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(2)

                if let detail = presentation.detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(2)
                }

                if let progress = presentation.progress {
                    Text(progress)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: AppSpacing.small)

            VStack(alignment: .trailing, spacing: AppSpacing.small) {
                Text(formatAmountString(obligation.amount))
                    .font(.headline)
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if let onPayNow {
                    Button(action: onPayNow) {
                        Text("button_pay_now".localized)
                            .font(.caption.bold())
                            .foregroundStyle(AppColors.onPrimary)
                            .padding(.horizontal, AppSpacing.medium)
                            .frame(minHeight: 36)
                            .background(AppColors.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.vertical, AppSpacing.large)
        .contentShape(Rectangle())
    }

    private var iconName: String {
        switch obligation.sourceType {
        case .expense:
            return "bag.fill"
        case .debt:
            return "creditcard.fill"
        case .expenseBundle:
            return "square.stack.3d.up.fill"
        case .borrowRequest:
            return "arrow.down.left.circle.fill"
        case .consolidation:
            return "arrow.triangle.merge"
        }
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
