import SwiftUI

struct RequestOTPView: View {
    @StateObject private var viewModel = AuthViewModel()
    @EnvironmentObject var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ZStack {
                if viewModel.currentStep == 1 {
                    Step1PhoneView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 2 {
                    Step2PhoneCodeView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 3 {
                    AuthMyIDDetailsView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 4 {
                    VerifyOTPView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else if viewModel.currentStep == 5 {
                    ProfileSetupView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                } else {
                    Step4ContactsSyncView(viewModel: viewModel)
                        .transition(.authSlide(viewModel.navDirection, reduceMotion: reduceMotion))
                }
            }
            .animation(.snappy(duration: 0.32, extraBounce: 0), value: viewModel.currentStep)
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                viewModel.bootstrap(appState: appState)
            }
            .onChange(of: appState.sessionState) { _ in
                viewModel.bootstrap(appState: appState)
            }
        }
    }
}
