import SwiftUI

// MARK: - Sheet context

/// What a report is about: the record, its type, and where the reader was
/// standing when they raised it.
///
/// `POST /reports` validates all four fields together
/// (`StoreContentReportController.php:23-29`) and 422s on an unknown
/// `reportable_type`, so the type travels as `ReportableType` rather than as a
/// string a call site could misspell. `context` defaults to the server's own
/// default (`StoreContentReportController.php:37`).
struct ReportContentTarget: Identifiable, Hashable {
    let reportableType: ReportableType
    let reportableId: Int
    let context: ReportContext
    /// The title of the thing being reported, echoed back in the sheet.
    ///
    /// A report form with no subject line is the one an anxious user abandons:
    /// they cannot tell whether they are flagging the record they long-pressed,
    /// the person, or the whole conversation — and a report filed against the
    /// wrong object is worse for the moderator than no report at all.
    let subject: String?

    var id: String { "\(reportableType.rawValue)-\(reportableId)-\(context.rawValue)" }

    init(
        reportableType: ReportableType,
        reportableId: Int,
        context: ReportContext = .pair,
        subject: String? = nil
    ) {
        self.reportableType = reportableType
        self.reportableId = reportableId
        self.context = context
        self.subject = subject
    }

    /// Recovers a target from a money-chat presentation id.
    ///
    /// `MoneyChatItemPresentation.id` is minted as `"expense-\(id)"`,
    /// `"debt-\(id)"` and `"bundle-\(id)"` — `MoneyChatPresentationSupport.swift`
    /// `:56`, `:108` and `:151` are the complete set of mint sites, and every
    /// `ChatSummaryItem` in the app is built from one of them
    /// (`MoneyChatInteractionSupport.swift:106`).
    ///
    /// Parsing it is what lets the summary sheet carry a Report control without
    /// `ChatSummaryItem` growing a numeric id that all of its construction sites
    /// would then have to thread. `bundle` maps to `expense_bundle` because that
    /// is the server's spelling (`ReportableTypeEnum`).
    init?(moneyChatItemID: String, context: ReportContext = .pair, subject: String? = nil) {
        let parts = moneyChatItemID.split(separator: "-")
        guard parts.count == 2, let recordId = Int(parts[1]), recordId > 0 else { return nil }

        switch String(parts[0]) {
        case "expense": self.reportableType = .expense
        case "debt": self.reportableType = .debt
        case "bundle": self.reportableType = .expenseBundle
        default: return nil
        }

        self.reportableId = recordId
        self.context = context
        self.subject = subject
    }
}

// MARK: - The visible control

/// The Report control itself, carrying its own sheet.
///
/// Packaged as one view rather than as a button plus a `.sheet` each host wires,
/// because App Store Review's precaution B3 is judged on whether a reviewer
/// following a script FINDS the flag — and a control whose presentation every
/// host re-implements is a control some host forgets to present. Drop it in and
/// it works.
struct ReportContentButton: View {
    let target: ReportContentTarget
    var title: String = "report_item_action".localized
    /// `true` draws the control as a bordered full-width row for a card or sheet
    /// body; `false` leaves a bare label for a `List` row, which supplies its own
    /// height, insets and tap highlight.
    var isBoxed: Bool = true

    @State private var isPresentingSheet = false
    @State private var hasReported = false

    var body: some View {
        Button {
            AppHaptics.selection()
            isPresentingSheet = true
        } label: {
            label
        }
        // This screen is not a `List`, so a role would not tint the label and a
        // styled button would fight the card it sits in; `.plain` buys the
        // layout, and the ink below is set explicitly.
        .buttonStyle(.plain)
        .disabled(hasReported)
        .accessibilityIdentifier("report_open_\(target.reportableType.rawValue)")
        .sheet(isPresented: $isPresentingSheet) {
            ReportContentSheet(
                target: target,
                onSubmitted: { hasReported = true }
            )
            // A form with a growing text field wants the tall detent; the medium
            // one puts the reason list under the keyboard.
            .appSheetChrome(detents: [.large])
        }
    }

    private var labelText: String {
        hasReported ? "report_state_reported".localized : title
    }

    private var labelTint: Color {
        // Report is not a red verb. It destroys nothing the reader owns, and red
        // would put it on the same footing as Block and Delete — see the note on
        // `appMoneyContextMenu` in `Core/DesignSystem.swift`.
        hasReported ? AppColors.textSecondary : AppColors.textPrimary
    }

    private func labelContent() -> some View {
        Label(labelText, systemImage: hasReported ? "flag.fill" : "flag")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(labelTint)
            .appControlLabelGeometry(
                minHeight: AppIconSize.medium,
                horizontalPadding: isBoxed ? AppSpacing.medium : 0
            )
    }

    @ViewBuilder
    private var label: some View {
        if isBoxed {
            labelContent()
                .frame(maxWidth: .infinity)
                .appSurface(
                    cornerRadius: AppRadius.small,
                    shadow: .none,
                    fill: AppColors.surface,
                    border: AppColors.border
                )
                .contentShape(RoundedRectangle(cornerRadius: AppRadius.small, style: .continuous))
        } else {
            labelContent()
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
        }
    }
}

// MARK: - The sheet

/// The flag-this-content form: App Store Review guideline 1.2, precaution B3.
///
/// Every list it renders is server-owned. `GET /reports/reasons`
/// (`ListReportReasonsController.php:16-23`) ships the reasons, which of them
/// demand free text, and the review window — handoff §13.7 says populate from it
/// and never hardcode, because all three change server-side without a client
/// release. `ReportReasonsPayload.offlineFallback` covers the fetch failing, so
/// the one screen Apple will film cannot open empty.
struct ReportContentSheet: View {
    let target: ReportContentTarget
    /// Fired once the report is on file — including the "already reported"
    /// answer, which from the reader's side is the same outcome — so the control
    /// that presented this can retire itself rather than invite a second
    /// submission the server would only 409.
    var onSubmitted: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @StateObject private var moderation = ModerationStore.shared

    /// The raw `value` rather than a decoded `ReportReason`: a reason the server
    /// adds tomorrow must still be selectable today (`Moderation.swift:12-15`).
    @State private var selectedReason: String?
    @State private var details = ""
    @FocusState private var detailsFocused: Bool
    @State private var phase: Phase = .composing
    @State private var errorMessage: String?
    /// Non-nil only while a 429 window is open. It gates Submit and drives the
    /// countdown, so the two can never disagree about whether the user may retry.
    @State private var retryDeadline: Date?

    private enum Phase: Equatable {
        case composing
        case submitting
        case submitted(reviewHours: Int?)
        case alreadyReported
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("report_sheet_title".localized)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        if isComposing {
                            Button("cancel".localized) { dismiss() }
                                .disabled(phase == .submitting)
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        confirmationControl
                    }
                }
                // The picker is fetched once per session by the store; this is
                // the appear hook handoff §13.7 asks for and it is a no-op on
                // every sheet after the first.
                .task { await moderation.loadReportReasonsIfNeeded() }
        }
        .interactiveDismissDisabled(phase == .submitting)
    }

    // MARK: - Phases

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .composing, .submitting:
            composer
        case .submitted(let reviewHours):
            outcome(
                systemImage: "checkmark.circle",
                title: "report_received_title".localized,
                message: confirmationMessage(reviewHours: reviewHours)
            )
        case .alreadyReported:
            // Not an error. The item is already in the queue, so presenting this
            // as a failure would only invite a second, pointless submission
            // (handoff §13.7; `CreateContentReportAction.php:49-55`).
            outcome(
                systemImage: "flag.fill",
                title: "report_already_reported_title".localized,
                message: "report_already_reported_message".localized
            )
        }
    }

    private func outcome(systemImage: String, title: String, message: String) -> some View {
        VStack {
            Spacer(minLength: 0)
            AppEmptyState(systemImage: systemImage, title: title, subtitle: message)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.background)
        .accessibilityIdentifier("report_outcome")
    }

    // MARK: - Composer

    private var composer: some View {
        Form {
            Section {
                Text("report_sheet_explanation".localized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if let subject = target.subject, !subject.isEmpty {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("report_subject_label".localized)
                            .font(.caption)
                            .foregroundStyle(AppColors.textSecondary)
                        Text(subject)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AppColors.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            Section {
                ForEach(moderation.reportReasons.reasons) { option in
                    Button {
                        AppHaptics.selection()
                        selectedReason = option.value
                        detailsFocused = requiresDetails(option.value)
                    } label: {
                        HStack {
                            Text(option.displayLabel)
                                .foregroundStyle(AppColors.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: AppSpacing.small)
                            if selectedReason == option.value {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(AppColors.primary)
                            }
                        }
                        .appControlLabelGeometry(minHeight: 44, horizontalPadding: 0)
                    }
                    .accessibilityIdentifier("report_reason_\(option.value)")
                    .accessibilityAddTraits(selectedReason == option.value ? .isSelected : [])
                }
            } header: {
                Text("report_reason_section_title".localized)
                    // Strings in this app arrive fully cased; the default
                    // uppercasing would mangle the Cyrillic header.
                    .textCase(nil)
            }

            if let selectedReason {
                Section {
                    TextField(
                        "report_details_placeholder".localized,
                        text: $details,
                        axis: .vertical
                    )
                    .lineLimit(3...8)
                    .focused($detailsFocused)
                    .accessibilityIdentifier("report_details")
                    // `details` is `max:2000` server-side
                    // (`StoreContentReportController.php:27`), so the field stops
                    // there rather than letting a long account come back as a
                    // validation error the user cannot see the cause of.
                    //
                    // Through `ComposerTextClamp`, like the other 13 composers,
                    // because Laravel counts what `mb_strlen` counts — code
                    // points — and `String.count` counts grapheme clusters. The
                    // two agree on Latin, Cyrillic and Uzbek prose and part
                    // company on emoji: 401 family emoji are 401 Characters and
                    // 2005 scalars, so the old `.count`/`.prefix` pair let the
                    // field through untouched and the submit came back 422 naming
                    // no field, under a footer promising 2000 characters.
                    .onChange(of: details) { newValue in
                        let clamped = ComposerTextClamp.clamped(
                            newValue,
                            to: ModerationFieldLimits.reportDetails
                        )
                        if clamped != newValue { details = clamped }
                    }

                    if showsScreeningWarning {
                        Label(
                            "report_screening_warning".localized,
                            systemImage: "exclamationmark.bubble"
                        )
                        .font(.footnote)
                        .foregroundStyle(AppColors.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("report_screening_warning")
                    }
                } footer: {
                    Text(detailsFooter(for: selectedReason))
                }
            }

            if let errorMessage, !errorMessage.isEmpty {
                Section {
                    // No `onRetry`: the toolbar's Submit IS the retry here, and a
                    // second Retry inside the form would be two controls for one
                    // action sitting a thumb apart.
                    AppErrorBanner(message: errorMessage)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)

                    if let retryDeadline {
                        ReportRetryCountdown(deadline: retryDeadline) {
                            self.retryDeadline = nil
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var confirmationControl: some View {
        switch phase {
        case .composing:
            Button("report_submit_action".localized, action: submit)
                .disabled(!canSubmit)
                .accessibilityIdentifier("report_submit")
        case .submitting:
            ProgressView()
                .accessibilityLabel("report_submitting_status".localized)
        case .submitted, .alreadyReported:
            Button("button_done".localized) { dismiss() }
                .accessibilityIdentifier("report_done")
        }
    }

    // MARK: - Derived state

    private var isComposing: Bool {
        phase == .composing || phase == .submitting
    }

    private var trimmedDetails: String? {
        let trimmed = details.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Read from `details_required_for` (`ListReportReasonsController.php:20`),
    /// never from the literal `other`. Submitting without details when the server
    /// wants them is a 422 the user cannot fix from a form that never showed the
    /// field, and the list is the server's to change.
    private func requiresDetails(_ reason: String) -> Bool {
        moderation.reportReasons.requiresDetails(for: reason)
    }

    /// Mirrors `required_if:reason,other` (`StoreContentReportController.php:27`)
    /// so the CTA is disabled rather than the submission refused.
    private var canSubmit: Bool {
        guard let selectedReason, retryDeadline == nil else { return false }
        guard requiresDetails(selectedReason) else { return true }
        return trimmedDetails != nil
    }

    /// Advisory only, and deliberately so.
    ///
    /// Handoff §13.8.2: "A false positive here is worse than a miss… When in
    /// doubt, let it through and let the server decide — and never block
    /// submission on the client check alone." That is doubly true on THIS field.
    /// The most useful report in the queue is the one that quotes the slur it is
    /// reporting, so a filter that refused it would suppress exactly the evidence
    /// a moderator needs. The warning explains; Submit stays live either way.
    private var showsScreeningWarning: Bool {
        guard let text = trimmedDetails else { return false }
        return ObjectionableTextScreening.isObjectionable(text)
    }

    private func detailsFooter(for reason: String) -> String {
        String(
            format: requiresDetails(reason)
                ? "report_details_required_footer".localized
                : "report_details_optional_footer".localized,
            ModerationFieldLimits.reportDetails
        )
    }

    /// The confirmation has to name the review window.
    ///
    /// `StoreContentReportController.php:49-51` sends `review_sla_hours: 24` with
    /// the receipt and `ListReportReasonsController.php:21` sends the same number
    /// with the picker, precisely so this sentence and the terms cannot drift
    /// apart. The receipt wins; the picker is the fallback for a server that
    /// stops sending it on one of the two, and a silent sentence is the fallback
    /// for neither — a promise of "within nil hours" is worse than no promise.
    private func confirmationMessage(reviewHours: Int?) -> String {
        guard let hours = reviewHours ?? moderation.reportReasons.reviewSLAHours, hours > 0 else {
            return "report_received_message".localized
        }
        return String(format: "report_received_sla".localized, hours)
    }

    // MARK: - Submit

    private func submit() {
        guard let selectedReason, canSubmit else { return }

        phase = .submitting
        errorMessage = nil
        detailsFocused = false

        Task { @MainActor in
            let outcome = await moderation.submitReport(
                reportableType: target.reportableType,
                reportableId: target.reportableId,
                reason: selectedReason,
                details: trimmedDetails,
                context: target.context
            )

            switch outcome {
            case .submitted(let receipt):
                AppHaptics.success()
                phase = .submitted(reviewHours: receipt.reviewSLAHours)
                onSubmitted?()
            case .alreadyReported:
                // A reversal, not a failure — the warning buzz, not the error one.
                AppHaptics.warning()
                phase = .alreadyReported
                onSubmitted?()
            case .failed(let message, let retryAfter):
                AppHaptics.error()
                phase = .composing
                errorMessage = message
                // A countdown ONLY when the server measured one. Two different
                // refusals share the code `moderation.report_rate_limited` and
                // only the per-minute route limiter sends a number; the per-user
                // hourly cap sends none (see `ModerationStore.submitReport`). On
                // that one `retryAfter` is nil and this deliberately does
                // nothing: the banner carries the server's sentence, Submit stays
                // live, and no "try again in 0:00" appears under a wait nobody
                // measured. Do not add a guessed fallback here — the auth flow's
                // `assumedResendCooldownSeconds` works because that cooldown is a
                // fixed 60s; this one is a rolling hour with no client-knowable
                // expiry, so any guess is either a lie or a second refusal.
                if let retryAfter, retryAfter > 0 {
                    retryDeadline = Date().addingTimeInterval(retryAfter)
                }
            }
        }
    }
}

/// The wait the SERVER measured, counted down in place.
///
/// `POST /reports` runs under `throttle:moderation-reports` (`routes/api.php:180`)
/// — `Limit::perMinute(10)` keyed by user id (`AppServiceProvider::boot`), ten a
/// MINUTE and not the "ten an hour" this comment used to say — and that limiter
/// sends both the `Retry-After` header and `retry_after`, so the number below is
/// read rather than the sixty seconds clients used to assume. The other 429 on
/// the same code, the per-user hourly cap, sends no number and never presents
/// this view at all. Clearing the parent's deadline at zero is the point of the
/// callback: a Submit button disabled with no visible reason is
/// indistinguishable from a broken one, and one that never comes back is worse.
private struct ReportRetryCountdown: View {
    let deadline: Date
    let onExpired: () -> Void

    @State private var now = Date()
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        let remaining = max(Int(deadline.timeIntervalSince(now).rounded(.up)), 0)
        Label(
            String(format: "error_retry_in_seconds".localized, remaining),
            systemImage: "clock"
        )
        .font(.footnote.weight(.bold))
        .foregroundStyle(AppColors.textSecondary)
        .monospacedDigit()
        // Matches the auth resend timer and the error banner: seconds roll
        // downward rather than snapping.
        .contentTransition(.numericText(countsDown: true))
        .animation(AppMotion.standard, value: remaining)
        .onReceive(tick) { instant in
            now = instant
            if deadline.timeIntervalSince(instant) <= 0 {
                onExpired()
            }
        }
        .accessibilityIdentifier("report_retry_countdown")
    }
}
