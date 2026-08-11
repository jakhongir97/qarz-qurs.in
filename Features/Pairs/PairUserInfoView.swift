import SwiftUI

/// The counterparty card of a 1:1 thread.
///
/// It used to sweep the whole user directory through `GET /users` and pick the
/// partner out of the result. That endpoint now validates
/// `'search' => ['required', 'string', 'min:3', …]`
/// (wepay app/Http/Controllers/Api/User/UsersListController.php:28-32) — an
/// unfiltered call is a 422, by design, because the directory must not be
/// enumerable. There is nothing to look up anyway: `ShowPairAction.php:77-86`
/// already embeds both members as `users: [{id, full_name}]`, which is the
/// whole of what the server will tell one member about the other. Phone and
/// account status are not part of that payload and are not fetchable from a
/// pair, so the card states the relationship instead of pretending to be a
/// contact record.
struct PairUserInfoView: View {
    let pair: Pair?
    let currentUserId: Int?
    let displayCurrencyCode: String?

    /// The viewer's own blocks. Observed rather than read once so the card flips
    /// between Block and Unblock on the same frame the command lands, and so a
    /// block made from anywhere else in the app is reflected here.
    @ObservedObject private var moderation = ModerationStore.shared
    @State private var isSettlingUp = false
    @State private var isConfirmingBlock = false
    @State private var isSubmittingBlock = false
    @State private var moderationErrorMessage: String?
    /// What the server said the block did, from the 201 (`effects`). Kept so the
    /// card's own copy is answerable to the payload and not only to the
    /// pre-block defaults — see `footnoteText`.
    @State private var lastBlockEffects: UserBlockEffects?

    /// Who this screen is about, as a user id.
    ///
    /// The screen has never held one — it renders `pair.other.full_name` and a
    /// pile of money and nothing else — but every safety control is addressed to
    /// a user id, so it is resolved here and the whole card is hidden when it
    /// cannot be. A dead Block button is the same failure the phone/status rows
    /// were removed for at :184-188.
    private var otherUserId: Int? {
        BlockedPairSupport.counterpartyUserId(in: pair, currentUserId: currentUserId)
    }

    /// Whether *the viewer* has blocked this person — deliberately not
    /// `pair.is_blocked`.
    ///
    /// The server's flag is symmetric (`UserBlockRegistry.php:35-55` returns ids
    /// blocked in either direction), so it is also true when the other party did
    /// the blocking. Offering "Unblock" then would be a lie: `DELETE /me/blocks/{user}`
    /// only removes the viewer's own row and would answer
    /// `404 moderation.block_not_found`, leaving the thread just as suppressed.
    /// The verb therefore reads from the viewer's own set, and only that.
    private var isBlockedByViewer: Bool {
        guard let otherUserId else { return false }
        return moderation.isBlocked(otherUserId)
    }

    private var otherUserName: String {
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

        // The screen title falls back to a plain word for a person, never the
        // internal "Direct User" entity label.
        return "user_default_name".localized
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
        // Whenever the pair has obligations in exactly one currency the honest
        // net is that currency's own bucket, not the converted sum: rounding in
        // `CurrencyConverter::convertMinor` can leave a couple of som behind on
        // a pair that is exactly settled in USD, which would read as an unpaid
        // balance the user cannot clear.
        if involvedCurrencyCodes.count == 1 {
            return netByCurrency[involvedCurrencyCodes[0]] ?? 0
        }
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
        if isMultiCurrency { return "label_balance".localized }
        // The amount is rendered separately as the card's value, so this title
        // uses the placeholder-free key. Tearing "%@" out of the sentence
        // leaves a hole mid-phrase in Uzbek ("Sizga  qarz").
        if displayNetMinor > 0 { return "title_you_are_owed".localized }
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

    /// The currency `current_user_owes_sum` / `current_user_takes_sum` are
    /// denominated in. `ShowPairAction.php:41-55,72` runs every obligation
    /// through `CurrencyConverter::convertMinor(…, config('currency.default_code'))`
    /// before summing, and emits that code beside them as
    /// `balances_currency_code` — so the sums are never in the obligation's own
    /// currency unless the two happen to coincide.
    private var convertedSumCurrencyCode: String {
        pair?.balancesCurrencyCode ?? displayCurrencyCode ?? "UZS"
    }

    /// Two different sources of money live on this screen and they must never
    /// be labelled with each other's code: the `*_by_currency` buckets are raw
    /// obligation minor units in their own currency, while the `*_sum` fields
    /// are those buckets already FX-converted into `balances_currency_code`.
    /// This used to label the converted sums with `involvedCurrencyCodes[0]`,
    /// which printed a UZS-converted figure behind a "$" on every USD pair —
    /// the rows disagreed with the hero above them by the exchange rate.
    private func formattedCurrency(_ amount: Int) -> String {
        MoneyCodec.currencyString(
            fromMinorUnits: amount,
            code: involvedCurrencyCodes.count == 1
                ? involvedCurrencyCodes[0]
                : convertedSumCurrencyCode
        )
    }

    var body: some View {
        ZStack {
            ChatBackground()

            ScrollView {
                VStack(spacing: AppSpacing.large) {
                    VStack(spacing: AppSpacing.small) {
                        AppAvatar(name: otherUserName, size: 84)

                        Text(otherUserName)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(AppSpacing.xLarge)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: AppRadius.medium)

                    MoneyChatContextCard(
                        icon: netIcon,
                        title: netTitle,
                        subtitle: "direct_profile_balance_subtitle".localized,
                        value: balanceValueText,
                        tone: netTone
                    )

                    // The phone/status card that used to sit here was fed by the
                    // directory sweep and is gone with it: a pair payload names
                    // the partner and nothing else, so those rows could only
                    // ever have shown "No phone" / "Unknown" — two dead rows
                    // that read as a broken screen.

                    // Ordinary balances stay monochrome — red is reserved for
                    // genuine failures; direction is carried by the labels and
                    // suffixes, matching the Home rows.
                    VStack(spacing: AppSpacing.small) {
                        if isMultiCurrency {
                            ForEach(Array(involvedCurrencyCodes.enumerated()), id: \.element) { index, code in
                                if index > 0 {
                                    Divider()
                                }
                                currencyMetricsSection(code)
                            }
                        } else if let code = involvedCurrencyCodes.first {
                            // A single-currency pair reads from the very same
                            // per-currency buckets the hero above uses. These
                            // rows used to render `current_user_*_sum` — the
                            // FX-converted totals — under this code's symbol,
                            // so a $100 loan showed a hero of "$100.00" over a
                            // row of "$1,260,000.00": the UZS conversion wearing
                            // a dollar sign. The header is dropped because the
                            // code is not in question when there is only one.
                            currencyMetricsSection(code, showsCode: false)
                        } else {
                            // No obligation buckets at all (an older payload, or
                            // a pair whose every bucket is zero): the converted
                            // sums are the only figures available, so they are
                            // labelled with the currency they are actually
                            // denominated in.
                            PairInfoMetricRow(
                                title: "label_you_owe".localized,
                                value: MoneyCodec.currencyString(
                                    fromMinorUnits: owesMinor,
                                    code: convertedSumCurrencyCode
                                ),
                                color: AppColors.textPrimary,
                                suffix: owesMinor == 0 ? nil : "suffix_pay".localized
                            )
                            PairInfoMetricRow(
                                title: "label_you_get".localized,
                                value: MoneyCodec.currencyString(
                                    fromMinorUnits: getsMinor,
                                    code: convertedSumCurrencyCode
                                ),
                                color: AppColors.textPrimary,
                                suffix: getsMinor == 0 ? nil : "suffix_receive".localized
                            )
                            PairInfoMetricRow(
                                title: "label_balance".localized,
                                value: MoneyCodec.currencyString(
                                    fromMinorUnits: abs(netMinor),
                                    code: convertedSumCurrencyCode
                                ),
                                color: AppColors.textPrimary,
                                suffix: netMinor == 0
                                    ? nil
                                    : (netMinor > 0 ? "suffix_receive".localized : "suffix_pay".localized)
                            )
                        }
                    }
                    .padding(AppSpacing.large)
                    .frame(maxWidth: .infinity)
                    .chatCardStyle(cornerRadius: AppRadius.medium)

                    // Settling up with a PERSON — the one §5.7 screen this app
                    // could not express (§0.0.10).
                    //
                    // `counterparty_user_id` is the only filter that spans
                    // scopes: owing the same person in a pair and in a group
                    // used to cost two flows, because the only way to say "pay"
                    // was to name a scope in the URL. It belongs here rather
                    // than on the thread's own Pay button, which is honestly
                    // scoped to this pair and must stay that way — this screen
                    // is the one that is *about the person*.
                    //
                    // The call returns one cash request per scope, each
                    // confirmed separately; there is no single cross-scope
                    // receipt, so nothing here promises one.
                    //
                    // Deliberately NOT gated on `owesMinor`: that figure is
                    // `current_user_owes_sum` off `GET /pairs/{id}` — this pair
                    // alone — and the case §0.0.10 exists for is owing the same
                    // person somewhere else. A settled 1:1 with an open group
                    // debt reads as `owesMinor == 0`, which is exactly when
                    // hiding the control costs the most: a scoped call for a
                    // group the payer has left 403s, and this unscoped one is
                    // the documented way through.
                    //
                    // Nor gated on a block. A block hides words, never money
                    // (§13.8, rule 14) — settlement must stay reachable.
                    if let otherUserId {
                        settleUpCard(otherUserId: otherUserId)
                    }

                    // App Store Review guideline 1.2 requires a way to flag
                    // content and a way to block its author, both reachable from
                    // the person the content is about. This screen is the only
                    // place in the app that is *about a counterparty*, so it is
                    // where both live. It is last on purpose: the card is
                    // destructive, and a debt screen must open on the money.
                    if let otherUserId {
                        safetyCard(otherUserId: otherUserId)
                    }
                }
                .appScreenGutter(top: true)
                .padding(.bottom, AppSpacing.xLarge)
            }
            .appBoundedScroll()
        }
        // The screen is about a person, so it carries the person's name; the
        // internal "Direct Profile" entity label never reaches the user.
        .navigationTitle(otherUserName)
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Settling up with this person (§5.7)

    @ViewBuilder
    private func settleUpCard(otherUserId: Int) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Button {
                isSettlingUp = true
            } label: {
                Text(String(format: "settle_up_with_person".localized, otherUserName))
                    .font(.headline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
            .buttonStyle(.appPrimary())
            .accessibilityIdentifier("settle_up_with_person")

            // The scope-spanning part is the whole point and is not visible from
            // the button's own words, so it is stated rather than implied.
            Text("settle_up_with_person_note".localized)
                .font(.footnote)
                .foregroundStyle(AppColors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity)
        .chatCardStyle(cornerRadius: AppRadius.medium)
        .sheet(isPresented: $isSettlingUp) {
            PayFlowView(
                selection: .counterparty(userId: otherUserId),
                // The picker lists every debt owed to this person, in every
                // scope — matching what the unscoped selection actually pays.
                allowTargetSelection: true,
                defaultMode: .all,
                defaultPayCurrencyCode: displayCurrencyCode
            )
        }
    }

    // MARK: - Safety controls (App Store Review 1.2)

    /// Red for Block, no role for Unblock. Restoring somebody destroys nothing,
    /// and a red Unblock would read as a second way to hurt them.
    private var blockButtonRole: ButtonRole? {
        if isBlockedByViewer { return nil }
        return .destructive
    }

    /// The sentence under the two controls.
    ///
    /// It is the money promise in both states, and it is re-derived from the
    /// server's own `effects` rather than frozen: handoff §13.8 makes `effects`
    /// the authority on what a block does, so if a future server ever answers
    /// `changes_balances: true` this card must stop printing a promise it can no
    /// longer keep and print what the server actually said instead.
    private var footnoteText: String {
        guard BlockedUserEffectsCopy.keepsBalances(lastBlockEffects) else {
            return BlockedUserEffectsCopy.message(for: lastBlockEffects)
        }
        return isBlockedByViewer
            ? "block_active_footnote".localized
            : "block_effect_keeps_balances".localized
    }

    /// Report and Block, in that order.
    ///
    /// Report leads and is not red: it destroys nothing of the reader's, and a
    /// red Report stacked on a red Block reads as two deletions. Block is last,
    /// red, and behind a confirmation — the same grammar `ProfileDeleteAccountRow`
    /// uses for the other irreversible-feeling verb in the app.
    private func safetyCard(otherUserId: Int) -> some View {
        VStack(alignment: .leading, spacing: AppSpacing.small) {
            Text("pair_safety_section_title".localized)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let moderationErrorMessage, !moderationErrorMessage.isEmpty {
                AppErrorBanner(message: moderationErrorMessage)
            }

            // The shared control, not a local button: it carries its own sheet
            // and its own "already reported" state, so the profile report and
            // the bubble report cannot drift apart. `context: .profile` because
            // the reader is standing on a person, not in a thread.
            ReportContentButton(
                target: ReportContentTarget(
                    reportableType: .user,
                    reportableId: otherUserId,
                    context: .profile,
                    subject: otherUserName
                ),
                title: "report_user_action".localized
            )

            // No rule between the two: `ReportContentButton` already draws its
            // own bordered box, and a divider under a boxed control reads as a
            // second edge. The weight difference carries the hierarchy — Report
            // is the encouraged action and wears an affordance, Block is bare
            // red text.
            //
            // `.buttonStyle(.plain)` opts out of SwiftUI's role tinting, so the
            // ink is set explicitly here exactly as `DebtDetailSections.swift:50-64`
            // documents; `.plain` is here for the full-width layout, not the
            // colour. Unblock is not destructive and stays in primary ink.
            Button(role: blockButtonRole) {
                if isBlockedByViewer {
                    performUnblock(otherUserId)
                } else {
                    isConfirmingBlock = true
                }
            } label: {
                HStack(spacing: AppSpacing.small) {
                    Label(
                        isBlockedByViewer
                            ? "unblock_user_action".localized
                            : "block_user_action".localized,
                        systemImage: isBlockedByViewer ? "hand.raised.slash" : "hand.raised"
                    )
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(isBlockedByViewer ? AppColors.textPrimary : AppColors.error)

                    if isSubmittingBlock {
                        ProgressView()
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: AppIconSize.control)
            }
            .buttonStyle(.plain)
            .disabled(isSubmittingBlock)
            .accessibilityIdentifier("pair_block_user")

            // The money promise, on screen BEFORE the tap rather than only
            // inside the dialog. This is a debt ledger: a user who suspects that
            // blocking a counterparty might quietly cancel what they are owed
            // will simply never use the control, which is the same outcome as
            // not shipping it. `changes_balances: false` is the server's own
            // word (StoreUserBlockController.php:42).
            Text(footnoteText)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity)
        .chatCardStyle(cornerRadius: AppRadius.medium)
        .confirmationDialog(
            String(format: "block_user_confirm_title".localized, otherUserName),
            isPresented: $isConfirmingBlock,
            titleVisibility: .visible
        ) {
            Button("block_user_action".localized, role: .destructive) {
                performBlock(otherUserId)
            }
            Button("cancel".localized, role: .cancel) { }
        } message: {
            // Handoff §13.8: "Render the confirmation dialog from `effects`."
            // There is no `effects` payload yet at this point — it arrives with
            // the 201 — so this states the same four facts from the server's
            // documented defaults. See `BlockedUserEffectsCopy`.
            Text(BlockedUserEffectsCopy.message(for: nil))
        }
    }

    /// `@MainActor` so the `Task` below inherits the main actor: the in-flight
    /// flag and the error sentence are `@State`, and resuming a nonisolated task
    /// after the `await` would write both off the main thread.
    @MainActor
    private func performBlock(_ userId: Int) {
        guard !isSubmittingBlock else { return }
        isSubmittingBlock = true
        moderationErrorMessage = nil

        Task {
            let outcome = await moderation.block(userId: userId)
            isSubmittingBlock = false

            switch outcome {
            case .blocked(let block):
                lastBlockEffects = block.effects
                // A reversing/withdrawing action, so the warning notification
                // rather than the success one — the same split `PairChatView`
                // uses for its cash-loan commands.
                AppHaptics.warning()
            case .unblocked:
                break
            case .failed(let message):
                AppHaptics.error()
                moderationErrorMessage = message
            }
        }
    }

    @MainActor
    private func performUnblock(_ userId: Int) {
        guard !isSubmittingBlock else { return }
        isSubmittingBlock = true
        moderationErrorMessage = nil

        Task {
            let outcome = await moderation.unblock(userId: userId)
            isSubmittingBlock = false

            switch outcome {
            case .unblocked:
                // The stale `effects` go with the block they described; leaving
                // them would let a re-block inherit the previous answer.
                lastBlockEffects = nil
                AppHaptics.success()
            case .blocked:
                break
            case .failed(let message):
                AppHaptics.error()
                moderationErrorMessage = message
            }
        }
    }

    private func currencyMetricsSection(_ code: String, showsCode: Bool = true) -> some View {
        let owes = max(pair?.currentUserOwesByCurrency?[code] ?? 0, 0)
        let gets = max(pair?.currentUserTakesByCurrency?[code] ?? 0, 0)
        let net = gets - owes

        return VStack(alignment: .leading, spacing: AppSpacing.small) {
            if showsCode {
                Text(code)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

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
                title: "label_balance".localized,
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
        // Three things on one line — label, figure, "to pay" — is one too many at
        // an accessibility size: the figure and its suffix are served first and
        // the 0.85 floor under the label runs out long before the label does, so
        // it truncated mid-word. Above that step the money moves under its label.
        AppAdaptiveMoneyRow(verticalAlignment: .firstTextBaseline, spacing: AppSpacing.small) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                // A long localized label ("Balans" / "Sizga tegishli") yields
                // to the money it introduces instead of pushing it off the row.
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        } trailing: { _ in
            HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                // Stacked money rows only align when the digits are tabular, and
                // roll when a refresh changes the balance. The amount keeps one
                // shrink-to-fit line so a big number never wraps or truncates.
                Text(value)
                    .font(.subheadline.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    .numericMoney(value)

                if let suffix {
                    Text(suffix)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
        }
    }
}
