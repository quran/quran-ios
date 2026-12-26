//
//  LikelyReadingBookmark.swift
//

import Combine
import Foundation
import QuranAnnotations
import QuranKit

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

    /// The last used bookmark before a change, for its Undo.
    public struct UndoPoint {
        fileprivate let lastUsed: ReadingBookmarkSlot?
        fileprivate let session: Int
    }

    @Published public private(set) var lastUsed: ReadingBookmarkSlot?

    /// Take it before the change saves.
    public var undoPoint: UndoPoint {
        UndoPoint(lastUsed: lastUsed, session: session)
    }

    /// - Parameter slot: The reading bookmark the Quran opened from, or nil when it opened from anywhere else.
    public func quranOpened(at place: ReadingBookmarkPlace, from slot: ReadingBookmarkSlot?) {
        openedAt = place
        openedSpread = nil
        startSession(lastUsed: slot)
    }

    /// Takes the pages the open reader shows. A Quran opened at a page can show it in a spread of two, known only once
    /// it's laid out, so a guess made from the page alone is made again from both.
    public func pagesShown(_ pages: [Page]) {
        guard openedSpread == nil, pages.count > 1, case .page(let page) = openedAt, pages.contains(page) else {
            return
        }
        openedSpread = pages.sorted()
        if isGuess {
            updateLastUsed(nil)
        }
    }

    /// Takes what the open reader observes, once loaded and after every change.
    public func bookmarksChanged(to bookmarks: ReadingBookmarks) {
        self.bookmarks = bookmarks
        updateLastUsed(lastUsed)
    }

    /// For a bookmark picked in the reader without changing it.
    public func use(_ slot: ReadingBookmarkSlot) {
        isGuess = false
        updateLastUsed(slot)
    }

    /// Records `bookmark` as the reader set, moved or cleared it. A cleared one stays the last used, so tapping again
    /// puts it back rather than moving another one.
    public func saved(_ bookmark: ReadingBookmark) {
        record(bookmark)
        updateLastUsed(bookmark.slot)
    }

    /// Records `bookmark` as the person deleted it, which stops it being the last used.
    public func deleted(_ bookmark: ReadingBookmark) {
        recordSave(of: bookmark)
        clearedHere.remove(bookmark.slot)
        updateLastUsed(lastUsed == bookmark.slot ? nil : lastUsed)
    }

    /// Records `bookmark` as Undo saved it, and puts back the last used from before the change, unless the Quran opened
    /// again or the person signed out since: a toast can outlive the reader that showed it.
    public func undone(_ bookmark: ReadingBookmark, to point: UndoPoint) {
        guard point.session == session else {
            return
        }
        record(bookmark)
        updateLastUsed(point.lastUsed)
    }

    public func signedOut() {
        startSession(lastUsed: nil)
    }

    // MARK: Private

    private struct Save {
        let bookmark: ReadingBookmark
        /// When the bookmark it replaced changed, as last observed.
        let replacedModifiedOn: Date?

        /// Whether `bookmarks` is from before the save. Another device's clock can be ahead, so the bookmark it replaced
        /// can look newer.
        func isPending(in bookmarks: ReadingBookmarks) -> Bool {
            let observed = bookmarks[bookmark.slot].modifiedOn
            return observed < bookmark.modifiedOn || (observed == replacedModifiedOn && observed != bookmark.modifiedOn)
        }
    }

    /// Changes when the Quran opens or the person signs out.
    private var session = 0
    private var openedAt: ReadingBookmarkPlace?
    /// The pages shown together with the one the Quran opened at, once a spread shows it.
    private var openedSpread: [Page]?
    /// Whether `lastUsed` is the first suggestion, not a bookmark the person used.
    private var isGuess = false
    /// The latest observed, or nil until they load.
    private var bookmarks: ReadingBookmarks?
    /// The reader's own saves that `bookmarks` doesn't show yet.
    private var pendingSaves: [ReadingBookmarkSlot: Save] = [:]
    /// The slots the reader cleared that are still unused.
    private var clearedHere: Set<ReadingBookmarkSlot> = []

    private func startSession(lastUsed slot: ReadingBookmarkSlot?) {
        session += 1
        bookmarks = nil
        pendingSaves = [:]
        clearedHere = []
        isGuess = false
        lastUsed = slot
    }

    private func record(_ bookmark: ReadingBookmark) {
        isGuess = false
        recordSave(of: bookmark)
        if bookmark.place == nil {
            clearedHere.insert(bookmark.slot)
        }
    }

    private func recordSave(of bookmark: ReadingBookmark) {
        pendingSaves[bookmark.slot] = Save(bookmark: bookmark, replacedModifiedOn: bookmarks?[bookmark.slot].modifiedOn)
    }

    private func updateLastUsed(_ slot: ReadingBookmarkSlot?) {
        var slot = slot
        if let bookmarks {
            pendingSaves = pendingSaves.filter { $0.value.isPending(in: bookmarks) }
            let current = pendingSaves.values.reduce(bookmarks) { $0.replacing($1.bookmark) }
            clearedHere.formIntersection(current.slotsToAdd)
            // Deleted, or cleared or deleted on another device.
            if let used = slot, current.slotsToAdd.contains(used), !clearedHere.contains(used) {
                slot = nil
            }
            if slot == nil {
                slot = firstSuggestion(in: current)
                isGuess = slot != nil
            }
        }
        if slot != lastUsed {
            lastUsed = slot
        }
    }

    /// Asked with where the Quran opened, not the page reached since.
    private func firstSuggestion(in bookmarks: ReadingBookmarks) -> ReadingBookmarkSlot? {
        let suggested: ReadingBookmark
        switch openedAt {
        case .ayah(let ayah) where ayah.quran == bookmarks.quran:
            suggested = bookmarks.suggested(ayah: ayah, lastUsed: nil)
        case .page(let page) where page.quran == bookmarks.quran:
            suggested = bookmarks.suggested(pages: openedSpread ?? [page], lastUsed: nil)
        default:
            // Nothing opened yet, or a reader still open in another mushaf.
            return nil
        }
        return suggested.place == nil ? nil : suggested.slot
    }
}
