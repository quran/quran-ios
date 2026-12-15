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
    func onReadingBookmarkButtonTapped() {
        logger.info("Quran: reading bookmark button tapped")
        toggleReadingBookmark()
    }

    /// Opens the list from the reading bookmark button's long press, VoiceOver action, or overflow menu entry.
    func onAllReadingBookmarksSelected() {
        logger.info("Quran: all reading bookmarks selected from the reading bookmark button")
        showReadingBookmarks()
    }

    func onReadingBookmarksTapped() {
        logger.info("Quran: reading bookmarks tapped in the More menu")
        presenter?.dismissPresentedViewController { [weak self] in
            self?.showReadingBookmarks()
        }
    }

    /// Opens the list of every reading bookmark, anchored to the reading bookmark button.
    func showReadingBookmarks() {
        guard let viewController = readingBookmarks.list(at: visiblePages) else {
            logger.info("Quran: ignore reading bookmarks tap when no visible pages")
            return
        }
        presenter?.presentReadingBookmarkMenu(viewController)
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

    private func toggleReadingBookmark() {
        let pages = visiblePages
        Task {
            do {
                if let toast = try await readingBookmarks.toggle(at: pages) {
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
