//
//  TranslationReaderPositions.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import QuranKit

/// The row at the top of each translation page after scrolling settled, so a rebuilt page, such as
/// after switching between single and side-by-side pages, keeps the reader's place.
///
/// Positions are kept by row rather than by offset, because the text reflows at a new width.
/// A page's position is forgotten once the reader leaves it, so returning to it later starts at its top.
@MainActor
final class TranslationReaderPositions {
    // MARK: Lifecycle

    nonisolated init() {}

    // MARK: Internal

    func item(on page: Page) -> TranslationItemId? {
        items[page]
    }

    /// Saves `item` for `page`, unless the reader already left it, such as a late settle while it leaves.
    func setItem(_ item: TranslationItemId?, on page: Page) {
        if let visiblePages, !visiblePages.contains(page) {
            return
        }
        items[page] = item
    }

    func visiblePagesChanged(to pages: [Page]) {
        visiblePages = pages
        items = items.filter { pages.contains($0.key) }
    }

    func removeAll() {
        items = [:]
    }

    // MARK: Private

    private var items: [Page: TranslationItemId] = [:]
    /// Unknown until the reader's pages first change, so every page counts until then.
    private var visiblePages: [Page]?
}
