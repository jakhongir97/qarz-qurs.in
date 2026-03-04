//
//  DismissKeyboardOnBackgroundTap.swift
//  Qarz-Qurs
//
//  Created by Jakhongir Nematov on 27/01/26.
//

import SwiftUI

enum Keyboard {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }
}

struct DismissKeyboardOnBackgroundTap: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(
                Color.clear
                    .contentShape(Rectangle())
                    // High priority makes it worse; don't do that.
                    // Simultaneous lets buttons still receive taps.
                    .simultaneousGesture(
                        TapGesture().onEnded { Keyboard.dismiss() }
                    )
            )
    }
}

extension View {
    func dismissKeyboardOnTap() -> some View {
        modifier(DismissKeyboardOnBackgroundTap())
    }
}

