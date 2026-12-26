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
    func onReadingBookmarkButtonTapped() {
        logger.info("Quran: reading bookmark button tapped")
        if presenter?.dismissReadingBookmarkPopover() == true {
            logger.info("Quran: closed the reading bookmark popover from its button")
            return
        }
        presentReadingBookmarkPopover(showsList: false)
    }

    /// From the reading bookmark button's long press or VoiceOver action.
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
        if let viewController = readingBookmarks.list(at: [page], undoFailed: readingBookmarkUndoFailed) {
            presenter?.presentReadingBookmarkMenu(viewController, in: sourceView, at: rect)
        }
    }

    /// Shows why undoing a reading bookmark's delete changed nothing, closing the list if it's still open.
    var readingBookmarkUndoFailed: @MainActor (Error) -> Void {
        { [weak self] error in
            logger.info("Quran: reading bookmark delete couldn't be undone: \(error)")
            self?.showError(error)
        }
    }

    // MARK: Private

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
            },
            undoFailed: readingBookmarkUndoFailed
        )
        guard let popover else {
            logger.info("Quran: ignore reading bookmark button when no visible pages")
            return
        }
        presenter?.presentReadingBookmarkPopover(popover, at: pages, presented: presented)
    }

    /// Returns false while another change is saving, so the popover stays open.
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
