import SwiftUI

struct DebtDetailContent: View {
    let snapshot: DebtDetailSnapshot
    let isLoading: Bool
    let onNextStep: (DebtDetailAction) -> Void
    let onDeleteDraft: () -> Void
    /// Writes off what is left of one obligation (§0.0.6), by its id.
    let onForgive: (Int) -> Void

    var body: some View {
        VStack(spacing: AppSpacing.xxLarge) {
            DebtDetailSummaryCard(snapshot: snapshot)

            // How overdue this is sits directly under the headline figure: the
            // due date alone in the facts card leaves the reader doing the
            // arithmetic the server already did.
            if let overdue = snapshot.overdue {
                ObligationOverdueBanner(presentation: overdue)
            }

            DebtDetailFactsSection(snapshot: snapshot)

            if !snapshot.participants.isEmpty {
                DebtDetailParticipantsSection(participants: snapshot.participants)
            }

            if !snapshot.obligations.isEmpty {
                DebtDetailObligationsSection(
                    obligations: snapshot.obligations,
                    isLoading: isLoading,
                    onForgive: onForgive
                )
            }

            if let document = snapshot.acceptanceDocument {
                DebtAcceptanceDocumentCard(
                    document: document,
                    isLoading: isLoading,
                    onAccept: { onNextStep(.accept) },
                    onReject: { onNextStep(.reject) }
                )
            } else if let nextStep = snapshot.nextStep {
                // The button itself is pinned above the fold; only the sentence
                // explaining it belongs in the scroll.
                Text(nextStep.subtitle)
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            // Not "Cancel debt": there is still no cancel of an ACTIVE debt. What
            // this removes is a record nobody has agreed to yet — a draft, a
            // finalized record still awaiting a decision, or one the counterparty
            // rejected (§0.0.3). The label names which of those it is, because
            // discarding a draft nobody has seen and withdrawing a record the
            // counterparty is looking at are not the same act.
            if snapshot.canDelete {
                Button(role: .destructive, action: onDeleteDraft) {
                    Text((snapshot.isDraft ? "debt_delete_draft" : "debt_delete_record").localized)
                        .font(.headline.weight(.semibold))
                        // `.buttonStyle(.plain)` opts out of SwiftUI's role
                        // tinting, so `role: .destructive` alone leaves this
                        // reading as an ordinary text button. The ink is set
                        // explicitly — the layout below is what `.plain` is here
                        // for, not the colour.
                        .foregroundStyle(AppColors.error)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: AppIconSize.control)
                }
                .buttonStyle(.plain)
                .disabled(isLoading)
            }

            if let informationalMessage = snapshot.informationalMessage {
                Label(informationalMessage, systemImage: snapshot.informationalSymbol)
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 16)
        }
        .appScreenGutter(top: true)
        .padding(.bottom, AppSpacing.xxLarge)
    }
}

/// Loading placeholder shaped like the content it precedes (near-black hero
/// block plus row capsules), sharing the skeleton vocabulary of
/// `ExpenseDetailLoadingSkeleton`, `BundleDetailLoadingSkeleton` and
/// `GroupDetailLoadingSkeleton`. Debt detail kept the lone spinner those were
/// written to replace: it announced only the system "In progress", never said
/// what was loading, and jumped the whole page when content arrived. The hero
/// block is taller than the bundle twin's because this hero also carries the
/// progress bar and its two stats.
struct DebtDetailLoadingSkeleton: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDimmed = false

    var body: some View {
        let palette = ChatPalette(colorScheme: colorScheme)

        VStack(spacing: AppSpacing.xxLarge) {
            RoundedRectangle(cornerRadius: AppRadius.xLarge, style: .continuous)
                .fill(AppColors.primary.opacity(0.88))
                .frame(height: 260)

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
        .animation(
            reduceMotion ? nil : .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: isDimmed
        )
        .onAppear { isDimmed = !reduceMotion }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("loading".localized)
    }
}

/// The primary next step, pinned so it never sits below the fold on a debt with
/// several participants — the same place the create sheet keeps its CTA.
struct DebtDetailPrimaryActionBar: View {
    let nextStep: DebtDetailNextStep
    let isLoading: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: AppSpacing.small) {
                if isLoading {
                    ProgressView()
                }
                Text(nextStep.buttonTitle)
                    .font(.headline.weight(.semibold))
            }
        }
        .buttonStyle(.appPrimary(isLoading: isLoading))
        .disabled(isLoading)
        .appScreenGutter()
        .padding(.top, AppSpacing.medium)
        .padding(.bottom, AppSpacing.small)
        // Content resolves into the bar through a short fixed fade while the bar's
        // own controls always sit on solid paper — a proportional gradient let the
        // see-through zone grow with the bar and swallow its own text.
        .background(alignment: .top) {
            AppColors.background
                // The fill must reach under the home indicator, or scrolling
                // content bleeds through the gap below the bar.
                .ignoresSafeArea(.container, edges: .bottom)
                .overlay(alignment: .top) {
                    LinearGradient(
                        colors: [AppColors.background.opacity(0), AppColors.background],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: AppSpacing.xLarge)
                    .alignmentGuide(.top) { $0[.bottom] }
                    // Painted outside the bar's frame, over the scroll view — it
                    // must not swallow taps meant for the content underneath.
                    .allowsHitTesting(false)
                }
        }
    }
}

private struct DebtAcceptanceDocumentCard: View {
    let document: ObligationAcceptanceDocument
    let isLoading: Bool
    let onAccept: () -> Void
    let onReject: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.large) {
            AppSectionHeader(title: "obligation_terms".localized)

            // Verbatim, in the server's own words (contract rule 6). The prose is
            // localized server-side since §0.0.7 and collapsed onto one language
            // before it is hashed, so `content_hash` proves agreement to exactly
            // these bytes — substituting app copy would put one set of words on
            // screen and sign another.
            if let acceptanceText = document.acceptanceText {
                Text(acceptanceText)
                    .font(.body)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let summary = document.summary, !summary.isEmpty {
                VStack(alignment: .leading, spacing: AppSpacing.medium) {
                    ForEach(summary, id: \.self) { item in
                        Label(item, systemImage: "checkmark")
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    // The client-composed settlement-mode line that used to ride
                    // with the summary is gone. It was defensible while the server
                    // built this document in English only and the whole card was
                    // already app copy. §0.0.7 ended that: the document is now
                    // rendered in ONE language and hashed over those exact bytes,
                    // so a line resolved against whatever the app is set to would
                    // put an Uzbek sentence inside a Russian agreement and present
                    // unsigned text as part of the signed artifact (contract rule
                    // 6). The fact itself is unchanged and still on screen — the
                    // Facts card above states the settlement mode.
                }
            }

            if let legalNote = document.legalNote {
                Text(legalNote)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: onAccept) {
                HStack(spacing: AppSpacing.small) {
                    if isLoading {
                        ProgressView()
                    }
                    Text(document.checkboxLabelOrDefault)
                        .font(.headline.weight(.semibold))
                }
            }
            .buttonStyle(.appPrimary(isLoading: isLoading))
            .disabled(isLoading)

            Button(role: .destructive, action: onReject) {
                Text("button_reject".localized)
                    .font(.headline.weight(.semibold))
                    // Same reason as the draft delete above: `.plain` cancels the
                    // destructive role's tint, and rejecting cannot be undone.
                    .foregroundStyle(AppColors.error)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: AppIconSize.control)
            }
            .buttonStyle(.plain)
            .disabled(isLoading)
        }
        .padding(AppSpacing.xLarge)
        .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
    }
}

private struct DebtDetailSummaryCard: View {
    let snapshot: DebtDetailSnapshot

    @ScaledMetric(relativeTo: .largeTitle) private var amountFontSize: CGFloat = 46

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xLarge) {
            HStack(spacing: AppSpacing.medium) {
                // No pill at all for a status this build does not know
                // (handoff §19.1) — same rule as `PairBorrowRequestCard`.
                if let statusText = snapshot.statusText {
                    Label(statusText, systemImage: statusIcon)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(snapshot.status == .rejected ? AppColors.error : AppColors.primary)
                        // A long localized status (uz "Tasdiqlash kutilmoqda") must
                        // stay on one line inside its capsule instead of wrapping
                        // into a vertical character-stack when the row is squeezed.
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .debtStatusSymbol(snapshot.status)
                        .padding(.horizontal, AppSpacing.medium)
                        .padding(.vertical, AppSpacing.small)
                        .background(AppColors.onPrimary, in: Capsule())
                        .layoutPriority(1)
                }

                Spacer(minLength: AppSpacing.small)

                // The banknote tile is decoration, not a control: unhidden it
                // becomes a dead stop in the rotor that speaks an English SF
                // Symbol description between the status pill and the title.
                Image(systemName: "banknote.fill")
                    .font(.headline)
                    .foregroundStyle(AppColors.primary)
                    .frame(width: AppIconSize.control, height: AppIconSize.control)
                    .background(AppColors.onPrimary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
                    .accessibilityHidden(true)
            }

            Text(snapshot.title)
                .font(.title.weight(.bold))
                .foregroundStyle(AppColors.onPrimary)
                .fixedSize(horizontal: false, vertical: true)

            // The hero always shows something. A debt whose payload carries no
            // figure — a list-sourced draft, where `finalized_amount` is null
            // until finalize and no `participants[]` are sent
            // (`ListGroupDebtsAction.php:45-66`) — gets an em-dash: "not known
            // yet", which is true, rather than a missing line that reads as a
            // layout fault or a fabricated "0" that reads as a debt of nothing.
            Text(snapshot.amountText ?? "—")
                .font(.system(size: amountFontSize, weight: .bold, design: .rounded))
                .numericMoney(snapshot.amountText ?? "—")
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.62)
                // The em-dash is a visual placeholder for a figure we do not
                // have; VoiceOver would read it as stray punctuation, so it is
                // hidden rather than announced as if it were an amount.
                .accessibilityHidden(snapshot.amountText == nil)

            if let progress = snapshot.progress {
                Divider().overlay(AppColors.onPrimary.opacity(0.24))
                ProgressView(value: progress.progress).tint(AppColors.onPrimary)

                // The titles come off the snapshot, not off a literal: once the
                // figures switch to the REPAY_EXACT return leg, "Paid 0" beside the
                // full amount reads as a payment that vanished, so the leg says so.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: AppSpacing.large) {
                        DebtHeroStat(title: progress.paidLabel, value: progress.paidText)
                        DebtHeroStat(title: progress.remainingLabel, value: progress.remainingText)
                    }

                    VStack(alignment: .leading, spacing: AppSpacing.medium) {
                        DebtHeroStat(title: progress.paidLabel, value: progress.paidText)
                        DebtHeroStat(title: progress.remainingLabel, value: progress.remainingText)
                    }
                }

                if let stageNote = progress.stageNote {
                    Text(stageNote)
                        .font(.footnote)
                        .foregroundStyle(AppColors.onPrimary.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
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
        // Long-press on the hero figure is the natural gesture for copy/share
        // of the debt's headline amount.
        .appMoneyContextMenu(
            copyAmount: snapshot.amountText,
            shareText: snapshot.amountText.map { "\(snapshot.title) — \($0)" }
        )
    }

    private var statusIcon: String {
        switch snapshot.status {
        case .draft: return "pencil"
        case .active, .partiallyAccepted, .approvalPending: return "clock.fill"
        case .settled: return "checkmark"
        // CLOSED is a settled debt the creator filed away (§0.0.12), not a
        // cancelled one — the padlock the expense screen already uses for the
        // same state, never the `xmark` the old `CANCELLED(4)` carried.
        case .closed: return "lock.fill"
        case .rejected: return "exclamationmark"
        // Unreachable in practice — the pill is hidden when the status is one
        // this build does not know — but the honest glyph is a question mark.
        case nil: return "questionmark"
        }
    }
}

private struct DebtHeroStat: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(AppColors.onPrimary.opacity(0.68))
            Text(value)
                .font(.headline.weight(.bold))
                .numericMoney(value)
                .foregroundStyle(AppColors.onPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct DebtDetailFactsSection: View {
    let snapshot: DebtDetailSnapshot

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "debt_details".localized)
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                // Direction leads: "who owes whom" is what the reader came for,
                // and it is a different question from how the debt settles.
                if let directionText = snapshot.directionText {
                    DebtFactRow(
                        title: "debt_direction_prompt".localized,
                        value: directionText,
                        caption: snapshot.directionExplanation
                    )
                    Divider()
                }

                // The mode row goes missing for a mode this build does not
                // know (handoff §19.1) — a wrong settlement rule is worse
                // than no row.
                if let modeText = snapshot.modeText {
                    DebtFactRow(
                        title: "label_mode".localized,
                        value: modeText,
                        caption: snapshot.modeExplanation
                    )
                }

                if let splitTypeText = snapshot.splitTypeText {
                    Divider()
                    DebtFactRow(title: "split_type".localized, value: splitTypeText)
                }

                if let period = cleaned(snapshot.period) {
                    Divider()
                    DebtFactRow(title: "label_period".localized, value: period)
                }

                if let dueDate = cleaned(snapshot.dueDate) {
                    Divider()
                    DebtFactRow(title: "label_due_date".localized, value: dueDate)
                }
            }
            .padding(.horizontal, AppSpacing.large)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }

    private func cleaned(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

private struct DebtFactRow: View {
    let title: String
    let value: String
    var caption: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.large) {
                    label
                    Spacer(minLength: AppSpacing.large)
                    detail.multilineTextAlignment(.trailing)
                }

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    label
                    detail.multilineTextAlignment(.leading)
                }
            }

            if let caption, !caption.isEmpty {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(AppColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.vertical, AppSpacing.large)
    }

    private var label: some View {
        Text(title)
            .font(.subheadline)
            .foregroundStyle(AppColors.textSecondary)
    }

    private var detail: some View {
        Text(value)
            .font(.body.weight(.semibold))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct DebtDetailParticipantsSection: View {
    let participants: [DebtDetailParticipantPresentation]

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "participants".localized)
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(participants.enumerated()), id: \.element.id) { index, participant in
                    DebtDetailParticipantRow(participant: participant)
                    if index < participants.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(
                                glyphSize: AppIconSize.medium
                            )
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct DebtDetailParticipantRow: View {
    let participant: DebtDetailParticipantPresentation

    var body: some View {
        // Serving the money first is only survivable while both columns fit on
        // one line. At an accessibility size the figure needs nearly the whole
        // width on its own, so the name it is starving stops wrapping between
        // words and starts breaking inside them; the row stacks instead and
        // both get the full width.
        AppAdaptiveMoneyRow(verticalAlignment: .center) {
            HStack(spacing: AppSpacing.medium) {
                Image(systemName: "person.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    Text(participant.displayName)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        // No layout priority: the name is the part with somewhere to go. It
                        // wraps to a second line, and a long single word still truncates
                        // legibly — a shortened name is readable, "$…" is not.
                        .fixedSize(horizontal: false, vertical: true)

                    // "Partially accepted" on the headline names nobody; without this the
                    // reader is told the debt is blocked and given no way to tell who is
                    // blocking it. Only the refusal earns colour. No caption at all for
                    // a status this build does not know (handoff §19.1).
                    if let statusText = participant.statusText {
                        Text(statusText)
                            .font(.caption)
                            .foregroundStyle(participant.isRejected ? AppColors.error : AppColors.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
            }
        } trailing: { _ in
            // The row measures the money before the name, so the hand-rolled
            // `.layoutPriority(1)` that used to sit here is gone. Before that the
            // priority sat on the name, and a long counterparty ("JAMSHIDDIN
            // ISMAILOV") consumed the row until the amount truncated to "$…".
            // minimumScaleFactor stays as the last resort for a huge figure.
            if let plannedAmountText = participant.plannedAmountText {
                Text(plannedAmountText)
                    .font(.body.weight(.bold))
                    .numericMoney(plannedAmountText)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
        }
        .padding(.vertical, AppSpacing.medium)
        .appMoneyContextMenu(copyAmount: participant.plannedAmountText)
    }
}

private struct DebtDetailObligationsSection: View {
    let obligations: [DebtDetailObligationPresentation]
    let isLoading: Bool
    let onForgive: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: AppSpacing.medium) {
            AppSectionHeader(title: "obligations".localized)
                .padding(.horizontal, AppSpacing.xSmall)

            VStack(spacing: 0) {
                ForEach(Array(obligations.enumerated()), id: \.element.id) { index, obligation in
                    DebtDetailObligationRow(
                        sequence: index + 1,
                        obligation: obligation,
                        isLoading: isLoading,
                        onForgive: { onForgive(obligation.id) }
                    )
                    if index < obligations.count - 1 {
                        AppRowSeparator(
                            leadingInset: AppRowSeparator.textColumnInset(
                                glyphSize: AppIconSize.medium
                            )
                        )
                    }
                }
            }
            .padding(.horizontal, AppSpacing.medium)
            .appSurface(cornerRadius: AppRadius.large, shadow: .subtle)
        }
    }
}

private struct DebtDetailObligationRow: View {
    let sequence: Int
    let obligation: DebtDetailObligationPresentation
    let isLoading: Bool
    let onForgive: () -> Void
    @State private var showsForgiveConfirmation = false

    var body: some View {
        // Two money lines beside a title and a status is the arrangement that
        // cannot hold at an accessibility size: the figures are sized first, so
        // whatever they leave the parties line is a handful of characters and it
        // breaks mid-word. Stacked, the money sits under the text at full width
        // and neither column has to give anything up.
        AppAdaptiveMoneyRow(verticalAlignment: .center) {
            HStack(spacing: AppSpacing.medium) {
                // An incoming-money arrow read as "already paid"; an obligation is
                // the opposite, so the glyph is neutral.
                Image(systemName: "doc.text.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AppColors.onPrimary)
                    .frame(width: AppIconSize.medium, height: AppIconSize.medium)
                    .background(AppColors.primary, in: RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))

                VStack(alignment: .leading, spacing: AppSpacing.xSmall) {
                    // "Debt 1" / "Debt 2" answered "who owes whom right now" with a
                    // position in a list. The viewer-relative line wins whenever the
                    // payload can support it; the index stays as the fallback for a
                    // bystander, who must not be told they are a party to either leg.
                    Text(obligation.partiesText ?? String(format: "obligation_index".localized, sequence))
                        .font(.body.weight(.semibold))
                        .lineLimit(1)
                    // A long localized status must truncate rather than wrap into a
                    // vertical character-stack when the amount column takes width.
                    // No line at all for a status this build does not know (§19.1).
                    if let statusText = obligation.statusText {
                        Text(statusText)
                            .font(.subheadline)
                            .foregroundStyle(AppColors.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                }
            }
        } trailing: { alignment in
            // The money column is sized first while the two are side by side and
            // the label column beside it gives up room. It used to be the other
            // way round, on the theory that the amount could always fall back on
            // minimumScaleFactor — but a 0.72 floor runs out well before a long
            // localized status does, and the figure truncated instead. Both
            // figures are one-line and scalable, so they degrade gracefully; a
            // clipped number does not.
            VStack(alignment: alignment, spacing: AppSpacing.xSmall) {
                VStack(alignment: alignment, spacing: AppSpacing.xSmall) {
                    Text(obligation.remainingText)
                        .font(.body.weight(.bold))
                        .numericMoney(obligation.remainingText)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                    Text(String(format: "amount_of_total".localized, obligation.totalText))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(AppColors.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel(
                    String(
                        format: "amount_remaining_of_total".localized,
                        obligation.remainingText,
                        obligation.totalText
                    )
                )

                // Payment used to be an accepted obligation's only exit (§0.0.6): if the
                // debtor never paid, the record was permanent — the debt could not be
                // closed (close needs SETTLED) and could not be deleted (an obligation
                // exists). Only the creditor sees this, and only on an open leg.
                //
                // It sits IN the money column rather than in an `.overlay`: an overlay
                // reserves no space, so the red verb was painted straight across the
                // figures this row exists to state — a whole caption line of them once
                // the reader is at an accessibility text size. The label carries its own
                // 44pt box because `.buttonStyle(.plain)` on a bare `Text` otherwise
                // collapses the tap target to the glyph rect.
                if obligation.canForgive {
                    Button(role: .destructive) {
                        showsForgiveConfirmation = true
                    } label: {
                        Text("obligation_forgive".localized)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppColors.error)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isLoading)
                }
            }
        }
        .padding(.vertical, AppSpacing.medium)
        .appMoneyContextMenu(copyAmount: obligation.remainingText)
        .confirmationDialog(
            "obligation_forgive_confirm_title".localized,
            isPresented: $showsForgiveConfirmation,
            titleVisibility: .visible
        ) {
            Button("obligation_forgive".localized, role: .destructive, action: onForgive)
            Button("cancel".localized, role: .cancel) {}
        } message: {
            // States the amount, because forgiving waives the REMAINDER — a
            // part-paid obligation keeps its existing allocations — and "write off
            // this debt" without a figure invites the creditor to guess.
            Text(String(format: "obligation_forgive_confirm_message".localized, obligation.remainingText))
        }
    }
}
