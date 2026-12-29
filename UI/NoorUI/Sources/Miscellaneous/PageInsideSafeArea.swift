//
//  PageInsideSafeArea.swift
//

import SwiftUI

extension EnvironmentValues {
    /// Whether the page is already laid out inside the safe area, unlike the reader's pages, which ignore it.
    var isPageInsideSafeArea: Bool {
        get { self[PageInsideSafeAreaKey.self] }
        set { self[PageInsideSafeAreaKey.self] = newValue }
    }
}

private struct PageInsideSafeAreaKey: EnvironmentKey {
    static let defaultValue = false
}

extension View {
    /// Marks the page as already laid out inside the safe area, so its readable insets don't add the window's safe
    /// area a second time.
    public func pageInsideSafeArea() -> some View {
        environment(\.isPageInsideSafeArea, true)
    }
}
