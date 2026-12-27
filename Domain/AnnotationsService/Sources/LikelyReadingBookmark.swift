//
//  LikelyReadingBookmark.swift
//

import Combine
import MobileCore
import QuranAnnotations
import QuranKit

/// Decides which reading bookmark to suggest: keeps, in memory only, what happened since the Quran opened, which
/// MobileCore's rules go by.
@MainActor
public final class LikelyReadingBookmark: ObservableObject {
    // MARK: Lifecycle

    /// Nonisolated so the app's dependency container can create it.
    public nonisolated init() {}

    // MARK: Public

    public struct UndoPoint {
        fileprivate let session: MobileSyncReadingBookmarkSession
        fileprivate let openings: Int
    }

    /// The one the Quran opened from, or the reader last picked, set, moved or cleared. Nil until there is one.
    public var lastUsed: ReadingBookmarkSlot? {
        session.lastUsed.map(ReadingBookmarkSlot.init)
    }

    public var lastUsedPublisher: AnyPublisher<ReadingBookmarkSlot?, Never> {
        $session.map { $0.lastUsed.map(ReadingBookmarkSlot.init) }.removeDuplicates().eraseToAnyPublisher()
    }

    /// Fires before the suggestion may change for the same bookmarks.
    public var changes: AnyPublisher<Void, Never> {
        $session.dropFirst().map { _ in }.eraseToAnyPublisher()
    }

    /// Take it before the change saves.
    public var undoPoint: UndoPoint {
        UndoPoint(session: session, openings: openings)
    }

    public func suggested(in bookmarks: ReadingBookmarks, on pages: [Page]) -> ReadingBookmark {
        bookmarks.suggested(pages: pages, session: session)
    }

    public func suggested(in bookmarks: ReadingBookmarks, on ayah: AyahNumber) -> ReadingBookmark {
        bookmarks.suggested(ayah: ayah, session: session)
    }

    /// - Parameter slot: The reading bookmark the Quran opened from, or nil when it opened from anywhere else.
    public func quranOpened(at place: ReadingBookmarkPlace, from slot: ReadingBookmarkSlot?) {
        openings += 1
        session = session.opened(at: MobileSyncReadingBookmarkPlace(place), from: slot?.mobileSyncSlot)
    }

    /// The Quran opens at one page and shows two only once laid out. Counting from the later one finds a bookmark on
    /// either.
    public func pagesShown(_ pages: [Page]) {
        let places = pages.sorted().map { MobileSyncReadingBookmarkPlace(.page($0)) }
        if let openedAt = session.openedAt, places.dropLast().contains(openedAt) {
            session = MobileSyncReadingBookmarkSession(
                openedAt: places.last,
                lastUsed: session.lastUsed,
                justAdded: session.justAdded
            )
        }
    }

    /// For a bookmark picked, set, moved or cleared in the reader.
    public func use(_ slot: ReadingBookmarkSlot) {
        session = session.used(slot.mobileSyncSlot)
    }

    /// For a bookmark added without a place.
    public func added(_ slot: ReadingBookmarkSlot) {
        session = session.added(slot.mobileSyncSlot)
    }

    /// For a bookmark cleared outside the reader.
    public func cleared(_ slot: ReadingBookmarkSlot) {
        session = session.cleared(slot.mobileSyncSlot)
    }

    public func deleted(_ slot: ReadingBookmarkSlot) {
        session = session.deleted(slot.mobileSyncSlot)
    }

    /// Ignored once the Quran opens again or the person signs out: a toast can outlive the reader that showed it.
    public func undone(to point: UndoPoint) {
        if point.openings == openings {
            session = point.session
        }
    }

    public func signedOut() {
        openings += 1
        session = MobileSyncReadingBookmarkSession(openedAt: session.openedAt)
    }

    // MARK: Private

    @Published private var session = MobileSyncReadingBookmarkSession()
    private var openings = 0
}
