#if QURAN_SYNC
//
//  LikelyReadingBookmark.swift
//

import Combine
import QuranAnnotations

/// Picks the reading bookmark the reader offers first, so one tap moves it.
///
/// In order: the reading the person is on in this launch, which is the one they opened the Quran from (a reading
/// bookmark row, ribbon, or underline) or last set, moved, or removed in the reader; else the reading placed most
/// recently; else the first slot. Opening the Quran from anywhere else ends the first.
///
/// Like Android's, it's kept in memory only, so a new launch starts from the reading placed most recently.
@MainActor
public final class LikelyReadingBookmark: ObservableObject {
    // MARK: Lifecycle

    public init() {}

    // MARK: Public

    public static let shared = LikelyReadingBookmark()

    /// The reading the person is on in this launch, until they open the Quran from elsewhere.
    @Published public private(set) var chosenSlot: ReadingBookmarkSlot?

    /// Records how the Quran opened: from `slot`'s reading bookmark, or from anywhere else when it's nil.
    public func quranOpened(from slot: ReadingBookmarkSlot?) {
        chosenSlot = slot
    }

    /// Records that the person opened, set, moved, or removed `slot`'s reading bookmark in the reader.
    ///
    /// A removed reading stays the likely one, so tapping again puts it back rather than moving another reading.
    public func choose(_ slot: ReadingBookmarkSlot) {
        chosenSlot = slot
    }

    /// The likely reading among `bookmarks`, the placed ones.
    public func slot(among bookmarks: [PlacedReadingBookmark]) -> ReadingBookmarkSlot {
        chosenSlot ?? PlacedReadingBookmark.sortedByDate(bookmarks).first?.slot ?? .teal
    }
}
#endif
