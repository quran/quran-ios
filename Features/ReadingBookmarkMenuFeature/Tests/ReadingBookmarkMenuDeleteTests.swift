import AnalyticsFake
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
final class ReadingBookmarkMenuDeleteTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private let likely = LikelyReadingBookmark()
    private let analytics = AnalyticsLibrarySpy()
    private let quran = Quran.hafsMadani1405
    private var service: MobileSyncReadingBookmarkService!
    private var sut: ReadingBookmarkMenuViewModel!
    private var startTask: Task<Void, Never>?
    private var undoErrors: [Error] = []

    override func setUp() async throws {
        try await super.setUp()
        try await database.reset()
        service = MobileSyncReadingBookmarkService(quranDataService: database.quranDataService)
    }

    override func tearDown() async throws {
        startTask?.cancel()
        sut = nil
        service = nil
        try await database.reset()
        try await super.tearDown()
    }

    func test_delete_emptiesTheBookmarkAndStaysInEdit() async throws {
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: page(300), quran: quran)
        await startEditing()
        sut.draftNames[.orange] = "Not saved"
        sut.draftNames[.teal] = "Review"

        let toast = await sut.delete(.orange)
        let stored = try await storedBookmark(in: .orange)

        XCTAssertNil(stored.name)
        XCTAssertNil(stored.place)
        XCTAssertEqual(sut.items, [.init(slot: .teal, name: nil, place: nil)])
        XCTAssertEqual(sut.draftNames, [.teal: "Review"])
        XCTAssertTrue(sut.editMode.isEditing)
        XCTAssertEqual(toast?.message.accessibilityText, "Khatmah deleted")
        XCTAssertEqual(analytics.events, [.init(name: "ReadingBookmarkDeleted", value: "Reader")])
    }

    func test_undo_bringsBackTheNameAndThePlace() async throws {
        let bookmark = try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: page(300), quran: quran)
        await startEditing()
        let toast = await sut.delete(.orange)

        try XCTUnwrap(toast?.action).handler()
        await waitUntil { self.sut.items.first { $0.slot == .orange }?.name == "Khatmah" }
        let stored = try await storedBookmark(in: .orange)

        XCTAssertEqual(stored.name, bookmark.name)
        XCTAssertEqual(stored.place, bookmark.place)
        XCTAssertTrue(undoErrors.isEmpty)
    }

    func test_undo_onceAnotherDeviceTookTheColor_leavesTheirsAndSaysSo() async throws {
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: page(300), quran: quran)
        await startEditing()
        let toast = await sut.delete(.orange)
        let theirs = try await service.addReadingBookmark(in: .orange, name: "Theirs", at: page(5), quran: quran)

        try XCTUnwrap(toast?.action).handler()
        await waitUntil { !self.undoErrors.isEmpty }
        let stored = try await storedBookmark(in: .orange)

        XCTAssertEqual(stored, theirs)
        XCTAssertEqual(undoErrors.first as? ReadingBookmarkInUseError, ReadingBookmarkInUseError(slot: .orange))
        XCTAssertEqual(undoErrors.first?.localizedDescription, l("bookmarks.reading.in-use"))
    }

    func test_deletedBookmark_isNoLongerOnOffer_untilUndone() async throws {
        try await service.setReadingBookmark(at: page(5), slot: .teal)
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: page(300), quran: quran)
        likely.quranOpened(at: page(300), from: .orange)
        await startEditing()

        let toast = await sut.delete(.orange)
        XCTAssertEqual(sut.items.map(\.slot), [.teal], "Gone from the list before the reader observes it")
        let suggested = try await suggestedSlot()
        XCTAssertEqual(suggested, .teal)

        try XCTUnwrap(toast?.action).handler()
        await waitUntil { self.likely.lastUsed == .orange }
        let restored = try await suggestedSlot()
        XCTAssertEqual(restored, .orange)
    }

    // MARK: Private

    private func startEditing() async {
        let target = Page(quran: quran, pageNumber: 300)!
        sut = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: likely),
            target: .pages(target, [target]),
            analytics: analytics,
            add: { _, _ in },
            undoFailed: { [weak self] in self?.undoErrors.append($0) }
        )
        startTask = await startMenu(sut)
        sut.beginEditing()
    }

    private func suggestedSlot() async throws -> ReadingBookmarkSlot {
        var iterator = service.readingBookmarksSequence(quran: quran).makeAsyncIterator()
        let bookmarks = try await iterator.next()
        return likely.suggested(in: try XCTUnwrap(bookmarks), on: [Page(quran: quran, pageNumber: 100)!]).slot
    }

    private func storedBookmark(in slot: ReadingBookmarkSlot) async throws -> ReadingBookmark {
        let stored = try await storedReadingBookmark(in: slot, service: service)
        return try XCTUnwrap(stored)
    }

    private func waitUntil(
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: @escaping @MainActor () -> Bool
    ) async {
        let deadline = Date().addingTimeInterval(5)
        while Date() < deadline {
            if condition() {
                return
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTFail("Condition was not met in time", file: file, line: line)
    }

    private func page(_ number: Int) -> ReadingBookmarkPlace {
        .page(Page(quran: quran, pageNumber: number)!)
    }
}
