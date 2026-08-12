import SwiftUI

struct HomeHeroBalanceSection: View {
    let totalBalanceText: String
    let totalBalanceSecondaryText: String?
    let activityMetrics: HomeActivityMetrics
    let polarity: HomeBalancePolarity
    var isLoadingPlaceholder: Bool = false
    var inlineErrorMessage: String? = nil
    var onRetry: (() -> Void)? = nil
    /// Same figure as `totalBalanceText`, grouped with the locale's own separator so
    /// VoiceOver speaks it as one number instead of fragmenting "1 200 000" into
    /// three. Built by the caller through `MoneyCodec.voiceOverAmountString`.
    var totalBalanceVoiceOverText: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
            VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                // The polarity is a caption, not a control: nothing on this card is
                // tappable, so nothing on it may wear the app's 48pt chip dress.
                Group {
                    // The polarity glyph flips owe⇄owed⇄settled with the ledger: let it
                    // morph in place rather than hard-cut when the number crosses zero.
                    if #available(iOS 17, *), !reduceMotion {
                        Label(polarity.title, systemImage: polarity.systemImage)
                            .contentTransition(.symbolEffect(.replace))
                    } else {
                        Label(polarity.title, systemImage: polarity.systemImage)
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.88))
                .animation(reduceMotion ? nil : AppMotion.quick, value: polarity.systemImage)
                .redacted(reason: placeholderRedaction)

                Text(totalBalanceText)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(AppColors.onPrimary)
                    // Long UZS totals wrap before they shrink: the one number the app
                    // exists to communicate must not be the first thing to give size back.
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    // Rolls the digits on change — monospaced, numericText, Reduce-Motion-gated.
                    .numericMoney(totalBalanceText)
                    .redacted(reason: placeholderRedaction)
                    .accessibilityLabel(
                        showsPlaceholder
                            ? "loading".localized
                            : (totalBalanceVoiceOverText ?? totalBalanceText)
                    )

                if let totalBalanceSecondaryText, !totalBalanceSecondaryText.isEmpty, !showsPlaceholder {
                    Text(totalBalanceSecondaryText)
                        .font(.body)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                        .padding(.top, AppSpacing.xSmall)
                }
            }
            // The polarity + total + view-currency line read as one announcement;
            // scoped here (not on the whole card) so the interactive retry Button in
            // the error branch below stays its own focusable, actionable element.
            .accessibilityElement(children: .combine)

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            if let inlineErrorMessage {
                // A failed balance load must not be a terminal state on the app's most
                // important card: offer an in-place retry in the on-dark ink, matching
                // the AppErrorBanner recovery grammar used everywhere else.
                VStack(alignment: .leading, spacing: AppSpacing.small) {
                    Label {
                        Text(inlineErrorMessage)
                            .font(.footnote)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.footnote.weight(.semibold))
                    }
                    .foregroundStyle(AppColors.onPrimary.opacity(0.85))

                    if let onRetry {
                        Button(action: onRetry) {
                            Label("retry".localized, systemImage: "arrow.clockwise")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(AppColors.onPrimary)
                                .frame(minHeight: 44, alignment: .leading)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                // Two counts at opposite ends of one line stop fitting long before the
                // accessibility sizes, and the loser did not truncate — it broke
                // mid-word, so the hero read "Re-/ceiv/e" beside "Pay". They stack
                // instead, which is the same ViewThatFits idiom the bento tiles use.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.medium) {
                        Label(receiveMetricText, systemImage: "arrow.down.left")
                        Spacer()
                        Label(payMetricText, systemImage: "arrow.up.right")
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.small) {
                        Label(receiveMetricText, systemImage: "arrow.down.left")
                        Label(payMetricText, systemImage: "arrow.up.right")
                    }
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(AppColors.onPrimary.opacity(0.78))
                // The receive/pay counts roll to their new values when stats refresh,
                // so the whole hero animates as one with the total above.
                .contentTransition(.numericText())
                .animation(reduceMotion ? nil : AppMotion.standard, value: receiveMetricText)
                .animation(reduceMotion ? nil : AppMotion.standard, value: payMetricText)
                .redacted(reason: placeholderRedaction)
                // The two counts read as one line, but stay separate from the balance
                // announcement above and from the error branch's retry action.
                .accessibilityElement(children: .combine)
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
        // .contain, not .combine: combining swallowed the retry Button in the inline
        // error branch, leaving a failed balance load with no reachable recovery for
        // VoiceOver. The informational groups combine individually (above); the button
        // keeps its own focus.
        .accessibilityElement(children: .contain)
    }
}

struct HomePendingCashConfirmationsRow: View {
    let count: Int

    @Environment(\.mainTabRouter) private var mainTabRouter

    private var message: String {
        count == 1
            ? "home_pending_cash_one".localized
            : String(format: "home_pending_cash_other".localized, count)
    }

    var body: some View {
        // Activity is a tab, not a Home detail: select it rather than pushing a
        // second live copy of its root under Home's stack.
        Button {
            mainTabRouter?.select(.activity)
        } label: {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: "banknote.fill")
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
                    // The sentence carries the count, and two lines beside a glyph and
                    // a chevron stopped holding it at accessibility sizes — the row
                    // announced "2 ta naqd to'l…" and dropped what was waiting. An
                    // inbox row may be as tall as its own sentence, so it wraps.
                    .fixedSize(horizontal: false, vertical: true)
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

/// The payer's own side of a cash handover.
///
/// The "Needs your action" inbox above it is receiver-gated, and the only thing that
/// ever puts a cash request on a device is the `POST /pay` response — which happens on
/// the PAYER's device. With no route that lists requests, the receiver's inbox is
/// structurally always empty, so Home used to have no account whatsoever of a handover:
/// the payer marked cash as given, their "Pay" figure did not move, and the screen said
/// nothing about why.
///
/// This section is deliberately NOT an action item — nothing here is waiting on the
/// reader — so it carries an eyebrow header, no button and no chevron. It exists only so
/// Home's silence stops reading as "that payment went through".
struct HomeOutgoingCashHandoversSection: View {
    let count: Int
    /// One formatted line per currency. Empty when any pending request is missing its
    /// amount or its currency code: a partial sum would understate what is in limbo,
    /// and there is no defensible way to render the rest as a number.
    let amountLines: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(
                title: "pay_cash_confirmation_pending".localized,
                count: count,
                style: .eyebrow
            )

            HStack(alignment: .top, spacing: AppSpacing.medium) {
                Image(systemName: "hourglass")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(width: AppIconSize.small, height: AppIconSize.small)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    ForEach(amountLines, id: \.self) { line in
                        Text(line)
                            .font(.subheadline.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.primary)
                    }

                    Text("pay_cash_confirmation_desc".localized)
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 0)
            }
            .padding(AppSpacing.medium)
            .frame(maxWidth: .infinity, alignment: .leading)
            .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Formats the payer's in-flight handovers for `HomeOutgoingCashHandoversSection`.
enum HomeOutgoingCashHandoverSupport {
    /// Sums the pending outgoing requests per currency. Minor units are only ever added
    /// inside one currency, and the whole result is dropped if a single request cannot
    /// say how much or in what — an understated figure next to "waiting for
    /// confirmation" would be worse than no figure at all.
    static func amountLines(for requests: [CashPaymentRequest]) -> [String] {
        var totals: [String: Int] = [:]

        for request in requests {
            guard let amount = request.amount,
                  let code = MoneyCodec.normalizedCurrencyCode(request.currencyCode) else {
                return []
            }
            totals[code, default: 0] += amount
        }

        return totals
            .sorted { lhs, rhs in CurrencyDisplaySupport.codeSort(lhs.key, rhs.key) }
            .map { MoneyCodec.currencyString(fromMinorUnits: $0.value, code: $0.key) }
    }
}

struct HomeBalanceBentoSection: View {
    let receiveSummaryText: String
    let paySummaryText: String

    @Namespace private var zoomNamespace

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

    @ViewBuilder
    private func balanceLink(type: BalanceType, icon: String, title: String, value: String) -> some View {
        // On iOS 18+ the tile zooms into the detail hero it opens (native card→screen
        // continuity); below 18 it keeps the standard push.
        if #available(iOS 18.0, *) {
            NavigationLink {
                BalanceListView(type: type)
                    .navigationTransition(.zoom(sourceID: type, in: zoomNamespace))
            } label: {
                HomeBalanceNavigationCard(icon: icon, title: title, value: value, polarity: HomeBalancePolarity(direction: type))
            }
            .buttonStyle(.plain)
            .matchedTransitionSource(id: type, in: zoomNamespace)
        } else {
            NavigationLink(destination: BalanceListView(type: type)) {
                HomeBalanceNavigationCard(icon: icon, title: title, value: value, polarity: HomeBalancePolarity(direction: type))
            }
            .buttonStyle(.plain)
        }
    }
}

struct HomeFrequentContactsSection: View {
    let contacts: [HomeContactSummary]
    let isLoading: Bool
    let errorMessage: String?
    /// The typed failure `errorMessage` was resolved from, when the caller has it.
    /// Contract §1 keys the recovery affordance off the HTTP status, so this is
    /// what makes Retry disappear on a 403 and count down on a 429. Defaulted so a
    /// caller that only ever had a sentence keeps today's plain Retry.
    var errorPayload: APIErrorPayload? = nil
    var onRetry: (() -> Void)? = nil
    var onStartChat: (() -> Void)? = nil
    /// Long-press shortcut: record a debt against this contact without first
    /// walking through the counterparty picker (the person is already known).
    var onNewDebt: ((HomeContactSummary) -> Void)? = nil

    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "section_direct_messages".localized)

            if isLoading && contacts.isEmpty {
                HomeSectionLoadingRow(title: "loading_direct_chats".localized)
            } else if let errorMessage, contacts.isEmpty {
                AppErrorBanner(message: errorMessage, onRetry: onRetry, serverError: errorPayload)
            } else if contacts.isEmpty {
                // The flagship screen gets the same empty treatment as the Chats
                // tab, next action included — not a bare gray line.
                AppEmptyState(
                    systemImage: "bubble.left.and.bubble.right",
                    title: "no_direct_chats".localized,
                    subtitle: "start_chat_desc".localized,
                    actionTitle: onStartChat == nil ? nil : "start_chat_button".localized,
                    action: onStartChat
                )
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(alignment: .top, spacing: AppSpacing.large) {
                        ForEach(contacts) { contact in
                            // Hand the conversation to the Chats tab through the
                            // existing routing hook instead of opening a second
                            // chat stack under Home: the user lands on the same
                            // conversation the Chats tab owns, and Back returns to
                            // the chat list rather than to Home.
                            Button {
                                appState.requestNavigation(to: .pair(contact.pairId))
                            } label: {
                                HomeContactItem(displayName: contact.displayName)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(contact.displayName)
                            .accessibilityHint("chat_open_hint".localized)
                            // Turn the strip into a fast action surface: record a debt
                            // straight against this person without visible chrome (the
                            // tap itself already opens the chat).
                            .contextMenu {
                                if let onNewDebt {
                                    Button {
                                        onNewDebt(contact)
                                    } label: {
                                        Label("new_debt_title".localized, systemImage: "plus")
                                    }
                                }
                            }
                        }
                    }
                }
                // Only bounce when the contacts actually overflow the width, so a
                // two-avatar strip stops rubber-banding against empty space.
                .appBoundedScroll()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HomeRecentActivitiesSection: View {
    let items: [HomeRecentActivityEntry]
    let isLoading: Bool
    let errorMessage: String?
    /// The typed failure `errorMessage` was resolved from. See
    /// `HomeFrequentContactsSection.errorPayload` — same contract §1 reason.
    var errorPayload: APIErrorPayload? = nil
    let onPayNow: (HomeQuickPayRequest) -> Void
    var onRetry: (() -> Void)? = nil
    var onCreateDebt: (() -> Void)? = nil
    /// §4's empty-state rewrite: the zero-coverage first run offers "write your
    /// first entry" — a path that works with no counterparty installed and no
    /// MyID — beside the invite-shaped one.
    var onWriteFirstLedgerEntry: (() -> Void)? = nil

    @Environment(\.mainTabRouter) private var mainTabRouter

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            // A .title2 heading and a link on one line stop fitting well before the
            // accessibility sizes: whichever loses the width fight truncates, and a
            // heading reading "Oxirgi fa…" beside "Barchasini…" names neither. The
            // link drops under the heading instead — the same ViewThatFits idiom the
            // bento tiles and the overview card use.
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    AppSectionHeader(title: "recent_activity".localized)
                    viewAllLink
                }

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    AppSectionHeader(title: "recent_activity".localized)
                    viewAllLink
                }
            }

            // Keep stale rows on screen during a refresh; only an empty list may
            // collapse to the loading indicator.
            if isLoading && items.isEmpty {
                HomeSectionLoadingRow(title: "loading_activity".localized)
            } else if let errorMessage, items.isEmpty {
                AppErrorBanner(message: errorMessage, onRetry: onRetry, serverError: errorPayload)
            } else if items.isEmpty {
                // An empty ledger is exactly where the app's core job must be
                // offered: copy promising content "as you use Qarz-Qurs" with no
                // way to use it is what made the first launch a dead end.
                VStack(spacing: 0) {
                    AppEmptyState(
                        systemImage: "clock",
                        title: "no_activity".localized,
                        subtitle: "ledger_empty_first_run_subtitle".localized,
                        actionTitle: onWriteFirstLedgerEntry == nil
                            ? nil
                            : "ledger_write_first_entry".localized,
                        action: onWriteFirstLedgerEntry
                    )

                    // The two-sided path stays offered, second: it needs a
                    // counterparty on the app, which the first-run user this
                    // state exists for usually does not have.
                    if let onCreateDebt {
                        Button(action: onCreateDebt) {
                            Text("home_record_first_debt".localized)
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(AppColors.primary)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.bottom, AppSpacing.small)
                    }
                }
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            } else {
                // Rows and error are NOT mutually exclusive. Pay and receive are two
                // independent requests: when one fails and the other succeeds the list
                // below is half a ledger, and rendering it bare asserted that the
                // missing half was empty. The banner therefore sits as a sibling ABOVE
                // the rows — folding it into the `else if` chain above would render it
                // twice in the empty-plus-error case.
                if let errorMessage {
                    AppErrorBanner(message: errorMessage, onRetry: onRetry, serverError: errorPayload)
                }

                LazyVStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        activityRow(for: item)

                        if index < items.count - 1 {
                            AppRowSeparator()
                        }
                    }
                }
                .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            }
        }
    }

    @ViewBuilder
    private var viewAllLink: some View {
        // "View all" must not stay lit while it leads to an empty screen.
        if !items.isEmpty {
            // Activity is a sibling tab: select it instead of pushing its
            // root, which used to leave Home highlighted behind a back button.
            Button {
                mainTabRouter?.select(.activity)
            } label: {
                Text("view_all".localized)
                    .font(.subheadline)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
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
                    scope: scope,
                    scopeTitle: HomeObligationDestinationSupport.scopeTitle(for: entry.item)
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

/// Recording a debt is the app's core job, so Home offers it directly instead of
/// hiding it four taps deep behind Chats → a pair → an "Add" menu. A debt has two
/// sides, so this sheet resolves the counterparty first — and hands anyone with no
/// contacts yet the same "start chat" step the Chats tab uses.
struct HomeNewDebtCounterpartyPicker: View {
    let contacts: [HomeContactSummary]
    let isLoading: Bool
    let errorMessage: String?
    /// The typed failure `errorMessage` was resolved from. See
    /// `HomeFrequentContactsSection.errorPayload` — same contract §1 reason.
    var errorPayload: APIErrorPayload? = nil
    var onRetry: (() -> Void)? = nil
    let onSelect: (HomeContactSummary) -> Void
    let onStartChat: () -> Void
    /// §4: the notebook path — "someone not on Qarz-Qurs yet". First-class,
    /// phone-only, and rendered FIRST for a read-only session, where it is the
    /// one row that works without MyID.
    var onCreateLedgerEntry: (() -> Void)? = nil
    var showsLedgerRowFirst: Bool = false

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                ChatBackground()

                ScrollView {
                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        Text("home_new_debt_pick_person".localized)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)

                        content
                    }
                    .appScreenGutter(top: true)
                    .padding(.bottom, AppSpacing.xxLarge)
                }
                .appBoundedScroll()
            }
            .navigationTitle("new_debt_title".localized)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("cancel".localized) { dismiss() }
                        .foregroundStyle(.secondary)
                }
            }
        }
        .appSheetChrome()
    }

    @ViewBuilder
    private var content: some View {
        if showsLedgerRowFirst {
            ledgerEntryRow
        }

        if isLoading && contacts.isEmpty {
            HomeSectionLoadingRow(title: "loading_direct_chats".localized)
        } else if let errorMessage, contacts.isEmpty {
            AppErrorBanner(message: errorMessage, onRetry: onRetry, serverError: errorPayload)
        } else if contacts.isEmpty {
            AppEmptyState(
                systemImage: "person.crop.circle.badge.plus",
                title: "no_direct_chats".localized,
                subtitle: "home_new_debt_no_contacts_desc".localized,
                actionTitle: "start_chat_button".localized,
                action: onStartChat
            )
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(Array(contacts.enumerated()), id: \.element.id) { index, contact in
                    Button {
                        // The counterparty choice is a selection: mark it with a light
                        // selection tick before the picker hands off to the form.
                        AppHaptics.selection()
                        onSelect(contact)
                    } label: {
                        counterpartyRow(name: contact.displayName)
                    }
                    .buttonStyle(HomeRowLinkButtonStyle())

                    if index < contacts.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(
                                glyphSize: AppIconSize.medium
                            )
                        )
                    }
                }
            }
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)

            Button(action: onStartChat) {
                Label(
                    "home_new_debt_other_person".localized,
                    systemImage: "person.crop.circle.badge.plus"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.primary)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }

        if !showsLedgerRowFirst {
            ledgerEntryRow
        }
    }

    /// The one-sided form's front door. Deliberately styled as a full row card
    /// — this is a first-class way to record a debt, not a fallback link.
    @ViewBuilder
    private var ledgerEntryRow: some View {
        if let onCreateLedgerEntry {
            Button {
                AppHaptics.selection()
                onCreateLedgerEntry()
            } label: {
                HStack(spacing: AppSpacing.medium) {
                    Image(systemName: "text.book.closed")
                        .font(.title3)
                        .foregroundStyle(AppColors.primary)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("ledger_picker_row_title".localized)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                        Text("ledger_picker_row_subtitle".localized)
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer()

                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColors.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(AppSpacing.medium)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
            .accessibilityElement(children: .combine)
        }
    }

    private func counterpartyRow(name: String) -> some View {
        HStack(spacing: AppSpacing.medium) {
            AppAvatar(name: name, size: AppIconSize.medium)

            Text(name)
                .font(.headline)
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(2)
                // The name is the whole content of this row, and at accessibility
                // sizes a single given name ("Jakhongir") is wider than the column
                // left beside the avatar — SwiftUI then splits it across two lines
                // mid-word. Tightening first, a scale floor second; both keep the
                // name one readable token instead of two halves.
                .allowsTightening(true)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: AppSpacing.small)
        }
        .padding(AppSpacing.medium)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
    }
}

/// Owns the pair-scoped debts view model for the Home create flow, so the form's
/// loading and failure state survive Home's re-renders instead of being rebuilt
/// under the sheet.
struct HomeNewDebtSheet: View {
    @StateObject private var viewModel: DebtsViewModel
    private let counterpartyName: String?

    init(pairId: Int, counterpartyName: String?) {
        _viewModel = StateObject(wrappedValue: DebtsViewModel(scope: .pair(pairId)))
        self.counterpartyName = counterpartyName
    }

    var body: some View {
        CreatePairDebtView(viewModel: viewModel, counterpartyName: counterpartyName)
    }
}

/// One loading grammar for both Home sections: a leading spinner with the
/// specific thing being loaded, never a bare centered spinner in whitespace.
private struct HomeSectionLoadingRow: View {
    let title: String

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            ProgressView()
            Text(title)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, AppSpacing.small)
        .accessibilityElement(children: .combine)
    }
}

private struct HomeBalanceNavigationCard: View {
    let icon: String
    let title: String
    let value: String
    /// Direction of this tile (Receive vs Pay), used only to tint the summary figure
    /// with the shared money hue as a redundant cue — the arrow glyph and the
    /// Receive/Pay title already state the direction on their own.
    let polarity: HomeBalancePolarity

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.control, height: AppIconSize.control)
                // Continuous curve so this tile matches the app's other near-black
                // glyph squircles (Activity/pending rows) side by side.
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.textSecondary)

                Text(value)
                    .font(.title3.bold())
                    .foregroundStyle(polarity.color)
                    .lineLimit(2)
                    .minimumScaleFactor(0.72)
                    .numericMoney(value)
            }
        }
        .padding(AppSpacing.xLarge)
        .frame(maxWidth: .infinity, minHeight: 152, alignment: .leading)
        .appSurface(cornerRadius: AppRadius.medium, shadow: .subtle)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

private struct HomeContactItem: View {
    let displayName: String

    /// Under an avatar the given name identifies the person; the full name only
    /// bought an ellipsis on every Uzbek fixture. The link keeps the full name
    /// as its accessibility label.
    private var captionName: String {
        displayName
            .split(separator: " ")
            .first
            .map(String.init) ?? displayName
    }

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            AppAvatar(name: displayName, size: AppIconSize.large)

            Text(captionName)
                .font(.subheadline)
                .foregroundStyle(AppColors.textSecondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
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

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The same threshold `AppAdaptiveMoneyRow` switches on, read here so the Pay
    /// button knows whether it is in a narrow trailing column or across the row.
    private var isStacked: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    var body: some View {
        let presentation = ActivityItemPresentationSupport.make(
            obligation: obligation,
            item: item
        )

        // A title column beside an amount AND a 44pt capsule cannot hold both at
        // accessibility sizes: the money column won the width fight and left the
        // title a few characters, broken mid-word. The shared row drops the money
        // and its action below the text there, full width, on the same Dynamic Type
        // step as the Activity ledger and the balance rows.
        AppAdaptiveMoneyRow {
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

                // Two lines each is a compact-row budget, and it holds while six rows
                // have to fit one screen. Stacked, the row has already committed to
                // being tall and this column owns the full width, so the caps come off
                // rather than ending the counterparty line in "Jasur Tursunov ow…".
                // `fixedSize` throughout: a line limit is a cap, not a grant of the
                // height those lines need.
                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text(presentation.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(isStacked ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)

                    Text(presentation.subtitle)
                        .font(.subheadline)
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(isStacked ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)

                    if let detail = presentation.detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(isStacked ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let progress = presentation.progress {
                        Text(progress)
                            .font(.footnote)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(isStacked ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        } trailing: { alignment in
            // Amount and Record-payment are typeset like ActivityRowCard so one
            // obligation reads as one object on both screens. Direction now carries a
            // redundant, colorblind-safe cue layered on the existing detail line and
            // arrow glyph: an explicit +/- sign and the shared teal/amber money hue —
            // never the sole signal.
            VStack(alignment: alignment, spacing: AppSpacing.small) {
                Text(signedAmountText)
                    .font(.headline)
                    .foregroundStyle(amountDirectionColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .numericMoney(signedAmountText)
                    .accessibilityLabel(
                        "\(balanceAccessibilityTitle), \(amountVoiceOverText)"
                    )

                // `/me/balances` sends no `created_at`, so this used to print the
                // fetch time — "Today" under a three-month-old debt — and, once the
                // projection stopped fabricating it, a bare "-" under every amount.
                // A row simply has no date to show, so it shows none.
                if let dateLabel = DateParser.shortDateLabel(from: obligation.createdAt) {
                    Text(dateLabel)
                        .font(.caption)
                        .foregroundStyle(AppColors.textSecondary)
                        // One digit width so the trailing amount+date column stays aligned,
                        // matching how the Activity ledger rows typeset the same pairing.
                        .monospacedDigit()
                }

                if let onPayNow {
                    Button(action: onPayNow) {
                        Text("button_record_payment".localized)
                            .font(.caption.bold())
                            .foregroundStyle(AppColors.onPrimary)
                            // In the narrow trailing column a long localized label
                            // ("To'lovni qayd etish") must stay on one line and scale
                            // down rather than char-stack under the amount. Stacked it
                            // owns the row's whole width, where no scale factor gets it
                            // onto one line, so it wraps and reads in full instead.
                            .lineLimit(isStacked ? nil : 1)
                            .minimumScaleFactor(0.8)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, AppSpacing.medium)
                            .frame(maxWidth: isStacked ? .infinity : nil, minHeight: 44)
                            .background(AppColors.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(AppSpacing.medium)
        // Long-press for the row's non-blocking verbs — settle in place, copy or
        // share the amount — matching the Activity ledger rows this mirrors.
        .appMoneyContextMenu(
            onPay: onPayNow,
            payTitle: onPayNow == nil ? nil : "button_record_payment".localized,
            copyAmount: formatAmountString(obligation.amount),
            shareText: "\(presentation.title) · \(formatAmountString(obligation.amount))"
        )
    }

    // One glyph per concept, from the shared ObligationSourceType.symbolName source,
    // so the same debt / expense / bundle / borrow / consolidation type renders the
    // same icon on Home, Activity and the money chat instead of drifting per switch.
    // A source type this build does not know (handoff §19.1) gets the honest
    // question mark, never another type's glyph.
    private var sourceIconName: String {
        // Plain, not `.circle.fill`: every sibling symbol is a bare glyph on the
        // filled tile (see the Activity row's twin).
        obligation.sourceType?.symbolName ?? "questionmark"
    }

    private var amountMinorUnits: Int {
        if let amount = MoneyCodec.minorUnits(fromMajorString: obligation.amount) {
            return amount
        }
        // nil past the domain ceiling — see HomeView.amountMinorUnits.
        return MoneyCodec.minorUnits(fromMajorDecimal: Decimal(Double(obligation.amount) ?? 0)) ?? 0
    }

    private var balanceAccessibilityTitle: String {
        if amountMinorUnits > 0 { return "home_balance_receivable".localized }
        if amountMinorUnits < 0 { return "home_balance_payable".localized }
        return "home_balance_settled".localized
    }

    private var isSettledAmount: Bool { amountMinorUnits == 0 }
    private var isIncomingAmount: Bool { amountMinorUnits > 0 }

    /// The amount with an explicit leading +/- from the shared money helper — a
    /// redundant cue on top of the arrow glyph and detail-line wording. A settled
    /// (zero) obligation stays unsigned rather than reading "-0".
    private var signedAmountText: String {
        guard !isSettledAmount else { return formatAmountString(obligation.amount) }
        return AppMoney.signedText(
            minor: amountMinorUnits,
            currency: obligation.currencyCode ?? "UZS",
            incoming: isIncomingAmount
        )
    }

    /// Teal (incoming) / amber (outgoing), the app's colorblind-safe money pair;
    /// settled falls back to primary ink. Never the only direction signal.
    private var amountDirectionColor: Color {
        isSettledAmount ? .primary : AppMoney.directionColor(incoming: isIncomingAmount)
    }

    /// Locale-grouped magnitude so VoiceOver reads the figure as one number.
    private var amountVoiceOverText: String {
        MoneyCodec.voiceOverAmountString(
            fromMinorUnits: abs(amountMinorUnits),
            code: obligation.currencyCode ?? "UZS"
        )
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
