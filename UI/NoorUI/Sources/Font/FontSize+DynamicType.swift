//
//  FontSize+DynamicType.swift
//  QuranEngine
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import QuranText
import SwiftUI

extension FontSize {
    /// The text size this in-app size picks at the given system text size.
    ///
    /// The in-app size reads as chosen at the default system size, Large, and every system step away from Large
    /// moves it one step too, up to the accessibility sizes.
    public func dynamicTypeSize(relativeTo systemSize: DynamicTypeSize) -> DynamicTypeSize {
        let sizes = DynamicTypeSize.allCases
        let index = dynamicTypeSize.index + systemSize.index - DynamicTypeSize.large.index
        return sizes[min(max(index, 0), sizes.count - 1)]
    }
}

private extension DynamicTypeSize {
    var index: Int {
        switch self {
        case .xSmall: 0
        case .small: 1
        case .medium: 2
        case .large: 3
        case .xLarge: 4
        case .xxLarge: 5
        case .xxxLarge: 6
        case .accessibility1: 7
        case .accessibility2: 8
        case .accessibility3: 9
        case .accessibility4: 10
        case .accessibility5: 11
        @unknown default: 3
        }
    }
}

extension View {
    /// Sizes the translation view's text with an in-app font size on top of the system text size.
    public func readerDynamicTypeSize(_ fontSize: FontSize) -> some View {
        modifier(SystemRelativeDynamicTypeSize(fontSize: fontSize))
    }
}

private struct SystemRelativeDynamicTypeSize: ViewModifier {
    @Environment(\.dynamicTypeSize) private var systemSize
    let fontSize: FontSize

    func body(content: Content) -> some View {
        content.dynamicTypeSize(fontSize.dynamicTypeSize(relativeTo: systemSize))
    }
}
