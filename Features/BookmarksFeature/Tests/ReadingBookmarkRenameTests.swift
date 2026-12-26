import AnnotationsService
import FeaturesSupport
import QuranAnnotations
import QuranKit
import ReadingService
import XCTest
@testable import BookmarksFeature

@MainActor
final class ReadingBookmarkRenameTests: BookmarkCollectionsTestCase {
    /// Another device can clear the bookmark after the tab last heard of it.
    func test_emptyingTheNameOfABookmarkWithNoPlace_keepsTheOldName() async throws {
        let service = makeReadingBookmarkService()
        let quran = ReadingPreferences.shared.reading.quran
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: .page(quran.pages[269]), quran: quran)
        let sut = makeSUT(readingBookmarkService: service)
        let task = Task { await sut.start() }
        await waitUntil { sut.readingBookmarks.contains { $0.slot == .orange } }
        task.cancel()
        await task.value
        try await service.clearReadingBookmark(in: .orange)
        sut.readingBookmarkName = "  "

        await sut.renameReadingBookmark(in: .orange)

        var iterator = service.readingBookmarksSequence(quran: quran).makeAsyncIterator()
        let stored = try await iterator.next()
        XCTAssertEqual(stored?[.orange].name, "Khatmah")
        XCTAssertNil(sut.error)
    }
}
