#if QURAN_SYNC
//
//  LikelyReadingBookmark.swift
//

import Combine
import QuranAnnotations

/// Picks the reading bookmark the reader offers first, so one tap moves it.
///
/// A reading saved exactly where the reader acts comes first, so it can be removed in one tap: the chosen one if it's
/// there, else the most recent there. Otherwise, in order: the reading chosen in this launch (opened from, or last
/// set, moved, or removed in the reader), else the one placed or moved most recently, else teal. Opening the Quran from
/// elsewhere ends the choice. Memory only, like Android.
@MainActor
public final class LikelyReadingBookmark: ObservableObject {
    // MARK: Lifecycle

    /// Nonisolated so the app's dependency container can create it.
    public nonisolated init() {}

    // MARK: Public

    /// The reading the person is on in this launch, until they open the Quran from elsewhere.
    @Published public private(set) var chosenSlot: ReadingBookmarkSlot?

    /// Records how the Quran opened: from `slot`'s reading bookmark, or from anywhere else when it's nil.
    public func quranOpened(from slot: ReadingBookmarkSlot?) {
        chosenSlot = slot
    }

    /// A removed reading stays likely, so tapping again puts it back rather than moving another reading.
    public func choose(_ slot: ReadingBookmarkSlot) {
        chosenSlot = slot
    }

    /// Puts back the reading chosen before a change that's undone, or none when nothing was.
    public func restoreChoice(_ slot: ReadingBookmarkSlot?) {
        chosenSlot = slot
    }

    /// `here` holds the exact placements the reader acts on: a page bookmark doesn't count for an ayah on that page,
    /// nor an ayah bookmark for its page. A reading saved here only shows first; it doesn't become the chosen one.
    public func slot(among bookmarks: [PlacedReadingBookmark], here: [PlacedReadingBookmark.Placement] = []) -> ReadingBookmarkSlot {
        let savedHere = bookmarks.filter { here.contains($0.placement) }
        if let chosenSlot, savedHere.contains(where: { $0.slot == chosenSlot }) {
            return chosenSlot
        }
        if let mostRecentHere = PlacedReadingBookmark.sortedByDate(savedHere).first {
            return mostRecentHere.slot
        }
        return chosenSlot ?? PlacedReadingBookmark.sortedByDate(bookmarks).first?.slot ?? .teal
    }
}
#endif
