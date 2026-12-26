//
//  LikelyReadingBookmark.swift
//

import Combine
import QuranAnnotations

/// Remembers the reading bookmark last used, which `ReadingBookmarks` needs to suggest the one a tap acts on.
/// Memory only, like Android.
///
/// It's the one the Quran opened from, or the reader last set, moved or cleared. When the Quran opens from anywhere
/// else, it's the first one suggested there, so reading past another bookmark doesn't switch to it.
@MainActor
public final class LikelyReadingBookmark: ObservableObject {
    // MARK: Lifecycle

    /// Nonisolated so the app's dependency container can create it.
    public nonisolated init() {}

    // MARK: Public

    @Published public private(set) var lastUsed: ReadingBookmarkSlot?

    /// - Parameter slot: The reading bookmark the Quran opened from, or nil when it opened from anywhere else.
    public func quranOpened(at placement: PlacedReadingBookmark.Placement, from slot: ReadingBookmarkSlot?) {
        openedAt = placement
        bookmarks = nil
        savedHere = [:]
        lastUsed = slot
    }

    /// Takes what the open reader observes, once loaded and after every change.
    public func bookmarksChanged(to bookmarks: ReadingBookmarks) {
        self.bookmarks = bookmarks
        updateLastUsed(lastUsed)
    }

    /// For a bookmark picked in the reader without changing it.
    public func use(_ slot: ReadingBookmarkSlot) {
        updateLastUsed(slot)
    }

    /// Records `bookmark` as the reader set, moved or cleared it. A cleared one stays the last used, so tapping again
    /// puts it back rather than moving another one.
    public func saved(_ bookmark: ReadingBookmark) {
        savedHere[bookmark.slot] = bookmark
        updateLastUsed(bookmark.slot)
    }

    /// Records `bookmark` as Undo saved it, and puts back the `lastUsed` from before the change.
    public func undone(_ bookmark: ReadingBookmark, lastUsed: ReadingBookmarkSlot?) {
        savedHere[bookmark.slot] = bookmark
        updateLastUsed(lastUsed)
    }

    public func signedOut() {
        bookmarks = nil
        savedHere = [:]
        lastUsed = nil
    }

    // MARK: Private

    private var openedAt: PlacedReadingBookmark.Placement?
    /// The latest observed, or nil until they load.
    private var bookmarks: ReadingBookmarks?
    /// The reader's own saves that `bookmarks` doesn't show yet, and its clears that left a slot unused.
    private var savedHere: [ReadingBookmarkSlot: ReadingBookmark] = [:]

    private func updateLastUsed(_ slot: ReadingBookmarkSlot?) {
        var slot = slot
        if let bookmarks {
            savedHere = savedHere.filter { isPending($0.value, in: bookmarks) }
            // Deleted, or cleared or deleted on another device.
            if let used = slot, bookmarks.slotsToAdd.contains(used), savedHere[used] == nil {
                slot = nil
            }
            slot = slot ?? firstSuggestion(in: bookmarks)
        }
        if slot != lastUsed {
            lastUsed = slot
        }
    }

    private func isPending(_ saved: ReadingBookmark, in bookmarks: ReadingBookmarks) -> Bool {
        let isObserved = bookmarks[saved.slot].modifiedOn >= saved.modifiedOn
        let isStillUnused = saved.placement == .unplaced && bookmarks.slotsToAdd.contains(saved.slot)
        return !isObserved || isStillUnused
    }

    /// Asked with where the Quran opened, not the page reached since.
    private func firstSuggestion(in bookmarks: ReadingBookmarks) -> ReadingBookmarkSlot? {
        let suggested: ReadingBookmark
        switch openedAt {
        case .ayah(let ayah) where ayah.quran == bookmarks.quran:
            suggested = bookmarks.suggested(ayah: ayah, lastUsed: nil)
        case .page(let page) where page.quran == bookmarks.quran:
            suggested = bookmarks.suggested(pages: [page], lastUsed: nil)
        default:
            // Nothing opened yet, or a reader still open in another mushaf.
            return nil
        }
        return suggested.placement == .unplaced ? nil : suggested.slot
    }
}
