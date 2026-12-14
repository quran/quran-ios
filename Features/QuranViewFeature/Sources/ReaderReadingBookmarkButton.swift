#if QURAN_SYNC
//
//  ReaderReadingBookmarkButton.swift
//

import NoorUI
import QuranAnnotations
import ReadingBookmarkMenuFeature

/// The reader's reading bookmark button for the pages on screen, in its own bar and in the rail.
///
/// A tap sets, moves, or removes the likely reading. A long press offers the same for the other two readings,
/// and the list of every reading bookmark.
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
        let likely = Self.slot(likelySlot, in: bookmarks)
        let likelyAction = ReadingBookmarkTargetAction(likely.placement, target: target)
        slot = likelySlot
        isHere = likelyAction == .remove
        title = likelyAction.title(name: ReadingBookmarkTargetAction.likelyName(likely.name))
        self.target = target

        let others = ReadingBookmarkSlot.allCases.filter { $0 != likelySlot }.map { slot in
            let other = Self.slot(slot, in: bookmarks)
            let action = ReadingBookmarkTargetAction(other.placement, target: target)
            return MenuItem.toggle(slot, title: action.title(name: other.displayName), isDestructive: action == .remove)
        }
        let removal = isHere ? [MenuItem.toggle(likelySlot, title: title, isDestructive: true)] : []
        menu = [others, removal, [.showAll]].filter { !$0.isEmpty }
    }

    // MARK: Internal

    /// The likely reading, which a tap acts on.
    let slot: ReadingBookmarkSlot
    /// Whether the likely reading is on the pages on screen, so the ribbon fills and a tap removes it.
    let isHere: Bool
    /// What a tap does, like "Move Teal here", which is also the button's VoiceOver label.
    let title: String
    let target: ReadingBookmarkTarget
    /// The long-press menu's sections.
    let menu: [[MenuItem]]

    // MARK: Private

    private struct Slot: ReadingBookmarkDisplayable {
        let slot: ReadingBookmarkSlot
        let name: String?
        let placement: ReadingBookmark.Placement
    }

    private static func slot(_ slot: ReadingBookmarkSlot, in bookmarks: [ReadingBookmark]) -> Slot {
        let bookmark = bookmarks.first { $0.slot == slot }
        return Slot(slot: slot, name: bookmark?.name, placement: bookmark?.placement ?? .unplaced)
    }
}
#endif
