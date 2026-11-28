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
    func dynamicTypeSize(relativeTo systemSize: DynamicTypeSize) -> DynamicTypeSize {
        let sizes = DynamicTypeSize.allCases
        guard let selected = sizes.firstIndex(of: dynamicTypeSize),
              let system = sizes.firstIndex(of: systemSize),
              let base = sizes.firstIndex(of: .large)
        else {
            return dynamicTypeSize
        }
        let index = min(max(selected + system - base, sizes.startIndex), sizes.index(before: sizes.endIndex))
        return sizes[index]
    }
}

extension View {
    /// Sizes text with an in-app font size on top of the system text size.
    public func dynamicTypeSize(followingSystem fontSize: FontSize) -> some View {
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
