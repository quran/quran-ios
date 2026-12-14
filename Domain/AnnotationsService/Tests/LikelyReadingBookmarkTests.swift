#if QURAN_SYNC
import Foundation
import MobileSyncTestSupport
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

    func test_withoutOpenedReading_isTheMostRecentlyPlaced() async throws {
        try await place(.red, at: page(10))
        try await place(.orange, at: page(20))
        let sut = LikelyReadingBookmark()

        let likely = try await sut.slot(among: placedBookmarks())

        XCTAssertEqual(likely, .orange)
    }

    func test_movingAnOlderReading_makesItTheMostRecentlyPlaced() async throws {
        try await place(.red, at: page(10))
        try await place(.orange, at: page(20))
        try await place(.red, at: page(30))
        let sut = LikelyReadingBookmark()

        let likely = try await sut.slot(among: placedBookmarks())

        XCTAssertEqual(likely, .red)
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

    private func bookmark(_ slot: ReadingBookmarkSlot, modifiedAt timestamp: TimeInterval) -> PlacedReadingBookmark {
        PlacedReadingBookmark(
            id: "\(slot)",
            slot: slot,
            placement: .page(page(10)),
            modifiedOn: Date(timeIntervalSince1970: timestamp)
        )
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
