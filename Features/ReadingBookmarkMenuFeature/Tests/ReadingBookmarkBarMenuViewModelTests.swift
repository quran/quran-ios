#if QURAN_SYNC
import AnnotationsService
import FeaturesSupport
import Localization
import MobileSyncTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

/// The reader bar's popover: the likely reading's button, and the list its chevron opens.
@MainActor
final class ReadingBookmarkBarMenuViewModelTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
        clock = TestClock()
        toggleCount = 0
        listShownCount = 0
    }

    override func tearDown() async throws {
        startTask?.cancel()
        startTask = nil
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    // MARK: Tap guard

    func test_tapGuard_ignoresTapsBeforeThePopoverAppears() {
        XCTAssertFalse(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: Date(), appearedAt: nil))
    }

    func test_tapGuard_ignoresTapsForAMomentAfterThePopoverAppears() {
        let appearedAt = Date(timeIntervalSinceReferenceDate: 0)

        XCTAssertFalse(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: appearedAt, appearedAt: appearedAt))
        XCTAssertFalse(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: appearedAt.addingTimeInterval(0.29), appearedAt: appearedAt))
        XCTAssertTrue(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: appearedAt.addingTimeInterval(0.3), appearedAt: appearedAt))
    }

    // MARK: Mode

    func test_opensOnTheLikelyReadingsButton() {
        let sut = makeSUT(mode: .button)

        XCTAssertEqual(sut.mode, .button)
    }

    func test_longPress_opensOnTheList() {
        let sut = makeSUT(mode: .list)

        XCTAssertEqual(sut.mode, .list)
    }

    func test_chevron_turnsThePopoverIntoTheList() async {
        let sut = await makeLoadedSUT()

        sut.showList()

        XCTAssertEqual(sut.mode, .list)
        XCTAssertEqual(listShownCount, 1)
    }

    func test_chevron_rightAfterThePopoverAppears_isIgnored() async {
        let sut = await makeLoadedSUT(waitsForTheGuard: false)

        sut.showList()

        XCTAssertEqual(sut.mode, .button)
        XCTAssertEqual(listShownCount, 0)
    }

    // MARK: Button

    func test_button_beforeTheBookmarksLoad_isLoadingAndIgnoresTaps() {
        let sut = makeSUT(mode: .button)
        sut.didAppear()
        clock.now += 1

        XCTAssertEqual(sut.buttonState, .loading)
        XCTAssertFalse(sut.toggleLikely())
        XCTAssertEqual(toggleCount, 0)
    }

    func test_button_unplacedLikelyReading_offersSettingIt() async {
        let sut = await makeLoadedSUT()

        XCTAssertEqual(sut.buttonState, .available(.init(
            slot: .teal,
            title: l("bookmarks.reading.set-here"),
            name: nil,
            location: .unplaced,
            showsNewBadge: false
        )))
    }

    func test_button_likelyReadingElsewhere_offersMovingIt() async throws {
        try await service.addReadingBookmark(at: .page(page(10)), slot: .orange)
        try await service.renameReadingBookmark(in: .orange, name: "Khatmah", quran: .hafsMadani1405)

        let sut = await makeLoadedSUT()

        XCTAssertEqual(sut.buttonState, .available(.init(
            slot: .orange,
            title: l("bookmarks.reading.move-here"),
            name: "Khatmah",
            location: .elsewhere(.page(page(10))),
            showsNewBadge: false
        )))
    }

    func test_button_likelyReadingOnTheSpreadsOtherPage_offersRemovingIt() async throws {
        try await service.addReadingBookmark(at: .page(page(21)), slot: .red)

        let sut = await makeLoadedSUT(pages: [page(20), page(21)])

        XCTAssertEqual(sut.buttonState, .available(.init(
            slot: .red,
            title: l("button.remove"),
            name: nil,
            location: .here,
            showsNewBadge: false
        )))
    }

    func test_button_actsOnTheLikelyReadingAndClosesThePopover() async {
        let sut = await makeLoadedSUT()

        let closes = sut.toggleLikely()

        XCTAssertTrue(closes)
        XCTAssertEqual(toggleCount, 1)
    }

    func test_button_rightAfterThePopoverAppears_isIgnored() async {
        let sut = await makeLoadedSUT(waitsForTheGuard: false)

        let closes = sut.toggleLikely()

        XCTAssertFalse(closes)
        XCTAssertEqual(toggleCount, 0)
    }

    // MARK: Private

    /// A clock the tests move, for the tap guard.
    private final class TestClock {
        var now = Date(timeIntervalSinceReferenceDate: 0)
    }

    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!
    private var clock: TestClock!
    private var startTask: Task<Void, Never>?
    private var toggleCount = 0
    private var listShownCount = 0

    private func makeSUT(mode: ReadingBookmarkBarMenuViewModel.Mode, pages: [Page]? = nil) -> ReadingBookmarkBarMenuViewModel {
        let pages = pages ?? [page(20)]
        let list = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: LikelyReadingBookmark()),
            target: .pages(pages[0], pages)
        )
        let clock = clock!
        return ReadingBookmarkBarMenuViewModel(
            list: list,
            mode: mode,
            toggleLikely: { [weak self] in self?.toggleCount += 1 },
            listShown: { [weak self] in self?.listShownCount += 1 },
            now: { clock.now }
        )
    }

    /// The popover on its button once the bookmarks load, shown long enough to take taps unless `waitsForTheGuard` is
    /// false.
    private func makeLoadedSUT(pages: [Page]? = nil, waitsForTheGuard: Bool = true) async -> ReadingBookmarkBarMenuViewModel {
        let sut = makeSUT(mode: .button, pages: pages)
        startTask = await startMenu(sut.list)
        sut.didAppear()
        if waitsForTheGuard {
            clock.now += ReadingBookmarkBarMenuTapGuard.delay
        }
        return sut
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
