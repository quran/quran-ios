//
//  ReaderVerseKeeping.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import SwiftUI
import UIx

/// Reports when the reader's scroll comes to rest, and scrolls rebuilt content back to the reader's
/// verse, such as after switching between single and side-by-side pages.
///
/// Resizing the same list keeps its rows' offset, so it needs no scroll.
private struct ReaderVerseKeepingModifier<ID: Hashable>: ViewModifier {
    let itemToRestore: ID?
    let onScrollEnded: () -> Void
    let onRestored: () -> Void

    func body(content: Content) -> some View {
        ScrollViewReader { scrollView in
            content
                .onScrollDragEnded(perform: onScrollEnded)
                .onAppear {
                    restore(itemToRestore, using: scrollView)
                }
                .onChange(of: itemToRestore) {
                    restore($0, using: scrollView)
                }
        }
    }

    private func restore(_ item: ID?, using scrollView: ScrollViewProxy) {
        guard let item else {
            return
        }
        // Scroll after the list lays out its new content.
        Task { @MainActor in
            await Task.yield()
            scrollView.scrollTo(item, anchor: .top)
            onRestored()
        }
    }
}

extension View {
    /// Scrolls `itemToRestore` to the top when it's set, then calls `onRestored`.
    ///
    /// `onScrollEnded` runs when the reader's scroll comes to rest, to remember their place.
    func keepingReaderVerse(
        itemToRestore: (some Hashable)?,
        onScrollEnded: @escaping () -> Void,
        onRestored: @escaping () -> Void
    ) -> some View {
        modifier(ReaderVerseKeepingModifier(
            itemToRestore: itemToRestore,
            onScrollEnded: onScrollEnded,
            onRestored: onRestored
        ))
    }
}
