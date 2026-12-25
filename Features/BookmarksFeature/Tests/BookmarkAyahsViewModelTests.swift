import Analytics
import AnalyticsFake
import AuthenticationClientFake
import FeaturesSupport
import Localization
import MobileCore
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import SystemDependenciesFake
import XCTest
@testable import AnnotationsService
@testable import BookmarksFeature

@MainActor
final class BookmarkAyahsViewModelTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private typealias Fixture = (
        collectionService: AyahBookmarkCollectionService,
        collections: [AyahBookmarkCollection]
    )

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        BookmarksPreferences.shared.isCollectionsIntroRetired = false
        SyncSignInNudgePreferences.shared.reset()
    }

    override func tearDown() async throws {
        BookmarksPreferences.shared.isCollectionsIntroRetired = false
        SyncSignInNudgePreferences.shared.reset()
        try await database.reset()
        try await super.tearDown()
    }

    func test_togglingMixedCollectionImmediatelyAddsAllSelectedAyahs() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture)
        let study = try XCTUnwrap(sut.displayedCollections.first { $0.name == "Study" })
        XCTAssertEqual(sut.collectionSelection(for: study), .mixed)

        await sut.toggleCollection(study)

        let stored = try await storedCollections()
        XCTAssertEqual(bookmarkedAyahs(in: stored, named: "Study"), ["1:7", "2:1"])
        XCTAssertEqual(sut.collectionSelection(for: study), .selected)
    }

    func test_dismissingCollectionsIntro_hidesItForThisAndLaterSheets() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture)
        XCTAssertTrue(sut.isCollectionsIntroVisible)

        sut.dismissCollectionsIntro()

        XCTAssertFalse(sut.isCollectionsIntroVisible)
        XCTAssertFalse(makeViewModel(fixture).isCollectionsIntroVisible)
    }

    func test_togglingCollection_retiresCollectionsIntroForLaterSheets() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture)
        let study = try XCTUnwrap(sut.displayedCollections.first { $0.name == "Study" })

        await sut.toggleCollection(study)

        XCTAssertTrue(sut.isCollectionsIntroVisible)
        XCTAssertFalse(makeViewModel(fixture).isCollectionsIntroVisible)
    }

    func test_creatingCollection_retiresCollectionsIntroForLaterSheets() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture)
        sut.presentAddCollection()
        sut.newCollectionName = "Duas"

        _ = await sut.createPendingCollection()

        XCTAssertTrue(sut.isCollectionsIntroVisible)
        XCTAssertFalse(makeViewModel(fixture).isCollectionsIntroVisible)
    }

    func test_createPendingCollection_addsEverySelectedAyahToNewCollection() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture)
        sut.presentAddCollection()
        sut.newCollectionName = "Duas"

        _ = await sut.createPendingCollection()

        let stored = try await storedCollections()
        XCTAssertEqual(bookmarkedAyahs(in: stored, named: "Duas"), ["1:7", "2:1"])
        XCTAssertEqual(bookmarkedAyahs(in: stored, named: "Study"), ["1:7"])
        XCTAssertEqual(defaultCollectionAyahs(in: stored), [])
        let duas = try await mappedCollection(named: "Duas")
        XCTAssertEqual(sut.collectionSelection(for: duas), .selected)
        XCTAssertFalse(sut.isUpdatingCollection(duas))
        XCTAssertNil(sut.error)
    }

    func test_createPendingCollection_withoutAyahsCreatesEmptyCollection() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture, verses: [])
        sut.presentAddCollection()
        sut.newCollectionName = "Duas"

        _ = await sut.createPendingCollection()

        let stored = try await storedCollections()
        XCTAssertTrue(stored.contains { $0.collection.name == "Duas" })
        XCTAssertEqual(bookmarkedAyahs(in: stored, named: "Duas"), [])
        XCTAssertNil(sut.error)
    }

    func test_titleShowsSingleAyah() {
        let title = BookmarkAyahsViewController.title(for: [verses[0]])

        XCTAssertEqual(title?.accessibilityText, verses[0].localizedName)
    }

    func test_titleShowsAyahRange() {
        let title = BookmarkAyahsViewController.title(for: verses)

        XCTAssertEqual(title?.accessibilityText, "Al-Fātihah, Ayah 7 to Al-Baqarah, Ayah 1")
    }

    private var verses: [AyahNumber] {
        [
            AyahNumber(quran: .hafsMadani1405, sura: 1, ayah: 7)!,
            AyahNumber(quran: .hafsMadani1405, sura: 2, ayah: 1)!,
        ]
    }

    func test_createPendingCollection_keepsTooLongNameAndShowsLimit() async throws {
        let fixture = try await makeFixture()
        let sut = makeViewModel(fixture)
        let longName = String(repeating: "a", count: 256)
        sut.presentAddCollection()
        sut.nameAlert = .hidden
        sut.newCollectionName = longName

        _ = await sut.createPendingCollection()

        XCTAssertEqual(
            sut.nameAlert,
            .rejected(.textLength(TextLengthLimitError(field: .collectionName, bound: .tooLong, limit: 255)))
        )
        XCTAssertEqual(sut.newCollectionName, longName)
        XCTAssertNil(sut.error)
        let collections = try await storedCollections()
        XCTAssertEqual(collections.count, 2)
        XCTAssertTrue(makeViewModel(fixture).isCollectionsIntroVisible)
    }

    func test_createPendingCollection_hidesAlertAfterRejectedNameIsFixed() async throws {
        let sut = BookmarkAyahsViewModel(
            verses: verses,
            collections: [],
            ayahBookmarkCollectionService: makeCollectionService(),
            signInNudge: makeSignInNudge()
        )
        sut.presentAddCollection()
        sut.nameAlert = .hidden
        sut.newCollectionName = String(repeating: "a", count: 256)
        _ = await sut.createPendingCollection()
        XCTAssertEqual(
            sut.nameAlert,
            .rejected(.textLength(TextLengthLimitError(field: .collectionName, bound: .tooLong, limit: 255)))
        )
        sut.newCollectionName = "Personal"

        _ = await sut.createPendingCollection()

        XCTAssertEqual(sut.nameAlert, .hidden)
        XCTAssertEqual(sut.newCollectionName, "")
        XCTAssertNil(sut.error)
        let collections = try await mappedCollections()
        XCTAssertTrue(collections.contains { $0.name == "Personal" })
    }

    func test_createPendingCollection_keepsDuplicateNameAndShowsWhichCollectionHasIt() async throws {
        let collectionService = makeCollectionService()
        _ = try await collectionService.createCollection(named: "Study")
        let sut = BookmarkAyahsViewModel(
            verses: verses,
            collections: [],
            ayahBookmarkCollectionService: collectionService,
            signInNudge: makeSignInNudge()
        )
        sut.presentAddCollection()
        sut.nameAlert = .hidden
        sut.newCollectionName = "STUDY"

        _ = await sut.createPendingCollection()

        XCTAssertEqual(sut.nameAlert, .rejected(.duplicate(DuplicateCollectionNameError(name: "Study"))))
        XCTAssertEqual(sut.newCollectionName, "STUDY")
        XCTAssertNil(sut.error)
        let collections = try await storedCollections()
        XCTAssertEqual(collections.count, 2)
        XCTAssertEqual(bookmarkedAyahs(in: collections, named: "Study"), [])
    }

    func test_createPendingCollection_showsSignInToastWhenSignedOut() async {
        let sut = BookmarkAyahsViewModel(
            verses: verses,
            collections: [],
            ayahBookmarkCollectionService: makeCollectionService(),
            signInNudge: makeSignInNudge()
        )
        sut.presentAddCollection()
        sut.newCollectionName = "Personal"

        let toast = await sut.createPendingCollection()

        XCTAssertEqual(toast?.message.accessibilityText, l("sync.nudge.collection-created"))
    }

    func test_rejectedCollectionName_doesNotShowSignInToastOrUseAShow() async {
        let sut = BookmarkAyahsViewModel(
            verses: verses,
            collections: [],
            ayahBookmarkCollectionService: makeCollectionService(),
            signInNudge: makeSignInNudge()
        )
        sut.presentAddCollection()
        sut.newCollectionName = String(repeating: "a", count: 256)

        let toast = await sut.createPendingCollection()

        XCTAssertNil(toast)
        let nextToast = await makeSignInNudge().toast(after: .collection)
        XCTAssertNotNil(nextToast)
    }

    func test_search_matchesNamesIgnoringCaseDiacriticsAndSurroundingWhitespace() {
        let sut = makeViewModel(collections: [
            collection(named: "Hifz review"),
            collection(named: "Duās"),
            collection(named: "Morning duas"),
        ])

        sut.searchTerm = " DUAS "

        XCTAssertEqual(sut.filteredCollections.map(\.name), ["Duās", "Morning duas"])
        XCTAssertTrue(sut.isSearching)
    }

    func test_search_matchesDisplayedNamesOfBuiltInCollections() {
        let sut = makeViewModel(collections: [
            collection(named: "stored-default-name", isDefault: true),
            collection(named: AyahBookmarkCollection.oldPageBookmarksName),
            collection(named: "Study"),
        ])

        sut.searchTerm = l("bookmarks.collections.favorites")
        XCTAssertEqual(sut.filteredCollections.map(\.kind), [.defaultBookmarks])

        sut.searchTerm = l("bookmarks.old-page-bookmarks")
        XCTAssertEqual(sut.filteredCollections.map(\.kind), [.oldPageBookmarks])

        sut.searchTerm = "stored-default-name"
        XCTAssertEqual(sut.filteredCollections.map(\.name), [])
    }

    func test_blankSearch_showsEveryCollectionInOrder() {
        let sut = makeViewModel(collections: [collection(named: "Study"), collection(named: "Duas")])

        for term in ["", " \n"] {
            sut.searchTerm = term

            XCTAssertEqual(sut.filteredCollections.map(\.name), ["Duas", "Study"])
            XCTAssertFalse(sut.isSearching)
        }
    }

    func test_togglingCollectionWhileSearching_keepsSearchAndOtherSelections() async throws {
        let fixture = try await makeFixture()
        _ = try await fixture.collectionService.createCollection(named: "Duas")
        let sut = makeViewModel((fixture.collectionService, try await mappedCollections()))
        let study = try XCTUnwrap(sut.displayedCollections.first { $0.name == "Study" })
        sut.searchTerm = "dua"
        let duas = try XCTUnwrap(sut.filteredCollections.first)

        await sut.toggleCollection(duas)

        XCTAssertEqual(sut.searchTerm, "dua")
        XCTAssertEqual(sut.filteredCollections.map(\.name), ["Duas"])
        XCTAssertEqual(sut.collectionSelection(for: duas), .selected)
        XCTAssertEqual(sut.collectionSelection(for: study), .mixed)
        let stored = try await storedCollections()
        XCTAssertEqual(bookmarkedAyahs(in: stored, named: "Duas"), ["1:7", "2:1"])
        XCTAssertEqual(bookmarkedAyahs(in: stored, named: "Study"), ["1:7"])
    }

    func test_createPendingCollection_clearsSearch() async throws {
        let sut = makeViewModel(try await makeFixture())
        sut.searchTerm = "stu"
        sut.presentAddCollection()
        sut.newCollectionName = "Duas"

        _ = await sut.createPendingCollection()

        XCTAssertEqual(sut.searchTerm, "")
    }

    func test_createPendingCollection_keepsSearchWhenNameIsRejected() async throws {
        let sut = makeViewModel(try await makeFixture())
        sut.searchTerm = "stu"
        sut.presentAddCollection()
        sut.newCollectionName = "Study"

        _ = await sut.createPendingCollection()

        XCTAssertEqual(sut.nameAlert, .rejected(.duplicate(DuplicateCollectionNameError(name: "Study"))))
        XCTAssertEqual(sut.searchTerm, "stu")
    }

    func test_createPendingCollection_keepsATermTypedWhileCreating() async throws {
        let sut = makeViewModel(try await makeFixture())
        sut.searchTerm = "stu"
        sut.presentAddCollection()
        sut.newCollectionName = "Duas"

        let creation = Task { await sut.createPendingCollection() }
        await Task.yield()
        XCTAssertEqual(sut.newCollectionName, "Duas", "The collection is still being created")
        sut.searchTerm = "dua"
        _ = await creation.value

        XCTAssertEqual(sut.newCollectionName, "")
        XCTAssertEqual(sut.searchTerm, "dua")
    }

    private func makeSignInNudge() -> SyncSignInNudge {
        SyncSignInNudge(
            authenticationClient: UnavailableAuthenticationClient(),
            analytics: AnalyticsLibrarySpy(),
            time: SystemTimeFake(),
            signInViewControllers: { [] }
        )
    }

    private func makeFixture() async throws -> Fixture {
        let collectionService = makeCollectionService()
        _ = try await collectionService.createCollection(named: "Study")

        var collections = try await mappedCollections()
        let study = try XCTUnwrap(collections.first { $0.name == "Study" })
        try await collectionService.addAyahBookmarkToCollection(collectionId: study.id, ayah: verses[0])
        collections = try await mappedCollections()
        return (collectionService, collections)
    }

    private func makeViewModel(_ fixture: Fixture, verses: [AyahNumber]? = nil) -> BookmarkAyahsViewModel {
        BookmarkAyahsViewModel(
            verses: verses ?? self.verses,
            collections: fixture.collections,
            ayahBookmarkCollectionService: fixture.collectionService,
            signInNudge: makeSignInNudge()
        )
    }

    private func makeViewModel(collections: [AyahBookmarkCollection]) -> BookmarkAyahsViewModel {
        makeViewModel((makeCollectionService(), collections))
    }

    private func collection(named name: String, isDefault: Bool = false) -> AyahBookmarkCollection {
        AyahBookmarkCollection(id: name, name: name, isDefault: isDefault, isReadOnly: isDefault, bookmarks: [])
    }

    private func mappedCollections() async throws -> [AyahBookmarkCollection] {
        AyahBookmarkCollectionService.collections(
            from: try await storedCollections(),
            quran: .hafsMadani1405
        )
    }

    private func mappedCollection(named name: String) async throws -> AyahBookmarkCollection {
        let collections = try await mappedCollections()
        return try XCTUnwrap(collections.first { $0.name == name })
    }

    private func defaultCollectionAyahs(in collections: [MobileSyncCollectionWithBookmarks]) -> Set<String> {
        let collection = collections.first { $0.collection.isDefault }
        return Set(collection?.bookmarks.map { "\($0.sura):\($0.ayah)" } ?? [])
    }

    private func storedCollections() async throws -> [MobileSyncCollectionWithBookmarks] {
        let iterator = database.quranDataService.collectionsWithBookmarksSequence().makeAsyncIterator()
        return try await iterator.next() ?? []
    }

    private func makeCollectionService() -> AyahBookmarkCollectionService {
        AyahBookmarkCollectionService(quranDataService: database.quranDataService)
    }

    private func bookmarkedAyahs(
        in collections: [MobileSyncCollectionWithBookmarks],
        named name: String
    ) -> Set<String> {
        let collection = collections.first {
            $0.collection.name.caseInsensitiveCompare(name) == .orderedSame
        }
        return Set(collection?.bookmarks.map { "\($0.sura):\($0.ayah)" } ?? [])
    }
}
