//
//  LikelyReadingBookmark.swift
//

import Combine
import Foundation
import QuranAnnotations
import QuranKit

/// The reading bookmark last used, in memory only: the one the Quran opened from, or the reader last set, moved or
/// cleared. When the Quran opens from anywhere else, it's the one just added in Bookmarks, or else the first one
/// suggested there, so reading past another bookmark doesn't switch to it.
@MainActor
public final class LikelyReadingBookmark: ObservableObject {
    // MARK: Lifecycle

    /// Nonisolated so the app's dependency container can create it.
    public nonisolated init() {}

    // MARK: Public

    public struct UndoPoint {
        fileprivate let lastUsed: ReadingBookmarkSlot?
        fileprivate let justAdded: ReadingBookmarkSlot?
        fileprivate let session: Int
    }

    @Published public private(set) var lastUsed: ReadingBookmarkSlot?

    /// Take it before the change saves.
    public var undoPoint: UndoPoint {
        UndoPoint(lastUsed: lastUsed, justAdded: justAdded, session: session)
    }

    /// - Parameter slot: The reading bookmark the Quran opened from, or nil when it opened from anywhere else.
    public func quranOpened(at place: ReadingBookmarkPlace, from slot: ReadingBookmarkSlot?) {
        openedAt = place
        openedSpread = nil
        if let slot {
            forgetJustAdded(slot)
        }
        startSession(lastUsed: slot ?? justAdded)
    }

    /// The Quran opens at one page and shows a spread only once laid out, so a guess is made again from both pages.
    public func pagesShown(_ pages: [Page]) {
        guard openedSpread == nil, pages.count > 1, case .page(let page) = openedAt, pages.contains(page) else {
            return
        }
        openedSpread = pages.sorted()
        if isGuess {
            updateLastUsed(nil)
        }
    }

    public func bookmarksChanged(to bookmarks: ReadingBookmarks) {
        let isFirstLoad = self.bookmarks == nil
        self.bookmarks = bookmarks
        var slot = lastUsed
        if let added = justAdded, !applyPendingSaves(to: bookmarks)[added].isNamedOnly {
            justAdded = nil
            // Another device placed or deleted it before the Quran opened.
            if isFirstLoad, slot == added {
                slot = nil
            }
        }
        updateLastUsed(slot)
    }

    /// For a bookmark added without a place. The Quran suggests it from the next time it opens until it's placed or
    /// deleted, and a reader that's already open keeps its own.
    public func added(_ bookmark: ReadingBookmark) {
        recordSave(of: bookmark)
        justAdded = bookmark.slot
    }

    /// For a bookmark that got a place outside the reader, so it's no longer one just added.
    public func forgetJustAdded(_ slot: ReadingBookmarkSlot) {
        if justAdded == slot {
            justAdded = nil
        }
    }

    /// For a bookmark picked in the reader without changing it.
    public func use(_ slot: ReadingBookmarkSlot) {
        isGuess = false
        updateLastUsed(slot)
    }

    /// A cleared bookmark stays the last used, so tapping again puts it back rather than moving another one.
    public func saved(_ bookmark: ReadingBookmark) {
        record(bookmark)
        updateLastUsed(bookmark.slot)
    }

    public func deleted(_ bookmark: ReadingBookmark) {
        forgetJustAdded(bookmark.slot)
        recordSave(of: bookmark)
        clearedHere.remove(bookmark.slot)
        updateLastUsed(lastUsed == bookmark.slot ? nil : lastUsed)
    }

    /// Ignored once the Quran opens again or the person signs out: a toast can outlive the reader that showed it.
    public func undone(_ bookmark: ReadingBookmark, to point: UndoPoint) {
        guard point.session == session else {
            return
        }
        record(bookmark)
        if point.justAdded == bookmark.slot, bookmark.place == nil {
            justAdded = bookmark.slot
        }
        updateLastUsed(point.lastUsed)
    }

    public func signedOut() {
        justAdded = nil
        startSession(lastUsed: nil)
    }

    // MARK: Private

    private struct Save {
        let bookmark: ReadingBookmark
        let replacedModifiedOn: Date?

        /// Another device's clock can be ahead, so the bookmark this save replaced can look newer.
        func isPending(in bookmarks: ReadingBookmarks) -> Bool {
            let observed = bookmarks[bookmark.slot].modifiedOn
            return observed < bookmark.modifiedOn || (observed == replacedModifiedOn && observed != bookmark.modifiedOn)
        }
    }

    private var session = 0
    private var justAdded: ReadingBookmarkSlot?
    private var openedAt: ReadingBookmarkPlace?
    private var openedSpread: [Page]?
    /// Whether `lastUsed` is the first suggestion, not a bookmark the person used.
    private var isGuess = false
    /// Nil until they load.
    private var bookmarks: ReadingBookmarks?
    /// The saves made here that `bookmarks` doesn't show yet.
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
        } else {
            forgetJustAdded(bookmark.slot)
        }
    }

    private func recordSave(of bookmark: ReadingBookmark) {
        pendingSaves[bookmark.slot] = Save(
            bookmark: bookmark,
            replacedModifiedOn: bookmarks?[bookmark.slot].modifiedOn
        )
    }

    /// Drops the saves `bookmarks` shows, and draws the rest over it.
    private func applyPendingSaves(to bookmarks: ReadingBookmarks) -> ReadingBookmarks {
        pendingSaves = pendingSaves.filter { $0.value.isPending(in: bookmarks) }
        return pendingSaves.values.reduce(bookmarks) { $0.replacing($1.bookmark) }
    }

    private func updateLastUsed(_ slot: ReadingBookmarkSlot?) {
        var slot = slot
        if let bookmarks {
            let current = applyPendingSaves(to: bookmarks)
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

private extension ReadingBookmark {
    var isNamedOnly: Bool {
        name != nil && place == nil
    }
}
