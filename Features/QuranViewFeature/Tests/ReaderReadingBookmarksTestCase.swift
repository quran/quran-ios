import AnnotationsService
import AppDependenciesFake
import Combine
import FeaturesSupport
import MobileCoreTestSupport
import QuranAnnotations
import QuranContentFeature
import QuranKit
import ReadingBookmarkMenuFeature
import SystemDependenciesFake
import XCTest
@testable import QuranViewFeature

/// Gives its tests a reader opened at page 20 and the real database.
@MainActor
class ReaderReadingBookmarksTestCase: XCTestCase {
    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
        likely = container.likelyReadingBookmark
        observer = QuranAnnotationsObserver(
            noteService: MobileSyncNoteService(quranDataService: database.quranDataService),
            highlightService: MobileSyncAyahHighlightService(quranDataService: database.quranDataService),
            collectionService: AyahBookmarkCollectionService(quranDataService: database.quranDataService),
            readingBookmarkService: service,
            likelyReadingBookmark: likely,
            quran: .hafsMadani1405,
            overlayService: overlayService
        )
        time = SystemTimeFake()
        sut = makeSUT(openedAt: page(20))
    }

    override func tearDown() async throws {
        observer.stop()
        observer = nil
        sut = nil
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    let database = MobileSyncTestDatabase.shared
    let container = AppDependenciesFake()
    let overlayService = VerseOverlayService()
    var service: MobileSyncReadingBookmarkService!
    var observer: QuranAnnotationsObserver!
    var likely: LikelyReadingBookmark!
    var time: SystemTimeFake!
    var sut: ReaderReadingBookmarks!

    func makeSUT(openedAt page: Page) -> ReaderReadingBookmarks {
        makeSUT(QuranInput(initialPage: page, lastPage: nil, navigationAyah: nil))
    }

    func makeSUT(_ input: QuranInput) -> ReaderReadingBookmarks {
        ReaderReadingBookmarks(
            actions: ReadingBookmarkActions(service: service, likely: likely),
            likely: likely,
            input: input,
            annotationsObserver: observer,
            menuBuilder: ReadingBookmarkMenuBuilder(container: container),
            addBuilder: AddReadingBookmarkBuilder(container: container),
            time: time
        )
    }

    @discardableResult
    func place(_ slot: ReadingBookmarkSlot, at page: Page) async throws -> PlacedReadingBookmark {
        // The persistence service timestamps writes in milliseconds; separate the writes to avoid ties.
        try await Task.sleep(nanoseconds: 10_000_000)
        return try await service.setReadingBookmark(at: .page(page), slot: slot)
    }

    /// Starts observing and waits until the placed bookmarks, once loaded, match.
    func observe(until predicate: @escaping ([PlacedReadingBookmark]) -> Bool) async {
        let observed = expectation(description: "Observes persisted reading bookmarks")
        let observation = observer.$readingBookmarks
            .compactMap { $0?.placed }
            .first(where: predicate)
            .sink { _ in observed.fulfill() }
        defer { observation.cancel() }
        observer.start()
        await fulfillment(of: [observed], timeout: 2)
    }

    func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?[slot]
    }

    /// Waits for an undo, which saves after its toast action returns.
    func waitForStoredBookmark(
        in slot: ReadingBookmarkSlot,
        until predicate: (ReadingBookmark?) -> Bool
    ) async throws {
        for _ in 0 ..< 100 {
            if try await predicate(storedBookmark(in: slot)) {
                return
            }
            try await Task.sleep(nanoseconds: 20_000_000)
        }
        XCTFail("\(slot)'s reading bookmark never matched")
    }

    func unplaced(_ slot: ReadingBookmarkSlot) -> ReadingBookmark {
        ReadingBookmarks([], quran: .hafsMadani1405)[slot]
    }

    func stored(_ slot: ReadingBookmarkSlot) async throws -> ReadingBookmark {
        let bookmark = try await storedBookmark(in: slot)
        return try XCTUnwrap(bookmark)
    }

    func pages(_ numbers: [Int]) -> ReadingBookmarkTarget {
        let pages = numbers.map(page)
        return .pages(pages[0], pages)
    }

    func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
