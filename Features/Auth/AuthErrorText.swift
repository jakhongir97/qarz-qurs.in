import SwiftUI

struct AuthErrorText: View {
    let message: String?

    init(_ message: String?) {
        self.message = message
    }

    var body: some View {
        if let message, !message.isEmpty {
            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(OnboardingColors.error)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
        }
    }
}
