import AnalyticsFake
import AnnotationsService
import AppDependenciesFake
import FeaturesSupport
import Localization
import MobileCoreTestSupport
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

    // MARK: Mode

    func test_builder_opensOnTheButtonOrTheListAtThePagesOnScreen() {
        let pages = [page(20), page(21)]
        let button = buildBar(showsList: false, pages: pages)
        let list = buildBar(showsList: true, pages: pages)

        XCTAssertEqual(button.viewModel.mode, .button)
        XCTAssertEqual(list.viewModel.mode, .list)
        XCTAssertEqual(button.viewModel.list.target, .pages(page(20), pages))
    }

    func test_chevron_turnsThePopoverIntoTheList() async {
        let sut = await makeLoadedSUT()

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

        XCTAssertEqual(sut.buttonState, .loading)
        XCTAssertFalse(sut.toggleLikely())
        XCTAssertTrue(toggles.isEmpty)
    }

    func test_button_likelyReadingOnTheSpreadsOtherPage_offersRemovingIt() async throws {
        try await service.setReadingBookmark(at: .page(page(21)), slot: .red)

        let sut = await makeLoadedSUT(pages: [page(20), page(21)])

        XCTAssertEqual(sut.buttonState, .available(.init(
            slot: .red,
            title: l("bookmarks.reading.clear"),
            name: nil,
            location: .here,
            showsNewBadge: false
        )))
    }

    func test_button_readingOnThePagesOnScreen_isOfferedOverTheChosenReading() async throws {
        try await service.setReadingBookmark(at: .page(page(10)), slot: .teal)
        try await service.setReadingBookmark(at: .page(page(21)), slot: .orange)
        likely.use(.teal)

        let sut = await makeLoadedSUT(pages: [page(20), page(21)])

        XCTAssertEqual(sut.list.likelyBookmark?.slot, .orange)
        XCTAssertEqual(sut.buttonState, .available(.init(
            slot: .orange,
            title: l("bookmarks.reading.clear"),
            name: nil,
            location: .here,
            showsNewBadge: false
        )))
    }

    func test_button_actsOnTheReadingItShowsAtThePagesOnScreenAndClosesThePopover() async throws {
        try await service.setReadingBookmark(at: .page(page(21)), slot: .red)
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

    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!
    private var likely = LikelyReadingBookmark()
    private var startTask: Task<Void, Never>?
    private var toggles: [(bookmark: ReadingBookmark, target: ReadingBookmarkTarget)] = []
    private var acceptsToggle = true
    private var listShownCount = 0

    private func makeSUT(pages: [Page]? = nil) -> ReadingBookmarkBarMenuViewModel {
        let pages = pages ?? [page(20)]
        let list = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: likely),
            target: .pages(pages[0], pages),
            analytics: AnalyticsLibrarySpy(),
            add: { _, _ in },
            undoFailed: { XCTFail("Undo failed: \($0)") }
        )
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
            listShown: { [weak self] in self?.listShownCount += 1 }
        )
    }

    private func makeLoadedSUT(pages: [Page]? = nil) async -> ReadingBookmarkBarMenuViewModel {
        let sut = makeSUT(pages: pages)
        startTask = await startMenu(sut.list)
        return sut
    }

    private func buildBar(showsList: Bool, pages: [Page]) -> ReadingBookmarkBarMenuViewController {
        ReadingBookmarkMenuBuilder(container: AppDependenciesFake()).buildBar(
            page: pages[0],
            pages: pages,
            showsList: showsList,
            toggleLikely: { _, _ in true },
            listShown: {},
            add: { _, _ in },
            undoFailed: { _ in }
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
