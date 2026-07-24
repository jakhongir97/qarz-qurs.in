import SwiftUI
import UIKit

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
                    // Red is the icon's job. A red paragraph shouts and reads
                    // worse than near-black copy at the same size, so the
                    // message itself stays in primary ink like AppErrorBanner.
                    // One error glyph across the app: the filled triangle is
                    // AppErrorBanner's identity; the circle stays reserved for
                    // neutral/informational notices.
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(AppColors.error)
                        .accessibilityHidden(true)

                    Text(message)
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .font(.footnote.weight(.semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .offset(y: -4).combined(with: .opacity)
                )
            }
        }
        .animation(reduceMotion ? nil : AppMotion.standard, value: message)
        .onChange(of: message) { newValue in
            // The OTP step submits on the sixth digit with no button press, so
            // a VoiceOver user gets total silence when it fails. Speak every
            // auth failure the moment it appears.
            guard let newValue, !newValue.isEmpty else { return }
            UIAccessibility.post(notification: .announcement, argument: newValue)
        }
    }
}
