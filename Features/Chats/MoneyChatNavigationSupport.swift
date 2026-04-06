import SwiftUI

enum MoneyChatNavigationSupport {
    static func detailNavigationBinding<T>(
        target: Binding<T?>
    ) -> Binding<Bool> {
        Binding(
            get: { target.wrappedValue != nil },
            set: { isPresented in
                if !isPresented {
                    target.wrappedValue = nil
                }
            }
        )
    }

    @discardableResult
    static func handleCreatedBundleDismiss(
        pendingCreatedBundleId: inout Int?,
        createdBundleDetailId: inout Int?,
        showCreatedBundleDetail: inout Bool,
        refresh: () -> Void
    ) -> Int? {
        refresh()

        guard let bundleId = pendingCreatedBundleId else { return nil }
        pendingCreatedBundleId = nil
        createdBundleDetailId = bundleId
        showCreatedBundleDetail = true
        return bundleId
    }

    static func clearCreatedBundleDetailIfNeeded(
        isPresented: Bool,
        createdBundleDetailId: inout Int?
    ) {
        if !isPresented {
            createdBundleDetailId = nil
        }
    }
}
