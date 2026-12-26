import MobileCore
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

final class MobileSyncReadingBookmarkServiceTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private var service: MobileSyncReadingBookmarkService!

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        try await database.reset()
        service = nil
        try await super.tearDown()
    }

    func test_setReadingBookmark_persistsAyahLocation() async throws {
        let ayah = ayah(255)
        let place = ReadingBookmarkPlace.ayah(ayah)

        let created: PlacedReadingBookmark = try await service.setReadingBookmark(at: place, slot: .teal)
        let stored = try await storedBookmark()

        XCTAssertEqual(created.place, .ayah(ayah))
        XCTAssertEqual(created.slot, .teal)
        XCTAssertEqual(stored?.place, .ayah(ayah))
        XCTAssertEqual(stored, ReadingBookmark(created))
    }

    func test_setReadingBookmark_replacesExistingBookmark() async throws {
        let original = ayah(254)
        let destination = ayah(255)
        try await service.setReadingBookmark(at: .ayah(original), slot: .orange)

        try await service.setReadingBookmark(at: .ayah(destination), slot: .orange)
        let stored = try await storedBookmark(in: .orange)

        XCTAssertEqual(stored?.place, .ayah(destination))
    }

    func test_clearReadingBookmark_clearsLocationButPreservesPin() async throws {
        let placed = try await service.setReadingBookmark(at: .ayah(ayah(255)), slot: .red)

        let cleared = try await service.clearReadingBookmark(in: .red)
        let stored = try await storedBookmark(in: .red)

        XCTAssertEqual(stored, cleared)
        XCTAssertEqual(stored?.id, placed.id)
        XCTAssertEqual(stored?.slot, .red)
        XCTAssertNil(stored?.place)
    }

    func test_readingBookmarksSequence_mapsMadani1405PageIntoEachReadersQuran() async throws {
        try await service.setReadingBookmark(at: .page(page(585, of: .hafsMadani1405)), slot: .teal)

        let madani1440 = try await storedBookmark(quran: .hafsMadani1440)
        let indoPak = try await storedBookmark(quran: .hafsIndoPak)

        XCTAssertEqual(madani1440?.place, .page(page(585, of: .hafsMadani1440)))
        XCTAssertEqual(indoPak?.place, .page(page(591, of: .hafsIndoPak)))
    }

    func test_readingBookmarksSequence_mapsIndoPakPageIntoMadaniAndBack() async throws {
        let indoPakPage = page(537, of: .hafsIndoPak)

        let madaniPage = page(536, of: .hafsMadani1440)

        let created = try await service.setReadingBookmark(at: .page(indoPakPage), slot: .teal)
        try await service.setReadingBookmark(at: .page(madaniPage), slot: .orange)
        let madani1440 = try await storedBookmarks(quran: .hafsMadani1440)
        let indoPak = try await storedBookmarks(quran: .hafsIndoPak)

        XCTAssertEqual(created.place, .page(indoPakPage))
        XCTAssertEqual(madani1440.placed.map(\.place), [.page(madaniPage), .page(madaniPage)])
        XCTAssertEqual(indoPak.placed.map(\.place), [.page(indoPakPage), .page(indoPakPage)])
    }

    func test_readingBookmark_pageTheReadersQuranDoesNotHaveIsUnplaced() {
        let bookmark = ReadingBookmark(
            pageBookmark(page: 1, mushaf: .indopak15Lines, name: "Study"),
            quran: .hafsIndoPak
        )

        XCTAssertNil(bookmark.place)
        XCTAssertEqual(bookmark.slot, .teal)
        XCTAssertEqual(bookmark.name, "Study")
    }

    func test_readingBookmark_pageReadInAnotherMushafIsUnplaced() {
        let bookmark = ReadingBookmark(
            pageBookmark(page: 255, mushaf: .madani1440),
            quran: .hafsMadani1405
        )

        XCTAssertNil(bookmark.place)
    }

    func test_setReadingBookmark_persistsPageLocation() async throws {
        let storedPage = Quran.hafsMadani1405.pages[254]

        let created = try await service.setReadingBookmark(at: .page(storedPage), slot: .teal)
        let stored = try await storedBookmark()

        XCTAssertEqual(created.place, .page(storedPage))
        XCTAssertEqual(stored?.place, .page(storedPage))
    }

    func test_setReadingBookmarks_preservesEachSlot() async throws {
        try await service.setReadingBookmark(at: .ayah(ayah(254)), slot: .teal)
        try await service.setReadingBookmark(at: .ayah(ayah(255)), slot: .orange)

        let bookmarks = try await storedBookmarks()

        XCTAssertEqual(Set(bookmarks.placed.map(\.slot)), [.teal, .orange])
    }

    func test_setReadingBookmark_storesTheMatchingMobileSyncSlot() async throws {
        try await service.setReadingBookmark(at: .ayah(ayah(1)), slot: .teal)
        try await service.setReadingBookmark(at: .ayah(ayah(2)), slot: .orange)
        try await service.setReadingBookmark(at: .ayah(ayah(3)), slot: .red)

        let iterator = database.quranDataService.readingBookmarksSequence(mushaf: .madani1405).makeAsyncIterator()
        let bookmarks = try await iterator.next()?.all ?? []

        // Other platforms read these slots, so a swapped mapping must fail even though it round-trips.
        let slots = bookmarks.compactMap { bookmark -> String? in
            guard case let .ayah(_, ayah) = bookmark.place else { return nil }
            return "\(bookmark.slot) 2:\(ayah)"
        }
        XCTAssertEqual(slots.sorted(), ["orange 2:2", "red 2:3", "teal 2:1"])
    }

    /// The page draws its ribbons and underlines in `allCases` order, and lists follow `ReadingBookmarks`.
    func test_slots_haveTheOrderOfReadingBookmarks() {
        XCTAssertEqual(ReadingBookmarkSlot.allCases, ReadingBookmarks([], quran: .hafsMadani1405).all.map(\.slot))
    }

    func test_placedReadingBookmarksSequence_filtersUnplacedPinsAndPreservesMetadata() async throws {
        let red = try await service.setReadingBookmark(at: .ayah(ayah(256)), slot: .red)
        let teal = try await service.setReadingBookmark(at: .ayah(ayah(254)), slot: .teal)
        try await service.setReadingBookmark(at: .ayah(ayah(255)), slot: .orange)
        try await service.clearReadingBookmark(in: .orange)

        var iterator = service.placedReadingBookmarksSequence(quran: .hafsMadani1405).makeAsyncIterator()
        let placed = try await iterator.next()
        let all = try await storedBookmarks()

        XCTAssertNil(all[.orange].place)
        XCTAssertEqual(placed, [
            PlacedReadingBookmark(
                id: teal.id, slot: .teal, place: .ayah(ayah(254)),
                modifiedOn: teal.modifiedOn, name: teal.name
            ),
            PlacedReadingBookmark(
                id: red.id, slot: .red, place: .ayah(ayah(256)),
                modifiedOn: red.modifiedOn, name: red.name
            ),
        ])
    }

    func test_placedReadingBookmarksSequence_mapsPageIntoRequestedQuran() async throws {
        try await service.setReadingBookmark(at: .page(page(585, of: .hafsMadani1405)), slot: .teal)
        let expectedPage = page(591, of: .hafsIndoPak)

        var iterator = service.placedReadingBookmarksSequence(quran: .hafsIndoPak).makeAsyncIterator()
        let placed = try await iterator.next()

        XCTAssertEqual(placed?.first?.place, .page(expectedPage))
        XCTAssertEqual(placed?.first?.suras, expectedPage.suras)
    }

    func test_renameReadingBookmark_preservesPlacedBookmark() async throws {
        let original = try await service.setReadingBookmark(at: .ayah(ayah(255)), slot: .teal)

        let renamed = try await service.renameReadingBookmark(in: .teal, name: "Daily reading", quran: .hafsMadani1405)
        let stored = try await storedBookmark()

        XCTAssertEqual(stored, renamed)
        XCTAssertEqual(stored?.id, original.id)
        XCTAssertEqual(stored?.place, .ayah(ayah(255)))
        XCTAssertEqual(stored?.name, "Daily reading")
    }

    func test_renameReadingBookmark_createsUnplacedPin() async throws {
        let renamed = try await service.renameReadingBookmark(in: .orange, name: "Review", quran: .hafsMadani1405)

        let stored = try await storedBookmark(in: .orange)
        XCTAssertEqual(stored, renamed)
        XCTAssertEqual(stored?.slot, .orange)
        XCTAssertNil(stored?.place)
        XCTAssertEqual(stored?.name, "Review")
    }

    func test_renameReadingBookmark_nilClearsNameWithoutClearingPage() async throws {
        let page = Quran.hafsMadani1405.pages[40]
        try await service.setReadingBookmark(at: .page(page), slot: .teal)
        try await service.renameReadingBookmark(in: .teal, name: "Review", quran: .hafsMadani1405)

        let renamed = try await service.renameReadingBookmark(in: .teal, name: nil, quran: .hafsMadani1405)
        let stored = try await storedBookmark()

        XCTAssertEqual(stored, renamed)
        XCTAssertNil(stored?.name)
        XCTAssertEqual(stored?.place, .page(page))
    }

    func test_renameReadingBookmark_nilKeepsTheNameOfAnUnplacedBookmark() async throws {
        let named = try await service.renameReadingBookmark(in: .red, name: "Review", quran: .hafsMadani1405)

        let renamed = try await service.renameReadingBookmark(in: .red, name: nil, quran: .hafsMadani1405)
        let stored = try await storedBookmark(in: .red)

        XCTAssertEqual(renamed, named)
        XCTAssertEqual(stored, named)
    }

    func test_namedBookmark_preservesNameWhenMovedAndCleared() async throws {
        try await service.renameReadingBookmark(in: .teal, name: "Daily reading", quran: .hafsMadani1405)

        let moved = try await service.setReadingBookmark(at: .ayah(ayah(255)), slot: .teal)
        let cleared = try await service.clearReadingBookmark(in: .teal)

        XCTAssertEqual(moved.name, "Daily reading")
        XCTAssertEqual(cleared.name, "Daily reading")
        XCTAssertNil(cleared.place)
    }

    func test_renameReadingBookmark_returnsPageInRequestedQuran() async throws {
        try await service.setReadingBookmark(at: .page(page(537, of: .hafsIndoPak)), slot: .teal)

        let renamed = try await service.renameReadingBookmark(in: .teal, name: "Review", quran: .hafsMadani1440)
        let stored = try await storedBookmark(quran: .hafsMadani1440)

        XCTAssertEqual(renamed, stored)
        XCTAssertEqual(renamed.place, .page(page(536, of: .hafsMadani1440)))
        XCTAssertEqual(renamed.name, "Review")
    }

    // MARK: Add and delete

    func test_addReadingBookmark_savesTheNameAndThePlace_andRefusesAColorInUse() async throws {
        let page = page(41, of: .hafsIndoPak)
        let added = try await service.addReadingBookmark(in: .red, name: "Review", at: .page(page), quran: .hafsIndoPak)
        let unplaced = try await service.addReadingBookmark(in: .orange, name: "Tafsir", at: nil, quran: .hafsIndoPak)
        let stored = try await storedBookmarks(quran: .hafsIndoPak)

        XCTAssertEqual(added.place, .page(page))
        XCTAssertEqual(stored[.red], added)
        XCTAssertEqual(stored[.orange], unplaced)
        XCTAssertEqual(stored.enabled.map(\.slot), [.red, .orange])
        XCTAssertEqual(stored.slotsToAdd, [.teal])

        await assertAdding(in: .orange, name: "Khatmah", throws: ReadingBookmarkInUseError(slot: .orange))
        await assertAdding(
            in: .teal,
            name: String(repeating: "a", count: 256),
            throws: TextLengthLimitError(field: .readingBookmarkName, bound: .tooLong, limit: 255)
        )
    }

    func test_deleteReadingBookmark_emptiesTheNameAndThePlace() async throws {
        try await service.addReadingBookmark(in: .red, name: "Review", at: .ayah(ayah(255)), quran: .hafsMadani1405)

        let deleted = try await service.deleteReadingBookmark(in: .red, quran: .hafsMadani1405)
        let stored = try await storedBookmarks()

        XCTAssertEqual(stored[.red], deleted)
        XCTAssertNil(deleted.place)
        XCTAssertNil(deleted.name)
    }

    func test_restoreDeletedReadingBookmark_bringsBackWhatWasThere() async throws {
        let place = ReadingBookmarkPlace.ayah(ayah(255))
        // Too long to add, but renaming accepts it.
        let longName = String(repeating: "a", count: 256)
        for (name, place) in [("Review", place), ("Review", nil), (nil, place), (longName, place), (longName, nil)] {
            if let place {
                try await service.setReadingBookmark(at: place, slot: .red)
            }
            if let name {
                try await service.renameReadingBookmark(in: .red, name: name, quran: .hafsMadani1405)
            }
            let bookmark = try await storedBookmarks()[.red]
            try await service.deleteReadingBookmark(in: .red, quran: .hafsMadani1405)

            let restored = try await service.restoreDeletedReadingBookmark(bookmark, quran: .hafsMadani1405)
            let stored = try await storedBookmarks()[.red]

            XCTAssertEqual(stored, restored)
            XCTAssertEqual(stored.name, name)
            XCTAssertEqual(stored.place, place)
            try await service.deleteReadingBookmark(in: .red, quran: .hafsMadani1405)
        }
    }

    func test_restoreDeletedReadingBookmark_leavesAColorTakenMeanwhile() async throws {
        let theirs = try await service.addReadingBookmark(in: .red, name: "Theirs", at: nil, quran: .hafsMadani1405)

        for name in ["Review", nil] {
            let deleted = ReadingBookmark(id: "", slot: .red, place: .ayah(ayah(255)), modifiedOn: .distantPast, name: name)
            do {
                try await service.restoreDeletedReadingBookmark(deleted, quran: .hafsMadani1405)
                XCTFail("Expected restoring \(name ?? "an unnamed bookmark") to fail")
            } catch {
                XCTAssertEqual(error as? ReadingBookmarkInUseError, ReadingBookmarkInUseError(slot: .red))
            }
            let stored = try await storedBookmarks()[.red]
            XCTAssertEqual(stored, theirs)
        }
    }

    // MARK: Private

    private func assertAdding<E: Error & Equatable>(
        in slot: ReadingBookmarkSlot,
        name: String,
        throws expected: E,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async {
        do {
            try await service.addReadingBookmark(in: slot, name: name, at: nil, quran: .hafsMadani1405)
            XCTFail("Expected adding to fail", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? E, expected, file: file, line: line)
        }
    }

    private func storedBookmark(
        in slot: ReadingBookmarkSlot = .teal,
        quran: Quran = .hafsMadani1405
    ) async throws -> ReadingBookmark? {
        try await storedBookmarks(quran: quran)[slot]
    }

    private func storedBookmarks(quran: Quran = .hafsMadani1405) async throws -> ReadingBookmarks {
        var iterator = service.readingBookmarksSequence(quran: quran).makeAsyncIterator()
        let bookmarks = try await iterator.next()
        return try XCTUnwrap(bookmarks, "Reading bookmark sequence ended unexpectedly")
    }

    private func page(_ number: Int, of quran: Quran) -> Page {
        Page(quran: quran, pageNumber: number)!
    }

    private func pageBookmark(page: Int, mushaf: MobileSyncMushaf, name: String? = nil) -> MobileSyncReadingBookmark {
        MobileSyncReadingBookmark(
            id: "1",
            slot: .teal,
            name: name,
            place: .page(page, mushaf: mushaf),
            lastUpdated: Date(timeIntervalSince1970: 0)
        )
    }

    private func ayah(_ number: Int) -> AyahNumber {
        AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: number)!
    }
}
