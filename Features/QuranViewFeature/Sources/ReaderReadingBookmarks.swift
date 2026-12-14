#if QURAN_SYNC
//
//  ReaderReadingBookmarks.swift
//

import AnnotationsService
import Combine
import NoorUI
import QuranAnnotations
import QuranKit
import ReadingBookmarkMenuFeature
import VLogging

/// The reader's reading bookmarks: the button for the pages on screen, and what its taps and the page's
/// ribbons and underlines do.
@MainActor
final class ReaderReadingBookmarks {
    // MARK: Lifecycle

    init(actions: ReadingBookmarkActions, annotationsObserver: QuranAnnotationsObserver) {
        self.actions = actions
        self.annotationsObserver = annotationsObserver
    }

    // MARK: Internal

    /// Fires after the bookmarks or the likely reading change, which can change the button.
    var changes: AnyPublisher<Void, Never> {
        annotationsObserver.$readingBookmarks.map { _ in }
            .merge(with: actions.likely.$chosenSlot.map { _ in })
            .eraseToAnyPublisher()
    }

    /// The button for `pages`, or nil while no page shows.
    func button(for pages: [Page]) -> ReaderReadingBookmarkButton? {
        guard let page = pages.min() else {
            return nil
        }
        let bookmarks = annotationsObserver.readingBookmarkSlots
        return ReaderReadingBookmarkButton(
            likelySlot: actions.likelySlot(among: bookmarks),
            bookmarks: bookmarks,
            target: .pages(page, pages)
        )
    }

    /// Sets, moves, or removes `slot`, or the likely reading when it's nil, at `pages`.
    ///
    /// Returns the toast to show, or nil when it's ignored: before the bookmarks load, so a bookmark placed
    /// elsewhere isn't replaced without an undo, or while another change is saving.
    func toggle(_ slot: ReadingBookmarkSlot?, at pages: [Page]) async throws -> Toast? {
        guard let bookmarks = annotationsObserver.loadedReadingBookmarkSlots, let button = button(for: pages) else {
            logger.info("Quran: ignore reading bookmark change before the bookmarks and pages load")
            return nil
        }
        guard !isMutating else {
            logger.info("Quran: ignore reading bookmark change while another is saving")
            return nil
        }
        isMutating = true
        defer { isMutating = false }

        let change = try await actions.toggle(slot ?? button.slot, at: button.target, bookmarks: bookmarks)
        return change.toast
    }

    /// Makes the newest reading bookmark at `placement` the likely one, as when its ribbon or underline is tapped.
    func focus(on placement: PlacedReadingBookmark.Placement) {
        if let bookmark = annotationsObserver.latestReadingBookmark(at: [placement]) {
            actions.likely.choose(bookmark.slot)
        }
    }

    // MARK: Private

    private let actions: ReadingBookmarkActions
    private let annotationsObserver: QuranAnnotationsObserver
    private var isMutating = false
}
#endif
