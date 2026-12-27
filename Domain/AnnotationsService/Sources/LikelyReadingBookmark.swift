//
//  LikelyReadingBookmark.swift
//

import Combine
import QuranAnnotations
import QuranKit

/// The reading bookmark last used, in memory only: the one the Quran opened from, or the reader last set, moved or
/// cleared. When the Quran opens from anywhere else, it's the one just added in Bookmarks, or else the first one
/// suggested there, so reading past another bookmark doesn't switch to it. After that only the person changes it, not a
/// sync.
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
            guess()
        }
    }

    public func bookmarksChanged(to bookmarks: ReadingBookmarks) {
        // Another device can have placed or deleted it before the Quran opened.
        if self.bookmarks == nil, let added = justAdded, !bookmarks[added].isNamedOnly {
            justAdded = nil
            if lastUsed == added {
                lastUsed = nil
            }
        }
        self.bookmarks = bookmarks
        if lastUsed == nil {
            guess()
        }
    }

    /// For a bookmark added without a place. It's suggested from the next time the Quran opens, not in an open reader.
    public func added(_ slot: ReadingBookmarkSlot) {
        justAdded = slot
    }

    /// For a bookmark that got a place outside the reader.
    public func forgetJustAdded(_ slot: ReadingBookmarkSlot) {
        if justAdded == slot {
            justAdded = nil
        }
    }

    /// For a bookmark picked, set, moved or cleared in the reader. A cleared one stays the last used, so the next
    /// tap can't change another one.
    public func use(_ slot: ReadingBookmarkSlot) {
        forgetJustAdded(slot)
        isGuess = false
        lastUsed = slot
    }

    public func deleted(_ bookmark: ReadingBookmark) {
        forgetJustAdded(bookmark.slot)
        guard lastUsed == bookmark.slot else {
            return
        }
        lastUsed = nil
        bookmarks = bookmarks?.replacing(bookmark)
        guess()
    }

    /// Ignored once the Quran opens again or the person signs out: a toast can outlive the reader that showed it.
    public func undone(to point: UndoPoint) {
        guard point.session == session else {
            return
        }
        justAdded = point.justAdded ?? justAdded
        isGuess = false
        lastUsed = point.lastUsed
    }

    public func signedOut() {
        justAdded = nil
        startSession(lastUsed: nil)
    }

    // MARK: Private

    private var session = 0
    private var justAdded: ReadingBookmarkSlot?
    private var openedAt: ReadingBookmarkPlace?
    private var openedSpread: [Page]?
    /// Whether `lastUsed` is the first suggestion, not a bookmark the person used.
    private var isGuess = false
    /// Nil until they load.
    private var bookmarks: ReadingBookmarks?

    private func startSession(lastUsed slot: ReadingBookmarkSlot?) {
        session += 1
        bookmarks = nil
        isGuess = false
        lastUsed = slot
    }

    /// Takes MobileCore's suggestion for where the Quran opened, not the page reached since.
    private func guess() {
        guard let bookmarks else {
            return
        }
        let suggested: ReadingBookmark
        switch openedAt {
        case .ayah(let ayah) where ayah.quran == bookmarks.quran:
            suggested = bookmarks.suggested(ayah: ayah, lastUsed: nil)
        case .page(let page) where page.quran == bookmarks.quran:
            suggested = bookmarks.suggested(pages: openedSpread ?? [page], lastUsed: nil)
        default:
            // Nothing opened yet, or a reader still open in another mushaf.
            return
        }
        if suggested.place != nil {
            isGuess = true
            lastUsed = suggested.slot
        }
    }
}

private extension ReadingBookmark {
    var isNamedOnly: Bool {
        name != nil && place == nil
    }
}
