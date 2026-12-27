//
//  ReadingBookmarkRow+Target.swift
//

import NoorUI
import QuranAnnotations

public extension AyahMenuUI.ReadingBookmarkRow {
    /// Titled by its action alone, like "Move here".
    init(_ bookmark: ReadingBookmark, target: ReadingBookmarkTarget, showsNewBadge: Bool = false) {
        let action = ReadingBookmarkTargetAction(bookmark.place, target: target)
        let location: Location = switch (action, bookmark.place) {
        case (.remove, _): .here
        case (_, nil): .unplaced
        case (_, let place?): .elsewhere(place)
        }
        self.init(slot: bookmark.slot, title: action.shortTitle, name: bookmark.name, location: location, showsNewBadge: showsNewBadge)
    }
}
