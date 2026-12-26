//
//  MobileSyncReadingBookmarkService.swift
//

import MobileCore
import QuranAnnotations
import QuranKit
import Utilities

public struct MobileSyncReadingBookmarkService {
    // MARK: Lifecycle

    public init(quranDataService: MobileSyncDataService) {
        self.quranDataService = quranDataService
    }

    // MARK: Public

    public func placedReadingBookmarksSequence(quran: Quran) -> AnyAsyncSequence<[PlacedReadingBookmark]> {
        .init(readingBookmarksSequence(quran: quran).map(\.placed))
    }

    public func readingBookmarksSequence(quran: Quran) -> AnyAsyncSequence<ReadingBookmarks> {
        let sequence = quranDataService.readingBookmarksSequence(mushaf: quran.mobileSyncMushaf)
            .map { bookmarks in
                ReadingBookmarks(bookmarks.all.map { ReadingBookmark($0, quran: quran) }, quran: quran)
            }
        return .init(sequence)
    }

    /// Sets `slot`'s bookmark, or moves it there.
    @discardableResult
    public func setReadingBookmark(
        at place: ReadingBookmarkPlace,
        slot: ReadingBookmarkSlot
    ) async throws -> PlacedReadingBookmark {
        switch place {
        case .ayah(let ayah):
            let bookmark = try await quranDataService.setAyahReadingBookmark(
                slot: slot.mobileSyncSlot,
                sura: ayah.sura.suraNumber,
                ayah: ayah.ayah
            )
            return PlacedReadingBookmark(
                id: bookmark.id,
                slot: slot,
                place: .ayah(ayah),
                modifiedOn: bookmark.lastUpdated,
                name: bookmark.name
            )
        case .page(let page):
            let bookmark = try await quranDataService.setPageReadingBookmark(
                slot: slot.mobileSyncSlot,
                page: page.pageNumber,
                mushaf: page.quran.mobileSyncMushaf
            )
            return PlacedReadingBookmark(
                id: bookmark.id,
                slot: slot,
                place: .page(page),
                modifiedOn: bookmark.lastUpdated,
                name: bookmark.name
            )
        }
    }

    @discardableResult
    public func clearReadingBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark {
        let bookmark = try await quranDataService.clearReadingBookmark(slot: slot.mobileSyncSlot)
        return ReadingBookmark(
            id: bookmark.id,
            slot: slot,
            place: nil,
            modifiedOn: bookmark.lastUpdated,
            name: bookmark.name
        )
    }

    /// Without a `name`, the bookmark goes by its color. One that also has no place keeps its old name, since it would
    /// otherwise disappear with no Undo.
    @discardableResult
    public func renameReadingBookmark(
        in slot: ReadingBookmarkSlot,
        name: String?,
        quran: Quran
    ) async throws -> ReadingBookmark {
        if name == nil {
            let current = try await currentReadingBookmarks(quran: quran)[slot]
            if current.place == nil {
                return current
            }
        }
        let bookmark = try await quranDataService.renameReadingBookmark(
            slot: slot.mobileSyncSlot,
            name: name,
            mushaf: quran.mobileSyncMushaf
        )
        return ReadingBookmark(bookmark, quran: quran)
    }

    /// Gives `slot`, one of `ReadingBookmarks.slotsToAdd`, a name and a place, or no place yet, in one save.
    ///
    /// - Throws: `ReadingBookmarkInUseError` when `slot` has a name or a place, and `TextLengthLimitError` when `name`
    ///   is blank or too long.
    @discardableResult
    public func addReadingBookmark(
        in slot: ReadingBookmarkSlot,
        name: String,
        at place: ReadingBookmarkPlace?,
        quran: Quran
    ) async throws -> ReadingBookmark {
        do {
            let bookmark = try await mapTextLengthLimit {
                try await quranDataService.addReadingBookmark(
                    slot: slot.mobileSyncSlot,
                    name: name,
                    place: place.map(MobileSyncReadingBookmarkPlace.init)
                )
            }
            return ReadingBookmark(bookmark, quran: quran)
        } catch let error as MobileSyncReadingBookmarkInUseError {
            throw ReadingBookmarkInUseError(slot: ReadingBookmarkSlot(error.slot))
        }
    }

    /// Empties `slot`'s name and place in one save. Deleting an empty one changes nothing.
    @discardableResult
    public func deleteReadingBookmark(in slot: ReadingBookmarkSlot, quran: Quran) async throws -> ReadingBookmark {
        let bookmark = try await quranDataService.deleteReadingBookmark(slot: slot.mobileSyncSlot)
        return ReadingBookmark(bookmark, quran: quran)
    }

    /// Brings back the name and the place `bookmark` had before `deleteReadingBookmark`.
    ///
    /// - Throws: `ReadingBookmarkInUseError` when its color got a name or a place since, such as on another device.
    @discardableResult
    public func restoreDeletedReadingBookmark(_ bookmark: ReadingBookmark, quran: Quran) async throws -> ReadingBookmark {
        if let name = bookmark.name {
            do {
                return try await addReadingBookmark(in: bookmark.slot, name: name, at: bookmark.place, quran: quran)
            } catch is TextLengthLimitError {
                // Renaming accepts a name that adding refuses, so what's below brings it back.
            }
        }
        // MobileCore only adds a bookmark with a name it accepts, so the others can't check and save in one step.
        guard try await currentReadingBookmarks(quran: quran).slotsToAdd.contains(bookmark.slot) else {
            throw ReadingBookmarkInUseError(slot: bookmark.slot)
        }
        var restored = bookmark
        if let place = bookmark.place {
            restored = try await ReadingBookmark(setReadingBookmark(at: place, slot: bookmark.slot))
        }
        if let name = bookmark.name {
            restored = try await renameReadingBookmark(in: bookmark.slot, name: name, quran: quran)
        }
        return restored
    }

    // MARK: Private

    private let quranDataService: MobileSyncDataService

    private func currentReadingBookmarks(quran: Quran) async throws -> ReadingBookmarks {
        for try await bookmarks in readingBookmarksSequence(quran: quran) {
            return bookmarks
        }
        throw CancellationError()
    }
}
