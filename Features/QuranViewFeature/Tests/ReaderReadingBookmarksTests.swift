import AnnotationsService
import AppDependenciesFake
import Combine
import FeaturesSupport
import Localization
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranContentFeature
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

    // MARK: Opening

    func test_openingFromAReadingBookmark_makesItLikely() async throws {
        let red = try await place(.red, at: page(10))
        try await place(.teal, at: page(30))

        sut = makeSUT(QuranInput(readingBookmark: red))
        await observe { $0.count == 2 }

        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20)])).slot, .red)
    }

    func test_openingFromElsewhere_keepsTheNearbyReadingWhileReadingPastAnother() async throws {
        try await place(.teal, at: page(95))
        try await place(.red, at: page(110))

        sut = makeSUT(openedAt: page(100))
        await observe { $0.count == 2 }

        XCTAssertEqual(sut.button(for: [page(100)])?.slot, .teal)
        XCTAssertEqual(sut.button(for: [page(110)])?.slot, .red)
        XCTAssertEqual(sut.button(for: [page(111)])?.slot, .teal)
    }

    func test_openingOnASpread_keepsTheReadingOnItsSecondPageWhilePagingOn() async throws {
        try await place(.teal, at: page(100))
        try await place(.red, at: page(500))

        sut = makeSUT(openedAt: page(99))
        await observe { $0.count == 2 }
        // The reader shows the page alone until it's laid out.
        sut.pagesShown([page(99)])
        sut.pagesShown([page(99), page(100)])

        XCTAssertEqual(sut.button(for: [page(99), page(100)])?.slot, .teal)
        XCTAssertEqual(sut.button(for: [page(101), page(102)])?.slot, .teal)
    }

    func test_openingWithNonePlaced_afterUsingOrange_offersTeal() async {
        likely.use(.orange)

        sut = makeSUT(openedAt: page(100))
        await observe { $0.isEmpty }

        XCTAssertEqual(sut.button(for: [page(100)])?.slot, .teal)
    }

    // MARK: Changes elsewhere

    /// Such as from the Bookmarks tab, or a sync.
    func test_deletingTheLastUsedWhileReading_offersAnother() async throws {
        let red = try await place(.red, at: page(10))
        try await place(.teal, at: page(300))
        sut = makeSUT(QuranInput(readingBookmark: red))
        await observe { $0.count == 2 }

        try await service.clearReadingBookmark(in: .red)
        await observe { $0.map(\.slot) == [.teal] }

        XCTAssertEqual(sut.button(for: [page(20)])?.slot, .teal)
    }

    func test_clearingTheLastUsed_thenASyncThatSetsIt_showsTheSyncedPlace() async throws {
        let red = try await place(.red, at: page(20))
        try await place(.teal, at: page(300))
        sut = makeSUT(QuranInput(readingBookmark: red))
        await observe { $0.count == 2 }

        _ = try await sut.toggle(stored(.red), at: pages([20]))
        await observe { $0.map(\.slot) == [.teal] }
        XCTAssertEqual(sut.button(for: [page(20)])?.slot, .red, "One the reader cleared stays on offer")

        try await place(.red, at: page(40))
        await observe { $0.count == 2 }

        XCTAssertEqual(sut.button(for: [page(21)])?.action, .moveHere)
        XCTAssertEqual(sut.button(for: [page(40)])?.isHere, true)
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

        XCTAssertEqual(teal?.place, .page(page(20)))
        XCTAssertEqual(change?.action, .setHere)
    }

    func test_popoverButton_movesTheReadingItShowedToThePage() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        await observe { $0.count == 2 }

        let change = try await sut.toggle(stored(.red), at: pages([20]))
        let red = try await storedBookmark(in: .red)

        XCTAssertEqual(red?.place, .page(page(20)))
        XCTAssertEqual(change?.action, .moveHere)
        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20)])).slot, .red, "The changed reading becomes likely")
    }

    func test_popoverButton_readingOnTheSpreadsOtherPage_clearsIt() async throws {
        try await place(.orange, at: page(21))
        await observe { $0.count == 1 }

        let change = try await sut.toggle(stored(.orange), at: pages([20, 21]))
        let orange = try await storedBookmark(in: .orange)

        XCTAssertNil(orange?.place)
        XCTAssertEqual(change?.action, .clear)
        XCTAssertNotNil(change?.toast.action, "Clearing offers an undo")
        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20), page(21)])).slot, .orange, "A cleared reading stays likely")
    }

    func test_popoverButton_beforeTheReaderLoadsTheBookmarks_actsOnWhatThePopoverShowed() async throws {
        try await place(.teal, at: page(10))

        let change = try await sut.toggle(stored(.teal), at: pages([20]))
        let teal = try await storedBookmark(in: .teal)

        XCTAssertEqual(change?.action, .moveHere)
        XCTAssertEqual(teal?.place, .page(page(20)))
    }

    /// The second change comes before the observer sees the first one's bookmark.
    func test_actingTwiceQuickly_placesThenClears() async throws {
        await observe { $0.isEmpty }

        let first = try await sut.toggle(unplaced(.teal), at: pages([20]))
        let afterFirstChange = try XCTUnwrap(sut.button(for: [page(20)]))
        let second = try await sut.toggle(try XCTUnwrap(first?.bookmark), at: pages([20]))
        let teal = try await storedBookmark(in: .teal)

        XCTAssertTrue(afterFirstChange.isHere)
        XCTAssertEqual(second?.action, .clear)
        XCTAssertNil(teal?.place)
    }

    // MARK: Undo

    func test_undoingAMove_restoresTheBookmarkAndTheOneOfferedBefore() async throws {
        let red = try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        sut = makeSUT(QuranInput(readingBookmark: red))
        await observe { $0.count == 2 }

        let change = try await sut.toggle(stored(.teal), at: pages([20]))
        XCTAssertEqual(likely.lastUsed, .teal)
        let restored = expectation(description: "Offers red again")
        let observation = likely.$lastUsed.first { $0 == .red }.sink { _ in restored.fulfill() }
        defer { observation.cancel() }
        try XCTUnwrap(change?.toast.action).handler()
        await fulfillment(of: [restored], timeout: 2)

        let teal = try await storedBookmark(in: .teal)
        XCTAssertEqual(teal?.place, .page(page(30)))
    }

    func test_undoingASave_clearsTheBookmark() async throws {
        await observe { $0.isEmpty }

        let change = try await sut.toggle(unplaced(.teal), at: pages([20]))
        try XCTUnwrap(change?.toast.action, "Saving offers an undo").handler()

        try await waitForStoredBookmark(in: .teal) { $0?.place == nil }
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

    private func makeSUT(openedAt page: Page) -> ReaderReadingBookmarks {
        makeSUT(QuranInput(initialPage: page, lastPage: nil, navigationAyah: nil))
    }

    private func makeSUT(_ input: QuranInput) -> ReaderReadingBookmarks {
        ReaderReadingBookmarks(
            actions: ReadingBookmarkActions(service: service, likely: likely),
            likely: likely,
            input: input,
            annotationsObserver: observer,
            menuBuilder: ReadingBookmarkMenuBuilder(container: container),
            addBuilder: AddReadingBookmarkBuilder(container: container)
        )
    }

    @discardableResult
    private func place(_ slot: ReadingBookmarkSlot, at page: Page) async throws -> PlacedReadingBookmark {
        // The persistence service timestamps writes in milliseconds; separate the writes to avoid ties.
        try await Task.sleep(nanoseconds: 10_000_000)
        return try await service.setReadingBookmark(at: .page(page), slot: slot)
    }

    /// Starts observing and waits until the placed bookmarks, once loaded, match.
    private func observe(until predicate: @escaping ([PlacedReadingBookmark]) -> Bool) async {
        let observed = expectation(description: "Observes persisted reading bookmarks")
        let observation = observer.$readingBookmarks
            .compactMap { $0?.placed }
            .first(where: predicate)
            .sink { _ in observed.fulfill() }
        defer { observation.cancel() }
        observer.start()
        await fulfillment(of: [observed], timeout: 2)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?[slot]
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

    private func unplaced(_ slot: ReadingBookmarkSlot) -> ReadingBookmark {
        ReadingBookmarks([], quran: .hafsMadani1405)[slot]
    }

    private func stored(_ slot: ReadingBookmarkSlot) async throws -> ReadingBookmark {
        let bookmark = try await storedBookmark(in: slot)
        return try XCTUnwrap(bookmark)
    }

    private func pages(_ numbers: [Int]) -> ReadingBookmarkTarget {
        let pages = numbers.map(page)
        return .pages(pages[0], pages)
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
