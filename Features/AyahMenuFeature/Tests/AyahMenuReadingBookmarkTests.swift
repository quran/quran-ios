#if QURAN_SYNC
import AnalyticsFake
import AnnotationsService
import FeaturesSupport
import Localization
import MobileSyncTestSupport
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

    func test_row_unnamedLikelyReadingElsewhere_saysWhereItIs() async throws {
        try await place(.teal, at: ayah(5))
        let sut = try await makeSUT(verses: [ayah(2)])
        let location = locationText(ayah(5))

        XCTAssertEqual(readingBookmarkRow(sut)?.subtitle?.accessibilityText, location)
        XCTAssertEqual(
            readingBookmarkRow(sut)?.accessibilityValue,
            lFormat("ayah.menu.reading-bookmark.accessibility-value", l("highlight.color.teal"), location)
        )
    }

    func test_row_namedLikelyReading_keepsTheShortTitleAndNamesItInTheSubtitle() async throws {
        try await place(.orange, at: ayah(5))
        try await service.renameReadingBookmark(in: .orange, name: "Khatmah", quran: .hafsMadani1405)
        let sut = try await makeSUT(verses: [ayah(2)])
        let row = try XCTUnwrap(readingBookmarkRow(sut))
        let location = locationText(ayah(5))

        XCTAssertEqual(row.title, l("bookmarks.reading.move-here"))
        XCTAssertEqual(row.name, "Khatmah")
        XCTAssertEqual(
            row.subtitle?.accessibilityText,
            MultipartText.localizedFormat("ayah.menu.reading-bookmark.subtitle", "Khatmah", .text(location)).accessibilityText
        )
        XCTAssertEqual(row.accessibilityValue, lFormat("ayah.menu.reading-bookmark.accessibility-value", "Khatmah", location))
    }

    func test_row_likelyReadingOnThisAyah_offersRemovingIt() async throws {
        try await place(.red, at: ayah(2))
        let sut = try await makeSUT(verses: [ayah(2)])
        let row = try XCTUnwrap(readingBookmarkRow(sut))

        XCTAssertEqual(row.title, l("button.remove"))
        XCTAssertEqual(row.location, .here)
        XCTAssertNil(row.subtitle, "The filled ribbon shows it's here")
        XCTAssertEqual(
            row.accessibilityValue,
            lFormat("ayah.menu.reading-bookmark.accessibility-value", l("highlight.color.red"), l("bookmarks.reading.saved-here"))
        )
    }

    func test_row_namedLikelyReadingOnThisAyah_showsOnlyItsName() async throws {
        try await place(.red, at: ayah(2))
        try await service.renameReadingBookmark(in: .red, name: "Hifz", quran: .hafsMadani1405)
        let sut = try await makeSUT(verses: [ayah(2)])

        XCTAssertEqual(readingBookmarkRow(sut)?.subtitle?.accessibilityText, "Hifz")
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
        XCTAssertEqual(readingBookmarkRow(sut)?.subtitle?.accessibilityText, l("bookmarks.reading.not-placed"))
        XCTAssertEqual(
            readingBookmarkRow(sut)?.accessibilityValue,
            lFormat("ayah.menu.reading-bookmark.accessibility-value", l("highlight.color.teal"), l("bookmarks.reading.not-placed"))
        )
    }

    func test_toggle_movesTheLikelyReadingToThisAyah() async throws {
        try await place(.teal, at: ayah(5))
        try await place(.red, at: ayah(6))
        likely.quranOpened(from: .teal)
        var toasts: [Toast] = []
        let sut = try await makeSUT(verses: [ayah(2)]) { toasts.append($0) }
        let listener = AyahMenuListenerSpy()
        sut.listener = listener

        await sut.toggleReadingBookmark()
        let teal = try await storedBookmark(in: .teal)

        XCTAssertEqual(teal?.placement, .ayah(ayah(2)))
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

        XCTAssertEqual(teal?.placement, .ayah(ayah(5)))
        XCTAssertFalse(listener.didDismiss)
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
        let bookmarks = try await iterator.next() ?? []
        return makeSUT(verses: verses, readingBookmarks: bookmarks, showToast: showToast)
    }

    private func makeSUT(
        verses: [AyahNumber],
        readingBookmarks: [ReadingBookmark]?,
        showToast: @escaping (Toast) -> Void = { _ in }
    ) -> AyahMenuViewModel {
        let unavailableDatabase = URL(fileURLWithPath: "/tmp/unavailable-quran-database")
        return AyahMenuViewModel(deps: .init(
            sourceView: UIView(),
            pointInView: .zero,
            verses: verses,
            textRetriever: ShareableVerseTextRetriever(databasesURL: unavailableDatabase, quranFileURL: unavailableDatabase),
            notes: [],
            analytics: AnalyticsLibrarySpy(),
            highlightService: MobileSyncAyahHighlightService(quranDataService: database.quranDataService),
            highlightVerses: [:],
            bookmarkedVerses: [],
            readingBookmarks: readingBookmarks,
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

    private func locationText(_ ayah: AyahNumber) -> String {
        MultipartText.localizedFormat("bookmarks.reading.location", "\(ayah: ayah)").accessibilityText
    }

    private func place(_ slot: ReadingBookmarkSlot, at ayah: AyahNumber) async throws {
        try await service.addReadingBookmark(at: .ayah(ayah), slot: slot)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark? {
        var iterator = service.readingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        return try await iterator.next()?.first { $0.slot == slot }
    }

    private func resetReadingBookmarkNewBadge() {
        AyahMenuPreferences.shared.readingBookmarkNewBadgeViews = 0
        AyahMenuPreferences.shared.isReadingBookmarkNewBadgeRetired = false
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: number)!
    }
}
#endif
