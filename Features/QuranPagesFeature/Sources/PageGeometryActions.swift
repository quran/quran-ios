//
//  PageGeometryActions.swift
//
//
//  Created by Mohamed Afifi on 2024-10-06.
//

import Foundation
import QuranKit
import SwiftUI

public struct PageGeometryActions: Equatable {
    let id: AnyHashable
    public var word: @MainActor (CGPoint) -> Word?
    public var verse: @MainActor (CGPoint) -> AyahNumber?
    /// The global frame around the ayahs' parts on the page, or `.null` when it shows none of them.
    public var frame: @MainActor ([AyahNumber]) -> CGRect

    public init(
        id: some Hashable,
        word: @escaping (CGPoint) -> Word?,
        verse: @escaping (CGPoint) -> AyahNumber?,
        frame: @escaping ([AyahNumber]) -> CGRect
    ) {
        self.id = id
        self.word = word
        self.verse = verse
        self.frame = frame
    }

    public nonisolated static func == (lhs: PageGeometryActions, rhs: PageGeometryActions) -> Bool {
        return lhs.id == rhs.id
    }
}

private struct PageGeometryActionsPreferenceKey: PreferenceKey {
    static var defaultValue: [PageGeometryActions] = []
    static func reduce(value: inout [PageGeometryActions], nextValue: () -> [PageGeometryActions]) {
        value.append(contentsOf: nextValue())
    }
}

@MainActor
private struct PageGeometryActionsViewModifier: ViewModifier {
    let actions: PageGeometryActions
    @State private var frame: CGRect = .zero

    func body(content: Content) -> some View {
        content
            .preference(key: PageGeometryActionsPreferenceKey.self, value: [actions])
            .onGlobalFrameChanged {
                frame = $0
            }
    }

    func toLocalPoint(_ globalPoint: CGPoint) -> CGPoint {
        CGPoint(
            x: globalPoint.x - frame.minX,
            y: globalPoint.y - frame.minY
        )
    }
}

extension View {
    public func geometryActions(_ actions: PageGeometryActions) -> some View {
        modifier(PageGeometryActionsViewModifier(actions: actions))
    }

    public func collectGeometryActions(_ actions: Binding<[PageGeometryActions]>) -> some View {
        onPreferenceChange(PageGeometryActionsPreferenceKey.self) {
            actions.wrappedValue = $0
        }
    }
}
