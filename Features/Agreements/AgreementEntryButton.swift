import SwiftUI

/// The one control that opens the keepable copy of an agreement (§0.0.13).
///
/// Offered on any debt or expense that has left DRAFT. Unsigned records download
/// too and say so on their own face, so the button does not have to guess
/// whether a signature exists yet — but a draft has nothing to be a party to, so
/// the host screen gates it there.
struct AgreementEntryButton: View {
    let request: AgreementRequest
    /// Candidates for the "which agreement?" picker, used only when the server
    /// answers `422 agreement.participant_required` — a creditor with more than
    /// one debtor has to say which of them they mean.
    var participantOptions: [AgreementParticipantOption] = []
    /// Paid-to-date, per debtor, read off the record this button sits on. The
    /// agreement payload carries no such figure — see `AgreementDocumentFacts`.
    var facts: AgreementDocumentFacts = .init()

    @State private var isPresenting = false

    var body: some View {
        Button {
            isPresenting = true
        } label: {
            HStack(spacing: AppSpacing.xSmall) {
                Image(systemName: "doc.text")
                    .font(.subheadline.weight(.semibold))
                Text("agreement_open".localized)
                    .font(.subheadline.weight(.semibold))
            }
            .foregroundStyle(AppColors.primary)
            .frame(maxWidth: .infinity)
            .appControlLabelGeometry(minHeight: 44, horizontalPadding: AppSpacing.large)
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityIdentifier("agreement_open")
        .sheet(isPresented: $isPresenting) {
            AgreementView(
                request: request,
                participantOptions: participantOptions,
                facts: facts
            )
        }
    }
}
