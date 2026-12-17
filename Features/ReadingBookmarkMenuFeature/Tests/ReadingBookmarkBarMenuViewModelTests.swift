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

    func test_tapGuard_ignoresTapsForADoubleTapsLengthAfterThePopoverStartsPresenting() async {
        let sut = makeSUT()
        startTask = await startMenu(sut.list)
        let presentedAt = clock.now

        XCTAssertFalse(sut.toggleLikely())
        sut.willPresent()
        clock.now = presentedAt + ReadingBookmarkBarMenuTapGuard.delay - 0.01
        XCTAssertFalse(sut.toggleLikely())
        clock.now = presentedAt + ReadingBookmarkBarMenuTapGuard.delay
        XCTAssertTrue(sut.toggleLikely())
        XCTAssertEqual(toggles.count, 1)
    }

    /// Regression: the guard started at viewDidAppear, which on iOS 26 comes over a second after the popover looks open,
    /// so the first tap on it did nothing.
    func test_tapGuard_startsWhenThePopoverStartsAppearingNotWhenItSettles() async {
        let sut = makeSUT()
        startTask = await startMenu(sut.list)
        let controller = ReadingBookmarkBarMenuViewController(viewModel: sut)

        controller.beginAppearanceTransition(true, animated: true)
        clock.now += ReadingBookmarkBarMenuTapGuard.delay

        XCTAssertTrue(sut.toggleLikely())
    }

    // MARK: Mode

    func test_builder_opensOnTheButtonOrTheListAtThePagesOnScreen() {
        let pages = [page(20), page(21)]
        let button = buildBar(showsList: false, pages: pages)
        let list = buildBar(showsList: true, pages: pages)

        XCTAssertEqual(button.viewModel.mode, .button)
        XCTAssertEqual(list.viewModel.mode, .list)
        XCTAssertEqual(button.viewModel.list.target, .pages(page(20), pages))
    }

    func test_chevron_pastTheTapGuard_turnsThePopoverIntoTheList() async {
        let sut = await makeLoadedSUT(waitsForTheGuard: false)

        sut.showList()
        XCTAssertEqual(sut.mode, .button)
        clock.now += ReadingBookmarkBarMenuTapGuard.delay
        sut.showList()

        XCTAssertEqual(sut.mode, .list)
        XCTAssertEqual(listShownCount, 1)
    }

    func test_longPressWhileShowing_turnsTheButtonIntoTheListOnce() {
        let sut = makeSUT()

        XCTAssertTrue(sut.switchToList())
        XCTAssertFalse(sut.switchToList())
        XCTAssertEqual(sut.mode, .list)
        XCTAssertEqual(listShownCount, 0, "The long press logs how it opened the list itself")
    }

    // MARK: Button

    func test_button_beforeTheBookmarksLoad_isLoadingAndIgnoresTaps() {
        let sut = makeSUT()
        sut.willPresent()
        clock.now += 1

        XCTAssertEqual(sut.buttonState, .loading)
        XCTAssertFalse(sut.toggleLikely())
        XCTAssertTrue(toggles.isEmpty)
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

    // MARK: Width

    func test_width_growsWithTextSizeInsideTheWindow() {
        let grown = width(window: 874, .accessibilityLarge)

        XCTAssertEqual(width(window: 874, .large), 320)
        XCTAssertGreaterThan(grown, 320)
        XCTAssertLessThanOrEqual(grown, 560)
        XCTAssertEqual(width(window: 375, .accessibilityLarge), 343)
    }

    // MARK: Private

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

    private func makeSUT(pages: [Page]? = nil) -> ReadingBookmarkBarMenuViewModel {
        let pages = pages ?? [page(20)]
        let list = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: LikelyReadingBookmark()),
            target: .pages(pages[0], pages)
        )
        let clock = clock!
        return ReadingBookmarkBarMenuViewModel(
            list: list,
            mode: .button,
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

    private func makeLoadedSUT(pages: [Page]? = nil, waitsForTheGuard: Bool = true) async -> ReadingBookmarkBarMenuViewModel {
        let sut = makeSUT(pages: pages)
        startTask = await startMenu(sut.list)
        sut.willPresent()
        if waitsForTheGuard {
            clock.now += ReadingBookmarkBarMenuTapGuard.delay
        }
        return sut
    }

    private func buildBar(showsList: Bool, pages: [Page]) -> ReadingBookmarkBarMenuViewController {
        ReadingBookmarkMenuBuilder(container: AppDependenciesFake()).buildBar(
            page: pages[0],
            pages: pages,
            showsList: showsList,
            toggleLikely: { _, _ in true },
            listShown: {}
        )
    }

    private func width(window: CGFloat, _ size: UIContentSizeCategory) -> CGFloat {
        ReadingBookmarkBarMenuViewController.preferredWidth(
            windowWidth: window,
            traits: UITraitCollection(preferredContentSizeCategory: size)
        )
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
