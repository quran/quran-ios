import AnalyticsFake
import AnnotationsService
import FeaturesSupport
import Localization
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import QuranTextKit
import UIKit
import XCTest
@testable import AyahMenuFeature

@MainActor
final class AyahMenuReadingBookmarkTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        resetReadingBookmarkNewBadge()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
        likely = LikelyReadingBookmark()
    }

    override func tearDown() async throws {
        try await database.reset()
        resetReadingBookmarkNewBadge()
        service = nil
        likely = nil
        try await super.tearDown()
    }

    func test_state_multipleAyahs_isDisabled() async throws {
        let sut = try await makeSUT(verses: [ayah(1), ayah(2)])

        XCTAssertEqual(sut.readingBookmarkState, .disabled(message: l("ayah.menu.reading-bookmark.single-ayah-only")))
        XCTAssertNil(sut.selectedAyah)
    }

    func test_state_unnamedLikelyReadingElsewhere_offersMovingItHere() async throws {
        try await place(.teal, at: ayah(5))
        let sut = try await makeSUT(verses: [ayah(2)])

        XCTAssertEqual(sut.readingBookmarkState, .available(.init(
            slot: .teal,
            title: l("bookmarks.reading.move-here"),
            name: nil,
            location: .elsewhere(.ayah(ayah(5))),
            showsNewBadge: false
        )))
    }

    func test_state_namedLikelyReading_keepsTheShortTitleAndItsName() async throws {
        try await place(.orange, at: ayah(5))
        try await service.renameReadingBookmark(in: .orange, name: "Khatmah", quran: .hafsMadani1405)
        let sut = try await makeSUT(verses: [ayah(2)])
        let row = try XCTUnwrap(readingBookmarkRow(sut))

        XCTAssertEqual(row.title, l("bookmarks.reading.move-here"))
        XCTAssertEqual(row.name, "Khatmah")
    }

    func test_state_likelyReadingOnThisAyah_offersRemovingIt() async throws {
        try await place(.red, at: ayah(2))
        let sut = try await makeSUT(verses: [ayah(2)])
        let row = try XCTUnwrap(readingBookmarkRow(sut))

        XCTAssertEqual(row.title, l("bookmarks.reading.clear"))
        XCTAssertEqual(row.location, .here)
    }

    func test_state_readingOnThisAyah_isOfferedOverTheOpenedReading() async throws {
        try await place(.teal, at: ayah(5))
        try await place(.red, at: ayah(2))
        likely.use(.teal)
        let sut = try await makeSUT(verses: [ayah(2)])
        let row = try XCTUnwrap(readingBookmarkRow(sut))

        XCTAssertEqual(row.slot, .red)
        XCTAssertEqual(row.title, l("bookmarks.reading.clear"))
    }

    func test_state_readingOnThisAyahsPage_isNotOfferedOverTheOpenedReading() async throws {
        try await place(.teal, at: ayah(5))
        try await service.setReadingBookmark(at: .page(ayah(2).page), slot: .red)
        likely.use(.teal)
        let sut = try await makeSUT(verses: [ayah(2)])
        let row = try XCTUnwrap(readingBookmarkRow(sut))

        XCTAssertEqual(row.slot, .teal)
        XCTAssertEqual(row.title, l("bookmarks.reading.move-here"))
    }

    func test_state_withoutBookmarks_offersSettingTheFirstSlotWithTheNewBadge() async throws {
        let sut = try await makeSUT(verses: [ayah(2)])

        XCTAssertEqual(sut.readingBookmarkState, .available(.init(
            slot: .teal,
            title: l("bookmarks.reading.set-here"),
            name: nil,
            location: .unplaced,
            showsNewBadge: true
        )))
    }

    func test_toggle_movesTheLikelyReadingToThisAyah() async throws {
        try await place(.teal, at: ayah(5))
        try await place(.red, at: ayah(6))
        likely.use(.teal)
        var toasts: [Toast] = []
        let sut = try await makeSUT(verses: [ayah(2)]) { toasts.append($0) }
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.toggleReadingBookmark()
        let teal = try await storedBookmark(in: .teal)

        XCTAssertEqual(teal?.place, .ayah(ayah(2)))
        XCTAssertTrue(listener.didDismiss)
        XCTAssertNotNil(toasts.first?.action, "Moving offers an undo")
    }

    func test_toggle_beforeBookmarksLoad_changesNothing() async throws {
        try await place(.teal, at: ayah(5))
        let sut = makeSUT(verses: [ayah(2)], readingBookmarks: nil)
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.toggleReadingBookmark()
        let teal = try await storedBookmark(in: .teal)

        XCTAssertEqual(teal?.place, .ayah(ayah(5)))
        XCTAssertFalse(listener.didDismiss)
    }

    func test_loadReadingBookmarks_whenOpenedBeforeTheyLoad_enablesTheButton() async throws {
        try await place(.teal, at: ayah(5))
        let sut = makeSUT(verses: [ayah(2)], readingBookmarks: nil)
        XCTAssertEqual(sut.readingBookmarkState, .loading)

        let changed = await sut.loadReadingBookmarks()

        XCTAssertTrue(changed)
        XCTAssertEqual(readingBookmarkRow(sut)?.location, .elsewhere(.ayah(ayah(5))))
        await sut.toggleReadingBookmark()
        let teal = try await storedBookmark(in: .teal)
        XCTAssertEqual(teal?.place, .ayah(ayah(2)))
    }

    func test_loadReadingBookmarks_whenAlreadyLoaded_changesNothing() async throws {
        let sut = try await makeSUT(verses: [ayah(2)])
        let state = sut.readingBookmarkState

        let changed = await sut.loadReadingBookmarks()

        XCTAssertFalse(changed)
        XCTAssertEqual(sut.readingBookmarkState, state)
    }

    func test_toggleToast_callsAnUnnamedLikelyReadingAReadingBookmark() async throws {
        var toasts: [Toast] = []
        let sut = try await makeSUT(verses: [ayah(2)]) { toasts.append($0) }
        sut.listener = AyahMenuListenerSpy()

        await sut.toggleReadingBookmark()

        XCTAssertEqual(
            toasts.first?.message.accessibilityText,
            MultipartText.localizedFormat("ayah.menu.reading-bookmark.saved", "\(ayah: ayah(2))").accessibilityText
        )
    }

    func test_showReadingBookmarkMenu_opensTheListForTheSelectedAyah() async throws {
        let sut = try await makeSUT(verses: [ayah(2)])
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        sut.showReadingBookmarkMenu()

        XCTAssertEqual(listener.readingBookmarkMenuAyah, ayah(2))
    }

    func test_showReadingBookmarkMenu_opensNothingForMultipleAyahs() async throws {
        let sut = try await makeSUT(verses: [ayah(1), ayah(2)])
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        sut.showReadingBookmarkMenu()

        XCTAssertNil(listener.readingBookmarkMenuAyah)
    }

    func test_newBadge_hiddenAndUncountedWhileBookmarksLoad() {
        let sut = makeSUT(verses: [ayah(2)], readingBookmarks: nil)

        XCTAssertEqual(sut.readingBookmarkState, .loading)
        XCTAssertEqual(AyahMenuPreferences.shared.readingBookmarkNewBadgeViews, 0)
        XCTAssertFalse(AyahMenuPreferences.shared.isReadingBookmarkNewBadgeRetired)
    }

    func test_newBadge_multiAyahMenusDoNotUseUpViews() async throws {
        for _ in 0 ..< 5 {
            _ = try await makeSUT(verses: [ayah(1), ayah(2)]).readingBookmarkState
        }

        let sut = try await makeSUT(verses: [ayah(2)])

        XCTAssertEqual(readingBookmarkRow(sut)?.showsNewBadge, true)
    }

    func test_newBadge_staysRetiredOnceAnyMenuSeesAPlacedBookmark() async throws {
        try await place(.teal, at: ayah(5))
        _ = try await makeSUT(verses: [ayah(2)]).readingBookmarkState
        try await service.clearReadingBookmark(in: .teal)

        let sut = try await makeSUT(verses: [ayah(2)])

        XCTAssertEqual(readingBookmarkRow(sut)?.showsNewBadge, false)
    }

    func test_newBadge_retiresAfterFiveViews() async throws {
        for _ in 0 ..< 5 {
            let sut = try await makeSUT(verses: [ayah(2)])
            XCTAssertEqual(readingBookmarkRow(sut)?.showsNewBadge, true)
        }

        let sut = try await makeSUT(verses: [ayah(2)])

        XCTAssertEqual(readingBookmarkRow(sut)?.showsNewBadge, false)
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!
    private var likely: LikelyReadingBookmark!

    /// A menu over the bookmarks as stored now.
    private func makeSUT(
        verses: [AyahNumber],
        showToast: @escaping (Toast) -> Void = { _ in }
    ) async throws -> AyahMenuViewModel {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        let bookmarks = try await iterator.next()
        return makeSUT(verses: verses, readingBookmarks: bookmarks, showToast: showToast)
    }

    private func makeSUT(
        verses: [AyahNumber],
        readingBookmarks: ReadingBookmarks?,
        showToast: @escaping (Toast) -> Void = { _ in }
    ) -> AyahMenuViewModel {
        let unavailableDatabase = URL(fileURLWithPath: "/tmp/unavailable-quran-database")
        return AyahMenuViewModel(deps: .init(
            sourceView: UIView(),
            sourceRect: .zero,
            verses: verses,
            textRetriever: ShareableVerseTextRetriever(databasesURL: unavailableDatabase, quranFileURL: unavailableDatabase),
            notes: [],
            analytics: AnalyticsLibrarySpy(),
            highlightService: MobileSyncAyahHighlightService(quranDataService: database.quranDataService),
            highlightVerses: [:],
            bookmarkedVerses: [],
            readingBookmarks: readingBookmarks,
            readingBookmarkService: service,
            readingBookmarkActions: ReadingBookmarkActions(service: service, likely: likely),
            showToast: showToast
        ))
    }

    private func readingBookmarkRow(_ sut: AyahMenuViewModel) -> AyahMenuUI.ReadingBookmarkRow? {
        guard case .available(let row) = sut.readingBookmarkState else {
            return nil
        }
        return row
    }

    private func place(_ slot: ReadingBookmarkSlot, at ayah: AyahNumber) async throws {
        try await service.setReadingBookmark(at: .ayah(ayah), slot: slot)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?[slot]
    }

    private func resetReadingBookmarkNewBadge() {
        AyahMenuPreferences.shared.readingBookmarkNewBadgeViews = 0
        AyahMenuPreferences.shared.isReadingBookmarkNewBadgeRetired = false
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: number)!
    }
}
