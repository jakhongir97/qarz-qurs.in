import SwiftUI

struct BundleDetailContent: View {
    let groupId: Int
    let bundle: ExpenseBundle
    let snapshot: BundleDetailSnapshot
    let obligations: [ObligationSnapshot]
    let isLoading: Bool
    /// Why the obligations could not be loaded — nil when they loaded (even to
    /// an empty set). It is deliberately NOT the screen-wide `errorMessage`:
    /// the bundle itself is on screen, so this failure gets an inline banner
    /// where its section would have been rather than replacing the whole view.
    let obligationsErrorMessage: String?
    let onRetryObligations: () -> Void
    var memberNames: [Int: String] = [:]
    var currentUserId: Int? = nil
    let onNextStep: (BundleDetailAction) -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xxLarge) {
            BundleDetailHeaderCard(snapshot: snapshot)

            // Drafted → Finalized → Settled is the one thing a first-time user
            // has to understand about a bundle; the snapshot has always
            // computed the stages, and nothing ever rendered them.
            MoneyFlowTimeline(steps: snapshot.statusSteps)

            if let expenses = bundle.expenses, !expenses.isEmpty {
                BundleDetailExpensesSection(groupId: groupId, expenses: expenses)
            }

            if !obligations.isEmpty {
                BundleDetailObligationsSection(
                    obligations: obligations,
                    memberNames: memberNames,
                    currentUserId: currentUserId
                )
            }

            // A silent obligations failure used to leave a finalized bundle
            // looking complete: no rows, no Pay step, no "Your share", and a
            // footnote saying the work was done. The banner names the failure and
            // offers the retry; the snapshot separately withholds that footnote.
            if let obligationsErrorMessage {
                AppErrorBanner(
                    message: obligationsErrorMessage,
                    onRetry: onRetryObligations
                )
            }

            if let nextStep = snapshot.nextStep {
                MoneyNextStepCard(
                    title: "next_step".localized,
                    subtitle: nextStep.subtitle,
                    buttonTitle: nextStep.buttonTitle,
                    isLoading: isLoading,
                    action: { onNextStep(nextStep.action) }
                )
            } else if let statusFootnote = snapshot.statusFootnote {
                Text(statusFootnote)
                    .font(.caption)
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }

            Spacer(minLength: 16)
        }
        .appScreenGutter(top: true)
        .padding(.bottom, 40)
    }
}

struct BundleDetailUnavailableState: View {
    let errorMessage: String?
    var onRetry: (() -> Void)? = nil

    var body: some View {
        // One diagnosis per failure: a transient load error gets the resolved
        // message plus Retry through the shared error banner; only a genuinely
        // missing bundle (no error to recover from) shows the empty state, its
        // tinted-circle look matching every other absence in the app.
        let transientMessage = errorMessage.flatMap { $0.isEmpty ? nil : $0 }

        Group {
            if let transientMessage {
                AppErrorBanner(message: transientMessage, onRetry: onRetry)
            } else {
                AppEmptyState(
                    systemImage: "questionmark.folder",
                    title: "bundle_not_found".localized
                )
            }
        }
        .appScreenGutter()
        .frame(maxWidth: 420)
    }
}

/// Loading placeholder shaped like the content it precedes (near-black hero
/// block plus row capsules) so the screen never reads as an empty void with a
/// lone spinner, and content arrival causes no full-page layout shift.
struct BundleDetailLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var isDimmed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xxLarge) {
            RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous)
                .fill(AppColors.primary.opacity(0.88))
                .frame(height: 224)

            VStack(spacing: AppSpacing.medium) {
                ForEach(0..<3, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: AppRadius.large, style: .continuous)
                        .fill(palette.surfaceAlt)
                        .frame(height: 64)
                }
            }
        }
        .appScreenGutter(top: true)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .opacity(isDimmed ? 0.6 : 1)
        // WCAG 2.3.3: a forever-looping shimmer becomes a still, redacted
        // skeleton under Reduce Motion. The latch has to be gated too —
        // animating nothing would still snap the screen to 0.6 in one frame.
        // Matches DebtDetailSections.swift:113-120 and five other siblings.
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}

private struct BundleDetailHeaderCard: View {
    let snapshot: BundleDetailSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            HStack(spacing: AppSpacing.medium) {
                Label(snapshot.statusText, systemImage: snapshot.statusIconName)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppColors.primary)
                    // A long localized status ("Tasdiqlash kutilmoqda") must ride
                    // on one line and shrink rather than character-stack inside its
                    // capsule when the row is squeezed on a small phone.
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    // The status glyph tracks state (pencil → clock → checkmark);
                    // cross-fade it rather than hard-cutting on a reload, and let
                    // the mark bounce once so a settlement punctuates itself.
                    .bundleSymbolReplaceTransition()
                    .bundleStatusBounce(snapshot.statusText)
                    .padding(.horizontal, AppSpacing.medium)
                    .padding(.vertical, AppSpacing.small)
                    .background(AppColors.onPrimary, in: Capsule())

                Spacer(minLength: AppSpacing.small)

                // The bundle mark is decoration, not a control. Wearing the
                // status pill's chip made it look tappable with nothing to tap.
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.headline)
                    .foregroundStyle(AppColors.onPrimary.opacity(0.45))
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: AppSpacing.small) {
                // Demoted below the planned total so the rounded money figure is
                // the single unambiguous hero number, not one of two large titles.
                Text(snapshot.title)
                    .font(.title2.weight(.bold))
                    .foregroundStyle(AppColors.onPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let note = snapshot.note {
                    Text(note)
                        .font(.body)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let plannedAmountText = snapshot.plannedAmountText {
                // The biggest number on the screen has to say what it is: it is
                // the bundle total, not the amount the pay sheet will ask for.
                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text("label_planned".localized)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppColors.onPrimary.opacity(0.68))

                    Text(plannedAmountText)
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.68)
                        // The hero total rolls its digits when a reload changes it.
                        .numericMoney(plannedAmountText)

                    // Anticipate the pay sheet's prefill instead of letting it
                    // contradict the hero figure after the tap.
                    if let yourShareText = snapshot.yourShareText {
                        Text(String(format: "bundle_your_share_format".localized, yourShareText))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                            .fixedSize(horizontal: false, vertical: true)
                            .numericMoney(yourShareText)
                    }
                }
            }

            // Refusing to add unlike currencies still owes the reader the money.
            // `summary.totals_by_currency` is the one place GET bundle states a mixed
            // bundle's figures, so print them one line per code instead of leaving
            // the hero with an explanation and no number.
            if !snapshot.mixedCurrencyTotals.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    ForEach(snapshot.mixedCurrencyTotals) { total in
                        Text(
                            MoneyCodec.currencyString(
                                fromMinorUnits: total.totalPlannedAmount,
                                code: total.currencyCode
                            )
                        )
                        .font(.title3.weight(.bold))
                        .foregroundStyle(AppColors.onPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }
                }
            }

            // A cross-currency bundle has no single total, and refusing in silence
            // left the hero's money slot blank — which reads as a broken screen
            // rather than as a deliberate refusal to add unlike currencies.
            if let note = snapshot.plannedAmountUnavailableNote {
                Text(note)
                    .font(.subheadline)
                    .foregroundStyle(AppColors.onPrimary.opacity(0.72))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()
                .overlay(AppColors.onPrimary.opacity(0.24))

            // Top-aligned so a two-line date value cannot push the "Created"
            // label a line above its neighbours and break the stat row.
            HStack(alignment: .top, spacing: AppSpacing.large) {
                BundleDetailStatRow(title: "label_created".localized, value: snapshot.createdAtText)
                BundleDetailStatRow(title: "label_expenses".localized, value: "\(snapshot.expenseCount)")
                if let paidAmountText = snapshot.paidAmountText {
                    BundleDetailStatRow(title: "label_paid".localized, value: paidAmountText)
                }
            }
        }
        .padding(AppSpacing.xLarge)
        .appSurface(
            cornerRadius: AppRadius.xLarge,
            shadow: .raised,
            fill: AppColors.primary,
            border: AppColors.primary
        )
    }
}

private struct BundleDetailExpensesSection: View {
    let groupId: Int
    let expenses: [Expense]
    @Namespace private var zoomNamespace

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppSectionHeader(title: "section_expenses".localized, count: expenses.count)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(expenses.enumerated()), id: \.element.id) { index, expense in
                    NavigationLink(
                        destination: ExpenseDetailView(scope: .group(groupId), expense: expense)
                            .appZoomDestination(id: expense.id, in: zoomNamespace)
                    ) {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                    // Long-press lifts the row and offers Copy amount, matching the
                    // money-row grammar used across the app.
                    .appMoneyContextMenu(
                        copyAmount: ExpenseAmountPresentationSupport.primaryAmountText(for: expense)
                    )
                    // The tapped card morphs into its detail on iOS 18+.
                    .appZoomSource(id: expense.id, in: zoomNamespace)

                    if index < expenses.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(glyphSize: 42, gap: 12)
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.small)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct BundleDetailObligationsSection: View {
    let obligations: [ObligationSnapshot]
    var memberNames: [Int: String] = [:]
    var currentUserId: Int? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppSectionHeader(title: "section_obligations".localized, count: obligations.count)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(obligations.enumerated()), id: \.element.id) { index, obligation in
                    BundleDetailObligationRow(
                        obligation: obligation,
                        memberNames: memberNames,
                        currentUserId: currentUserId
                    )

                    if index < obligations.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(
                                glyphSize: AppIconSize.medium,
                                gap: AppSpacing.small
                            )
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.small)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct BundleDetailObligationRow: View {
    let obligation: ObligationSnapshot
    var memberNames: [Int: String] = [:]
    var currentUserId: Int? = nil

    // "Aziza owes You" beats an anonymous "Obligation" in a debt product;
    // fall back to the generic label only when names are unavailable.
    private var directionText: String {
        let debtorId = obligation.debtorId ?? obligation.fromUserId
        let creditorId = obligation.creditorId ?? obligation.toUserId
        guard let debtorName = displayName(for: debtorId),
              let creditorName = displayName(for: creditorId) else {
            return "label_obligation".localized
        }
        return String(format: "obligation_direction".localized, debtorName, creditorName)
    }

    private func displayName(for userId: Int?) -> String? {
        guard let userId else { return nil }
        if userId == currentUserId { return "obligation_you".localized }
        return memberNames[userId]
    }

    private var amountText: String {
        MoneyCodec.currencyString(
            fromMinorUnits: obligation.remainingAmount ?? obligation.amount,
            code: obligation.currencyCode ?? "UZS"
        )
    }

    var body: some View {
        HStack {
            // The leading glyph is the row's state, not its decoration: an open
            // obligation still points money outwards, a settled one is done. The
            // checkmark is the same mark the header pill reserves for a settled
            // bundle, so row and header agree on what it means. The filled
            // primary chip stays in both states so the leading rhythm holds.
            Image(systemName: obligation.status == .open ? "arrow.up.right" : "checkmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary)
                .bundleSymbolReplaceTransition()
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))

            Text(directionText)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Spacer(minLength: AppSpacing.small)

            VStack(alignment: .trailing, spacing: AppSpacing.xSmall) {
                Text(amountText)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
                    // A large sum keeps to one line and shrinks instead of
                    // wrapping vertically when the direction text is long.
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
                    // The amount is the row's payload: let the direction text
                    // truncate first rather than crushing the figure.
                    .layoutPriority(1)
                    .numericMoney(amountText)

                // Unsettled obligations carry their own waiting grammar so a
                // pending settlement is distinguishable from a finished one;
                // tint stays secondary — color is reserved for real errors.
                if obligation.status == .open {
                    AppStatusPill(
                        "bundle_obligation_pending".localized,
                        systemImage: "clock",
                        tint: .secondary
                    )
                }
            }
        }
        .padding(AppSpacing.medium)
        // Long-press offers Copy amount, matching the money-row grammar the rest
        // of the app uses. Pay stays on the pinned next-step card, where the
        // status/eligibility gating already lives.
        .appMoneyContextMenu(copyAmount: amountText)
    }
}

private struct BundleDetailStatRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.68))

            Text(value)
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                // Shared across three stats (created / expenses / paid): one edit
                // rolls the paid figure and expense count when a reload changes them.
                .numericMoney(value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private extension View {
    /// Cross-fades an SF Symbol whose name tracks a state change, on iOS 17+.
    /// Takes effect only inside an animated update, so a plain reload with no
    /// animation transaction (and Reduce Motion) simply swaps without motion.
    @ViewBuilder
    func bundleSymbolReplaceTransition() -> some View {
        if #available(iOS 17, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }

    /// Bounces an SF Symbol once when the tracked value changes, on iOS 17+.
    /// Reduce Motion is honoured by the system symbol-effect engine.
    @ViewBuilder
    func bundleStatusBounce<V: Equatable>(_ value: V) -> some View {
        if #available(iOS 17, *) {
            self.appSymbolBounce(value)
        } else {
            self
        }
    }
}
