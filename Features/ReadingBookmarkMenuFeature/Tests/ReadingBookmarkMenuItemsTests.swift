import AnnotationsService
import FeaturesSupport
import MobileCoreTestSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

/// Which bookmarks the list shows, and what adding one starts from.
@MainActor
final class ReadingBookmarkMenuItemsTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private let quran = Quran.hafsMadani1405
    private var service: MobileSyncReadingBookmarkService!
    private var startTask: Task<Void, Never>?
    private var addedTo: [(bookmarks: ReadingBookmarks, target: ReadingBookmarkTarget)] = []

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        startTask?.cancel()
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    func test_clearingAnUnnamedBookmark_keepsItListed() async throws {
        try await service.setReadingBookmark(at: .page(page(5)), slot: .teal)
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: .page(page(300)), quran: quran)
        let sut = await startedSUT(at: page(5))

        _ = await sut.select(.teal)

        XCTAssertEqual(sut.items, [
            .init(slot: .teal, name: nil, place: nil),
            .init(slot: .orange, name: "Khatmah", place: .page(page(300))),
        ])
    }

    func test_add_passesTheListedBookmarksAndTheTarget() async throws {
        try await service.setReadingBookmark(at: .page(page(5)), slot: .teal)
        let sut = await startedSUT(at: page(7))

        sut.add()

        XCTAssertEqual(addedTo.map(\.bookmarks.slotsToAdd), [[.red, .orange]])
        XCTAssertEqual(addedTo.map(\.target), [.pages(page(7), [page(7)])])
    }

    func test_add_isHiddenInEdit() async {
        let sut = await startedSUT(at: page(7))
        XCTAssertTrue(sut.showsAdd)

        sut.beginEditing()

        XCTAssertFalse(sut.showsAdd)
    }

    /// What the limit alert highlights or saves instead.
    func test_targetAyah_isTheAyahItselfOrThePagesFirst() {
        let ayah = quran.suras[1].verses[16]

        XCTAssertEqual(ReadingBookmarkTarget.ayah(ayah).ayah, ayah)
        XCTAssertEqual(ReadingBookmarkTarget.pages(page(4), [page(3), page(4)]).ayah, page(4).firstVerse)
    }

    // MARK: Private

    private func startedSUT(at page: Page) async -> ReadingBookmarkMenuViewModel {
        let sut = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: LikelyReadingBookmark()),
            target: .pages(page, [page]),
            add: { [weak self] in self?.addedTo.append(($0, $1)) },
            undoFailed: { XCTFail("Undo failed: \($0)") }
        )
        startTask = await startMenu(sut)
        return sut
    }

    private func page(_ number: Int) -> Page {
        Page(quran: quran, pageNumber: number)!
    }
}
