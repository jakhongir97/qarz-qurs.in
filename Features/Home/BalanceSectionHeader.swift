import SwiftUI

/// Balance-list placement (optical inset) around the one shared section-header
/// grammar; the typography itself lives in AppSectionHeader.
struct BalanceSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        AppSectionHeader(title: title, subtitle: subtitle)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, AppSpacing.xSmall)
    }
}
