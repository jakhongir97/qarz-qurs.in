import SwiftUI

struct OTPRow: View {
    let code: String
    let metrics: AuthMetrics
    /// The real input is an invisible field stacked on top of this row, so the
    /// row itself has to show that it is accepting input and where the next
    /// digit lands.
    var isFocused: Bool = false

    private var activeIndex: Int? {
        guard isFocused else { return nil }
        let next = code.count
        return next < 6 ? next : nil
    }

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
                            .foregroundStyle(OnboardingColors.textSecondary)
                    }
                }
                .font(.title3.bold().monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .frame(minHeight: metrics.otpBoxHeight)
                .overlay(alignment: .bottom) {
                    if index == activeIndex {
                        Capsule()
                            .fill(AppColors.primary)
                            .frame(width: 22, height: 2)
                            .padding(.bottom, AppSpacing.medium)
                    }
                }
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
            // The capsule sits directly on the page, so it takes the raised
            // surface (surfaceInset is the page color in light mode and would
            // dissolve the field); its edge comes from the hairline, which
            // .appSurface already widens in dark where the shadow is lost.
            fill: AppColors.surface,
            border: AppColors.border
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("auth_otp_code".localized)
        .accessibilityValue(code)
    }
}
