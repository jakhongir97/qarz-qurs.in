import SwiftUI

struct AuthErrorText: View {
    let message: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(_ message: String?) {
        self.message = message
    }

    var body: some View {
        Group {
            if let message, !message.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: AppSpacing.small) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .accessibilityHidden(true)

                    Text(message)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(OnboardingColors.error)
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .offset(y: -4).combined(with: .opacity)
                )
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: message)
    }
}
