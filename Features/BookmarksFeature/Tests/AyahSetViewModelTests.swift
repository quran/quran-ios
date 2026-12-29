import Combine
import HelpFeature
import Localization
import MobileCore
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import QuranResources
import QuranTextKit
import ReadingService
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature

@MainActor
final class AyahSetViewModelTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private let oldPageBookmarksCollectionName = AyahBookmarkCollection.oldPageBookmarksName

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
    }

    override func tearDown() async throws {
        try await database.reset()
        try await super.tearDown()
    }

    func test_start_observesCollectionsFromMobileSyncDatabase() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let stored = try await storedCollections {
            $0.contains { !$0.collection.isDefault }
        }
        let collection = try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405)
                .first { !$0.isDefault }
        )
        let sut = makeSUT(collection: collection, service: service)
        let observed = expectation(description: "Observes persisted collection")
        let observation = sut.$content
            .filter { $0.title == "Personal" }
            .prefix(1)
            .sink { _ in observed.fulfill() }

        let task = Task { await sut.start() }
        await fulfillment(of: [observed], timeout: 2)

        XCTAssertNil(sut.error)
        task.cancel()
        observation.cancel()
    }

    func test_start_loadsArabicTextForCollectionBookmarks() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let storedCollection = try await firstCollection()
        let ayah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1))
        try await service.addAyahBookmarkToCollection(
            collectionId: storedCollection.id,
            ayah: ayah
        )
        let collection = try await firstCollection()
        let sut = makeSUT(collection: collection, service: service)
        let retrieved = expectation(description: "Retrieves Arabic text")
        let observation = sut.$ayahTexts
            .filter { $0[ayah]?.text.isEmpty == false }
            .prefix(1)
            .sink { _ in retrieved.fulfill() }

        let task = Task { await sut.start() }
        await fulfillment(of: [retrieved], timeout: 2)

        XCTAssertFalse(try XCTUnwrap(sut.ayahTexts[ayah]).text.isEmpty)
        XCTAssertNil(sut.error)
        task.cancel()
        observation.cancel()
    }

    func test_content_userCollectionHasNoHeader() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Duas")
        let created = try await firstCollection()
        try await service.addAyahBookmarkToCollection(
            collectionId: created.id,
            ayah: XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 255))
        )
        let collection = try await storedCollection(id: created.id, bookmarkCount: 1)

        let sut = makeSUT(collection: collection, service: service)

        XCTAssertNil(sut.content.header)
    }

    func test_deleteBookmark_removesOldPageBookmarkFromMobileSyncDatabaseAndItsHeader() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: oldPageBookmarksCollectionName)
        var stored = try await storedCollections()
        let storedCollection = try XCTUnwrap(
            stored.first { $0.collection.name == oldPageBookmarksCollectionName }
        )
        try await service.addAyahBookmarkToCollection(
            collectionId: storedCollection.collection.id,
            ayah: AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1)!
        )
        stored = try await storedCollections {
            $0.first { $0.collection.name == oldPageBookmarksCollectionName }?.bookmarks.count == 1
        }
        let collection = try XCTUnwrap(
            AyahBookmarkCollectionService
                .collections(from: stored, quran: .hafsMadani1405)
                .first { $0.name == oldPageBookmarksCollectionName }
        )
        let bookmark = try XCTUnwrap(collection.bookmarks.first)
        let sut = makeSUT(collection: collection, service: service)
        XCTAssertEqual(
            sut.content.header,
            AyahSetHeader(text: l("bookmarks.old-page-bookmarks.explanation"), image: .book, helpTopic: .bookmarksIn3_1)
        )
        let headerRemoved = expectation(description: "Header removed with the last ayah")
        let observation = sut.$content
            .filter { $0.ayahs.isEmpty && $0.header == nil }
            .prefix(1)
            .sink { _ in headerRemoved.fulfill() }
        let task = Task { await sut.start() }
        defer {
            task.cancel()
            observation.cancel()
        }

        await sut.removeAyah(bookmark.ayah)

        stored = try await storedCollections {
            $0.first { $0.collection.name == oldPageBookmarksCollectionName }?.bookmarks.isEmpty == true
        }
        let updatedCollection = try XCTUnwrap(
            stored.first { $0.collection.name == oldPageBookmarksCollectionName }
        )
        XCTAssertTrue(updatedCollection.bookmarks.isEmpty)
        await fulfillment(of: [headerRemoved], timeout: 2)
        XCTAssertNil(sut.error)
    }

    func test_renamePendingCollection_updatesRealMobileSyncDatabase() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let collection = try await firstCollection()
        let sut = makeSUT(collection: collection, service: service)
        sut.pendingName = " Duas "

        await sut.renamePending()

        let renamedCollection = try await firstCollection()
        XCTAssertEqual(renamedCollection.name, "Duas")
        XCTAssertNil(sut.error)
    }

    func test_renamePending_unchangedOldPageBookmarksNameDoesNotWrite() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: oldPageBookmarksCollectionName)
        let collection = try await collection(named: oldPageBookmarksCollectionName)
        let before = try await storedCollections()
        let lastUpdated = try XCTUnwrap(before.first { $0.collection.id == collection.id }).collection.lastUpdated
        let sut = makeSUT(collection: collection, service: service)
        sut.presentRename()
        XCTAssertEqual(sut.pendingName, l("bookmarks.old-page-bookmarks"))

        await sut.renamePending()

        XCTAssertEqual(sut.nameAlert, .hidden)
        XCTAssertNil(sut.error)
        let after = try await storedCollections()
        let stored = try XCTUnwrap(after.first { $0.collection.id == collection.id })
        XCTAssertEqual(stored.collection.name, oldPageBookmarksCollectionName)
        XCTAssertEqual(stored.collection.lastUpdated, lastUpdated)
    }

    func test_renamePending_hidesAlertAfterRejectedNameIsFixed() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let collection = try await firstCollection()
        let sut = makeSUT(collection: collection, service: service)
        sut.presentRename()
        sut.nameAlert = .hidden
        sut.pendingName = String(repeating: "a", count: 256)
        await sut.renamePending()
        XCTAssertEqual(
            sut.nameAlert,
            .rejected(.textLength(TextLengthLimitError(field: .collectionName, bound: .tooLong, limit: 255)))
        )
        sut.pendingName = "Duas"

        await sut.renamePending()

        XCTAssertEqual(sut.nameAlert, .hidden)
        XCTAssertNil(sut.error)
        let renamedCollection = try await firstCollection()
        XCTAssertEqual(renamedCollection.name, "Duas")
    }

    func test_presentRename_afterRejectionRestoresTitle() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Study")
        _ = try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        let sut = makeSUT(collection: personal, service: service)
        sut.presentRename()
        sut.nameAlert = .hidden
        sut.pendingName = "study"
        await sut.renamePending()
        sut.nameAlert = .hidden

        sut.presentRename()

        XCTAssertEqual(sut.nameAlert, .editing)
        XCTAssertEqual(sut.pendingName, "Personal")
    }

    func test_renamePending_keepsTooLongNameAndShowsLimit() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let collection = try await firstCollection()
        let sut = makeSUT(collection: collection, service: service)
        let longName = String(repeating: "a", count: 256)
        sut.presentRename()
        sut.nameAlert = .hidden
        sut.pendingName = longName

        await sut.renamePending()

        XCTAssertEqual(
            sut.nameAlert,
            .rejected(.textLength(TextLengthLimitError(field: .collectionName, bound: .tooLong, limit: 255)))
        )
        XCTAssertEqual(sut.pendingName, longName)
        XCTAssertNil(sut.error)
        let storedCollection = try await firstCollection()
        XCTAssertEqual(storedCollection.name, "Personal")
    }

    func test_renamePending_keepsDuplicateNameAndShowsWhichCollectionHasIt() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Study")
        _ = try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        let sut = makeSUT(collection: personal, service: service)
        sut.presentRename()
        sut.nameAlert = .hidden
        sut.pendingName = "study"

        await sut.renamePending()

        XCTAssertEqual(sut.nameAlert, .rejected(.duplicate(DuplicateCollectionNameError(name: "Study"))))
        XCTAssertEqual(sut.nameAlert.error?.localizedMessage, lFormat("bookmarks.collections.name.duplicate", "Study"))
        XCTAssertEqual(sut.pendingName, "study")
        XCTAssertNil(sut.error)
        let storedCollection = try await collection(named: "Personal")
        XCTAssertEqual(storedCollection.id, personal.id)
    }

    func test_requestDeleteCollection_deletesEmptyCollectionAndNotifiesListener() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let collection = try await firstCollection()
        var didDeleteCollection = false
        let sut = makeSUT(
            collection: collection,
            service: service,
            collectionDeleted: { didDeleteCollection = true }
        )

        await sut.requestDelete()

        let stored = try await storedCollections {
            $0.count == 1 && $0[0].collection.isDefault
        }
        XCTAssertTrue(stored[0].collection.isDefault)
        XCTAssertTrue(didDeleteCollection)
        XCTAssertFalse(sut.isPresentingDeleteConfirmation)
        XCTAssertNil(sut.error)
    }

    func test_requestDeleteCollection_requiresConfirmationForNonEmptyCollection() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let storedCollection = try await firstCollection()
        try await service.addAyahBookmarkToCollection(
            collectionId: storedCollection.id,
            ayah: AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1)!
        )
        let stored = try await storedCollections {
            $0.first { $0.collection.name == "Personal" }?.bookmarks.count == 1
        }
        let collection = try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405)
                .first { $0.name == "Personal" }
        )
        var didDeleteCollection = false
        let sut = makeSUT(
            collection: collection,
            service: service,
            collectionDeleted: { didDeleteCollection = true }
        )

        await sut.requestDelete()

        XCTAssertTrue(sut.isPresentingDeleteConfirmation)
        let unchangedCollections = try await storedCollections()
        XCTAssertTrue(unchangedCollections.contains { $0.collection.id == collection.id })
        XCTAssertFalse(didDeleteCollection)
        XCTAssertNil(sut.error)
    }

    func test_start_signingOutReplacesFavorites_endsTheScreen() async throws {
        let service = makeService()
        let stored = try await storedCollections { $0.contains { $0.collection.isDefault } }
        let favoritesID = try XCTUnwrap(stored.first { $0.collection.isDefault }).collection.id
        try await service.addAyahs(try ayahs([(2, 10)]), toCollectionWithID: favoritesID)
        let favorites = try await storedCollection(id: favoritesID, bookmarkCount: 1)
        let ended = expectation(description: "Ends the screen")
        let sut = makeSUT(collection: favorites, service: service, collectionDeleted: { ended.fulfill() })
        let task = Task { await sut.start() }
        defer { task.cancel() }

        // Signing out deletes every collection and seeds a new, empty Favorites.
        try await database.reset()

        await fulfillment(of: [ended], timeout: 2)
        let reseeded = try await storedCollections { $0.contains { $0.collection.isDefault } }
        XCTAssertNotEqual(try XCTUnwrap(reseeded.first { $0.collection.isDefault }).collection.id, favoritesID)
        XCTAssertNil(sut.error)
    }

    func test_start_collectionRenamedElsewhere_refreshesWithoutEndingTheScreen() async throws {
        let service = makeService()
        try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        var didEnd = false
        let sut = makeSUT(collection: personal, service: service, collectionDeleted: { didEnd = true })
        let renamed = expectation(description: "Shows the new name")
        let observation = sut.$content
            .filter { $0.title == "Duas" }
            .prefix(1)
            .sink { _ in renamed.fulfill() }
        let task = Task { await sut.start() }
        defer {
            task.cancel()
            observation.cancel()
        }

        try await service.renameCollection(id: personal.id, to: "Duas")

        await fulfillment(of: [renamed], timeout: 2)
        XCTAssertFalse(didEnd)
        XCTAssertNil(sut.error)
    }

    func test_deleteDataSource_whileObserving_endsTheScreenOnce() async throws {
        let service = makeService()
        try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        var endCount = 0
        let sut = makeSUT(collection: personal, service: service, collectionDeleted: { endCount += 1 })
        let task = Task { await sut.start() }
        defer { task.cancel() }

        await sut.deleteDataSource()
        await task.value

        XCTAssertEqual(endCount, 1)
        XCTAssertNil(sut.error)
    }

    func test_navigateToBookmark_navigatesToBookmarkedAyah() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Highlights")
        let storedCollection = try await firstCollection()
        let ayah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 255))
        try await service.addAyahBookmarkToCollection(
            collectionId: storedCollection.id,
            ayah: ayah
        )
        let collection = try await firstCollection()
        let bookmark = try XCTUnwrap(collection.bookmarks.first)
        var navigatedAyah: AyahNumber?
        let sut = makeSUT(
            collection: collection,
            service: service,
            navigateToAyah: { navigatedAyah = $0 }
        )

        sut.navigateTo(bookmark.ayah)

        XCTAssertEqual(navigatedAyah, ayah)
    }

    func test_start_observesSelectedHighlightsAndLoadsArabicText() async throws {
        let service = makeHighlightService()
        let pinkAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 255))
        let greenAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1))
        try await service.setHighlight(.pink, for: [pinkAyah])
        try await service.setHighlight(.green, for: [greenAyah])
        let sut = makeHighlightSUT(color: .pink, service: service)
        let observed = expectation(description: "Observes selected highlights and Arabic text")
        let observation = Publishers.CombineLatest(sut.$content, sut.$ayahTexts)
            .filter { content, texts in
                content.ayahs == [pinkAyah] && texts[pinkAyah]?.text.isEmpty == false
            }
            .prefix(1)
            .sink { _ in observed.fulfill() }

        let task = Task { await sut.start() }
        await fulfillment(of: [observed], timeout: 2)

        XCTAssertEqual(sut.content.title, HighlightColor.pink.localizedName)
        XCTAssertEqual(sut.content.ayahs, [pinkAyah])
        XCTAssertEqual(sut.content.highlightColor, .pink)
        XCTAssertNil(sut.ayahTexts[greenAyah])
        XCTAssertNil(sut.error)
        task.cancel()
        observation.cancel()
    }

    func test_removeAyah_removesOnlySelectedHighlight() async throws {
        let service = makeHighlightService()
        let pinkAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 1))
        let greenAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 2))
        try await service.setHighlight(.pink, for: [pinkAyah])
        try await service.setHighlight(.green, for: [greenAyah])
        let sut = makeHighlightSUT(color: .pink, service: service)

        await sut.removeAyah(pinkAyah)

        let highlights = try await storedHighlights(using: service) {
            $0[pinkAyah] == nil && $0[greenAyah] == .green
        }
        XCTAssertNil(highlights[pinkAyah])
        XCTAssertEqual(highlights[greenAyah], .green)
        XCTAssertNil(sut.error)
    }

    func test_start_remapsCollectionAyahs_whenReadingChanges() async throws {
        let readingPreferences = ReadingPreferences.shared
        let originalReading = readingPreferences.reading
        readingPreferences.reading = .hafs_1405
        defer { readingPreferences.reading = originalReading }
        let madaniAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 255))
        let indoPakAyah = try XCTUnwrap(AyahNumber(quran: .hafsIndoPak, sura: 2, ayah: 255))
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        try await service.addAyahBookmarkToCollection(collectionId: personal.id, ayah: madaniAyah)
        let sut = makeSUT(collection: personal, service: service)

        await assertContentAyahs(of: sut, are: [madaniAyah], thenAfterSwitchingTo: .indoPak, are: [indoPakAyah])
    }

    func test_start_remapsHighlightAyahs_whenReadingChanges() async throws {
        let readingPreferences = ReadingPreferences.shared
        let originalReading = readingPreferences.reading
        readingPreferences.reading = .hafs_1405
        defer { readingPreferences.reading = originalReading }
        let madaniAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 255))
        let indoPakAyah = try XCTUnwrap(AyahNumber(quran: .hafsIndoPak, sura: 2, ayah: 255))
        let service = makeHighlightService()
        try await service.setHighlight(.pink, for: [madaniAyah])
        let sut = makeHighlightSUT(color: .pink, service: service)

        await assertContentAyahs(of: sut, are: [madaniAyah], thenAfterSwitchingTo: .indoPak, are: [indoPakAyah])
    }

    func test_removeAllAyahs_emptiesUserCollectionAndKeepsIt() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        try await service.addAyahs(try ayahs([(1, 1), (2, 255)]), toCollectionWithID: personal.id)
        let collection = try await storedCollection(id: personal.id, bookmarkCount: 2)
        let sut = makeSUT(collection: collection, service: service)

        await sut.removeAllAyahs()

        let stored = try await storedCollections {
            $0.first { $0.collection.id == personal.id }?.bookmarks.isEmpty == true
        }
        let emptied = try XCTUnwrap(stored.first { $0.collection.id == personal.id })
        XCTAssertEqual(emptied.collection.name, "Personal")
        XCTAssertTrue(emptied.bookmarks.isEmpty)
        XCTAssertNil(sut.error)
    }

    func test_removeAllAyahs_emptiesReadOnlyFavorites() async throws {
        let service = makeService()
        let stored = try await storedCollections { $0.contains { $0.collection.isDefault } }
        let favorites = try XCTUnwrap(stored.first { $0.collection.isDefault }?.collection)
        XCTAssertTrue(favorites.isReadOnly)
        try await service.addAyahs(try ayahs([(1, 1), (2, 255)]), toCollectionWithID: favorites.id)
        let collection = try await storedCollection(id: favorites.id, bookmarkCount: 2)
        let sut = makeSUT(collection: collection, service: service)

        await sut.removeAllAyahs()

        let emptied = try await storedCollections {
            $0.first { $0.collection.id == favorites.id }?.bookmarks.isEmpty == true
        }
        XCTAssertTrue(try XCTUnwrap(emptied.first { $0.collection.id == favorites.id }).bookmarks.isEmpty)
        XCTAssertNil(sut.error)
    }

    func test_removeAllAyahs_removesOnlySelectedHighlightColor() async throws {
        let service = makeHighlightService()
        let pinkAyahs = try ayahs([(1, 1), (1, 2)])
        let greenAyah = try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 3))
        try await service.setHighlight(.pink, for: pinkAyahs)
        try await service.setHighlight(.green, for: [greenAyah])
        let sut = makeHighlightSUT(color: .pink, initialAyahs: pinkAyahs, service: service)

        await sut.removeAllAyahs()

        let highlights = try await storedHighlights(using: service) {
            !$0.values.contains(.pink) && $0[greenAyah] == .green
        }
        XCTAssertEqual(highlights, [greenAyah: .green])
        XCTAssertNil(sut.error)
    }

    func test_removeAllAyahs_exitsEditMode() async throws {
        let service = makeService()
        _ = try await service.createCollection(named: "Personal")
        let personal = try await collection(named: "Personal")
        try await service.addAyahs(try ayahs([(1, 1)]), toCollectionWithID: personal.id)
        let collection = try await storedCollection(id: personal.id, bookmarkCount: 1)
        let sut = makeSUT(collection: collection, service: service)
        sut.editMode = .active

        await sut.removeAllAyahs()

        XCTAssertEqual(sut.editMode, .inactive)
        XCTAssertFalse(sut.isRemovingAllAyahs)
        XCTAssertNil(sut.error)
    }

    private func assertContentAyahs(
        of sut: AyahSetViewModel,
        are initialAyahs: [AyahNumber],
        thenAfterSwitchingTo reading: Reading,
        are remappedAyahs: [AyahNumber]
    ) async {
        let observedInitial = expectation(description: "Observes the ayahs in the initial Quran")
        let observedRemapped = expectation(description: "Observes the ayahs in the new Quran")
        observedInitial.assertForOverFulfill = false
        observedRemapped.assertForOverFulfill = false
        let observation = sut.$content.sink { content in
            if content.ayahs == initialAyahs {
                observedInitial.fulfill()
            } else if content.ayahs == remappedAyahs {
                observedRemapped.fulfill()
            }
        }
        let task = Task { await sut.start() }
        defer {
            task.cancel()
            observation.cancel()
        }
        await fulfillment(of: [observedInitial], timeout: 2)

        ReadingPreferences.shared.reading = reading

        await fulfillment(of: [observedRemapped], timeout: 2)
        XCTAssertEqual(sut.content.ayahs.map(\.quran), remappedAyahs.map(\.quran))
    }

    private func makeSUT(
        collection: AyahBookmarkCollection,
        service: AyahBookmarkCollectionService? = nil,
        quranTextDataService: QuranTextDataService? = nil,
        navigateToAyah: @escaping (AyahNumber) -> Void = { _ in },
        openHelp: @escaping (HelpTopic) -> Void = { _ in },
        collectionDeleted: @escaping () -> Void = {}
    ) -> AyahSetViewModel {
        let service = service ?? makeService()
        return AyahSetViewModel(
            dataSource: BookmarkCollectionAyahSetDataSource(
                collection: collection,
                service: service
            ),
            quranTextDataService: quranTextDataService ?? makeQuranTextDataService(),
            navigateToAyah: navigateToAyah,
            openHelp: openHelp,
            dataSourceDeleted: collectionDeleted
        )
    }

    private func makeService() -> AyahBookmarkCollectionService {
        AyahBookmarkCollectionService(quranDataService: database.quranDataService)
    }

    private func makeHighlightSUT(
        color: HighlightColor,
        initialAyahs: [AyahNumber] = [],
        service: MobileSyncAyahHighlightService? = nil,
        navigateToAyah: @escaping (AyahNumber) -> Void = { _ in }
    ) -> AyahSetViewModel {
        let service = service ?? makeHighlightService()
        return AyahSetViewModel(
            dataSource: HighlightAyahSetDataSource(
                color: color,
                initialHighlights: initialAyahs.map { HighlightedAyah(ayah: $0, color: color, lastUpdated: .distantPast) },
                service: service
            ),
            quranTextDataService: makeQuranTextDataService(),
            navigateToAyah: navigateToAyah,
            openHelp: { _ in },
            dataSourceDeleted: {}
        )
    }

    private func makeHighlightService() -> MobileSyncAyahHighlightService {
        MobileSyncAyahHighlightService(quranDataService: database.quranDataService)
    }

    private func makeQuranTextDataService() -> QuranTextDataService {
        QuranTextDataService(
            databasesURL: URL(fileURLWithPath: "/tmp/unavailable-translations-database"),
            quranFileURL: QuranResources.quranUthmaniV2Database
        )
    }

    private func storedCollections(
        where predicate: ([MobileSyncCollectionWithBookmarks]) -> Bool = { _ in true }
    ) async throws -> [MobileSyncCollectionWithBookmarks] {
        let iterator = database.quranDataService.collectionsWithBookmarksSequence().makeAsyncIterator()
        while let collections = try await iterator.next() {
            if predicate(collections) {
                return collections
            }
        }
        throw TestError.expectedDatabaseStateNotObserved
    }

    private func collection(named name: String) async throws -> AyahBookmarkCollection {
        let stored = try await storedCollections {
            $0.contains { $0.collection.name == name }
        }
        return try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405)
                .first { $0.name == name }
        )
    }

    private func storedCollection(id: String, bookmarkCount: Int) async throws -> AyahBookmarkCollection {
        let stored = try await storedCollections {
            $0.first { $0.collection.id == id }?.bookmarks.count == bookmarkCount
        }
        return try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405)
                .first { $0.id == id }
        )
    }

    private func ayahs(_ verses: [(sura: Int, ayah: Int)]) throws -> [AyahNumber] {
        try verses.map { try XCTUnwrap(AyahNumber(quran: .hafsMadani1405, sura: $0.sura, ayah: $0.ayah)) }
    }

    private func firstCollection() async throws -> AyahBookmarkCollection {
        let stored = try await storedCollections {
            $0.contains { !$0.collection.isDefault }
        }
        return try XCTUnwrap(
            AyahBookmarkCollectionService.collections(from: stored, quran: .hafsMadani1405)
                .first { !$0.isDefault }
        )
    }

    private func storedHighlights(
        using service: MobileSyncAyahHighlightService,
        where predicate: ([AyahNumber: HighlightColor]) -> Bool
    ) async throws -> [AyahNumber: HighlightColor] {
        var iterator = service.highlightsSequence(quran: .hafsMadani1405).makeAsyncIterator()
        while let highlights = try await iterator.next() {
            if predicate(highlights) {
                return highlights
            }
        }
        throw TestError.expectedDatabaseStateNotObserved
    }
}

private enum TestError: Error {
    case expectedDatabaseStateNotObserved
}
