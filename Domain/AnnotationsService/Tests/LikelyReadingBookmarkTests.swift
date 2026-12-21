#if QURAN_SYNC
import Foundation
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

@MainActor
final class LikelyReadingBookmarkTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        service = nil
        try await super.tearDown()
    }

    func test_withoutPlacedBookmarks_isTheFirstSlot() {
        let sut = LikelyReadingBookmark()

        XCTAssertEqual(sut.slot(among: []), .teal)
    }

    func test_withoutOpenedReading_isTheMostRecentlyPlacedOrMoved() async throws {
        try await place(.red, at: page(10))
        try await place(.orange, at: page(20))
        let sut = LikelyReadingBookmark()

        let afterPlacing = try await sut.slot(among: placedBookmarks())
        try await place(.red, at: page(30))
        let afterMoving = try await sut.slot(among: placedBookmarks())

        XCTAssertEqual(afterPlacing, .orange)
        XCTAssertEqual(afterMoving, .red, "Moving an older reading makes it the most recent")
    }

    func test_openedReading_winsOverTheMostRecentlyPlaced() {
        let sut = LikelyReadingBookmark()

        sut.quranOpened(from: .red)

        XCTAssertEqual(sut.slot(among: [bookmark(.red, modifiedAt: 1), bookmark(.orange, modifiedAt: 2)]), .red)
    }

    func test_openingFromElsewhere_endsTheOpenedReading() {
        let sut = LikelyReadingBookmark()
        sut.quranOpened(from: .red)

        sut.quranOpened(from: nil)

        XCTAssertEqual(sut.slot(among: [bookmark(.red, modifiedAt: 1), bookmark(.orange, modifiedAt: 2)]), .orange)
    }

    func test_openedReading_staysLikelyOnceRemoved() {
        let sut = LikelyReadingBookmark()
        sut.quranOpened(from: .orange)

        XCTAssertEqual(sut.slot(among: [bookmark(.red, modifiedAt: 1)]), .orange)
    }

    // MARK: Saved here

    func test_readingSavedHere_winsOverTheOpenedReadingWithoutBeingChosen() {
        let sut = LikelyReadingBookmark()
        sut.quranOpened(from: .red)
        let bookmarks = [
            bookmark(.red, at: .page(page(10)), modifiedAt: 2),
            bookmark(.orange, at: .page(page(20)), modifiedAt: 1),
        ]

        XCTAssertEqual(sut.slot(among: bookmarks, here: [.page(page(20))]), .orange)
        XCTAssertEqual(sut.chosenSlot, .red, "Showing it doesn't choose it")
        XCTAssertEqual(sut.slot(among: bookmarks, here: [.page(page(30))]), .red, "Elsewhere, the opened reading again")
    }

    func test_severalSavedHere_preferTheOpenedReadingThenTheMostRecent() {
        let sut = LikelyReadingBookmark()
        let here = PlacedReadingBookmark.Placement.page(page(20))
        let bookmarks = [
            bookmark(.red, at: here, modifiedAt: 1),
            bookmark(.orange, at: here, modifiedAt: 2),
            bookmark(.teal, at: .page(page(10)), modifiedAt: 3),
        ]

        let mostRecent = sut.slot(among: bookmarks, here: [here])
        sut.quranOpened(from: .red)
        let opened = sut.slot(among: bookmarks, here: [here])

        XCTAssertEqual(mostRecent, .orange)
        XCTAssertEqual(opened, .red)
    }

    /// A page and an ayah on it are different places.
    func test_onlyTheExactPlacementCountsAsHere() {
        let sut = LikelyReadingBookmark()
        sut.quranOpened(from: .teal)
        let ayahOnPage = page(20).firstVerse
        let bookmarks = [
            bookmark(.teal, at: .page(page(10)), modifiedAt: 1),
            bookmark(.red, at: .page(page(20)), modifiedAt: 2),
            bookmark(.orange, at: .ayah(page(30).firstVerse), modifiedAt: 3),
        ]

        XCTAssertEqual(sut.slot(among: bookmarks, here: [.ayah(ayahOnPage)]), .teal, "Not the bookmark on its page")
        XCTAssertEqual(sut.slot(among: bookmarks, here: [.page(page(30))]), .teal, "Not a bookmark on one of its ayahs")
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!

    private func place(_ slot: ReadingBookmarkSlot, at page: Page) async throws {
        // The persistence service timestamps writes in milliseconds; separate the writes to avoid ties.
        try await Task.sleep(nanoseconds: 10_000_000)
        try await service.addReadingBookmark(at: .page(page), slot: slot)
    }

    private func placedBookmarks() async throws -> [PlacedReadingBookmark] {
        var iterator = service.placedReadingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next() ?? []
    }

    private func bookmark(
        _ slot: ReadingBookmarkSlot,
        at placement: PlacedReadingBookmark.Placement? = nil,
        modifiedAt timestamp: TimeInterval
    ) -> PlacedReadingBookmark {
        PlacedReadingBookmark(
            id: "\(slot)",
            slot: slot,
            placement: placement ?? .page(page(10)),
            modifiedOn: Date(timeIntervalSince1970: timestamp)
        )
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
