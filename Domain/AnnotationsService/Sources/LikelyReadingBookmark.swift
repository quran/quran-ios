#if QURAN_SYNC
//
//  LikelyReadingBookmark.swift
//

import Combine
import QuranAnnotations

/// Picks the reading bookmark the reader offers first, so one tap moves it.
///
/// In order: the reading chosen in this launch (opened from, or last set, moved, or removed in the reader), else the
/// one placed or moved most recently, else teal. Opening the Quran from elsewhere ends the choice. Memory only, like
/// Android.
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

    /// Records that the person acted on `slot`'s reading bookmark in the reader.
    ///
    /// A removed reading stays likely, so tapping again puts it back rather than moving another reading.
    public func choose(_ slot: ReadingBookmarkSlot) {
        chosenSlot = slot
    }

    /// Puts back the reading chosen before a change that's undone, or none when nothing was.
    public func restoreChoice(_ slot: ReadingBookmarkSlot?) {
        chosenSlot = slot
    }

    /// The likely reading among `bookmarks`, the placed ones.
    public func slot(among bookmarks: [PlacedReadingBookmark]) -> ReadingBookmarkSlot {
        chosenSlot ?? PlacedReadingBookmark.sortedByDate(bookmarks).first?.slot ?? .teal
    }
}
#endif
