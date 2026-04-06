import SwiftUI

struct AuthFieldLabel: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .tracking(1.6)
            .foregroundStyle(OnboardingColors.textTertiary)
    }
}
