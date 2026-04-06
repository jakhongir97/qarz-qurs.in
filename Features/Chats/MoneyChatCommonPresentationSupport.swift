import SwiftUI

enum MoneyChatCommonPresentationSupport {
    static func intentBinding(
        _ pendingIntent: Binding<ChatIntent?>
    ) -> Binding<ChatIntent> {
        Binding(
            get: { pendingIntent.wrappedValue ?? ChatIntent.empty },
            set: { pendingIntent.wrappedValue = $0 }
        )
    }

    static func errorAlertBinding(
        _ intentError: Binding<String?>
    ) -> Binding<Bool> {
        Binding(
            get: { intentError.wrappedValue != nil },
            set: {
                if !$0 {
                    intentError.wrappedValue = nil
                }
            }
        )
    }
}
