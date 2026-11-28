//
//  TranslationReaderPositions.swift
//
//
//  Created by Mohamed Afifi on 2026-11-28.
//

import QuranKit

/// The verse at the top of each translation page after the reader scrolled it, so a resized or
/// rebuilt page, such as after switching between single and side-by-side pages, keeps the reader's place.
///
/// Positions are kept by verse rather than by offset, because the text reflows at a new width.
/// A page's position is forgotten once the reader leaves it, so returning to it later starts at its top.
@MainActor
public final class TranslationReaderPositions {
    // MARK: Lifecycle

    public nonisolated init() {}

    // MARK: Internal

    func verse(on page: Page) -> AyahNumber? {
        verses[page]
    }

    func setVerse(_ verse: AyahNumber?, on page: Page) {
        verses[page] = verse
    }

    func visiblePagesChanged(to pages: [Page]) {
        verses = verses.filter { pages.contains($0.key) }
    }

    // MARK: Private

    private var verses: [Page: AyahNumber] = [:]
}
