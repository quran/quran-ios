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
/// A tap sets, moves, or removes the likely reading. A long press offers the same for the other two readings,
/// the list of every reading bookmark, and removing the likely reading when it's here.
struct ReaderReadingBookmarkButton: Equatable {
    enum MenuItem: Equatable {
        /// Sets, moves, or removes a reading at the pages on screen.
        case toggle(ReadingBookmarkSlot, title: String, isDestructive: Bool)
        /// Opens the list of every reading bookmark.
        case showAll
    }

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

        // Beside each other, every reading goes by its name or its color.
        let others = ReadingBookmarkSlot.allCases.filter { $0 != likelySlot }.map { slot in
            let other = bookmarks.readingBookmark(in: slot)
            let action = ReadingBookmarkTargetAction(other.placement, target: target)
            return MenuItem.toggle(slot, title: action.title(for: other, naming: .distinct), isDestructive: action == .remove)
        }
        let removal = isHere
            ? [MenuItem.toggle(likelySlot, title: likelyAction.title(for: likely, naming: .distinct), isDestructive: true)]
            : []
        menu = [others, [.showAll], removal].filter { !$0.isEmpty }
    }

    /// A disabled button while the bookmarks load, since a tap can't tell yet whether it moves a bookmark.
    init(loadingAt target: ReadingBookmarkTarget, likelySlot: ReadingBookmarkSlot) {
        slot = likelySlot
        isEnabled = false
        isHere = false
        title = l("ayah.menu.reading-bookmark.title")
        accessibilityValue = nil
        self.target = target
        menu = []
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
    /// The long-press menu's sections: the other readings, the list, then removing the likely reading when it's here.
    let menu: [[MenuItem]]
}
#endif
