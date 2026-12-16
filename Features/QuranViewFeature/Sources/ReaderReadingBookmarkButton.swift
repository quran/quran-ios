#if QURAN_SYNC
//
//  ReaderReadingBookmarkButton.swift
//

import FeaturesSupport
import NoorUI
import QuranAnnotations

/// The reader's reading bookmark button for the pages on screen, in its own bar and in the rail. It shows the likely
/// reading's ribbon and opens a popover to set, move, or remove it.
struct ReaderReadingBookmarkButton: Equatable {
    // MARK: Lifecycle

    init(likelySlot: ReadingBookmarkSlot, bookmarks: [ReadingBookmark], target: ReadingBookmarkTarget) {
        let likely = bookmarks.readingBookmark(in: likelySlot)
        let action = ReadingBookmarkTargetAction(likely.placement, target: target)
        slot = likelySlot
        isEnabled = true
        isHere = action == .remove
        self.action = action
        accessibilityValue = AyahMenuUI.ReadingBookmarkRow(likely, target: target).nameAndLocationAccessibilityText
    }

    /// A disabled button while the bookmarks load, since its popover can't tell yet whether it moves a bookmark.
    init(loadingAt target: ReadingBookmarkTarget, likelySlot: ReadingBookmarkSlot) {
        slot = likelySlot
        isEnabled = false
        isHere = false
        action = nil
        accessibilityValue = nil
    }

    // MARK: Internal

    /// The likely reading, which the popover acts on.
    let slot: ReadingBookmarkSlot
    /// Whether the bookmarks have loaded, so the popover can act.
    let isEnabled: Bool
    /// Whether the likely reading is on the pages on screen, so the ribbon fills and the popover removes it.
    let isHere: Bool
    /// What the popover's button does to the likely reading, or nil while the bookmarks load.
    let action: ReadingBookmarkTargetAction?
    /// Which reading and where, like "Teal, at Page 21", for VoiceOver.
    let accessibilityValue: String?
}
#endif
