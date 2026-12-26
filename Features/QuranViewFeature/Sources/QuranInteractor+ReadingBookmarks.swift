//
//  QuranInteractor+ReadingBookmarks.swift
//

import AnnotationsService
import Crashing
import FeaturesSupport
import QuranAnnotations
import QuranKit
import ReadingBookmarkMenuFeature
import UIKit
import VLogging

extension QuranInteractor {
    /// - Parameter button: The button as it was drawn when tapped.
    func onReadingBookmarkButtonTapped(_ button: ReaderReadingBookmarkButton) {
        logger.info("Quran: reading bookmark button tapped")
        if presenter?.dismissReadingBookmarkPopover() == true {
            logger.info("Quran: closed the reading bookmark popover from its button")
            readingBookmarks.noteRibbonTap()
            return
        }
        switch button.tap {
        case .change(let bookmark, let target):
            logger.info("Quran: change reading bookmark from its button")
            showReadingBookmarkChange(fromBar: true) { [self] in
                try await readingBookmarks.changeFromRibbon(bookmark, at: target, undoFailed: readingBookmarkUndoFailed)
            }
        case .choices:
            presentReadingBookmarkPopover(showsList: false)
        case nil:
            logger.info("Quran: ignore reading bookmark button while the bookmarks load")
        }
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
        let viewController = readingBookmarks.list(
            at: [page],
            add: addReadingBookmark,
            undoFailed: readingBookmarkUndoFailed
        )
        if let viewController {
            presenter?.presentReadingBookmarkMenu(viewController, in: sourceView, at: rect)
        }
    }

    func clearReadingBookmark(_ bookmark: PlacedReadingBookmark, on page: Page) {
        logger.info("Quran: clear the only reading bookmark from page \(page.pageNumber) ribbon")
        let target = ReadingBookmarkTarget.pages(page, [page])
        showReadingBookmarkChange(fromBar: false) { [self] in
            try await readingBookmarks.changeFromRibbon(ReadingBookmark(bookmark), at: target, undoFailed: readingBookmarkUndoFailed)
        }
    }

    /// Closes the list if it's still open, to show the error.
    var readingBookmarkUndoFailed: @MainActor (Error) -> Void {
        { [weak self] error in
            logger.info("Quran: reading bookmark change couldn't be undone: \(error)")
            self?.showError(error)
        }
    }

    /// Opens the sheet that adds a bookmark in place of the list, or shows the limit over it.
    var addReadingBookmark: @MainActor (ReadingBookmarks, ReadingBookmarkTarget) -> Void {
        { [weak self] bookmarks, target in
            self?.presentAddReadingBookmark(to: bookmarks, at: target)
        }
    }

    // MARK: Private

    private func presentAddReadingBookmark(to bookmarks: ReadingBookmarks, at target: ReadingBookmarkTarget) {
        let sheet = readingBookmarks.addSheet(
            for: bookmarks,
            at: target,
            added: { [weak self] toast in
                self?.analytics.readerReadingBookmarkAdded(at: target)
                if let toast {
                    self?.presenter?.showToast(toast)
                }
            },
            limitReached: { [weak self] in self?.presentReadingBookmarkLimit(at: target) }
        )
        guard let sheet else {
            presentReadingBookmarkLimit(at: target)
            return
        }
        logger.info("Quran: add a reading bookmark")
        presenter?.dismissPresentedViewController { [weak self] in
            self?.presenter?.presentAddReadingBookmark(sheet)
        }
    }

    private func presentReadingBookmarkLimit(at target: ReadingBookmarkTarget) {
        analytics.readerReadingBookmarkLimitReached()
        let ayah = target.ayah
        let alert = ReadingBookmarkLimitAlert.make(
            highlight: { [weak self] in
                logger.info("Quran: highlight an ayah instead of adding a reading bookmark")
                self?.presenter?.dismissPresentedViewController {
                    self?.contentViewModel?.presentAyahMenu(for: ayah)
                }
            },
            saveToCollection: { [weak self] in
                self?.showCollectionEditor(for: [ayah])
            }
        )
        presenter?.presentReadingBookmarkLimit(alert)
    }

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
            add: addReadingBookmark,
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
        showReadingBookmarkChange(fromBar: true) { [self] in
            try await readingBookmarks.toggle(bookmark, at: target, undoFailed: readingBookmarkUndoFailed)
        }
        return true
    }

    private func showReadingBookmarkChange(
        fromBar: Bool,
        _ change: @escaping @MainActor () async throws -> ReadingBookmarkChange?
    ) {
        Task {
            do {
                if let change = try await change() {
                    presenter?.showToast(change.toast)
                    if fromBar {
                        analytics.readerBarReadingBookmark(change.action)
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
