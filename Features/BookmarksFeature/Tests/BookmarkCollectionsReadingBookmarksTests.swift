import AnalyticsFake
import Localization
import NoorUI
import QuranAnnotations
import QuranKit
import ReadingService
import UIKit
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature

@MainActor
final class BookmarkCollectionsReadingBookmarksTests: BookmarkCollectionsTestCase {
    private let quran = ReadingPreferences.shared.reading.quran
    private var service: MobileSyncReadingBookmarkService { makeReadingBookmarkService() }

    // MARK: Listing

    func test_nothingInUse_listsAnEmptyTealWithoutEdit() async {
        let sut = await startedSUT()

        XCTAssertEqual(rows(sut), [.init(slot: .teal)])
        XCTAssertFalse(sut.hasDeletableItems)
    }

    func test_listsTheOnesInUse_asTealRedOrange() async throws {
        try await service.addReadingBookmark(in: .orange, name: "Review", at: nil, quran: quran)
        try await service.setReadingBookmark(at: page(5), slot: .teal)
        try await service.setReadingBookmark(at: page(300), slot: .red)

        let sut = await startedSUT()

        XCTAssertEqual(rows(sut), [
            .init(slot: .teal, place: page(5)),
            .init(slot: .red, place: page(300)),
            .init(slot: .orange, name: "Review"),
        ])
    }

    func test_editButton_showsForAReadingBookmarkWithOnlyAName() async throws {
        try await service.addReadingBookmark(in: .red, name: "Review", at: nil, quran: quran)
        let sut = makeSUT()
        let viewController = BookmarkCollectionsViewController(viewModel: sut)
        await start(sut)

        await waitUntil { viewController.navigationItem.rightBarButtonItems?.count == 1 }

        let systemEditTitle = UIBarButtonItem(barButtonSystemItem: .edit, target: nil, action: nil).title
        XCTAssertEqual(viewController.navigationItem.rightBarButtonItem?.title, systemEditTitle)
    }

    // MARK: Opening

    func test_select_opensTheQuranFromAPlacedBookmark() async throws {
        let bookmark = try await service.setReadingBookmark(at: page(270), slot: .orange)
        var opened: [PlacedReadingBookmark] = []
        let navigationController = navigationControllerInWindow()
        let sut = makeSUT(navigationController: navigationController, navigateToReadingBookmark: { opened.append($0) })

        sut.selectReadingBookmark(ReadingBookmark(bookmark))

        XCTAssertEqual(opened, [bookmark])
        XCTAssertNil(navigationController.presentedViewController)
    }

    func test_select_oneThatIsntSet_saysHowToSetIt() async throws {
        let named = try await service.addReadingBookmark(in: .red, name: "Memorization", at: nil, quran: quran)
        var opened: [PlacedReadingBookmark] = []
        let navigationController = navigationControllerInWindow()
        let sut = makeSUT(navigationController: navigationController, navigateToReadingBookmark: { opened.append($0) })

        sut.selectReadingBookmark(named)

        let alert = try XCTUnwrap(navigationController.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.title, "Memorization isn't set yet")
        XCTAssertEqual(alert.actions.map(\.title), [l("button.ok")])
        XCTAssertEqual(opened, [])
    }

    // MARK: Adding

    func test_add_withTwoInUse_opensTheSheet() async throws {
        try await service.setReadingBookmark(at: page(5), slot: .teal)
        try await service.setReadingBookmark(at: page(300), slot: .red)
        let navigationController = navigationControllerInWindow()
        let sut = await startedSUT(navigationController: navigationController)

        sut.addReadingBookmark()

        let sheet = try XCTUnwrap(navigationController.presentedViewController as? UINavigationController)
        XCTAssertEqual(sheet.topViewController?.navigationItem.title, l("bookmarks.reading.new.title"))
    }

    func test_add_withThreeInUse_saysWhatHasNoLimit() async throws {
        try await service.setReadingBookmark(at: page(5), slot: .teal)
        try await service.setReadingBookmark(at: page(300), slot: .red)
        try await service.addReadingBookmark(in: .orange, name: "Review", at: nil, quran: quran)
        let analytics = AnalyticsLibrarySpy()
        let navigationController = navigationControllerInWindow()
        let sut = await startedSUT(analytics: analytics, navigationController: navigationController)

        sut.addReadingBookmark()

        let alert = try XCTUnwrap(navigationController.presentedViewController as? UIAlertController)
        XCTAssertEqual(alert.message, l("bookmarks.reading.limit.message-outside-reader"))
        XCTAssertEqual(alert.actions.map(\.title), [l("button.ok")])
        XCTAssertEqual(analytics.events.map(\.name), ["BookmarksReadingBookmarkLimitReached"])
    }

    // MARK: Deleting

    func test_deletingTheLastOne_leavesAnEmptyTeal_andUndoBringsItBack() async throws {
        let bookmark = try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: page(300), quran: quran)
        let analytics = AnalyticsLibrarySpy()
        let sut = await startedSUT(analytics: analytics)
        sut.editMode = .active

        let toast = await sut.deleteReadingBookmark(bookmark)
        XCTAssertEqual(analytics.events, [.init(name: "ReadingBookmarkDeleted", value: "Bookmarks")])
        await waitUntil { self.rows(sut) == [.init(slot: .teal)] }

        XCTAssertEqual(toast?.message.accessibilityText, "Khatmah deleted")
        XCTAssertEqual(sut.editMode, .inactive)

        try XCTUnwrap(toast?.action).handler()
        await waitUntil { self.rows(sut) == [.init(slot: .orange, name: "Khatmah", place: self.page(300))] }
        XCTAssertNil(sut.error)
    }

    func test_undoingADelete_afterAnotherDeviceTookTheColor_keepsTheirsAndSaysWhy() async throws {
        let bookmark = try await service.addReadingBookmark(in: .red, name: "Khatmah", at: page(300), quran: quran)
        let sut = await startedSUT()
        let toast = await sut.deleteReadingBookmark(bookmark)
        try await service.addReadingBookmark(in: .red, name: "Review", at: nil, quran: quran)

        try XCTUnwrap(toast?.action).handler()

        await waitUntil { sut.error != nil }
        XCTAssertEqual(sut.error as? ReadingBookmarkInUseError, ReadingBookmarkInUseError(slot: .red))
        await waitUntil { self.rows(sut) == [.init(slot: .red, name: "Review")] }
    }

    // MARK: Clearing

    func test_clear_keepsTheName_andUndoPutsBackThePlaceAndTheLastUsed() async throws {
        let bookmark = try await service.addReadingBookmark(in: .red, name: "Khatmah", at: page(300), quran: quran)
        let likely = LikelyReadingBookmark()
        likely.use(.red)
        let sut = await startedSUT(likelyReadingBookmark: likely)

        let placed = try XCTUnwrap(PlacedReadingBookmark(bookmark))
        let toast = await sut.clearReadingBookmark(placed)
        await waitUntil { self.rows(sut) == [.init(slot: .red, name: "Khatmah")] }
        XCTAssertEqual(toast?.message.accessibilityText, "Khatmah cleared")
        likely.use(.teal) // What a reader in another tab offers meanwhile.

        try XCTUnwrap(toast?.action).handler()

        await waitUntil { self.rows(sut) == [.init(slot: .red, name: "Khatmah", place: self.page(300))] }
        await waitUntil { likely.lastUsed == .red }
        XCTAssertNil(sut.error)
    }

    func test_clear_ofOneAddedHereAndPlacedElsewhere_doesntSuggestItFirst() async throws {
        let teal = try await service.setReadingBookmark(at: page(95), slot: .teal)
        let added = try await service.addReadingBookmark(in: .red, name: "Khatmah", at: nil, quran: quran)
        let likely = LikelyReadingBookmark()
        likely.added(added)
        let placed = try await service.setReadingBookmark(at: page(300), slot: .red)
        let sut = await startedSUT(likelyReadingBookmark: likely)

        _ = await sut.clearReadingBookmark(placed)

        likely.quranOpened(at: page(100), from: nil)
        try await likely.bookmarksChanged(to: storedBookmarks())
        XCTAssertEqual(likely.lastUsed, teal.slot)
    }

    // MARK: Renaming

    func test_rename_startsFromTheNameItHas() async throws {
        let named = try await service.addReadingBookmark(in: .red, name: "Hifz", at: nil, quran: quran)
        let unnamed = try await ReadingBookmark(service.setReadingBookmark(at: page(5), slot: .teal))
        let sut = makeSUT()

        sut.presentRenameReadingBookmark(named)
        XCTAssertEqual(sut.renamingReadingBookmark, .red)
        XCTAssertEqual(sut.readingBookmarkName, "Hifz")

        sut.presentRenameReadingBookmark(unnamed)
        XCTAssertEqual(sut.renamingReadingBookmark, .teal)
        XCTAssertEqual(sut.readingBookmarkName, "")
    }

    func test_rename_savesTheTrimmedName() async throws {
        try await service.setReadingBookmark(at: page(270), slot: .orange)
        let sut = await startedSUT()
        sut.readingBookmarkName = "  Khatmah \n"

        await sut.renameReadingBookmark(in: .orange)

        await waitUntil { self.rows(sut) == [.init(slot: .orange, name: "Khatmah", place: self.page(270))] }
        XCTAssertNil(sut.error)
    }

    func test_rename_toTheSameName_keepsItsDate() async throws {
        let bookmark = try await service.addReadingBookmark(in: .teal, name: "Hifz", at: page(270), quran: quran)
        let sut = await startedSUT()
        sut.readingBookmarkName = " Hifz  "

        await sut.renameReadingBookmark(in: .teal)

        let stored = try await storedBookmarks()
        XCTAssertEqual(stored[.teal], bookmark)
    }

    func test_emptyingTheName_ofOneWithoutAPlace_keepsTheName() async throws {
        try await service.addReadingBookmark(in: .teal, name: "Hifz", at: page(270), quran: quran)
        try await service.addReadingBookmark(in: .red, name: "Review", at: nil, quran: quran)
        let sut = await startedSUT()
        sut.readingBookmarkName = "   "

        await sut.renameReadingBookmark(in: .teal)
        await sut.renameReadingBookmark(in: .red)

        await waitUntil {
            self.rows(sut) == [.init(slot: .teal, place: self.page(270)), .init(slot: .red, name: "Review")]
        }
        XCTAssertNil(sut.error)
    }

    // MARK: Private

    private struct Row: Equatable {
        let slot: ReadingBookmarkSlot
        var name: String?
        var place: ReadingBookmarkPlace?
    }

    private func rows(_ sut: BookmarkCollectionsViewModel) -> [Row] {
        (sut.readingBookmarks?.enabled ?? []).map { Row(slot: $0.slot, name: $0.name, place: $0.place) }
    }

    private func startedSUT(
        likelyReadingBookmark: LikelyReadingBookmark = LikelyReadingBookmark(),
        analytics: AnalyticsLibrarySpy = AnalyticsLibrarySpy(),
        navigationController: UINavigationController? = nil
    ) async -> BookmarkCollectionsViewModel {
        let sut = makeSUT(
            likelyReadingBookmark: likelyReadingBookmark,
            analytics: analytics,
            navigationController: navigationController
        )
        await start(sut)
        return sut
    }

    /// Observes until the test ends, and returns once the reading bookmarks load.
    private func start(_ sut: BookmarkCollectionsViewModel) async {
        let task = Task { await sut.start() }
        addTeardownBlock { task.cancel() }
        await waitUntil { sut.readingBookmarks != nil }
    }

    private func navigationControllerInWindow() -> UINavigationController {
        let navigationController = UINavigationController(rootViewController: UIViewController())
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        window.rootViewController = navigationController
        window.makeKeyAndVisible()
        addTeardownBlock { @MainActor in
            window.isHidden = true
        }
        return navigationController
    }

    private func storedBookmarks() async throws -> ReadingBookmarks {
        var iterator = service.readingBookmarksSequence(quran: quran).makeAsyncIterator()
        let bookmarks = try await iterator.next()
        return try XCTUnwrap(bookmarks)
    }

    private func page(_ number: Int) -> ReadingBookmarkPlace {
        .page(quran.pages[number - 1])
    }
}
