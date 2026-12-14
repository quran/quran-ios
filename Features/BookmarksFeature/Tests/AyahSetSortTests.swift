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
            bookmark(try ayah(2, 255)),
            bookmark(try ayah(1, 1)),
            bookmark(try ayah(1, 5)),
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

    func test_sortByNewestFirst_keepsTheCollectionsMostRecentlyAddedFirstOrder() throws {
        let sut = makeCollectionSUT(bookmarks: [
            bookmark(try ayah(2, 255)),
            bookmark(try ayah(1, 1)),
        ])

        sut.sort(by: .newestFirst)

        XCTAssertEqual(sut.entries.map(\.ayah), [try ayah(2, 255), try ayah(1, 1)])
    }

    func test_newestFirst_putsAnAyahFirstInACollectionItJoinedLast_evenWhenItWasSavedEarlier() async throws {
        let dataService = database.quranDataService
        let service = AyahBookmarkCollectionService(quranDataService: dataService)
        let duasID = try await service.createCollection(named: "Duas")
        let favoritesID = try await storedCollection(from: service) { $0.isDefault }.id
        let kursi = try ayah(2, 255)
        let fatiha = try ayah(1, 1)
        _ = try await dataService.addAyahBookmarkToCollection(
            collectionID: favoritesID, sura: 2, ayah: 255, timestamp: date(daysAgo: 300)
        )
        _ = try await dataService.setAyahHighlight(sura: 2, ayah: 255, color: .green, timestamp: date(daysAgo: 300))
        _ = try await dataService.addAyahBookmarkToCollection(
            collectionID: duasID, sura: 1, ayah: 1, timestamp: date(daysAgo: 2)
        )
        _ = try await dataService.addAyahBookmarkToCollection(
            collectionID: duasID, sura: 2, ayah: 255, timestamp: date(daysAgo: 1)
        )
        let duas = try await storedCollection(from: service) { $0.id == duasID && $0.bookmarks.count == 2 }
        let sut = AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(collection: duas, service: service),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            dataSourceDeleted: {}
        )

        sut.sort(by: .newestFirst)

        XCTAssertEqual(sut.entries.map(\.ayah), [kursi, fatiha])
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

    func test_collectionPage_rowsHaveNoDate() async throws {
        let service = AyahBookmarkCollectionService(quranDataService: database.quranDataService)
        let id = try await service.createCollection(named: "Personal")
        try await service.addAyahs([try ayah(1, 1)], toCollectionWithID: id)
        let collection = try await storedCollection(from: service) { $0.id == id && !$0.bookmarks.isEmpty }

        let sut = AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(collection: collection, service: service),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: { _ in },
            dataSourceDeleted: {}
        )

        XCTAssertEqual(sut.entries, [AyahSetEntry(ayah: try ayah(1, 1), date: nil)])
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

    private func bookmark(_ ayah: AyahNumber) -> AyahCollectionBookmark {
        AyahCollectionBookmark(id: ayah.nonLocalizedDescription, collectionID: "personal", ayah: ayah)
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

    private func storedCollection(
        from service: AyahBookmarkCollectionService,
        where matches: (AyahBookmarkCollection) -> Bool
    ) async throws -> AyahBookmarkCollection {
        for try await collections in service.collectionsSequence(quran: .hafsMadani1405) {
            if let collection = collections.first(where: matches) {
                return collection
            }
        }
        throw AyahSetSortTestError.expectedDatabaseStateNotObserved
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

private enum AyahSetSortTestError: Error {
    case expectedDatabaseStateNotObserved
}
#endif
