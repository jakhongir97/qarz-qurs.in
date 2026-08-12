import SwiftUI
import UIKit

struct ActivityHeaderSection: View {
    @Binding var selectedFilter: ActivityFilter
    let summaryCounts: ActivitySummaryCounts
    let errorMessage: String?
    var hasBlockingLoadError: Bool = false
    var onRetryLoad: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            Text("activity_header_subtitle".localized)
                .font(.body)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            // A failed load knows nothing about the ledger. "0 Total / 0 Open /
            // 0 Settled" beside an error reads as a confirmed-empty ledger, so
            // the counts stay away until they are real, and the failure is
            // stated once by the content card below.
            if !hasBlockingLoadError {
                ActivityFilterBar(
                    selectedFilter: $selectedFilter,
                    summaryCounts: summaryCounts
                )

                if let errorMessage, !errorMessage.isEmpty {
                    AppErrorBanner(message: errorMessage, onRetry: onRetryLoad)
                }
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
    /// What the card may not know about, stated once beneath it. Empty when the
    /// inbox is complete.
    var limitationNotice: String? = nil
    /// Stands in for the card when there is nothing to list — see
    /// `ActivityCashRequestInboxAvailability.emptyStateNotice`. Separate copy
    /// because an empty inbox here means something different from a short one.
    var emptyStateNotice: String? = nil
    /// The third argument is the actor's own reason. Carried by dispute and by
    /// cancel — the two terminal actions, and the only two the endpoints accept a
    /// `reason` on — and empty when confirming, or when the actor chose to say
    /// nothing.
    let onAction: (CashPaymentRequestUserAction, CashPaymentRequest, String) -> Void
    @State private var pendingAction: CashPaymentRequestUserAction?
    @State private var pendingRequest: CashPaymentRequest?
    @State private var performingAction: CashPaymentRequestUserAction?
    @Environment(\.colorScheme) private var colorScheme

    private var hasCard: Bool {
        !requests.isEmpty || errorMessage?.isEmpty == false
    }

    /// The local-only fallback keeps its caveat outside the card so an empty
    /// session cache never claims the account has no pending handovers.
    private var notice: String? {
        let text = requests.isEmpty ? emptyStateNotice : limitationNotice
        return text?.isEmpty == false ? text : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            pendingCard

            if let notice {
                Text(notice)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, hasCard ? AppSpacing.xSmall : 0)
            }
        }
    }

    @ViewBuilder
    private var pendingCard: some View {
        if hasCard {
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
                            .accessibilityHidden(true)

                        Spacer(minLength: AppSpacing.large)

                        // A bare "3" tells a listener nothing; name what is
                        // being counted.
                        Text("\(requests.count)")
                            .font(.subheadline.bold())
                            .monospacedDigit()
                            .numericMoney(requests.count)
                            .foregroundStyle(AppColors.primary)
                            .frame(minWidth: 34, minHeight: 34)
                            .background(AppColors.onPrimary, in: Capsule())
                            .accessibilityLabel(
                                "\("pay_cash_confirmation_pending".localized): \(requests.count)"
                            )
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
                                performingAction: performingAction,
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
                    AppErrorBanner(message: errorMessage)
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
                Button(CashPaymentRequestUserAction.confirm.title) {
                    performConfirmedAction(.confirm)
                }
                Button("cancel".localized, role: .cancel) {}
            } message: {
                Text(confirmationMessageText)
            }
            // Dispute is terminal and has no appeal, so it is the one action
            // that asks the receiver for their own words before it fires.
            .cashDisputeReasonAlert(
                isPresented: disputePresented,
                message: confirmationMessageText
            ) { reason in
                performConfirmedDispute(reason: reason)
            }
            // Cancel is terminal too, and the reason is the only thing the
            // counterparty who was told to expect the cash will ever be told.
            .cashCancelReasonAlert(
                isPresented: cancelPresented,
                message: confirmationMessageText
            ) { reason in
                performConfirmedCancel(reason: reason)
            }
        }
    }

    /// "Confirm cash received?" with no name or amount invites confirming the
    /// wrong handover; spell out both whenever they are known.
    private var confirmationMessageText: String {
        guard let action = pendingAction else { return "" }
        guard let request = pendingRequest else {
            return action.confirmationMessage
        }

        let amountText = PayFlowComponentSupport.cashRequestAmountText(
            request,
            fallbackCurrencyCode: request.currencyCode ?? "UZS"
        )

        // Cancel and dispute are terminal too; they get the money restated the
        // same way, just without the "you received" framing confirm carries.
        guard action == .confirm else {
            return action.confirmationMessage(amountText: amountText)
        }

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

    /// Confirm keeps the plain dialog: it takes no `reason` server-side, and it
    /// is the one action here that is not a withdrawal.
    private var confirmationPresented: Binding<Bool> {
        Binding(
            get: { pendingAction == .confirm && pendingRequest != nil },
            set: { presented in
                if !presented {
                    pendingAction = nil
                    pendingRequest = nil
                }
            }
        )
    }

    private var disputePresented: Binding<Bool> {
        Binding(
            get: { pendingAction == .dispute && pendingRequest != nil },
            set: { presented in
                if !presented {
                    pendingAction = nil
                    pendingRequest = nil
                }
            }
        )
    }

    private var cancelPresented: Binding<Bool> {
        Binding(
            get: { pendingAction == .cancel && pendingRequest != nil },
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
        performingAction = action
        onAction(action, request, "")
    }

    private func performConfirmedDispute(reason: String) {
        performConfirmedReasonedAction(.dispute, reason: reason)
    }

    private func performConfirmedCancel(reason: String) {
        performConfirmedReasonedAction(.cancel, reason: reason)
    }

    private func performConfirmedReasonedAction(
        _ action: CashPaymentRequestUserAction,
        reason: String
    ) {
        guard let request = pendingRequest else { return }
        pendingAction = nil
        pendingRequest = nil
        performingAction = action
        onAction(action, request, reason)
    }
}

/// The visible resolution of a confirmed cash handover: the amount that was
/// acknowledged, and where the change landed. Shown for a beat, then gone.
struct ActivitySettledCashCard: View {
    let confirmation: ActivitySettledCashConfirmation
    @Environment(\.colorScheme) private var colorScheme
    // The strongest action in the app just resolved: bounce the settle glyph
    // once on appear so the outcome lands as a beat, not a silent swap.
    @State private var didSettle = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        HStack(alignment: .top, spacing: AppSpacing.medium) {
            // A partial or nil-applied confirm is not a settlement, and must not
            // wear a settlement's tick.
            Image(systemName: isFullSettlement ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.title3.weight(.bold))
                .foregroundStyle(isFullSettlement ? AppColors.primary : AppColors.warning)
                .settleBounce(didSettle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                Text(headline)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(bodyText)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                // The one fact the receiver cannot afford to miss: part of what
                // they just confirmed could not be applied, so the remainder is
                // still owed.
                if let shortfallText = confirmation.shortfallText {
                    Text(shortfallText)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppColors.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appSurface(
            cornerRadius: AppRadius.large,
            shadow: .subtle,
            fill: palette.surface,
            border: palette.border
        )
        .accessibilityElement(children: .combine)
        // Combining would otherwise read the visible headline, whose ASCII-space
        // grouping VoiceOver splits into two numbers — on the card that reports a
        // completed cash handover, of all places.
        .accessibilityLabel(
            [
                headline(amountText: confirmation.spokenAmountText ?? confirmation.amountText),
                bodyText,
                confirmation.shortfallText
            ]
            .compactMap { $0 }
            .joined(separator: ", ")
        )
        .onAppear { didSettle = true }
    }

    private var isFullSettlement: Bool {
        confirmation.shortfallText == nil && !confirmation.appliedNothing
    }

    private var bodyText: String {
        if confirmation.appliedNothing { return "cash_nothing_applied_body".localized }
        if confirmation.shortfallText != nil { return "cash_partial_recorded_body".localized }
        return "activity_cash_settled_desc".localized
    }

    private var headline: String {
        headline(amountText: confirmation.amountText)
    }

    private func headline(amountText: String?) -> String {
        let title = confirmation.headline
        switch (amountText, confirmation.counterpartyName) {
        case let (amount?, name?):
            return "\(title) · \(amount) · \(name)"
        case let (amount?, nil):
            return "\(title) · \(amount)"
        default:
            return title
        }
    }
}

struct ActivityContentSection: View {
    let isLoading: Bool
    let filteredSections: [ActivityViewModel.ActivitySection]
    let isLoadingMore: Bool
    let showsEmptyState: Bool
    var loadErrorMessage: String? = nil
    var activeFilter: ActivityFilter = .all
    var hasMorePages: Bool = false
    var loadedItemCount: Int = 0
    /// Set when the server capped the ledger rather than running out of rows, so
    /// the list can say so instead of ending as if it were the whole thing.
    var truncationNotice: String? = nil
    var onRetry: (() -> Void)? = nil
    var onLoadMore: (() -> Void)? = nil
    /// §4's phone-only path, offered from this tab as well as Home. Nil outside
    /// the tab shell (previews, the DEBUG catalog), where the card degrades to
    /// the chats-only empty state rather than to a dead button.
    var onWriteFirstLedgerEntry: (() -> Void)? = nil
    let itemForObligation: (Obligation) -> MeBalanceItem?
    let makePayRequest: (Obligation) -> ActivityQuickPayRequest?
    let onSelectPayRequest: (ActivityQuickPayRequest) -> Void
    let onItemVisible: (Int) -> Void

    @ViewBuilder
    var body: some View {
        // Refreshing must not collapse an already-loaded timeline.
        if isLoading, filteredSections.isEmpty {
            // Preview the loaded layout, not a lone spinner: redacted rows in the
            // same shape the ledger will take, so the wait reads as "this is what
            // is coming" rather than an empty pause. The labeled ActivityLoadingRow
            // stays for the load-more footer and the filter-gap card.
            ActivityLoadingSkeleton()
        } else if filteredSections.isEmpty, let loadErrorMessage {
            // A failed load is not an empty ledger; never claim "no activity"
            // while the failure is unresolved.
            //
            // The notebook stands BESIDE the banner rather than behind it. This
            // chain is exclusive, so an error used to delete the one call to
            // action on the screen — and the read that fails here is exactly the
            // gated one a phone-only session cannot make, i.e. precisely when the
            // on-device notebook is the only thing that works.
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                AppErrorBanner(message: loadErrorMessage, onRetry: onRetry)

                if let onWriteFirstLedgerEntry {
                    ActivityNotebookFirstEntryCard(action: onWriteFirstLedgerEntry)
                }
            }
        } else if filteredSections.isEmpty, activeFilter != .all, hasMorePages {
            // The loaded pages have no match for this filter, but deeper pages
            // may. Without a visible last row nothing drives pagination, so
            // keep fetching from here instead of claiming "no activity yet".
            ActivityFilteredGapCard(
                isLoadingMore: isLoadingMore,
                onLoadMore: onLoadMore
            )
            .task(id: loadedItemCount) {
                onLoadMore?()
            }
        } else if filteredSections.isEmpty, activeFilter != .all {
            // Every page is loaded and nothing matches: say so per filter;
            // the generic "no activity yet" would contradict the All chip. Same
            // designed empty-state grammar as the all-empty branch — one system,
            // not a bare sentence beside a tinted-circle card.
            // Open is the only non-.all filter, so this branch has one voice.
            AppEmptyState(
                systemImage: "tray",
                title: "activity_filter_empty_open".localized
            )
            .frame(maxWidth: .infinity)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        } else if filteredSections.isEmpty, showsEmptyState {
            ActivityEmptyState(onWriteFirstLedgerEntry: onWriteFirstLedgerEntry)
        } else {
            VStack(alignment: .leading, spacing: AppSpacing.medium) {
                ActivityListSection(
                    filteredSections: filteredSections,
                    isLoadingMore: isLoadingMore,
                    itemForObligation: itemForObligation,
                    makePayRequest: makePayRequest,
                    onSelectPayRequest: onSelectPayRequest,
                    onItemVisible: onItemVisible
                )

                if let truncationNotice, !truncationNotice.isEmpty {
                    Text(truncationNotice)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, AppSpacing.xSmall)
                }
            }
        }
    }
}

/// The one labeled loading row on this screen. The same wait used to render
/// three ways here — a carded `.subheadline` row, an uncarded `.footnote` row
/// and a generic "Loading…" inside the filter-gap card — so a single pause read
/// as three different states. The container stays with the caller (card, list
/// footer, gap card); the spinner, the copy and the voice do not change.
private struct ActivityLoadingRow: View {
    var title: String = "loading_obligations".localized

    var body: some View {
        HStack(spacing: AppSpacing.small) {
            ProgressView()
                .tint(.primary)

            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        // One spoken sentence: "Loading obligations", not a spinner and a
        // label as two separate stops.
        .accessibilityElement(children: .combine)
    }
}

/// The first-load stand-in: a few redacted rows in the exact shape the ledger
/// will take (leading glyph tile, two text lines, a trailing amount), so the
/// wait previews the loaded layout instead of a lone spinner. Slow pulse to read
/// as "loading", not as real disabled content.
private struct ActivityLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<4, id: \.self) { index in
                // Through the same row layout the ledger uses, so the preview is
                // still the shape of what is coming once the reader is at an
                // accessibility size and the real rows stack.
                AppAdaptiveMoneyRow {
                    HStack(alignment: .top, spacing: AppSpacing.medium) {
                        RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                            .fill(palette.surfaceAlt)
                            .frame(width: AppIconSize.control, height: AppIconSize.control)

                        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                .fill(palette.surfaceAlt)
                                .frame(width: 168, height: 15)
                            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                .fill(palette.surfaceAlt)
                                .frame(width: 116, height: 13)
                        }
                    }
                } trailing: { _ in
                    RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        .fill(palette.surfaceAlt)
                        .frame(width: 72, height: 15)
                }
                .padding(.vertical, AppSpacing.large)

                if index < 3 {
                    AppRowSeparator(
                        leadingInset: AppRowSeparator.textColumnInset(rowPadding: 0)
                    )
                }
            }
        }
        .padding(.horizontal, AppSpacing.large)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        .opacity(isDimmed ? 0.6 : 1)
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading_obligations".localized)
    }
}

private struct ActivityPendingCashRow: View {
    let request: CashPaymentRequest
    let currentUserId: Int?
    var counterpartyName: String? = nil
    let isPerforming: Bool
    /// Which pill the reader actually pressed, so progress shows up there.
    var performingAction: CashPaymentRequestUserAction? = nil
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
            AppAdaptiveMoneyRow(
                verticalAlignment: .firstTextBaseline,
                spacing: AppSpacing.small
            ) {
                VStack(alignment: .leading, spacing: 3) {
                    // The counterparty is the fact the receiver is swearing to;
                    // "Cash payment" alone cannot distinguish two handovers.
                    Text(headlineText)
                        .font(.headline)
                        .foregroundStyle(primaryTextColor)
                        .lineLimit(2)
                        // "Cash from Umidjon Abdurahmonov" is one long token away
                        // from breaking inside a name at accessibility sizes, and
                        // the name is the fact this row exists to state.
                        .allowsTightening(true)
                        .minimumScaleFactor(0.85)

                    if counterpartyName != nil {
                        Text("type_cash_payment".localized)
                            .font(.caption)
                            .foregroundStyle(secondaryTextColor)
                            .lineLimit(1)
                    }

                    HStack(spacing: AppSpacing.xSmall) {
                        if let scopeText {
                            Text(scopeText)
                                .font(.caption.bold())
                                .lineLimit(1)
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
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }
                }
            } trailing: { _ in
                // The amount is the fact being sworn to; it stays put while the
                // request is in flight. Progress belongs in the tapped button.
                // One figure, so there is no column of its own to align and the
                // row's own alignment is discarded.
                if let amountText {
                    Text(amountText)
                        .font(.title3.bold())
                        .monospacedDigit()
                        .numericMoney(amountText)
                        .foregroundStyle(primaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        // The visible figure keeps its ASCII-space grouping;
                        // VoiceOver reads that as two separate numbers, which on
                        // the sum someone is being asked to swear to is ambiguity,
                        // not awkwardness. Spoken form only.
                        .accessibilityLabel(spokenAmountText ?? amountText)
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
        // A discoverable secondary path to the same verbs: long-press to confirm
        // or dispute without hunting for the pill, and to lift the sworn amount.
        // Routes through the exact same onSelectAction gate (confirmationDialog),
        // so it changes discoverability, never behaviour.
        .contextMenu {
            if !actionsDisabled {
                ForEach(actions) { action in
                    Button(role: action == .confirm ? nil : .destructive) {
                        onSelectAction(action)
                    } label: {
                        Label(
                            action.title,
                            systemImage: action == .confirm ? "checkmark.circle.fill" : "xmark.circle"
                        )
                    }
                }
            }

            if let amountText {
                Button {
                    UIPasteboard.general.string = amountText
                } label: {
                    Label("copy_amount".localized, systemImage: "doc.on.doc")
                }
            }
        }
    }

    @ViewBuilder
    private func actionButtons(expand: Bool) -> some View {
        ForEach(actions) { action in
            let foreground = action == .confirm ? AppColors.primary : primaryTextColor

            Button {
                onSelectAction(action)
            } label: {
                HStack(spacing: AppSpacing.xSmall) {
                    // Progress sits in the button that was pressed, tinted
                    // against its own fill — an untinted spinner disappears
                    // into the inverse card in light mode.
                    if isPerforming, performingAction == action {
                        ProgressView()
                            .controlSize(.small)
                            .tint(foreground)
                    }

                    Text(action.title)
                        .font(.subheadline.bold())
                }
                .foregroundStyle(foreground)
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
            // A disabled pill that renders exactly like an enabled one turns a
            // blocked tap into a bug report. The pill that is actually working
            // stays at full strength so its spinner reads as progress.
            .opacity(actionsDisabled && !isPerforming ? 0.4 : 1)
            .disabled(actionsDisabled)
        }
    }

    private var amountText: String? {
        PayFlowComponentSupport.cashRequestAmountText(
            request,
            fallbackCurrencyCode: request.currencyCode ?? "UZS"
        )
    }

    /// Same figure, grouped with the locale's own separator so VoiceOver speaks it
    /// as one number. Nil exactly when `amountText` is, so the visible and spoken
    /// forms can never disagree about whether there is an amount at all.
    private var spokenAmountText: String? {
        ActivityCashAmountSpeech.spokenAmountText(for: request)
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

    var body: some View {
        // Toolbar chrome floats over the scrolling ledger, so on iOS 26 the
        // export control takes Liquid Glass — the canonical spot for it — while
        // pre-26 keeps the plain tinted button. Glass on the control, never on a
        // bar/card background.
        exportButton
            .disabled(isExporting)
            .accessibilityLabel("button_export_csv".localized)
    }

    /// No explicit glass here: this Button lives in a navigation-bar ToolbarItem,
    /// and on iOS 26 the bar already renders its items on Liquid Glass. Adding
    /// `.buttonStyle(.glass)` stacked a second glass capsule inside the bar's own.
    private var exportButton: some View {
        exportButtonLabel
    }

    private var exportButtonLabel: some View {
        // A lone share glyph is indistinguishable from "share this screen".
        // The word says what the tap does; the glyph only decorates it.
        Button(action: onExport) {
            HStack(spacing: AppSpacing.xSmall) {
                if isExporting {
                    ProgressView()
                        .controlSize(.small)
                        .tint(AppColors.primary)
                } else {
                    Image(systemName: "square.and.arrow.up")
                        .font(.subheadline.weight(.semibold))
                }

                Text("button_export".localized)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(AppColors.primary)
        }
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
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // One selection pill that slides between segments instead of three fills
    // that blink on/off — the native segmented-control feel. The existing
    // withAnimation at the tap drives (and Reduce Motion suppresses) the slide.
    @Namespace private var filterPill

    var body: some View {
        HStack(spacing: AppSpacing.xSmall) {
            ForEach(ActivityFilter.allCases) { filter in
                let isSelected = selectedFilter == filter

                Button {
                    // Switching filters re-lays out the whole ledger below.
                    // That is exactly the large jump Reduce Motion exists to
                    // suppress, so the setting decides here too — a calm
                    // entrance followed by full motion inside is not a setting.
                    withAnimation(reduceMotion ? nil : AppMotion.standard) {
                        selectedFilter = filter
                    }
                    // iOS 16 fallback; iOS 17+ gets the crisper .sensoryFeedback
                    // on the bar itself so it fires once per landed selection.
                    if #available(iOS 17, *) {} else { AppHaptics.selection() }
                } label: {
                    VStack(spacing: 2) {
                        Text(summaryCounts.displayText(for: filter))
                            .font(.headline)
                            .monospacedDigit()
                            .numericMoney(summaryCounts.displayText(for: filter))
                            // A truncated ledger count is a legibility issue, not
                            // a cosmetic one — a long "999+" scales down, never clips.
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(filter.title)
                            .font(.caption.weight(.semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(isSelected ? AppColors.onPrimary : AppColors.textPrimary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 54)
                    // Every segment is a tappable option, so every segment gets
                    // an edge. Only the fill says which one is on: an unpilled
                    // label on the track reads as a static statistic. The lit
                    // fill is a single shared pill so it slides between segments.
                    .background {
                        ZStack {
                            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                .fill(AppColors.surface)

                            if isSelected {
                                RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                    .fill(AppColors.primary)
                                    .matchedGeometryEffect(id: "activityFilterPill", in: filterPill)
                            }
                        }
                    }
                    .overlay {
                        if !isSelected {
                            RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                                .strokeBorder(
                                    AppColors.border,
                                    lineWidth: AppHairline.width(for: colorScheme)
                                )
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    summaryCounts.isUnknown
                        ? filter.title
                        : "\(filter.title), \(summaryCounts.displayText(for: filter))"
                )
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(AppSpacing.xSmall)
        .background(AppColors.secondaryBackground)
        .clipShape(RoundedRectangle(cornerRadius: AppRadius.medium, style: .continuous))
        .accessibilityElement(children: .contain)
        .activitySelectionFeedback(selectedFilter)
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
    // The detail grows out of the tapped ledger row on iOS 18+; a no-op below.
    @Namespace private var cardZoom

    var body: some View {
        LazyVStack(alignment: .leading, spacing: AppSpacing.xxLarge) {
            ForEach(filteredSections) { section in
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    Text(section.title)
                        .font(.title3.bold())
                        .foregroundStyle(.primary)

                    LazyVStack(spacing: 0) {
                        ForEach(Array(section.items.enumerated()), id: \.element.id) { index, obligation in
                            row(for: obligation)
                                .onAppear {
                                    onItemVisible(obligation.id)
                                }

                            if index < section.items.count - 1 {
                                // Inside the card's own 18pt inset, so the rule
                                // is measured from the glyph, not from a magic
                                // number that overshoots into the text column.
                                AppRowSeparator(
                                    leadingInset: AppRowSeparator.textColumnInset(rowPadding: 0)
                                )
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
                ActivityLoadingRow()
                    .padding(.vertical, AppSpacing.small)
            }
        }
    }

    /// Rows drill into the source detail (or the scoped money chat) exactly as
    /// Home's do: an obligation the reader does not recognise has to be
    /// openable from the ledger it appears in, not hunted for in Chats.
    @ViewBuilder
    private func row(for obligation: Obligation) -> some View {
        let balanceItem = itemForObligation(obligation)
        let payRequest = makePayRequest(obligation)
        let destinationScope = HomeObligationDestinationSupport.scope(for: balanceItem)
        let card = ActivityRowCard(
            obligation: obligation,
            item: balanceItem,
            showsDisclosure: destinationScope != nil,
            onPayNow: payRequest.map { request in
                { onSelectPayRequest(request) }
            }
        )

        if let scope = destinationScope {
            NavigationLink {
                HomeObligationDestinationSupport.destination(
                    sourceType: balanceItem?.sourceType ?? obligation.sourceType,
                    sourceId: balanceItem?.sourceId
                        ?? (obligation.sourceId > 0 ? obligation.sourceId : nil),
                    scope: scope
                )
                .appZoomDestination(id: obligation.id, in: cardZoom)
            } label: {
                card
                    .appZoomSource(id: obligation.id, in: cardZoom)
            }
            .buttonStyle(HomeRowLinkButtonStyle())
        } else {
            card
        }
    }
}

private struct ActivityEmptyState: View {
    /// Nil outside the tab shell (previews, the DEBUG catalog), where the card
    /// falls back to its chats-only shape rather than to a dead button.
    var onWriteFirstLedgerEntry: (() -> Void)? = nil

    /// Nil outside the tab shell (previews, the DEBUG catalog), where the button
    /// degrades to a no-op instead of crashing.
    @Environment(\.mainTabRouter) private var mainTabRouter

    var body: some View {
        // Activity used to be "only ever born in a chat", and this card said so
        // by offering one way out: the Chats tab. Both doors on that tab are
        // write-tier, so for a phone-only session the whole screen resolved to a
        // passport demand. The notebook (§4) is the one path that needs no
        // counterparty and no MyID — it works on-device even when the server has
        // no route for it — so it leads, and the two-sided path stays second.
        //
        // The chats route still hands the user to the Chats *tab* rather than
        // pushing `ChatsView()` onto this stack. A push would leave two live
        // Chats lists with their own scroll position, refresh state and unread
        // badges, under a back button that contradicts the highlighted tab — the
        // hazard `MainTabRouter` was introduced to prevent, and which Home
        // already avoids the same way.
        VStack(spacing: 0) {
            AppEmptyState(
                systemImage: onWriteFirstLedgerEntry == nil
                    ? "clock.arrow.circlepath"
                    : "square.and.pencil",
                title: "no_activity".localized,
                subtitle: onWriteFirstLedgerEntry == nil
                    ? "no_activity_desc".localized
                    : "ledger_empty_first_run_subtitle".localized,
                actionTitle: onWriteFirstLedgerEntry == nil
                    ? "activity_empty_go_to_chats".localized
                    : "ledger_write_first_entry".localized,
                action: onWriteFirstLedgerEntry ?? goToChats
            )

            if onWriteFirstLedgerEntry != nil {
                Button(action: goToChats) {
                    Text("activity_empty_go_to_chats".localized)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(AppColors.primary)
                        // Padding before `contentShape`, never after: the shape
                        // is what the tap tests against.
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, AppSpacing.large)
                .padding(.bottom, AppSpacing.small)
            }
        }
        .frame(maxWidth: .infinity)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }

    private func goToChats() {
        mainTabRouter?.select(.chat)
    }
}

/// The notebook offer in its compact form, for the branches where something else
/// already owns the top of the screen — today the failed-load banner, which is
/// where a phone-only session lands against a server that gates the balances
/// read. The empty-state card above says the same thing at full size.
private struct ActivityNotebookFirstEntryCard: View {
    let action: () -> Void

    var body: some View {
        AppEmptyState(
            systemImage: "square.and.pencil",
            title: "ledger_section_title".localized,
            subtitle: "ledger_empty_first_run_subtitle".localized,
            actionTitle: "ledger_write_first_entry".localized,
            action: action
        )
        .frame(maxWidth: .infinity)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct ActivityFilteredGapCard: View {
    let isLoadingMore: Bool
    let onLoadMore: (() -> Void)?

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if isLoadingMore {
                // The reader is waiting on the same ledger as everywhere else
                // on this screen, so they hear the same sentence — a bare
                // "Loading…" here made one wait sound like two different ones.
                ActivityLoadingRow()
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
        // This card only ever renders for a non-.all filter, and Open is the
        // only one, so there is nothing to branch on.
        "activity_filter_gap_open".localized
    }
}

private struct ActivityRowCard: View {
    let obligation: Obligation
    let item: MeBalanceItem?
    var showsDisclosure: Bool = false
    let onPayNow: (() -> Void)?
    private static let fallbackAmountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = " "
        return formatter
    }()
    /// The same fallback for spoken labels, minus the pinned ASCII space — the
    /// locale's own separator is what keeps VoiceOver reading one number.
    private static let spokenFallbackAmountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter
    }()

    var body: some View {
        let presentation = ActivityItemPresentationSupport.make(
            obligation: obligation,
            item: item
        )

        AppAdaptiveMoneyRow {
            HStack(alignment: .top, spacing: AppSpacing.medium) {
                ZStack {
                    RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous)
                        .fill(AppColors.primary)
                        .frame(width: AppIconSize.control, height: AppIconSize.control)

                    // Question mark for a source type this build does not know
                    // (handoff §19.1), never another type's glyph. Plain, not
                    // `.circle.fill` — every sibling symbol is a bare glyph on
                    // the filled tile, and the enclosed disc rendered as a solid
                    // light circle heavier than any known type's icon.
                    Image(systemName: obligation.sourceType?.symbolName ?? "questionmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary)
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text(presentation.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        // The column has real width now, so two lines hold almost
                        // every title. What two lines still cannot hold is one
                        // token longer than the line — a name or a source label —
                        // and SwiftUI breaks that inside the word rather than
                        // truncating it. Tighten, then shrink a little, before
                        // letting a title read as "Activ / e".
                        .allowsTightening(true)
                        .minimumScaleFactor(0.85)

                    // Conditional since the neutral-branch change: with BOTH the
                    // source type and the status unknown the subtitle is empty,
                    // and an empty Text still reserves a line — a gap that reads
                    // as a broken row.
                    if !presentation.subtitle.isEmpty {
                        Text(presentation.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(2)
                    }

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

                    // The screen whose filter chips exist to answer "which of these
                    // should I settle first?" has to say which of them is three months
                    // late. Both halves are the shared ones the debt, expense and
                    // pay-picker screens use, so the same obligation does not read as
                    // more or less urgent depending on which tab it is seen from. One
                    // line, not two: this column already stacks five, and the row
                    // would run away at accessibility text sizes.
                    if presentation.overdue != nil || presentation.dueDateLabel != nil
                        || presentation.pendingReceiptBadge != nil {
                        HStack(alignment: .firstTextBaseline, spacing: AppSpacing.xSmall) {
                            if let pendingBadge = presentation.pendingReceiptBadge {
                                AppStatusPill(
                                    pendingBadge,
                                    systemImage: "hourglass",
                                    tint: AppColors.textSecondary
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            }

                            if let overdue = presentation.overdue {
                                AppStatusPill(
                                    overdue.title,
                                    systemImage: overdue.systemImage,
                                    tint: overdue.tint
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            }

                            if let dueDateLabel = presentation.dueDateLabel {
                                Text(dueDateLabel)
                                    .font(.footnote)
                                    .foregroundStyle(AppColors.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                        }
                    }

                    // The section header groups by day (Today / Yesterday / 9 Mar);
                    // that is not proof. Each row carries the exact moment it was
                    // recorded — time + zone, and the year once the item is not from
                    // this year — so a ledger entry answers "when, precisely" on its
                    // own. Core `.receipt` keeps this identical to payment receipts.
                    if let receiptTimestamp {
                        Text(receiptTimestamp)
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                // One obligation is one thing to hear: title, what it is, and the
                // amount — not five separate VoiceOver stops per row.
                .accessibilityElement(children: .combine)
                .accessibilityLabel(rowAccessibilityLabel(for: presentation))
            }
        } trailing: { alignment in
            VStack(alignment: alignment, spacing: AppSpacing.small) {
                Text(formatAmountString(obligation.amount))
                    .font(.headline)
                    .monospacedDigit()
                    .numericMoney(formatAmountString(obligation.amount))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityHidden(true)

                if let onPayNow {
                    Button(action: onPayNow) {
                        // Was "Pay Now". Every payment in this app is a cash
                        // handover the counterparty still has to confirm, so
                        // "Pay Now" promised something the button cannot do — and
                        // Home and the balance list already say "Record payment"
                        // for the very same obligation.
                        Text("button_record_payment".localized)
                            .font(.caption.bold())
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .foregroundStyle(AppColors.onPrimary)
                            .padding(.horizontal, AppSpacing.medium)
                            .frame(minHeight: 44)
                            .background(AppColors.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    // The verb alone names neither the debt nor the sum it moves —
                    // the one button here that spends money. Spoken form of the
                    // amount, not the ASCII-spaced visible one.
                    .accessibilityLabel(
                        "\("button_record_payment".localized), \(presentation.title), \(spokenAmountString(obligation.amount))"
                    )
                }
            }
        } accessory: {
            if showsDisclosure {
                Image(systemName: "chevron.forward")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .padding(.top, AppSpacing.xSmall)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, AppSpacing.large)
        .contentShape(Rectangle())
        // Long-press the row for its non-blocking verbs: settle it in place when
        // that is offered, copy the sum, or share it. Opening details stays the
        // row's own tap, so it isn't duplicated here.
        .appMoneyContextMenu(
            onPay: onPayNow,
            payTitle: onPayNow == nil ? nil : "button_record_payment".localized,
            copyAmount: formatAmountString(obligation.amount),
            shareText: "\(presentation.title) · \(formatAmountString(obligation.amount))"
        )
        .accessibilityElement(children: .contain)
    }

    /// A proof-grade timestamp for the row: exact time + timezone, with the year
    /// carried for anything outside the current year. `nil` only when the stored
    /// `created_at` cannot be parsed, so a malformed date reads as "no stamp"
    /// rather than a wrong one.
    private var receiptTimestamp: String? {
        guard let date = DateParser.parse(obligation.createdAt) else { return nil }
        return AppDateFormat.receipt(date)
    }

    private func rowAccessibilityLabel(for presentation: ActivityItemPresentation) -> String {
        let parts: [String?] = [
            presentation.title,
            presentation.subtitle,
            presentation.detail,
            presentation.progress,
            // Pill and day count are one statement; the shared type joins them so
            // the number is never heard as an orphaned fragment.
            presentation.overdue?.accessibilityText,
            presentation.dueDateLabel,
            receiptTimestamp,
            spokenAmountString(obligation.amount)
        ]
        return parts
            .compactMap { $0 }
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }

    private func formatAmountString(_ amount: String) -> String {
        formatAmountString(amount, spoken: false)
    }

    /// The same figure as `formatAmountString`, grouped with the locale's own
    /// separator. The visible form pins an ASCII space for one numeric style
    /// across the app, and VoiceOver reads "50 000" with a plain space as two
    /// separate numbers — which on a button that moves money is not awkwardness,
    /// it is ambiguity about the sum being authorized. `accessibilityLabel`s only.
    private func spokenAmountString(_ amount: String) -> String {
        formatAmountString(amount, spoken: true)
    }

    private func formatAmountString(_ amount: String, spoken: Bool) -> String {
        let currencyCode = obligation.currencyCode ?? "UZS"
        if let minorUnits = MoneyCodec.minorUnits(fromMajorString: amount) {
            return spoken
                ? MoneyCodec.voiceOverAmountString(fromMinorUnits: minorUnits, code: currencyCode)
                : MoneyCodec.currencyString(fromMinorUnits: minorUnits, code: currencyCode)
        }

        let value = Double(amount) ?? 0
        let formatter = spoken ? Self.spokenFallbackAmountFormatter : Self.fallbackAmountFormatter
        let text = formatter.string(from: NSNumber(value: value)) ?? amount
        return "\(text) \(currencyCode)"
    }
}

private extension View {
    /// A single, landed haptic when the segmented filter changes. iOS 17+ only;
    /// iOS 16 gets the `AppHaptics.selection()` fallback fired in the button.
    @ViewBuilder
    func activitySelectionFeedback<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17, *) {
            self.sensoryFeedback(.selection, trigger: value)
        } else {
            self
        }
    }

    /// One-shot bounce for a settle/success glyph, gated to iOS 17+.
    @ViewBuilder
    func settleBounce<Value: Equatable>(_ value: Value) -> some View {
        if #available(iOS 17, *) {
            self.appSymbolBounce(value)
        } else {
            self
        }
    }
}
