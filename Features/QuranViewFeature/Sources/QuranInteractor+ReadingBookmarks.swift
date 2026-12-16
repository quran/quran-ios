#if QURAN_SYNC
//
//  QuranInteractor+ReadingBookmarks.swift
//

import Crashing
import FeaturesSupport
import QuranAnnotations
import QuranKit
import UIKit
import VLogging

extension QuranInteractor {
    /// Opens the reading bookmark button's popover with the likely reading's button, or closes it while it shows.
    func onReadingBookmarkButtonTapped() {
        logger.info("Quran: reading bookmark button tapped")
        if presenter?.dismissReadingBookmarkPopover() == true {
            logger.info("Quran: closed the reading bookmark popover from its button")
            return
        }
        presentReadingBookmarkPopover(showsList: false)
    }

    /// Opens the button's popover on the list of every reading bookmark, from the button's long press or VoiceOver
    /// action, or turns the popover that shows into it.
    func onAllReadingBookmarksSelected() {
        logger.info("Quran: all reading bookmarks selected from the reading bookmark button")
        if let popover = presenter?.readingBookmarkPopover {
            if popover.showList() {
                analytics.readerBarReadingBookmarksList(from: .longPress)
            }
            return
        }
        presentReadingBookmarkPopover(showsList: true) { [weak self] in
            self?.analytics.readerBarReadingBookmarksList(from: .longPress)
        }
    }

    func focusReadingBookmark(at ayah: AyahNumber) {
        readingBookmarks.focus(on: .ayah(ayah))
    }

    func presentReadingBookmarkMenu(for page: Page, in sourceView: UIView, at rect: CGRect) {
        logger.info("Quran: present reading bookmarks from page \(page.pageNumber) ribbon")
        readingBookmarks.focus(on: .page(page))
        // Only the ribbon's own page is "here", so a bookmark on the other page of a spread offers Move here.
        if let viewController = readingBookmarks.list(at: [page]) {
            presenter?.presentReadingBookmarkMenu(viewController, in: sourceView, at: rect)
        }
    }

    // MARK: Private

    /// Presents the popover for the pages on screen. `presented` runs once it shows, and not when UIKit drops it.
    private func presentReadingBookmarkPopover(showsList: Bool, presented: @escaping () -> Void = {}) {
        let pages = visiblePages
        let popover = readingBookmarks.popover(
            at: pages,
            showsList: showsList,
            toggleLikely: { [weak self] bookmark, target in
                self?.toggleReadingBookmark(bookmark, at: target) ?? false
            },
            listShown: { [weak self] in
                logger.info("Quran: all reading bookmarks selected from the reading bookmark popover")
                self?.analytics.readerBarReadingBookmarksList(from: .chevron)
            }
        )
        guard let popover else {
            logger.info("Quran: ignore reading bookmark button when no visible pages")
            return
        }
        presenter?.presentReadingBookmarkPopover(popover, at: pages, presented: presented)
    }

    /// Changes `bookmark` as the popover showed it. Returns whether it took the change, which it doesn't while
    /// another change is saving, so the popover stays open.
    private func toggleReadingBookmark(_ bookmark: ReadingBookmark, at target: ReadingBookmarkTarget) -> Bool {
        guard !readingBookmarks.isChanging else {
            logger.info("Quran: keep the reading bookmark popover open while another change saves")
            return false
        }
        logger.info("Quran: toggle reading bookmark from the reading bookmark popover")
        Task {
            do {
                if let change = try await readingBookmarks.toggle(bookmark, at: target) {
                    presenter?.showToast(change.toast)
                    analytics.readerBarReadingBookmark(change.action)
                }
            } catch is CancellationError {
            } catch {
                crasher.recordError(error, reason: "Failed to change reading bookmark from the reader")
                presenter?.showErrorAlert(error: error)
            }
        }
        return true
    }
}
#endif
