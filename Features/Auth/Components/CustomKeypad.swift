
import SwiftUI
import UIKit

struct CustomKeypad: View {
    var onKeyPress: (String) -> Void
    var onDelete: () -> Void
    
    let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]
    
    var body: some View {
        LazyVGrid(columns: columns, spacing: 20) {
            ForEach(1...9, id: \.self) { number in
                KeypadButton(text: "\(number)") {
                    onKeyPress("\(number)")
                }
            }
            
            // Empty space for layout
            Color.clear
                .frame(height: 64)
            
            KeypadButton(text: "0") {
                onKeyPress("0")
            }
            
            Button {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
                onDelete()
            } label: {
                Image(systemName: "delete.left")
                    .font(.title) // Matches HTML "text-2xl" approximately
                    .frame(maxWidth: .infinity, idealHeight: 64)
                    .frame(height: 64)
                    .foregroundStyle(OnboardingColors.textPrimary)
                    .background(Color.clear) // Transparent bg
            }
        }
    }
}

private struct KeypadButton: View {
    let text: String
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            action()
        }) {
            Text(text)
                .font(.system(size: 32, weight: .medium, design: .rounded)) // HTML text-3xl font-medium
                .foregroundStyle(OnboardingColors.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 64) // HTML h-16
                .background(Color.clear)
                .contentShape(Rectangle()) // Make entire area tappable
        }
        .buttonStyle(KeypadButtonStyle())
    }
}

struct KeypadButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(configuration.isPressed ? OnboardingColors.card : Color.clear)
            .cornerRadius(12) // rounded-xl
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}
