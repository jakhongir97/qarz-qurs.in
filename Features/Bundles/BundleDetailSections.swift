import SwiftUI

struct BundleDetailContent: View {
    let groupId: Int
    let bundle: ExpenseBundle
    let snapshot: BundleDetailSnapshot
    let obligations: [ObligationSnapshot]
    let isLoading: Bool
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

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)
        // One diagnosis per failure: a transient load error gets the resolved
        // message plus Retry; only a genuinely missing bundle (no error to
        // recover from) says "not found" and leaves Close as the sole exit.
        let transientMessage = errorMessage.flatMap { $0.isEmpty ? nil : $0 }

        VStack(spacing: AppSpacing.large) {
            ZStack {
                Circle()
                    .fill(palette.surfaceAlt)
                    .frame(width: 58, height: 58)

                Image(systemName: transientMessage != nil ? "arrow.clockwise" : "questionmark.folder")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.primary)
                    .bundleSymbolReplaceTransition()
            }

            Text(transientMessage ?? "bundle_not_found".localized)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if transientMessage != nil, let onRetry {
                Button {
                    onRetry()
                } label: {
                    Text("retry".localized)
                        .font(.headline.weight(.semibold))
                }
                .buttonStyle(.appPrimary())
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
        .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isDimmed)
        .onAppear { isDimmed = true }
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
                    // The status glyph tracks state (pencil → clock → checkmark);
                    // cross-fade it rather than hard-cutting on a reload.
                    .bundleSymbolReplaceTransition()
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
                Text(snapshot.title)
                    .font(.largeTitle.weight(.bold))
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

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AppSectionHeader(title: "section_expenses".localized)
                .padding(.horizontal, 4)

            VStack(spacing: 0) {
                ForEach(Array(expenses.enumerated()), id: \.element.id) { index, expense in
                    NavigationLink(destination: ExpenseDetailView(scope: .group(groupId), expense: expense)) {
                        ExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)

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
            AppSectionHeader(title: "section_obligations".localized)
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
            Image(systemName: "arrow.up.right")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary)
                .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))

            Text(directionText)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)

            Spacer()

            VStack(alignment: .trailing, spacing: AppSpacing.xSmall) {
                Text(amountText)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.primary)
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
}
