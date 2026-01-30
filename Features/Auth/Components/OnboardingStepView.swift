
import SwiftUI

struct OnboardingStepView<Content: View>: View {
    let step: Int
    let totalSteps: Int
    let showBackButton: Bool
    let onBack: (() -> Void)?
    let content: Content
    
    init(step: Int, totalSteps: Int, showBackButton: Bool = true, onBack: (() -> Void)? = nil, @ViewBuilder content: () -> Content) {
        self.step = step
        self.totalSteps = totalSteps
        self.showBackButton = showBackButton
        self.onBack = onBack
        self.content = content()
    }
    
    var body: some View {
        ZStack {
            OnboardingColors.background
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Header
                HStack {
                    if showBackButton {
                        Button {
                            onBack?()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(OnboardingColors.textPrimary)
                                .frame(width: 40, height: 40)
                                .background(OnboardingColors.card)
                                .clipShape(Circle())
                        }
                    } else {
                        Spacer().frame(width: 40) // Maintain spacing
                    }
                    
                    Spacer()
                    
                    Text("Step \(step) of \(totalSteps)")
                        .font(.caption)
                        .fontWeight(.bold)
                        .textCase(.uppercase)
                        .tracking(2)
                        .foregroundStyle(OnboardingColors.textTertiary)
                }
                .padding(.horizontal, 28)
                .padding(.top, 20)
                .padding(.bottom, 30)
                
                content
                    .padding(.horizontal, 28)
            }
        }
        .preferredColorScheme(.dark)
    }
}
