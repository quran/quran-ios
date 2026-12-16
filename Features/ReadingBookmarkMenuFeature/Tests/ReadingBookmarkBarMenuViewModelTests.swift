#if QURAN_SYNC
import AnnotationsService
import AppDependenciesFake
import FeaturesSupport
import Localization
import MobileSyncTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import UIKit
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
        toggles = []
        acceptsToggle = true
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

    func test_tapGuard_ignoresTapsBeforeThePopoverFinishesPresenting() {
        XCTAssertFalse(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: Date(), presentedAt: nil))
    }

    func test_tapGuard_ignoresTapsForHalfASecondAfterThePopoverFinishesPresenting() {
        let presentedAt = Date(timeIntervalSinceReferenceDate: 0)

        XCTAssertEqual(ReadingBookmarkBarMenuTapGuard.delay, 0.5)
        XCTAssertFalse(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: presentedAt, presentedAt: presentedAt))
        XCTAssertFalse(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: presentedAt.addingTimeInterval(0.49), presentedAt: presentedAt))
        XCTAssertTrue(ReadingBookmarkBarMenuTapGuard.acceptsTap(at: presentedAt.addingTimeInterval(0.5), presentedAt: presentedAt))
    }

    /// The clock starts when the presentation finishes, not when the popover's content first appears, so the
    /// popover's own animation doesn't use up the guard.
    func test_button_whileThePopoverPresents_ignoresTapsHowEverLongItTakes() async {
        let sut = makeSUT(mode: .button)
        startTask = await startMenu(sut.list)
        clock.now += 10

        XCTAssertFalse(sut.toggleLikely())
        sut.didPresent()
        clock.now += 0.49
        XCTAssertFalse(sut.toggleLikely())
        clock.now += 0.01
        XCTAssertTrue(sut.toggleLikely())
        XCTAssertEqual(toggles.count, 1)
    }

    // MARK: Mode

    func test_builder_opensOnTheLikelyReadingsButton() {
        let popover = buildBar(showsList: false)

        XCTAssertEqual(popover.viewModel.mode, .button)
    }

    func test_builder_longPress_opensOnTheList() {
        let popover = buildBar(showsList: true)

        XCTAssertEqual(popover.viewModel.mode, .list)
    }

    func test_builder_actsAtThePagesOnScreen() {
        let popover = buildBar(showsList: false, pages: [page(20), page(21)])

        XCTAssertEqual(popover.viewModel.list.target, .pages(page(20), [page(20), page(21)]))
    }

    func test_chevron_turnsThePopoverIntoTheList() async {
        let sut = await makeLoadedSUT()

        sut.showList()

        XCTAssertEqual(sut.mode, .list)
        XCTAssertEqual(listShownCount, 1)
    }

    func test_longPressWhileShowing_turnsTheButtonIntoTheListOnce() {
        let sut = makeSUT(mode: .button)

        XCTAssertTrue(sut.switchToList())
        XCTAssertFalse(sut.switchToList())
        XCTAssertEqual(sut.mode, .list)
        XCTAssertEqual(listShownCount, 0, "The long press logs how it opened the list itself")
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
        sut.didPresent()
        clock.now += 1

        XCTAssertEqual(sut.buttonState, .loading)
        XCTAssertFalse(sut.toggleLikely())
        XCTAssertTrue(toggles.isEmpty)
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

    func test_button_actsOnTheReadingItShowsAtThePagesOnScreenAndClosesThePopover() async throws {
        try await service.addReadingBookmark(at: .page(page(21)), slot: .red)
        let stored = try await storedReadingBookmark(in: .red, service: service)
        let shown = try XCTUnwrap(stored)
        let sut = await makeLoadedSUT(pages: [page(20), page(21)])

        let closes = sut.toggleLikely()

        XCTAssertTrue(closes)
        XCTAssertEqual(toggles.map(\.bookmark), [shown])
        XCTAssertEqual(toggles.map(\.target), [.pages(page(20), [page(20), page(21)])])
    }

    func test_button_whenTheReaderCantTakeTheChange_keepsThePopoverOpen() async {
        acceptsToggle = false
        let sut = await makeLoadedSUT()

        let closes = sut.toggleLikely()

        XCTAssertFalse(closes)
        XCTAssertEqual(toggles.count, 1)
    }

    func test_button_rightAfterThePopoverPresents_isIgnored() async {
        let sut = await makeLoadedSUT(waitsForTheGuard: false)

        let closes = sut.toggleLikely()

        XCTAssertFalse(closes)
        XCTAssertTrue(toggles.isEmpty)
    }

    // MARK: Width

    func test_width_isAPopoversUsualWidthAtTheDefaultTextSize() {
        let width = ReadingBookmarkBarMenuViewController.preferredWidth(windowWidth: 874, traits: traits(.large))

        XCTAssertEqual(width, 320)
    }

    func test_width_growsWithTextSizeWhereTheWindowHasRoom() {
        let width = ReadingBookmarkBarMenuViewController.preferredWidth(windowWidth: 874, traits: traits(.accessibilityLarge))

        XCTAssertGreaterThan(width, 320)
        XCTAssertLessThanOrEqual(width, 560)
    }

    func test_width_staysInsideTheWindow() {
        let width = ReadingBookmarkBarMenuViewController.preferredWidth(windowWidth: 375, traits: traits(.accessibilityLarge))

        XCTAssertEqual(width, 343)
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
    private var toggles: [(bookmark: ReadingBookmark, target: ReadingBookmarkTarget)] = []
    private var acceptsToggle = true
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
            toggleLikely: { [weak self] bookmark, target in
                guard let self else {
                    return false
                }
                toggles.append((bookmark, target))
                return acceptsToggle
            },
            listShown: { [weak self] in self?.listShownCount += 1 },
            now: { clock.now }
        )
    }

    /// The popover on its button once the bookmarks load, shown long enough to take taps unless `waitsForTheGuard` is
    /// false.
    private func makeLoadedSUT(pages: [Page]? = nil, waitsForTheGuard: Bool = true) async -> ReadingBookmarkBarMenuViewModel {
        let sut = makeSUT(mode: .button, pages: pages)
        startTask = await startMenu(sut.list)
        sut.didPresent()
        if waitsForTheGuard {
            clock.now += ReadingBookmarkBarMenuTapGuard.delay
        }
        return sut
    }

    private func buildBar(showsList: Bool, pages: [Page]? = nil) -> ReadingBookmarkBarMenuViewController {
        let pages = pages ?? [page(20)]
        return ReadingBookmarkMenuBuilder(container: AppDependenciesFake()).buildBar(
            page: pages[0],
            pages: pages,
            showsList: showsList,
            toggleLikely: { _, _ in true },
            listShown: {}
        )
    }

    private func traits(_ size: UIContentSizeCategory) -> UITraitCollection {
        UITraitCollection(preferredContentSizeCategory: size)
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
