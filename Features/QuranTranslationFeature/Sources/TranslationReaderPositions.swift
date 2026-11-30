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
public final class TranslationReaderPositions {
    // MARK: Lifecycle

    public nonisolated init() {}

    // MARK: Internal

    func item(on page: Page) -> TranslationItemId? {
        items[page]
    }

    func setItem(_ item: TranslationItemId?, on page: Page) {
        items[page] = item
    }

    func visiblePagesChanged(to pages: [Page]) {
        items = items.filter { pages.contains($0.key) }
    }

    func removeAll() {
        items = [:]
    }

    // MARK: Private

    private var items: [Page: TranslationItemId] = [:]
}
