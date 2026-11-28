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

/// An open collection follows changes made outside its screen, such as on another device or by signing out.
@MainActor
final class AyahSetCollectionChangesTests: XCTestCase {
    // MARK: Internal

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
    }

    override func tearDown() async throws {
        try await database.reset()
        try await super.tearDown()
    }

    func test_start_collectionRemovedElsewhere_endsTheScreen() async throws {
        let service = makeService()
        try await service.createCollection(named: "Personal")
        let personal = try await collection { $0.name == "Personal" }
        let ended = expectation(description: "Ends the screen")
        let sut = makeSUT(collection: personal, service: service, collectionDeleted: { ended.fulfill() })
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitForContent(of: sut) { $0.title == "Personal" }

        try await service.removeCollection(id: personal.id)

        await fulfillment(of: [ended], timeout: 2)
        await task.value
        XCTAssertEqual(sut.content.title, "Personal")
        XCTAssertNil(sut.error)
    }

    func test_start_signingOutReplacesFavorites_endsTheScreen() async throws {
        let service = makeService()
        let favorites = try await collection { $0.isDefault }
        try await service.addAyahs([XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 10))], toCollectionWithID: favorites.id)
        let favoritesWithAyah = try await collection { $0.isDefault && $0.bookmarks.count == 1 }
        let ended = expectation(description: "Ends the screen")
        let sut = makeSUT(collection: favoritesWithAyah, service: service, collectionDeleted: { ended.fulfill() })
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitForContent(of: sut) { $0.ayahs.count == 1 }

        // Signing out deletes every collection and seeds a new, empty Favorites.
        try await database.reset()

        await fulfillment(of: [ended], timeout: 2)
        let newFavorites = try await collection { $0.isDefault }
        XCTAssertNotEqual(newFavorites.id, favorites.id)
        XCTAssertNil(sut.error)
    }

    func test_start_collectionRenamedElsewhere_refreshesTheScreen() async throws {
        let service = makeService()
        try await service.createCollection(named: "Personal")
        let personal = try await collection { $0.name == "Personal" }
        var didEnd = false
        let sut = makeSUT(collection: personal, service: service, collectionDeleted: { didEnd = true })
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitForContent(of: sut) { $0.title == "Personal" }

        try await service.renameCollection(id: personal.id, to: "Duas")

        await waitForContent(of: sut) { $0.title == "Duas" }
        XCTAssertFalse(didEnd)
        XCTAssertNil(sut.error)
    }

    func test_deleteDataSource_whileObserving_endsTheScreenOnce() async throws {
        let service = makeService()
        try await service.createCollection(named: "Personal")
        let personal = try await collection { $0.name == "Personal" }
        var endCount = 0
        let sut = makeSUT(collection: personal, service: service, collectionDeleted: { endCount += 1 })
        let task = Task { await sut.start() }
        defer { task.cancel() }
        await waitForContent(of: sut) { $0.title == "Personal" }

        await sut.deleteDataSource()
        await task.value

        XCTAssertEqual(endCount, 1)
        XCTAssertNil(sut.error)
    }

    // MARK: Private

    private let database = MobileSyncTestDatabase.shared

    private func makeSUT(
        collection: AyahBookmarkCollection,
        service: AyahBookmarkCollectionService,
        collectionDeleted: @escaping () -> Void
    ) -> AyahSetViewModel {
        AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(collection: collection, service: service),
            quranTextDataService: QuranTextDataService(
                databasesURL: URL(fileURLWithPath: "/tmp/unavailable-translations-database"),
                quranFileURL: QuranResources.quranUthmaniV2Database
            ),
            navigateToAyah: { _ in },
            dataSourceDeleted: collectionDeleted
        )
    }

    private func makeService() -> AyahBookmarkCollectionService {
        AyahBookmarkCollectionService(quranDataService: database.quranDataService)
    }

    private func waitForContent(of sut: AyahSetViewModel, where predicate: @escaping (AyahSetContent) -> Bool) async {
        let observed = expectation(description: "Observes the expected content")
        let observation = sut.$content
            .filter(predicate)
            .prefix(1)
            .sink { _ in observed.fulfill() }
        await fulfillment(of: [observed], timeout: 2)
        observation.cancel()
    }

    private func collection(where predicate: (AyahBookmarkCollection) -> Bool) async throws -> AyahBookmarkCollection {
        let iterator = database.quranDataService.collectionsWithBookmarksSequence().makeAsyncIterator()
        while let stored = try await iterator.next() {
            let collections = AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405)
            if let collection = collections.first(where: predicate) {
                return collection
            }
        }
        throw TestError.expectedDatabaseStateNotObserved
    }
}

private enum TestError: Error {
    case expectedDatabaseStateNotObserved
}
#endif
