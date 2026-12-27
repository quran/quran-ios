//
//  ReadingBookmarks.swift
//

import MobileCore
import QuranAnnotations
import QuranKit

/// The reading bookmarks at one moment, read in `quran`, and MobileCore's rules about them.
public struct ReadingBookmarks: Equatable, Sendable {
    // MARK: Lifecycle

    /// Takes at most one bookmark per slot; a missing one was never saved.
    public init(_ bookmarks: [ReadingBookmark], quran: Quran) {
        self.quran = quran
        shared = MobileSyncReadingBookmarks(bookmarks.map(MobileSyncReadingBookmark.init), mushaf: quran.mobileSyncMushaf)
        all = shared.all.map { ReadingBookmark($0, quran: quran) }
    }

    // MARK: Public

    public let quran: Quran

    /// All three as teal, red, orange. One that was never saved has an empty `id` and the oldest date.
    public let all: [ReadingBookmark]

    /// Those with a name or a place, or an empty teal when there are none.
    public var enabled: [ReadingBookmark] {
        shared.enabled.map { self[ReadingBookmarkSlot($0.slot)] }
    }

    /// The colors a new bookmark can take: those without a name or a place.
    public var slotsToAdd: [ReadingBookmarkSlot] {
        shared.slotsToAdd.map(ReadingBookmarkSlot.init)
    }

    public var placed: [PlacedReadingBookmark] {
        all.compactMap(PlacedReadingBookmark.init)
    }

    /// Whether no bookmark but `slot`'s has a name or a place, or was just cleared. The reader keeps the one it just
    /// cleared as `lastUsed`, and it counts as in use until the reader closes, so the next tap can't change another.
    public func isOnlyOneInUse(_ slot: ReadingBookmarkSlot, lastUsed: ReadingBookmarkSlot?) -> Bool {
        let unused = slotsToAdd.filter { $0 != lastUsed }
        return all.allSatisfy { $0.slot == slot || unused.contains($0.slot) }
    }

    public subscript(slot: ReadingBookmarkSlot) -> ReadingBookmark {
        guard let bookmark = all.first(where: { $0.slot == slot }) else {
            preconditionFailure("MobileCore returns every slot")
        }
        return bookmark
    }

    /// One already on `pages`, or else `lastUsed`'s, even when it's empty, or else a guess from the first page.
    public func suggested(pages: [Page], lastUsed: ReadingBookmarkSlot?) -> ReadingBookmark {
        let suggested = shared.suggested(pages: pages.map(\.pageNumber), lastUsed: lastUsed?.mobileSyncSlot)
        return self[ReadingBookmarkSlot(suggested.slot)]
    }

    public func suggested(ayah: AyahNumber, lastUsed: ReadingBookmarkSlot?) -> ReadingBookmark {
        let suggested = shared.suggested(sura: ayah.sura.suraNumber, ayah: ayah.ayah, lastUsed: lastUsed?.mobileSyncSlot)
        return self[ReadingBookmarkSlot(suggested.slot)]
    }

    public func replacing(_ bookmark: ReadingBookmark) -> Self {
        Self(all.map { $0.slot == bookmark.slot ? bookmark : $0 }, quran: quran)
    }

    // MARK: Private

    private let shared: MobileSyncReadingBookmarks
}
