#if QURAN_SYNC
//
//  ReadingBookmarkRow+Target.swift
//

import NoorUI
import QuranAnnotations

public extension AyahMenuUI.ReadingBookmarkRow {
    /// The reading bookmark button for `bookmark` acting at `target`: its action alone, like "Move here", and where
    /// the bookmark is.
    init(_ bookmark: ReadingBookmark, target: ReadingBookmarkTarget, showsNewBadge: Bool = false) {
        let action = ReadingBookmarkTargetAction(bookmark.placement, target: target)
        let location: Location = switch (action, bookmark.placement) {
        case (.remove, _): .here
        case (_, .unplaced): .unplaced
        case (_, .ayah(let ayah)): .elsewhere(.ayah(ayah))
        case (_, .page(let page)): .elsewhere(.page(page))
        }
        self.init(slot: bookmark.slot, title: action.shortTitle, name: bookmark.name, location: location, showsNewBadge: showsNewBadge)
    }
}
#endif
