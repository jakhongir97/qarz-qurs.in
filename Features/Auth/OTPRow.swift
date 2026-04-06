import SwiftUI

struct OTPRow: View {
    let code: String
    let metrics: AuthMetrics

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<6, id: \.self) { index in
                ZStack {
                    RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                        .fill(OnboardingColors.card)
                        .frame(height: metrics.otpBoxHeight)
                        .overlay(
                            RoundedRectangle(cornerRadius: metrics.cardRadius, style: .continuous)
                                .stroke(OnboardingColors.cardFocus, lineWidth: 1)
                        )

                    if index < code.count {
                        let digit = String(Array(code)[index])
                        Text(digit)
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textPrimary)
                            .monospacedDigit()
                    } else {
                        Text("•")
                            .font(.system(size: 18, weight: .bold, design: .rounded))
                            .foregroundStyle(OnboardingColors.textTertiary.opacity(0.42))
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}
