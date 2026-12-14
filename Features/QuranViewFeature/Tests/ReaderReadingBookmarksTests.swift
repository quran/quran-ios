#if QURAN_SYNC
import AnnotationsService
import Combine
import Localization
import MobileSyncTestSupport
import QuranAnnotations
import QuranKit
import ReadingBookmarkMenuFeature
import XCTest
@testable import QuranViewFeature

@MainActor
final class ReaderReadingBookmarksTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
        observer = QuranAnnotationsObserver(
            noteService: MobileSyncNoteService(quranDataService: database.quranDataService),
            highlightService: MobileSyncAyahHighlightService(quranDataService: database.quranDataService),
            collectionService: AyahBookmarkCollectionService(quranDataService: database.quranDataService),
            readingBookmarkService: service,
            quran: .hafsMadani1405,
            overlayService: VerseOverlayService()
        )
        likely = LikelyReadingBookmark()
        sut = ReaderReadingBookmarks(
            actions: ReadingBookmarkActions(service: service, likely: likely),
            annotationsObserver: observer
        )
    }

    override func tearDown() async throws {
        observer.stop()
        observer = nil
        sut = nil
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    func test_button_likelyReadingElsewhere_showsItsOutlineAndOffersMovingIt() async throws {
        try await place(.teal, at: page(10))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.slot, .teal)
        XCTAssertFalse(button.isHere)
        XCTAssertEqual(button.title, lFormat("bookmarks.reading.move-named-here", l("ayah.menu.reading-bookmark.title")))
    }

    func test_button_namedLikelyReading_usesItsName() async throws {
        try await place(.teal, at: page(10))
        try await service.renameReadingBookmark(in: .teal, name: "Khatmah", quran: .hafsMadani1405)
        await observe { $0.first?.name == "Khatmah" }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.title, lFormat("bookmarks.reading.move-named-here", "Khatmah"))
    }

    func test_button_likelyReadingOnTheSpreadsOtherPage_isHere() async throws {
        try await place(.orange, at: page(21))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20), page(21)]))

        XCTAssertEqual(button.slot, .orange)
        XCTAssertTrue(button.isHere)
    }

    func test_tap_movesTheLikelyReadingToThePage() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        await observe { $0.count == 2 }
        likely.quranOpened(from: .red)

        let toast = try await sut.toggle(nil, at: [page(20)])
        let red = try await storedBookmark(in: .red)

        XCTAssertEqual(red?.placement, .page(page(20)))
        XCTAssertNotNil(toast?.action, "Moving offers an undo")
    }

    func test_tap_whenTheLikelyReadingIsHere_removesIt() async throws {
        try await place(.orange, at: page(20))
        await observe { $0.count == 1 }

        let toast = try await sut.toggle(nil, at: [page(20)])
        let orange = try await storedBookmark(in: .orange)

        XCTAssertEqual(orange?.placement, .unplaced)
        XCTAssertNotNil(toast?.action, "Removing offers an undo")
        XCTAssertEqual(likely.chosenSlot, .orange, "A removed reading stays likely, so another tap puts it back")
    }

    func test_tap_beforeTheBookmarksLoad_isIgnored() async throws {
        try await place(.teal, at: page(10))

        let toast = try await sut.toggle(nil, at: [page(20)])
        let teal = try await storedBookmark(in: .teal)

        XCTAssertNil(toast)
        XCTAssertEqual(teal?.placement, .page(page(10)))
    }

    func test_menu_whenTheLikelyReadingIsElsewhere_offersTheOtherTwoAndTheList() async throws {
        try await place(.red, at: page(30))
        try await place(.teal, at: page(10))
        await observe { $0.count == 2 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.menu, [
            [
                .toggle(.orange, title: lFormat("bookmarks.reading.set-named-here", l("highlight.color.orange")), isDestructive: false),
                .toggle(.red, title: lFormat("bookmarks.reading.move-named-here", l("highlight.color.red")), isDestructive: false),
            ],
            [.showAll],
        ])
    }

    func test_menu_whenTheLikelyReadingIsHere_offersRemovingIt() async throws {
        try await place(.teal, at: page(20))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.menu, [
            [
                .toggle(.orange, title: lFormat("bookmarks.reading.set-named-here", l("highlight.color.orange")), isDestructive: false),
                .toggle(.red, title: lFormat("bookmarks.reading.set-named-here", l("highlight.color.red")), isDestructive: false),
            ],
            [.toggle(.teal, title: lFormat("bookmarks.reading.remove-named", l("ayah.menu.reading-bookmark.title")), isDestructive: true)],
            [.showAll],
        ])
    }

    func test_menu_whenAnotherReadingIsHere_offersRemovingThatOne() async throws {
        try await place(.red, at: page(20))
        try await place(.teal, at: page(10))
        await observe { $0.count == 2 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.slot, .teal)
        XCTAssertEqual(
            button.menu.first?.last,
            .toggle(.red, title: lFormat("bookmarks.reading.remove-named", l("highlight.color.red")), isDestructive: true)
        )
    }

    func test_ribbonTap_makesItsReadingTheLikelyOne() async throws {
        try await place(.teal, at: page(10))
        try await place(.orange, at: page(20))
        await observe { $0.count == 2 }

        sut.focus(on: .page(page(10)))
        let button = try XCTUnwrap(sut.button(for: [page(10)]))

        XCTAssertEqual(button.slot, .teal)
        XCTAssertTrue(button.isHere)
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!
    private var observer: QuranAnnotationsObserver!
    private var likely: LikelyReadingBookmark!
    private var sut: ReaderReadingBookmarks!

    private func place(_ slot: ReadingBookmarkSlot, at page: Page) async throws {
        // The persistence service timestamps writes in milliseconds; separate the writes to avoid ties.
        try await Task.sleep(nanoseconds: 10_000_000)
        try await service.addReadingBookmark(at: .page(page), slot: slot)
    }

    /// Starts observing and waits until the placed bookmarks match.
    private func observe(until predicate: @escaping ([PlacedReadingBookmark]) -> Bool) async {
        let observed = expectation(description: "Observes persisted reading bookmarks")
        let observation = observer.$readingBookmarks.first(where: predicate)
            .sink { _ in observed.fulfill() }
        defer { observation.cancel() }
        observer.start()
        await fulfillment(of: [observed], timeout: 2)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?.first { $0.slot == slot }
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
