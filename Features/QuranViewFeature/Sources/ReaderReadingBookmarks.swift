#if QURAN_SYNC
//
//  ReaderReadingBookmarks.swift
//

import AnnotationsService
import Combine
import FeaturesSupport
import NoorUI
import QuranAnnotations
import QuranKit
import ReadingBookmarkMenuFeature
import UIKit
import VLogging

/// The reader's reading bookmarks: the button for the pages on screen, what its taps and the page's ribbons and
/// underlines do, and the list of every reading bookmark.
@MainActor
final class ReaderReadingBookmarks {
    // MARK: Lifecycle

    /// - Parameter openedSlot: The reading bookmark the Quran opened from, or nil when it opened from anywhere else,
    ///   which ends the reading it last opened from.
    init(
        actions: ReadingBookmarkActions,
        likely: LikelyReadingBookmark,
        openedFrom openedSlot: ReadingBookmarkSlot?,
        annotationsObserver: QuranAnnotationsObserver,
        menuBuilder: ReadingBookmarkMenuBuilder
    ) {
        self.actions = actions
        self.likely = likely
        self.annotationsObserver = annotationsObserver
        self.menuBuilder = menuBuilder
        likely.quranOpened(from: openedSlot)
        // Fires once `readingBookmarkSlots` holds the new value.
        annotationsObserver.$readingBookmarks
            .sink { [weak self] _ in self?.dropObservedWrites() }
            .store(in: &cancellables)
    }

    // MARK: Internal

    /// Fires after the bookmarks or the likely reading change, which can change the button.
    var changes: AnyPublisher<Void, Never> {
        annotationsObserver.$readingBookmarks.map { _ in }
            .merge(with: likely.$chosenSlot.map { _ in }, $pendingWrites.map { _ in })
            .eraseToAnyPublisher()
    }

    /// Every slot, including this reader's changes the observer hasn't caught up with, or nil while they load.
    var loadedBookmarks: [ReadingBookmark]? {
        annotationsObserver.loadedReadingBookmarkSlots.map { observed in
            observed.filter { pendingWrites[$0.slot] == nil } + pendingWrites.values
        }
    }

    /// The slots placed anywhere, empty while the bookmarks load.
    var placedSlots: Set<ReadingBookmarkSlot> {
        Set((loadedBookmarks ?? []).filter { $0.placement != .unplaced }.map(\.slot))
    }

    /// The button for `pages`, or nil while no page shows. It's disabled until the bookmarks load.
    func button(for pages: [Page]) -> ReaderReadingBookmarkButton? {
        guard let page = pages.min() else {
            return nil
        }
        let target = ReadingBookmarkTarget.pages(page, pages)
        guard let bookmarks = loadedBookmarks else {
            return ReaderReadingBookmarkButton(loadingAt: target, likelySlot: actions.likelySlot(among: []))
        }
        return ReaderReadingBookmarkButton(
            likelySlot: actions.likelySlot(among: bookmarks),
            bookmarks: bookmarks,
            target: target
        )
    }

    /// Sets, moves, or removes `slot`, or the likely reading when it's nil, at `pages`.
    ///
    /// Returns the toast to show, or nil when it's ignored: before the bookmarks load, so a bookmark placed
    /// elsewhere isn't replaced without an undo, or while another change is saving.
    func toggle(_ slot: ReadingBookmarkSlot?, at pages: [Page]) async throws -> Toast? {
        guard let bookmarks = loadedBookmarks, let page = pages.min() else {
            logger.info("Quran: ignore reading bookmark change before the bookmarks and pages load")
            return nil
        }
        guard !isMutating else {
            logger.info("Quran: ignore reading bookmark change while another is saving")
            return nil
        }
        isMutating = true
        defer { isMutating = false }

        let change = try await actions.toggle(
            slot ?? actions.likelySlot(among: bookmarks),
            at: .pages(page, pages),
            bookmarks: bookmarks,
            // The button names the likely reading on its own; its menu names each reading beside the others.
            naming: slot == nil ? .likely : .distinct
        )
        // Until the observer catches up, so a quick second tap removes what the first one placed.
        pendingWrites[change.bookmark.slot] = change.bookmark
        // The observer may have caught up while the change saved.
        dropObservedWrites()
        return change.toast
    }

    /// Makes the newest reading bookmark at `placement` the likely one, as when its ribbon or underline is tapped.
    func focus(on placement: PlacedReadingBookmark.Placement) {
        if let bookmark = annotationsObserver.latestReadingBookmark(at: [placement]) {
            likely.choose(bookmark.slot)
        }
    }

    /// The list of every reading bookmark, saving to the first of `pages`, where every one counts as "here".
    func list(at pages: [Page]) -> UIViewController? {
        guard let page = pages.min() else {
            return nil
        }
        return menuBuilder.build(page: page, pages: pages)
    }

    /// The list of every reading bookmark, saving to `ayah`.
    func list(at ayah: AyahNumber) -> UIViewController {
        menuBuilder.build(ayah: ayah)
    }

    // MARK: Private

    private let actions: ReadingBookmarkActions
    private let likely: LikelyReadingBookmark
    private let annotationsObserver: QuranAnnotationsObserver
    private let menuBuilder: ReadingBookmarkMenuBuilder
    private var isMutating = false
    private var cancellables: Set<AnyCancellable> = []

    /// This reader's latest change to each slot, kept until the observer shows it or anything newer.
    @Published private var pendingWrites: [ReadingBookmarkSlot: ReadingBookmark] = [:]

    private func dropObservedWrites() {
        let observed = annotationsObserver.readingBookmarkSlots
        // Each write stamps its slot, so the observer has caught up once the slot is at least as new as the write.
        let pending = pendingWrites.filter { slot, write in
            guard let current = observed.first(where: { $0.slot == slot }) else {
                return true
            }
            return current.modifiedOn < write.modifiedOn
        }
        if pending.count != pendingWrites.count {
            pendingWrites = pending
        }
    }
}
#endif
