#if QURAN_SYNC
//
//  QuranInteractor+ReadingBookmarks.swift
//

import Crashing
import QuranAnnotations
import QuranKit
import UIKit
import VLogging

extension QuranInteractor {
    /// Opens the reading bookmark button's popover with the likely reading's button.
    func onReadingBookmarkButtonTapped() {
        logger.info("Quran: reading bookmark button tapped")
        presentReadingBookmarkPopover(showsList: false)
    }

    /// Opens the button's popover on the list of every reading bookmark, from the button's long press or VoiceOver
    /// action.
    func onAllReadingBookmarksSelected() {
        logger.info("Quran: all reading bookmarks selected from the reading bookmark button")
        if presentReadingBookmarkPopover(showsList: true) {
            analytics.readerBarReadingBookmarksList(from: .longPress)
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

    /// Returns whether it presented, which it doesn't while no page shows.
    @discardableResult
    private func presentReadingBookmarkPopover(showsList: Bool) -> Bool {
        let pages = visiblePages
        let popover = readingBookmarks.popover(
            at: pages,
            showsList: showsList,
            toggleLikely: { [weak self] in
                self?.toggleReadingBookmark(at: pages)
            },
            listShown: { [weak self] in
                logger.info("Quran: all reading bookmarks selected from the reading bookmark popover")
                self?.analytics.readerBarReadingBookmarksList(from: .chevron)
            }
        )
        guard let popover else {
            logger.info("Quran: ignore reading bookmark button when no visible pages")
            return false
        }
        presenter?.presentReadingBookmarkMenu(popover)
        return true
    }

    private func toggleReadingBookmark(at pages: [Page]) {
        logger.info("Quran: toggle reading bookmark from the reading bookmark popover")
        let action = readingBookmarks.button(for: pages)?.action
        Task {
            do {
                if let toast = try await readingBookmarks.toggle(at: pages) {
                    presenter?.showToast(toast)
                    if let action {
                        analytics.readerBarReadingBookmark(action)
                    }
                }
            } catch is CancellationError {
            } catch {
                crasher.recordError(error, reason: "Failed to change reading bookmark from the reader")
                presenter?.showErrorAlert(error: error)
            }
        }
    }
}
#endif
