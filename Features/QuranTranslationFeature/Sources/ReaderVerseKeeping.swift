//
//  ReaderVerseKeeping.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import NoorUI
import SwiftUI
import UIx

/// Reports when scrolling comes to rest, and scrolls rebuilt content back to the reader's row,
/// such as after switching between single and side-by-side pages.
///
/// Resizing the same list keeps its rows' offset, so it needs no scroll.
private struct ReaderVerseKeepingModifier<ID: Hashable>: ViewModifier {
    let itemToRestore: ID?
    let onScrollSettled: () -> Void
    let onRestored: () -> Void
    @StateObject private var scheduler = QuranScrollScheduler<ID>()

    func body(content: Content) -> some View {
        ScrollViewReader { scrollView in
            content
                // The reader takes over from a restore that hasn't run yet.
                .onScroll(dragBegan: { scheduler.cancel() }, settled: onScrollSettled)
                .onAppear {
                    restore(itemToRestore, using: scrollView)
                }
                .onChange(of: itemToRestore) {
                    restore($0, using: scrollView)
                }
                .onDisappear {
                    scheduler.cancel()
                }
        }
    }

    private func restore(_ item: ID?, using scrollView: ScrollViewProxy) {
        // Scrolls after the list lays out its new content; no item cancels a pending restore.
        scheduler.scroll(to: item) { item in
            scrollView.scrollTo(item, anchor: .top)
            onRestored()
        }
    }
}

extension View {
    /// Scrolls `itemToRestore` to the top when it's set, then calls `onRestored`.
    ///
    /// `onScrollSettled` runs when scrolling comes to rest, whatever moved it, to remember the reader's place.
    func keepingReaderVerse(
        itemToRestore: (some Hashable)?,
        onScrollSettled: @escaping () -> Void,
        onRestored: @escaping () -> Void
    ) -> some View {
        modifier(ReaderVerseKeepingModifier(
            itemToRestore: itemToRestore,
            onScrollSettled: onScrollSettled,
            onRestored: onRestored
        ))
    }
}
