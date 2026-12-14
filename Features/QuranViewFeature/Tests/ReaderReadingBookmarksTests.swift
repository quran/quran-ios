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

    func test_openingFromElsewhere_endsTheReadingItOpenedFrom() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        sut = makeSUT(openedFrom: .red)

        sut = makeSUT(openedFrom: nil)
        await observe { $0.count == 2 }

        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20)])).slot, .teal, "The most recently placed")
    }

    // MARK: Button

    func test_button_beforeTheBookmarksLoad_isDisabled() throws {
        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertFalse(button.isEnabled)
        XCTAssertEqual(button.title, l("ayah.menu.reading-bookmark.title"))
        XCTAssertEqual(button.menu, [])
    }

    func test_button_unnamedLikelyReadingElsewhere_offersMovingItAndNamesItsColorToVoiceOver() async throws {
        try await place(.teal, at: page(10))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertTrue(button.isEnabled)
        XCTAssertEqual(button.slot, .teal)
        XCTAssertFalse(button.isHere)
        XCTAssertEqual(button.title, l("bookmarks.reading.likely.move-here"))
        XCTAssertEqual(button.accessibilityValue, l("highlight.color.teal"))
    }

    func test_button_namedLikelyReading_usesItsName() async throws {
        try await place(.teal, at: page(10))
        try await service.renameReadingBookmark(in: .teal, name: "Khatmah", quran: .hafsMadani1405)
        await observe { $0.first?.name == "Khatmah" }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.title, lFormat("bookmarks.reading.move-named-here", "Khatmah"))
        XCTAssertEqual(button.accessibilityValue, "Khatmah")
    }

    func test_button_likelyReadingOnTheSpreadsOtherPage_isHere() async throws {
        try await place(.orange, at: page(21))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20), page(21)]))

        XCTAssertEqual(button.slot, .orange)
        XCTAssertTrue(button.isHere)
    }

    // MARK: Tap

    func test_tap_movesTheLikelyReadingToThePage() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        await observe { $0.count == 2 }
        likely.quranOpened(from: .red)

        let toast = try await sut.toggle(nil, at: [page(20)])
        let red = try await storedBookmark(in: .red)

        XCTAssertEqual(red?.placement, .page(page(20)))
        XCTAssertNotNil(toast?.action, "Moving offers an undo")
    }

    func test_tap_whenTheLikelyReadingIsHere_removesIt() async throws {
        try await place(.orange, at: page(20))
        await observe { $0.count == 1 }

        let toast = try await sut.toggle(nil, at: [page(20)])
        let orange = try await storedBookmark(in: .orange)

        XCTAssertEqual(orange?.placement, .unplaced)
        XCTAssertNotNil(toast?.action, "Removing offers an undo")
        XCTAssertEqual(try XCTUnwrap(sut.button(for: [page(20)])).slot, .orange, "A removed reading stays likely")
    }

    /// The second tap comes before the observer sees the first tap's bookmark.
    func test_twoQuickTaps_placeThenRemove() async throws {
        await observe { $0.isEmpty }

        _ = try await sut.toggle(nil, at: [page(20)])
        let afterFirstTap = try XCTUnwrap(sut.button(for: [page(20)]))
        _ = try await sut.toggle(nil, at: [page(20)])
        let teal = try await storedBookmark(in: .teal)

        XCTAssertTrue(afterFirstTap.isHere)
        XCTAssertEqual(afterFirstTap.menu.last, [.toggle(
            .teal,
            title: lFormat("bookmarks.reading.remove-named", l("highlight.color.teal")),
            isDestructive: true
        )])
        XCTAssertEqual(teal?.placement, .unplaced)
    }

    func test_tap_beforeTheBookmarksLoad_isIgnored() async throws {
        try await place(.teal, at: page(10))

        let toast = try await sut.toggle(nil, at: [page(20)])
        let teal = try await storedBookmark(in: .teal)

        XCTAssertNil(toast)
        XCTAssertEqual(teal?.placement, .page(page(10)))
    }

    // MARK: Undo

    func test_undoingAMove_restoresTheBookmarkAndTheLikelyReading() async throws {
        try await place(.red, at: page(10))
        try await place(.teal, at: page(30))
        await observe { $0.count == 2 }
        likely.quranOpened(from: .teal)

        let toast = try await sut.toggle(.red, at: [page(20)])
        try XCTUnwrap(toast?.action).handler()
        try await waitForStoredBookmark(in: .red) { $0?.placement == .page(page(10)) }

        XCTAssertEqual(likely.slot(among: []), .teal)
    }

    func test_settingANeverPlacedSlot_offersAnUndoThatClearsIt() async throws {
        try await place(.teal, at: page(10))
        await observe { $0.count == 1 }
        likely.quranOpened(from: .teal)

        let toast = try await sut.toggle(.orange, at: [page(20)])
        try XCTUnwrap(toast?.action, "Setting offers an undo").handler()
        try await waitForStoredBookmark(in: .orange) { $0?.placement == .unplaced }

        XCTAssertEqual(likely.slot(among: []), .teal)
    }

    // MARK: Toasts

    func test_tapToast_callsAnUnnamedLikelyReadingAReadingBookmark() async throws {
        await observe { $0.isEmpty }

        let toast = try await sut.toggle(nil, at: [page(20)])

        XCTAssertEqual(
            toast?.message.accessibilityText,
            MultipartText.localizedFormat("ayah.menu.reading-bookmark.saved", "\(page: page(20))").accessibilityText
        )
    }

    func test_menuToast_namesAnUnnamedReadingByItsColor() async throws {
        await observe { $0.isEmpty }

        let toast = try await sut.toggle(.orange, at: [page(20)])

        XCTAssertEqual(
            toast?.message.accessibilityText,
            MultipartText.localizedFormat(
                "bookmarks.reading.named.saved",
                .text(l("highlight.color.orange")),
                "\(page: page(20))"
            ).accessibilityText
        )
    }

    // MARK: Menu

    func test_menu_whenTheLikelyReadingIsElsewhere_offersTheOtherTwoAndTheList() async throws {
        try await place(.red, at: page(30))
        try await place(.teal, at: page(10))
        await observe { $0.count == 2 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.menu, [
            [
                .toggle(.orange, title: lFormat("bookmarks.reading.set-named-here", l("highlight.color.orange")), isDestructive: false),
                .toggle(.red, title: lFormat("bookmarks.reading.move-named-here", l("highlight.color.red")), isDestructive: false),
            ],
            [.showAll],
        ])
    }

    func test_menu_whenTheLikelyReadingIsHere_offersRemovingItByNameLast() async throws {
        try await place(.teal, at: page(20))
        await observe { $0.count == 1 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.menu, [
            [
                .toggle(.orange, title: lFormat("bookmarks.reading.set-named-here", l("highlight.color.orange")), isDestructive: false),
                .toggle(.red, title: lFormat("bookmarks.reading.set-named-here", l("highlight.color.red")), isDestructive: false),
            ],
            [.showAll],
            [.toggle(.teal, title: lFormat("bookmarks.reading.remove-named", l("highlight.color.teal")), isDestructive: true)],
        ])
    }

    func test_menu_whenAnotherReadingIsHere_offersRemovingThatOne() async throws {
        try await place(.red, at: page(20))
        try await place(.teal, at: page(10))
        await observe { $0.count == 2 }

        let button = try XCTUnwrap(sut.button(for: [page(20)]))

        XCTAssertEqual(button.slot, .teal)
        XCTAssertEqual(
            button.menu.first?.last,
            .toggle(.red, title: lFormat("bookmarks.reading.remove-named", l("highlight.color.red")), isDestructive: true)
        )
    }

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

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
