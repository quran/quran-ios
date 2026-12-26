import AnnotationsService
import FeaturesSupport
import Localization
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

/// The menu opened for pages: one page, or both pages of an iPad spread.
@MainActor
final class ReadingBookmarkMenuPageTargetTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        resetExplanationPreferences()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        resetExplanationPreferences()
        service = nil
        try await super.tearDown()
    }

    func test_pageTarget_usesFirstVisiblePage() async throws {
        let firstPage = Quran.hafsMadani1405.pages[40]
        let secondPage = Quran.hafsMadani1405.pages[41]
        let sut = makeSUT(target: .pages(firstPage, [secondPage, firstPage]))
        let startTask = await start(sut)
        defer { startTask.cancel() }

        _ = await sut.select(.orange)
        let storedBookmark = try await storedBookmark(in: .orange)

        XCTAssertEqual(storedBookmark?.place, .page(firstPage))
    }

    func test_spreadTarget_selectSlotOnOtherVisiblePage_clearsItInsteadOfMoving() async throws {
        let firstPage = Quran.hafsMadani1405.pages[298]
        let secondPage = Quran.hafsMadani1405.pages[299]
        try await service.setReadingBookmark(at: .page(secondPage), slot: .orange)
        let sut = makeSUT(target: .pages(firstPage, [firstPage, secondPage]))
        let startTask = await start(sut)
        defer { startTask.cancel() }

        let toast = await sut.select(.orange)
        let storedBookmark = try await storedBookmark(in: .orange)

        XCTAssertNil(storedBookmark?.place)
        XCTAssertEqual(
            toast?.message.accessibilityText,
            lFormat("bookmarks.reading.named.cleared", l("highlight.color.orange"))
        )
        XCTAssertEqual(toast?.subtitle?.accessibilityText, lFormat("bookmarks.reading.toast.was-at", "Al-Kahf, Page 300"))
    }

    func test_spreadTarget_selectSlotPlacedElsewhere_movesItToTargetPage() async throws {
        let firstPage = Quran.hafsMadani1405.pages[298]
        let secondPage = Quran.hafsMadani1405.pages[299]
        try await service.setReadingBookmark(at: .page(Quran.hafsMadani1405.pages[10]), slot: .orange)
        let sut = makeSUT(target: .pages(firstPage, [firstPage, secondPage]))
        let startTask = await start(sut)
        defer { startTask.cancel() }

        _ = await sut.select(.orange)
        let storedBookmark = try await storedBookmark(in: .orange)

        XCTAssertEqual(storedBookmark?.place, .page(firstPage))
    }

    func test_selectUnsetSlotAtPageTarget_toastNamesTheSlotAndPageWithItsFirstSura() async {
        let page = Quran.hafsMadani1405.pages[199]
        let sut = makeSUT(target: .pages(page, [page]))
        let startTask = await start(sut)
        defer { startTask.cancel() }

        let toast = await sut.select(.orange)

        XCTAssertEqual(
            toast?.message.accessibilityText,
            lFormat("bookmarks.reading.named.saved", l("highlight.color.orange"), "At-Tawbah, Page 200")
        )
    }

    func test_pageTarget_exposesBookmarkOnCurrentPage() async throws {
        let page = Quran.hafsMadani1405.pages[40]
        try await service.setReadingBookmark(at: .page(page), slot: .teal)
        let sut = makeSUT(target: .pages(page, [page]))
        let startTask = await start(sut)
        defer { startTask.cancel() }

        let current = sut.items.first { $0.slot == .teal }
        XCTAssertEqual(current?.place, .page(page))
        XCTAssertEqual(sut.target.place, .page(page))
    }

    func test_singlePageTarget_selectSlotOnOtherPageOfSpread_movesItHere() async throws {
        // The ribbon passes only its own page, so it's how a bookmark moves between the pages of a spread.
        let firstPage = Quran.hafsMadani1405.pages[298]
        let secondPage = Quran.hafsMadani1405.pages[299]
        try await service.setReadingBookmark(at: .page(firstPage), slot: .teal)
        try await service.setReadingBookmark(at: .page(secondPage), slot: .orange)
        let sut = makeSUT(target: .pages(firstPage, [firstPage]))
        let startTask = await start(sut)
        defer { startTask.cancel() }

        let toast = await sut.select(.orange)
        let movedBookmark = try await storedBookmark(in: .orange)
        let unchangedBookmark = try await storedBookmark(in: .teal)

        XCTAssertEqual(movedBookmark?.place, .page(firstPage))
        XCTAssertEqual(unchangedBookmark?.place, .page(firstPage))
        XCTAssertNotNil(toast?.action)
    }

    // MARK: Private

    private func resetExplanationPreferences() {
        ReadingBookmarkExplanationPreferences.shared.hasExplainedSave = false
        ReadingBookmarkExplanationPreferences.shared.hasExplainedMove = false
    }

    private func makeSUT(target: ReadingBookmarkMenuViewModel.Target) -> ReadingBookmarkMenuViewModel {
        ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: LikelyReadingBookmark()),
            target: target,
            add: { _, _ in },
            undoFailed: { XCTFail("Undo failed: \($0)") }
        )
    }

    private func start(_ sut: ReadingBookmarkMenuViewModel) async -> Task<Void, Never> {
        await startMenu(sut)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        try await storedReadingBookmark(in: slot, service: service)
    }
}
