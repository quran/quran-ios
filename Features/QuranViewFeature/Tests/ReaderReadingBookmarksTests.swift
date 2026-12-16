#if QURAN_SYNC
import AnnotationsService
import AppDependenciesFake
import Combine
import FeaturesSupport
import Localization
import MobileSyncTestSupport
import NoorUI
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
        likely = container.likelyReadingBookmark
        sut = makeSUT(openedFrom: nil)
    }

    override func tearDown() async throws {
        observer.stop()
        observer = nil
        sut = nil
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    // MARK: Opening

    func test_openingFromAReadingBookmark_makesItLikely() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))

        sut = makeSUT(openedFrom: .red)
        await observe { $0.count == 2 }

        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20)])).slot, .red)
    }

    // MARK: Button

    func test_button_beforeTheBookmarksLoad_isDisabled() throws {
        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertFalse(button.isEnabled)
    }

    func test_button_unnamedLikelyReadingElsewhere_offersMovingItAndTellsVoiceOverItsColorAndWhereItIs() async throws {
        try await place(.teal, at: page(10))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertTrue(button.isEnabled)
        XCTAssertEqual(button.slot, .teal)
        XCTAssertFalse(button.isHere)
        XCTAssertEqual(button.action, .moveHere)
        let location = MultipartText.localizedFormat("bookmarks.reading.location", "\(page: page(10))").accessibilityText
        XCTAssertEqual(button.accessibilityValue, l("highlight.color.teal") + l("list.separator.comma") + location)
    }

    func test_button_likelyReadingOnTheSpreadsOtherPage_isHere() async throws {
        try await place(.orange, at: page(21))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20), page(21)]))

        XCTAssertEqual(button.slot, .orange)
        XCTAssertTrue(button.isHere)
    }

    // MARK: Popover button

    func test_popoverButton_setsAnUnplacedReadingHere() async throws {
        await observe { $0.isEmpty }

        let change = try await sut.toggle(unplaced(.teal), at: pages([20]))
        let teal = try await storedBookmark(in: .teal)

        XCTAssertEqual(teal?.placement, .page(page(20)))
        XCTAssertEqual(change?.action, .setHere)
        XCTAssertNotNil(change?.toast.action, "Saving offers an undo")
    }

    func test_popoverButton_movesTheReadingItShowedToThePage() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        await observe { $0.count == 2 }

        let change = try await sut.toggle(stored(.red), at: pages([20]))
        let red = try await storedBookmark(in: .red)

        XCTAssertEqual(red?.placement, .page(page(20)))
        XCTAssertEqual(change?.action, .moveHere)
        XCTAssertNotNil(change?.toast.action, "Moving offers an undo")
        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20)])).slot, .red, "The changed reading becomes likely")
    }

    func test_popoverButton_readingOnTheSpreadsOtherPage_removesIt() async throws {
        try await place(.orange, at: page(21))
        await observe { $0.count == 1 }

        let change = try await sut.toggle(stored(.orange), at: pages([20, 21]))
        let orange = try await storedBookmark(in: .orange)

        XCTAssertEqual(orange?.placement, .unplaced)
        XCTAssertEqual(change?.action, .remove)
        XCTAssertNotNil(change?.toast.action, "Removing offers an undo")
        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20), page(21)])).slot, .orange, "A removed reading stays likely")
    }

    /// The popover acts on what it showed, even before the reader's own observer loads the bookmarks.
    func test_popoverButton_beforeTheReaderLoadsTheBookmarks_actsOnWhatThePopoverShowed() async throws {
        try await place(.teal, at: page(10))

        let change = try await sut.toggle(stored(.teal), at: pages([20]))
        let teal = try await storedBookmark(in: .teal)

        XCTAssertEqual(change?.action, .moveHere)
        XCTAssertEqual(teal?.placement, .page(page(20)))
    }

    /// The second change comes before the observer sees the first one's bookmark.
    func test_actingTwiceQuickly_placesThenRemoves() async throws {
        await observe { $0.isEmpty }

        let first = try await sut.toggle(unplaced(.teal), at: pages([20]))
        let afterFirstChange = try XCTUnwrap(sut.button(for: [page(20)]))
        let second = try await sut.toggle(try XCTUnwrap(first?.bookmark), at: pages([20]))
        let teal = try await storedBookmark(in: .teal)

        XCTAssertTrue(afterFirstChange.isHere)
        XCTAssertEqual(second?.action, .remove)
        XCTAssertEqual(teal?.placement, .unplaced)
    }

    // MARK: Undo

    func test_undoingAMove_restoresTheBookmarkAndTheLikelyReading() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        await observe { $0.count == 2 }

        let change = try await sut.toggle(stored(.teal), at: pages([20]))
        try XCTUnwrap(change?.toast.action).handler()
        try await waitForStoredBookmark(in: .teal) { $0?.placement == .page(page(30)) }

        XCTAssertNil(likely.chosenSlot, "The most recently placed reading is likely again, not a chosen one")
    }

    func test_undoingASave_clearsTheBookmark() async throws {
        await observe { $0.isEmpty }

        let change = try await sut.toggle(unplaced(.teal), at: pages([20]))
        try XCTUnwrap(change?.toast.action, "Saving offers an undo").handler()

        try await waitForStoredBookmark(in: .teal) { $0?.placement == .unplaced }
    }

    // MARK: Toasts

    func test_popoverButtonToast_callsAnUnnamedLikelyReadingAReadingBookmark() async throws {
        await observe { $0.isEmpty }

        let change = try await sut.toggle(unplaced(.teal), at: pages([20]))

        XCTAssertEqual(
            change?.toast.message.accessibilityText,
            MultipartText.localizedFormat("ayah.menu.reading-bookmark.saved", "\(page: page(20))").accessibilityText
        )
    }

    // MARK: Ribbon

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
    private let container = AppDependenciesFake()
    private var service: MobileSyncReadingBookmarkService!
    private var observer: QuranAnnotationsObserver!
    private var likely: LikelyReadingBookmark!
    private var sut: ReaderReadingBookmarks!

    private func makeSUT(openedFrom slot: ReadingBookmarkSlot?) -> ReaderReadingBookmarks {
        ReaderReadingBookmarks(
            actions: ReadingBookmarkActions(service: service, likely: likely),
            likely: likely,
            openedFrom: slot,
            annotationsObserver: observer,
            menuBuilder: ReadingBookmarkMenuBuilder(container: container)
        )
    }

    private func place(_ slot: ReadingBookmarkSlot, at page: Page) async throws {
        // The persistence service timestamps writes in milliseconds; separate the writes to avoid ties.
        try await Task.sleep(nanoseconds: 10_000_000)
        try await service.addReadingBookmark(at: .page(page), slot: slot)
    }

    /// Starts observing and waits until the placed bookmarks, once loaded, match.
    private func observe(until predicate: @escaping ([PlacedReadingBookmark]) -> Bool) async {
        let observed = expectation(description: "Observes persisted reading bookmarks")
        let observation = observer.$readingBookmarks
            .dropFirst() // The empty value before the first load.
            .first(where: predicate)
            .sink { _ in observed.fulfill() }
        defer { observation.cancel() }
        observer.start()
        await fulfillment(of: [observed], timeout: 2)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?.first { $0.slot == slot }
    }

    /// Waits for an undo, which saves after its toast action returns.
    private func waitForStoredBookmark(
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

    /// An unplaced reading, as the popover shows a slot never placed.
    private func unplaced(_ slot: ReadingBookmarkSlot) -> ReadingBookmark {
        [ReadingBookmark]().readingBookmark(in: slot)
    }

    /// A reading as stored, as the popover shows it.
    private func stored(_ slot: ReadingBookmarkSlot) async throws -> ReadingBookmark {
        let bookmark = try await storedBookmark(in: slot)
        return try XCTUnwrap(bookmark)
    }

    /// The pages on screen, saving to the first.
    private func pages(_ numbers: [Int]) -> ReadingBookmarkTarget {
        let pages = numbers.map(page)
        return .pages(pages[0], pages)
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
