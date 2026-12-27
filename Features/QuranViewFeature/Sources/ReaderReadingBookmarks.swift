//
//  ReaderReadingBookmarks.swift
//

import AnnotationsService
import Combine
import FeaturesSupport
import Foundation
import NoorUI
import QuranAnnotations
import QuranContentFeature
import QuranKit
import ReadingBookmarkMenuFeature
import SystemDependencies
import UIKit
import VLogging

/// The reader's reading bookmarks: the button for the pages on screen, what its popover and the page's ribbons and
/// underlines do, and the list of every reading bookmark.
@MainActor
final class ReaderReadingBookmarks {
    // MARK: Lifecycle

    init(
        actions: ReadingBookmarkActions,
        likely: LikelyReadingBookmark,
        input: QuranInput,
        annotationsObserver: QuranAnnotationsObserver,
        menuBuilder: ReadingBookmarkMenuBuilder,
        addBuilder: AddReadingBookmarkBuilder,
        time: SystemTime
    ) {
        self.actions = actions
        self.likely = likely
        self.annotationsObserver = annotationsObserver
        self.menuBuilder = menuBuilder
        self.addBuilder = addBuilder
        self.time = time
        likely.quranOpened(at: input.openedPlace, from: input.openedReadingBookmark)
        annotationsObserver.$readingBookmarks
            .compactMap { $0 }
            .sink { [weak self] bookmarks in
                self?.dropWrites(observedIn: bookmarks)
                self?.likely.bookmarksChanged(to: bookmarks)
            }
            .store(in: &cancellables)
    }

    // MARK: Internal

    /// Fires after the bookmarks or the likely reading change, which can change the button.
    var changes: AnyPublisher<Void, Never> {
        annotationsObserver.$readingBookmarks.map { _ in }
            .merge(with: likely.$lastUsed.map { _ in }, $pendingWrites.map { _ in })
            .eraseToAnyPublisher()
    }

    /// Includes this reader's changes the observer hasn't caught up with. Nil while they load.
    var loadedBookmarks: ReadingBookmarks? {
        annotationsObserver.readingBookmarks.map { observed in
            pendingWrites.values.reduce(observed) { $0.replacing($1) }
        }
    }

    func pagesShown(_ pages: [Page]) {
        likely.pagesShown(pages)
    }

    /// The button for `pages`, or nil while no page shows.
    func button(for pages: [Page]) -> ReaderReadingBookmarkButton? {
        guard let page = pages.min() else {
            return nil
        }
        let target = ReadingBookmarkTarget.pages(page, pages)
        guard let bookmarks = loadedBookmarks else {
            return ReaderReadingBookmarkButton(loading: likely.lastUsed ?? .teal)
        }
        return ReaderReadingBookmarkButton(
            actions.suggested(in: bookmarks, at: target),
            in: bookmarks,
            lastUsed: likely.lastUsed,
            target: target
        )
    }

    var isChanging: Bool { isMutating }

    /// For a ribbon that changes its bookmark at once, from `bookmark` as the ribbon drew it. Returns nil for the second
    /// tap of a double tap, which would undo the first, and while another change is saving.
    func changeFromRibbon(
        _ bookmark: ReadingBookmark,
        at target: ReadingBookmarkTarget,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) async throws -> ReadingBookmarkChange? {
        if let lastRibbonTap, time.uptime - lastRibbonTap < Self.doubleTapDuration {
            logger.info("Quran: ignore the second tap on a reading bookmark ribbon")
            return nil
        }
        noteRibbonTap()
        return try await toggle(bookmark, at: target, undoFailed: undoFailed)
    }

    /// For a tap that only closed the popover, so a double tap doesn't also change the bookmark.
    func noteRibbonTap() {
        lastRibbonTap = time.uptime
    }

    /// Decides from `bookmark` as the popover or the ribbon showed it. Returns nil while another change is saving.
    func toggle(
        _ bookmark: ReadingBookmark,
        at target: ReadingBookmarkTarget,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) async throws -> ReadingBookmarkChange? {
        guard !isMutating else {
            logger.info("Quran: ignore reading bookmark change while another is saving")
            return nil
        }
        isMutating = true
        defer { isMutating = false }

        let change = try await actions.toggle(bookmark, at: target, naming: .likely, undoFailed: undoFailed)
        // Until the observer catches up, so the ribbon shows the change at once.
        pendingWrites[change.bookmark.slot] = change.bookmark
        // The observer may have caught up while the change saved.
        if let observed = annotationsObserver.readingBookmarks {
            dropWrites(observedIn: observed)
        }
        return change
    }

    /// Makes the newest reading bookmark at `place` the last used, as when its ribbon or underline is tapped.
    func focus(on place: ReadingBookmarkPlace) {
        if let bookmark = annotationsObserver.latestReadingBookmark(at: [place]) {
            likely.use(bookmark.slot)
        }
    }

    func popover(
        at pages: [Page],
        showsList: Bool,
        toggleLikely: @escaping @MainActor (ReadingBookmark, ReadingBookmarkTarget) -> Bool,
        listShown: @escaping @MainActor () -> Void,
        add: @escaping @MainActor (ReadingBookmarks, ReadingBookmarkTarget) -> Void,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> ReadingBookmarkBarMenuViewController? {
        guard let page = pages.min() else {
            return nil
        }
        return menuBuilder.buildBar(
            page: page,
            pages: pages,
            showsList: showsList,
            toggleLikely: toggleLikely,
            listShown: listShown,
            add: add,
            undoFailed: undoFailed
        )
    }

    /// The list of every reading bookmark, saving to the first of `pages`, where every one counts as "here".
    func list(
        at pages: [Page],
        add: @escaping @MainActor (ReadingBookmarks, ReadingBookmarkTarget) -> Void,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> UIViewController? {
        guard let page = pages.min() else {
            return nil
        }
        return menuBuilder.build(page: page, pages: pages, add: add, undoFailed: undoFailed)
    }

    func list(
        at ayah: AyahNumber,
        add: @escaping @MainActor (ReadingBookmarks, ReadingBookmarkTarget) -> Void,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> UIViewController {
        menuBuilder.build(ayah: ayah, bookmarks: loadedBookmarks, add: add, undoFailed: undoFailed)
    }

    /// Nil when all three are in use.
    func addSheet(
        for bookmarks: ReadingBookmarks,
        at target: ReadingBookmarkTarget,
        added: @escaping @MainActor (Toast?) -> Void,
        limitReached: @escaping @MainActor () -> Void,
        undoFailed: @escaping @MainActor (Error) -> Void
    ) -> UIViewController? {
        guard !bookmarks.slotsToAdd.isEmpty else {
            return nil
        }
        return addBuilder.build(
            bookmarks: bookmarks,
            place: target.place,
            added: { _, toast in added(toast) },
            limitReached: limitReached,
            undoFailed: undoFailed
        )
    }

    // MARK: Private

    private static let doubleTapDuration: TimeInterval = 0.5

    private let actions: ReadingBookmarkActions
    private let likely: LikelyReadingBookmark
    private let annotationsObserver: QuranAnnotationsObserver
    private let menuBuilder: ReadingBookmarkMenuBuilder
    private let addBuilder: AddReadingBookmarkBuilder
    private let time: SystemTime
    private var isMutating = false
    private var lastRibbonTap: TimeInterval?
    private var cancellables: Set<AnyCancellable> = []

    /// This reader's latest change to each slot, kept until the observer shows it or anything newer.
    @Published private var pendingWrites: [ReadingBookmarkSlot: ReadingBookmark] = [:]

    private func dropWrites(observedIn observed: ReadingBookmarks) {
        // Each write stamps its slot, so the observer has caught up once the slot is at least as new as the write.
        let pending = pendingWrites.filter { slot, write in
            observed[slot].modifiedOn < write.modifiedOn
        }
        if pending.count != pendingWrites.count {
            pendingWrites = pending
        }
    }
}
