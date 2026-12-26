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
        at placement: PlacedReadingBookmark.Placement,
        slot: ReadingBookmarkSlot
    ) async throws -> PlacedReadingBookmark {
        switch placement {
        case .ayah(let ayah):
            let bookmark = try await quranDataService.setAyahReadingBookmark(
                slot: slot.mobileSyncSlot,
                sura: ayah.sura.suraNumber,
                ayah: ayah.ayah
            )
            return PlacedReadingBookmark(
                id: bookmark.id,
                slot: slot,
                placement: .ayah(ayah),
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
                placement: .page(page),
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
            placement: .unplaced,
            modifiedOn: bookmark.lastUpdated,
            name: bookmark.name
        )
    }

    @discardableResult
    public func renameReadingBookmark(
        in slot: ReadingBookmarkSlot,
        name: String?,
        quran: Quran
    ) async throws -> ReadingBookmark {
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
        at placement: PlacedReadingBookmark.Placement?,
        quran: Quran
    ) async throws -> ReadingBookmark {
        do {
            let bookmark = try await mapTextLengthLimit {
                try await quranDataService.addReadingBookmark(
                    slot: slot.mobileSyncSlot,
                    name: name,
                    place: placement.map(MobileSyncReadingBookmarkPlace.init)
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

    // MARK: Private

    private let quranDataService: MobileSyncDataService
}
