import SwiftUI

struct OTPRow: View {
    let code: String
    let metrics: AuthMetrics

    var body: some View {
        let digits = Array(code)

        HStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { index in
                Group {
                    if index < digits.count {
                        Text(String(digits[index]))
                            .foregroundStyle(OnboardingColors.textPrimary)
                    } else {
                        Text("•")
                            .foregroundStyle(OnboardingColors.textTertiary.opacity(0.46))
                    }
                }
                .font(.title3.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(minHeight: metrics.otpBoxHeight)
                .overlay(alignment: .trailing) {
                    if index < 5 {
                        Rectangle()
                            .fill(AppColors.border)
                            .frame(width: 1, height: 28)
                    }
                }
            }
        }
        .appSurface(
            cornerRadius: metrics.cardRadius,
            shadow: .subtle,
            fill: AppColors.surface,
            border: AppColors.border
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("auth_otp_code".localized)
        .accessibilityValue(code)
    }
}
