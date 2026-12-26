//
//  BookmarkCollectionsViewModel+ReadingBookmarks.swift
//

import Analytics
import AnnotationsService
import FeaturesSupport
import Localization
import NoorUI
import QuranAnnotations
import ReadingBookmarkMenuFeature
import UIKit
import VLogging

extension BookmarkCollectionsViewModel {
    /// Opens the Quran at the bookmark, or says how to set it.
    func selectReadingBookmark(_ bookmark: ReadingBookmark) {
        if let placed = PlacedReadingBookmark(bookmark) {
            navigateToReadingBookmark(placed)
            return
        }
        logger.info("Bookmarks: selected a reading bookmark that isn't set")
        let alert = UIAlertController(
            title: lFormat("bookmarks.reading.not-set-alert.title", bookmark.displayName),
            message: l("bookmarks.reading.not-set-alert.message"),
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: l("button.ok"), style: .default))
        navigationController?.present(alert, animated: true)
    }

    /// Opens the sheet that adds a reading bookmark, or says there's no room for one.
    func addReadingBookmark() {
        guard let readingBookmarks else {
            return
        }
        guard !readingBookmarks.slotsToAdd.isEmpty else {
            presentReadingBookmarkLimit()
            return
        }
        logger.info("Bookmarks: add a reading bookmark")
        let sheet = addReadingBookmarkBuilder.build(
            bookmarks: readingBookmarks,
            place: nil,
            added: { [analytics] _, _ in analytics.bookmarksReadingBookmarkAdded() },
            limitReached: { [weak self] in self?.presentReadingBookmarkLimit() }
        )
        navigationController?.present(sheet, animated: true)
    }

    /// Takes the bookmark off its place and keeps its name.
    func clearReadingBookmark(_ bookmark: PlacedReadingBookmark) async -> Toast? {
        let undoPoint = likelyReadingBookmark.undoPoint
        do {
            try await readingBookmarkService.clearReadingBookmark(in: bookmark.slot)
        } catch {
            logger.error("Quran Sync: failed to clear reading bookmark from Bookmarks: \(error)")
            self.error = error
            return nil
        }
        // Another device can have placed the one just added here.
        likelyReadingBookmark.forgetJustAdded(bookmark.slot)
        // The toast can outlive this screen, so Undo keeps the view model alive until it restores.
        return ReadingBookmarkUndoToast.cleared(bookmark, name: bookmark.displayName) {
            Task { @MainActor in
                await self.restoreClearedReadingBookmark(bookmark, to: undoPoint)
            }
        }
    }

    /// Empties the bookmark's name and place.
    func deleteReadingBookmark(_ bookmark: ReadingBookmark) async -> Toast? {
        guard let quran = readingBookmarks?.quran else {
            return nil
        }
        let actions = ReadingBookmarkActions(service: readingBookmarkService, likely: likelyReadingBookmark)
        do {
            let toast = try await actions.delete(bookmark, quran: quran, undoFailed: { error in
                logger.info("Quran Sync: reading bookmark delete from Bookmarks couldn't be undone: \(error)")
                self.error = error
            }).toast
            analytics.readingBookmarkDeleted(from: .bookmarks)
            return toast
        } catch {
            logger.error("Quran Sync: failed to delete reading bookmark from Bookmarks: \(error)")
            self.error = error
            return nil
        }
    }

    func presentRenameReadingBookmark(_ bookmark: ReadingBookmark) {
        readingBookmarkName = bookmark.name ?? ""
        renamingReadingBookmark = bookmark.slot
    }

    /// Renames the reading bookmark in `slot`. Without a name, one that's set goes by its place, and one that isn't
    /// keeps the name it has.
    func renameReadingBookmark(in slot: ReadingBookmarkSlot) async {
        let name = readingBookmarkName.trimmingCharacters(in: .whitespacesAndNewlines)
        // The bookmark can be cleared or deleted while the alert is open.
        guard let readingBookmarks, readingBookmarks[slot].isInUse else {
            return
        }
        do {
            try await readingBookmarkService.renameReadingBookmark(
                in: slot,
                name: name.isEmpty ? nil : name,
                quran: readingBookmarks.quran
            )
        } catch {
            logger.error("Quran Sync: failed to rename reading bookmark from Bookmarks: \(error)")
            self.error = error
        }
    }

    // MARK: Private

    private func presentReadingBookmarkLimit() {
        analytics.bookmarksReadingBookmarkLimitReached()
        navigationController?.present(ReadingBookmarkLimitAlert.make(), animated: true)
    }

    /// - Parameter undoPoint: From before the clear, for a reader in another tab to offer the same bookmark again.
    private func restoreClearedReadingBookmark(
        _ bookmark: PlacedReadingBookmark,
        to undoPoint: LikelyReadingBookmark.UndoPoint
    ) async {
        do {
            let restored = try await readingBookmarkService.setReadingBookmark(at: bookmark.place, slot: bookmark.slot)
            likelyReadingBookmark.undone(ReadingBookmark(restored), to: undoPoint)
        } catch {
            logger.error("Quran Sync: failed to restore reading bookmark from Bookmarks: \(error)")
            self.error = error
        }
    }
}
