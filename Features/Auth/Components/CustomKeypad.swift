import SwiftUI
import UIKit

struct CustomKeypad: View {
    var onKeyPress: (String) -> Void
    var onDelete: () -> Void
    var buttonHeight: CGFloat = 60
    var spacing: CGFloat = 16

    private let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: spacing) {
            ForEach(1...9, id: \.self) { number in
                KeypadButton(title: "\(number)", height: buttonHeight) {
                    onKeyPress("\(number)")
                }
            }

            Color.clear
                .frame(height: buttonHeight)

            KeypadButton(title: "0", height: buttonHeight) {
                onKeyPress("0")
            }

            Button {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
                onDelete()
            } label: {
                Image(systemName: "delete.left")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: buttonHeight)
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(KeypadButtonStyle())
        }
    }
}

private struct KeypadButton: View {
    let title: String
    let height: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            action()
        }) {
            Text(title)
                .font(.system(size: 26, weight: .semibold, design: .rounded))
                .foregroundStyle(OnboardingColors.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(KeypadButtonStyle())
    }
}

struct KeypadButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(configuration.isPressed ? OnboardingColors.cardFocus : Color.clear)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeInOut(duration: 0.12), value: configuration.isPressed)
    }
}
