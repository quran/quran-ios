//
//  ReaderReadingBookmarkButton.swift
//

import AnnotationsService
import FeaturesSupport
import Localization
import NoorUI
import QuranAnnotations

/// The reader's reading bookmark button for the pages on screen, in its own bar and in the rail.
struct ReaderReadingBookmarkButton: Equatable {
    enum Tap: Equatable {
        /// Sets, moves or clears the bookmark at once.
        case change(ReadingBookmark, ReadingBookmarkTarget)
        /// Opens the popover, since more than one bookmark is in use, counting one just cleared.
        case choices
    }

    // MARK: Lifecycle

    /// - Parameter bookmark: The likely reading, one of `bookmarks`.
    init(
        _ bookmark: ReadingBookmark,
        in bookmarks: ReadingBookmarks,
        lastUsed: ReadingBookmarkSlot?,
        target: ReadingBookmarkTarget
    ) {
        let action = ReadingBookmarkTargetAction(bookmark.place, target: target)
        slot = bookmark.slot
        isHere = action == .clear
        self.action = action
        accessibilityValue = AyahMenuUI.ReadingBookmarkRow(bookmark, target: target).nameAndLocationAccessibilityText
        if bookmarks.isOnlyOneInUse(bookmark.slot, lastUsed: lastUsed) {
            tap = .change(bookmark, target)
            accessibilityHint = action.accessibilityHint
            menuTitle = action.title(for: bookmark)
        } else {
            tap = .choices
            accessibilityHint = l("bookmarks.reading.choices.hint")
            menuTitle = l("ayah.menu.reading-bookmark.title")
        }
    }

    /// A disabled button while the bookmarks load, since a tap can't tell yet what it would change.
    init(loading slot: ReadingBookmarkSlot) {
        self.slot = slot
        isHere = false
        action = nil
        tap = nil
        accessibilityValue = nil
        accessibilityHint = nil
        menuTitle = l("ayah.menu.reading-bookmark.title")
    }

    // MARK: Internal

    /// The likely reading, which a tap or the popover acts on.
    let slot: ReadingBookmarkSlot
    /// Whether the likely reading is on the pages on screen, so the ribbon fills.
    let isHere: Bool
    /// What a tap, or the popover's button, does to the likely reading.
    let action: ReadingBookmarkTargetAction?
    /// Keeps the bookmark as drawn, so a sync before the tap can't change what it does. Nil while they load.
    let tap: Tap?
    /// Which reading and where, like "Teal, at Page 21", for VoiceOver.
    let accessibilityValue: String?
    let accessibilityHint: String?
    /// In the bar's overflow menu, which shows no place or hint.
    let menuTitle: String

    var isEnabled: Bool { tap != nil }
}
