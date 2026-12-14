#if QURAN_SYNC
import Combine
import MobileSync
import MobileSyncTestSupport
import QuranAnnotations
import QuranKit
import QuranResources
import QuranTextKit
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature

@MainActor
final class AyahSetSortTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        BookmarksPreferences.reset()
    }

    override func tearDown() async throws {
        BookmarksPreferences.reset()
        try await database.reset()
        try await super.tearDown()
    }

    // MARK: - Defaults

    func test_highlightPage_defaultsToNewestFirst() throws {
        let sut = makeHighlightSUT(highlights: [
            highlight(try ayah(1, 1), daysAgo: 3),
            highlight(try ayah(2, 255), daysAgo: 1),
            highlight(try ayah(1, 5), daysAgo: 2),
        ])

        XCTAssertEqual(sut.sortOrder, .newestFirst)
        XCTAssertEqual(sut.entries.map(\.ayah), [try ayah(2, 255), try ayah(1, 5), try ayah(1, 1)])
    }

    func test_collectionPage_defaultsToQuranOrder() throws {
        let sut = makeCollectionSUT(bookmarks: [
            bookmark(try ayah(2, 255), daysAgo: 1),
            bookmark(try ayah(1, 1), daysAgo: 3),
            bookmark(try ayah(1, 5), daysAgo: 2),
        ])

        XCTAssertEqual(sut.sortOrder, .quranOrder)
        XCTAssertEqual(sut.entries.map(\.ayah), [try ayah(1, 1), try ayah(1, 5), try ayah(2, 255)])
    }

    // MARK: - Sorting

    func test_sortByQuranOrder_ordersHighlightsAsInTheQuran() throws {
        let sut = makeHighlightSUT(highlights: [
            highlight(try ayah(2, 255), daysAgo: 1),
            highlight(try ayah(1, 1), daysAgo: 2),
        ])

        sut.sort(by: .quranOrder)

        XCTAssertEqual(sut.entries.map(\.ayah), [try ayah(1, 1), try ayah(2, 255)])
    }

    func test_sortByNewestFirst_ordersCollectionByWhenAyahsWereAdded() throws {
        let sut = makeCollectionSUT(bookmarks: [
            bookmark(try ayah(1, 1), daysAgo: 2),
            bookmark(try ayah(2, 255), daysAgo: 1),
        ])

        sut.sort(by: .newestFirst)

        XCTAssertEqual(sut.entries.map(\.ayah), [try ayah(2, 255), try ayah(1, 1)])
    }

    func test_newestFirst_ordersAyahsWithTheSameDateAsInTheQuran() throws {
        let sut = makeHighlightSUT(highlights: [
            highlight(try ayah(2, 255), daysAgo: 1),
            highlight(try ayah(1, 1), daysAgo: 1),
        ])

        XCTAssertEqual(sut.entries.map(\.ayah), [try ayah(1, 1), try ayah(2, 255)])
    }

    // MARK: - Remembering

    func test_sortChoice_isRememberedForLaterPagesOfTheSameKind() {
        makeHighlightSUT(highlights: []).sort(by: .quranOrder)
        makeCollectionSUT(bookmarks: []).sort(by: .newestFirst)

        XCTAssertEqual(makeHighlightSUT(highlights: []).sortOrder, .quranOrder)
        XCTAssertEqual(makeCollectionSUT(bookmarks: []).sortOrder, .newestFirst)
    }

    // MARK: - Dates

    func test_highlightPage_rowsCarryWhenEachAyahWasHighlighted() async throws {
        let service = MobileSyncAyahHighlightService(quranDataService: database.quranDataService)
        try await service.setHighlight(.pink, for: [try ayah(1, 1), try ayah(1, 2)])
        let stored = try await storedHighlightDates()
        let sut = AyahSetViewModel(
            dataSource: HighlightAyahSetDataSource(color: .pink, initialHighlights: [], service: service),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            dataSourceDeleted: {}
        )

        await observeEntries(of: sut) { $0.count == 2 }

        XCTAssertEqual(sut.entries.count, 2)
        for entry in sut.entries {
            XCTAssertEqual(entry.date, stored[entry.ayah.ayah])
        }
    }

    func test_collectionPage_rowsCarryWhenEachAyahWasAdded() async throws {
        let service = AyahBookmarkCollectionService(quranDataService: database.quranDataService)
        let id = try await service.createCollection(named: "Personal")
        try await service.addAyahs([try ayah(1, 1)], toCollectionWithID: id)
        let stored = try await storedCollections()
        let storedBookmark = try XCTUnwrap(stored.first { $0.collection.id == id }?.bookmarks.first)
        let collection = try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405).first { $0.id == id }
        )

        let sut = AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(collection: collection, service: service),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            dataSourceDeleted: {}
        )

        XCTAssertEqual(sut.entries, [AyahSetEntry(ayah: try ayah(1, 1), date: storedBookmark.bookmarkAddedDate)])
    }

    // MARK: Private

    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    private func makeHighlightSUT(highlights: [HighlightedAyah]) -> AyahSetViewModel {
        AyahSetViewModel(
            dataSource: HighlightAyahSetDataSource(
                color: .green,
                initialHighlights: highlights,
                service: MobileSyncAyahHighlightService(quranDataService: database.quranDataService)
            ),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            dataSourceDeleted: {}
        )
    }

    private func makeCollectionSUT(bookmarks: [AyahCollectionBookmark]) -> AyahSetViewModel {
        AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(
                collection: AyahBookmarkCollection(
                    id: "personal",
                    name: "Personal",
                    isDefault: false,
                    isReadOnly: false,
                    bookmarks: bookmarks
                ),
                service: AyahBookmarkCollectionService(quranDataService: database.quranDataService)
            ),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            dataSourceDeleted: {}
        )
    }

    private func highlight(_ ayah: AyahNumber, daysAgo: Int) -> HighlightedAyah {
        HighlightedAyah(ayah: ayah, color: .green, lastUpdated: date(daysAgo: daysAgo))
    }

    private func bookmark(_ ayah: AyahNumber, daysAgo: Int) -> AyahCollectionBookmark {
        AyahCollectionBookmark(
            id: ayah.nonLocalizedDescription,
            collectionID: "personal",
            ayah: ayah,
            addedDate: date(daysAgo: daysAgo)
        )
    }

    private func date(daysAgo: Int) -> Date {
        now.addingTimeInterval(-Double(daysAgo) * 24 * 60 * 60)
    }

    private func ayah(_ sura: Int, _ ayah: Int) throws -> AyahNumber {
        try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: sura, ayah: ayah))
    }

    private func makeQuranTextDataService() -> QuranTextDataService {
        QuranTextDataService(
            databasesURL: URL(fileURLWithPath: "/tmp/unavailable-translations-database"),
            quranFileURL: QuranResources.quranUthmaniV2Database
        )
    }

    /// The dates of the stored sura 1 highlights, by ayah.
    private func storedHighlightDates() async throws -> [Int: Date] {
        let iterator = database.quranDataService.highlightsSequence().makeAsyncIterator()
        let highlights = try await iterator.next() ?? []
        return Dictionary(uniqueKeysWithValues: highlights.map { ($0.ayah, $0.lastUpdated) })
    }

    private func storedCollections() async throws -> [MobileSyncCollectionWithBookmarks] {
        let iterator = database.quranDataService.collectionsWithBookmarksSequence().makeAsyncIterator()
        return try await iterator.next() ?? []
    }

    private func observeEntries(of sut: AyahSetViewModel, until predicate: @escaping ([AyahSetEntry]) -> Bool) async {
        let observed = expectation(description: "Observes the entries")
        let observation = sut.$content
            .filter { predicate($0.entries) }
            .prefix(1)
            .sink { _ in observed.fulfill() }
        let task = Task { await sut.start() }
        await fulfillment(of: [observed], timeout: 2)
        task.cancel()
        observation.cancel()
    }
}
#endif
