#if QURAN_SYNC
//
//  QuranInteractor+ReadingBookmarks.swift
//

import Crashing
import QuranAnnotations
import QuranKit
import UIKit
import VLogging

/// The reader's reading bookmark button, its menu, the More menu's row, and the page's ribbons and underlines.
extension QuranInteractor {
    /// Sets, moves, or removes the likely reading at the pages on screen.
    func onReadingBookmarkButtonTapped() {
        logger.info("Quran: reading bookmark button tapped")
        toggleReadingBookmark(nil)
    }

    func onReadingBookmarkMenuItemSelected(_ item: ReaderReadingBookmarkButton.MenuItem) {
        switch item {
        case .toggle(let slot, _, _):
            logger.info("Quran: reading bookmark menu toggles \(slot)")
            toggleReadingBookmark(slot)
        case .showAll:
            showReadingBookmarks()
        }
    }

    /// Opens the list of every reading bookmark from the reading bookmark button, once the More menu closes.
    func onReadingBookmarksTapped() {
        logger.info("Quran: reading bookmarks tapped in the More menu")
        presenter?.dismissPresentedViewController { [weak self] in
            self?.showReadingBookmarks()
        }
    }

    /// Opens the list of every reading bookmark from the reading bookmark button.
    func showReadingBookmarks() {
        guard let firstPage = visiblePages.min() else {
            logger.info("Quran: ignore reading bookmarks tap when no visible pages")
            return
        }
        let viewController = deps.readingBookmarkMenuBuilder.build(
            page: firstPage,
            pages: visiblePages
        )
        presenter?.presentReadingBookmarkMenu(viewController)
    }

    func focusReadingBookmark(at ayah: AyahNumber) {
        deps.readingBookmarks.focus(on: .ayah(ayah))
    }

    func presentReadingBookmarkMenu(for page: Page, in sourceView: UIView, at rect: CGRect) {
        logger.info("Quran: present reading bookmarks from page \(page.pageNumber) ribbon")
        // The ribbon's reading becomes the one the reader offers first, as if the Quran opened from it.
        deps.readingBookmarks.focus(on: .page(page))
        // Only the ribbon's own page is "here", so a bookmark on the other page of a spread offers Move here.
        let viewController = deps.readingBookmarkMenuBuilder.build(
            page: page,
            pages: [page]
        )
        presenter?.presentReadingBookmarkMenu(viewController, in: sourceView, at: rect)
    }

    // MARK: Private

    private func toggleReadingBookmark(_ slot: ReadingBookmarkSlot?) {
        let pages = visiblePages
        Task {
            do {
                if let toast = try await deps.readingBookmarks.toggle(slot, at: pages) {
                    presenter?.showToast(toast)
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
