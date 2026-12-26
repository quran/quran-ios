import AnnotationsService
import FeaturesSupport
import Localization
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

@MainActor
final class AddReadingBookmarkViewModelTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private let likely = LikelyReadingBookmark()
    private let quran = Quran.hafsMadani1405
    private var service: MobileSyncReadingBookmarkService!
    private var startTask: Task<Void, Never>?
    private var added: [(bookmark: ReadingBookmark, toast: Toast?)] = []
    private var limitReachedCount = 0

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

    // MARK: Adding

    func test_add_savesTheNameAndThePlace_andBecomesTheLastUsed() async throws {
        let sut = try await makeSUT()
        sut.name = "  Khatmah "

        await sut.add()
        let stored = try await storedBookmark(in: .teal)

        XCTAssertEqual(stored.name, "Khatmah")
        XCTAssertEqual(stored.place, place)
        XCTAssertEqual(added.map(\.bookmark), [stored])
        XCTAssertEqual(likely.lastUsed, .teal)
        XCTAssertFalse(sut.canAdd, "A second tap while the sheet closes adds nothing")
    }

    func test_undo_deletesItAndPutsBackTheLastUsed() async throws {
        try await service.setReadingBookmark(at: place, slot: .orange)
        likely.use(.orange)
        let sut = try await makeSUT()
        sut.name = "Khatmah"
        await sut.add()

        try XCTUnwrap(added.first?.toast?.action).handler()

        try await waitUntil { try await self.storedBookmark(in: .teal).name == nil }
        let stored = try await storedBookmark(in: .teal)
        XCTAssertNil(stored.place)
        await assertEventually { self.likely.lastUsed == .orange }
    }

    func test_add_withoutAPlace_onlyCreatesIt() async throws {
        let sut = try await makeSUT(place: nil)
        sut.name = "Review"

        await sut.add()
        let stored = try await storedBookmark(in: .teal)

        XCTAssertEqual(stored.name, "Review")
        XCTAssertNil(stored.place)
        XCTAssertEqual(added.count, 1)
        XCTAssertNil(added.first?.toast)
        XCTAssertNil(likely.lastUsed)
    }

    func test_blankName_cantBeAdded() async throws {
        let sut = try await makeSUT()
        sut.name = " \n"

        XCTAssertFalse(sut.canAdd)
        await sut.add()

        XCTAssertTrue(added.isEmpty)
    }

    func test_nameTooLong_saysSoAndKeepsTheSheet() async throws {
        let sut = try await makeSUT()
        sut.name = String(repeating: "a", count: 1000)

        await sut.add()

        XCTAssertEqual(sut.error?.localizedDescription, l("sync.held.reason.too-long"))
        XCTAssertTrue(added.isEmpty)
        XCTAssertTrue(sut.canAdd)
    }

    // MARK: Colors

    func test_color_switchesAmongTheFreeOnes() async throws {
        try await service.setReadingBookmark(at: place, slot: .red)
        let sut = try await makeSUT()
        XCTAssertEqual(sut.slot, .teal)

        sut.switchColor()
        XCTAssertEqual(sut.slot, .orange)
        sut.switchColor()
        XCTAssertEqual(sut.slot, .teal)
    }

    func test_color_withOneFree_cantSwitch() async throws {
        try await service.setReadingBookmark(at: place, slot: .teal)
        try await service.setReadingBookmark(at: place, slot: .red)
        let sut = try await makeSUT()

        XCTAssertEqual(sut.slot, .orange)
        XCTAssertNil(sut.nextSlot)
        sut.switchColor()
        XCTAssertEqual(sut.slot, .orange)
    }

    func test_colorTakenByASync_switchesToAFreeOneAndKeepsTheName() async throws {
        let sut = try await makeSUT()
        startTask = Task { await sut.start() }
        sut.name = "Khatmah"

        try await service.addReadingBookmark(in: .teal, name: "Theirs", at: nil, quran: quran)

        await assertEventually { sut.slot == .red }
        XCTAssertEqual(sut.nextSlot, .orange)
        XCTAssertEqual(sut.name, "Khatmah")
    }

    func test_colorRefused_movesOnToEachFreeOne_thenReachesTheLimit() async throws {
        let sut = try await makeSUT()
        sut.name = "Khatmah"
        // Taken without the sheet observing it, as for a place this mushaf can't show.
        for slot in ReadingBookmarkSlot.allCases {
            try await service.setReadingBookmark(at: place, slot: slot)
        }

        await sut.add()
        XCTAssertEqual(sut.slot, .red)
        XCTAssertEqual(sut.nextSlot, .orange, "The refused color isn't offered again")
        await sut.add()
        XCTAssertEqual(sut.slot, .orange)
        XCTAssertNil(sut.nextSlot)
        XCTAssertEqual(limitReachedCount, 0)
        await sut.add()

        XCTAssertEqual(limitReachedCount, 1)
        XCTAssertEqual(sut.name, "Khatmah")
        XCTAssertNil(sut.error)
        XCTAssertTrue(added.isEmpty)
    }

    // MARK: Suggested names

    func test_suggestedNames_hideUsedOnes_ignoringCaseAndSpaces() async throws {
        try await service.addReadingBookmark(in: .orange, name: "KHATMAH", at: nil, quran: quran)
        let bookmarks = try await storedBookmarks()

        XCTAssertEqual(
            SuggestedReadingBookmarkNames.unused(in: bookmarks, language: .english),
            ["Memorization", "Review", "Listening", "Tafsir"]
        )
        XCTAssertTrue(SuggestedReadingBookmarkNames.isSame(" tafsir ", "Tafsir", language: .english))
    }

    func test_suggestedNames_areComparedInTheCurrentLanguage() async throws {
        try await service.addReadingBookmark(in: .teal, name: "Khatmah", at: nil, quran: quran)
        try await service.addReadingBookmark(in: .orange, name: "الحفظ", at: nil, quran: quran)
        let bookmarks = try await storedBookmarks()

        XCTAssertEqual(
            SuggestedReadingBookmarkNames.unused(in: bookmarks, language: .arabic),
            ["الختمة", "المراجعة", "الاستماع", "التفسير"]
        )
    }

    // MARK: Private

    private var place: ReadingBookmarkPlace {
        .page(Page(quran: quran, pageNumber: 4)!)
    }

    private func makeSUT() async throws -> AddReadingBookmarkViewModel {
        try await makeSUT(place: place)
    }

    private func makeSUT(place: ReadingBookmarkPlace?) async throws -> AddReadingBookmarkViewModel {
        try await AddReadingBookmarkViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: likely),
            bookmarks: storedBookmarks(),
            place: place,
            added: { [weak self] in self?.added.append(($0, $1)) },
            limitReached: { [weak self] in self?.limitReachedCount += 1 }
        )
    }

    private func storedBookmarks() async throws -> ReadingBookmarks {
        var iterator = service.readingBookmarksSequence(quran: quran).makeAsyncIterator()
        let bookmarks = try await iterator.next()
        return try XCTUnwrap(bookmarks)
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark {
        try await storedBookmarks()[slot]
    }

    private func assertEventually(
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: @escaping @MainActor () -> Bool
    ) async {
        try? await waitUntil(file: file, line: line) { condition() }
    }

    private func waitUntil(
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: @escaping @MainActor () async throws -> Bool
    ) async throws {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if try await condition() {
                return
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }
}
