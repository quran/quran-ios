#if QURAN_SYNC
//
//  ReaderReadingBookmarkButton.swift
//

import FeaturesSupport
import Localization
import NoorUI
import QuranAnnotations

/// The reader's reading bookmark button for the pages on screen, in its own bar and in the rail.
///
/// A tap sets, moves, or removes the likely reading. A long press opens the list of every reading bookmark.
struct ReaderReadingBookmarkButton: Equatable {
    // MARK: Lifecycle

    /// - Parameters:
    ///   - likelySlot: The reading a tap acts on.
    ///   - bookmarks: Every slot.
    ///   - target: The pages on screen.
    init(likelySlot: ReadingBookmarkSlot, bookmarks: [ReadingBookmark], target: ReadingBookmarkTarget) {
        let likely = bookmarks.readingBookmark(in: likelySlot)
        let likelyAction = ReadingBookmarkTargetAction(likely.placement, target: target)
        slot = likelySlot
        isEnabled = true
        isHere = likelyAction == .remove
        title = likelyAction.title(for: likely, naming: .likely)
        accessibilityValue = likely.displayName
        self.target = target
    }

    /// A disabled button while the bookmarks load, since a tap can't tell yet whether it moves a bookmark.
    init(loadingAt target: ReadingBookmarkTarget, likelySlot: ReadingBookmarkSlot) {
        slot = likelySlot
        isEnabled = false
        isHere = false
        title = l("ayah.menu.reading-bookmark.title")
        accessibilityValue = nil
        self.target = target
    }

    // MARK: Internal

    /// The likely reading, which a tap acts on.
    let slot: ReadingBookmarkSlot
    /// Whether the bookmarks have loaded, so a tap can act.
    let isEnabled: Bool
    /// Whether the likely reading is on the pages on screen, so the ribbon fills and a tap removes it.
    let isHere: Bool
    /// What a tap does, like "Move Teal Here", which is also the button's VoiceOver label.
    let title: String
    /// The likely reading's name, or its color when it has none, for VoiceOver.
    let accessibilityValue: String?
    let target: ReadingBookmarkTarget
}
#endif
