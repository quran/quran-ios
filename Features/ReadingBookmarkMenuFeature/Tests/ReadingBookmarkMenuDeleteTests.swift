import AnnotationsService
import FeaturesSupport
import Localization
import MobileCoreTestSupport
import NoorUI
import QuranAnnotations
import QuranKit
import XCTest
@testable import ReadingBookmarkMenuFeature

/// Edit's delete button and its Undo.
@MainActor
final class ReadingBookmarkMenuDeleteTests: XCTestCase {
    private let database = MobileSyncTestDatabase.shared
    private let likely = LikelyReadingBookmark()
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
        sut.draftNames[.red] = "Review"

        let toast = await sut.delete(.orange)
        let stored = try await storedBookmark(in: .orange)

        XCTAssertNil(stored.name)
        XCTAssertNil(stored.place)
        XCTAssertEqual(sut.items, [.init(slot: .teal, name: nil, place: nil)])
        XCTAssertEqual(sut.draftNames, [.red: "Review"])
        XCTAssertTrue(sut.editMode.isEditing)
        XCTAssertEqual(toast?.message.accessibilityText, "Khatmah deleted")
        XCTAssertEqual(toast?.subtitle?.accessibilityText, "Was at Al-Kahf, Page 300")
    }

    func test_undo_bringsBackTheNameAndThePlace() async throws {
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: page(300), quran: quran)
        try await assertUndoRestores(.orange, name: "Khatmah", place: page(300))
    }

    func test_undo_bringsBackOnlyTheName() async throws {
        try await service.addReadingBookmark(in: .orange, name: "Khatmah", at: nil, quran: quran)
        try await assertUndoRestores(.orange, name: "Khatmah", place: nil)
    }

    func test_undo_bringsBackOnlyThePlace() async throws {
        try await service.setReadingBookmark(at: page(300), slot: .teal)
        try await assertUndoRestores(.teal, name: nil, place: page(300))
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
        try await updateLikely()
        await startEditing()

        let toast = await sut.delete(.orange)
        XCTAssertEqual(sut.items.map(\.slot), [.teal], "Gone from the list before the reader observes it")
        try await updateLikely()
        XCTAssertEqual(likely.lastUsed, .teal)

        try XCTUnwrap(toast?.action).handler()
        await waitUntil { self.likely.lastUsed == .orange }
        try await updateLikely()
        XCTAssertEqual(likely.lastUsed, .orange)
    }

    // MARK: Private

    private func assertUndoRestores(
        _ slot: ReadingBookmarkSlot,
        name: String?,
        place: ReadingBookmarkPlace?,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        await startEditing()
        let toast = await sut.delete(slot)
        await waitUntil { self.sut.items == [.init(slot: .teal, name: nil, place: nil)] }

        try XCTUnwrap(toast?.action, file: file, line: line).handler()
        await waitUntil { self.sut.items.first { $0.slot == slot }.map { $0.name == name && $0.place == place } == true }
        let stored = try await storedBookmark(in: slot)

        XCTAssertEqual(stored.name, name, file: file, line: line)
        XCTAssertEqual(stored.place, place, file: file, line: line)
        XCTAssertTrue(undoErrors.isEmpty, file: file, line: line)
    }

    private func startEditing() async {
        let target = Page(quran: quran, pageNumber: 300)!
        sut = ReadingBookmarkMenuViewModel(
            service: service,
            actions: ReadingBookmarkActions(service: service, likely: likely),
            target: .pages(target, [target]),
            add: { _, _ in },
            undoFailed: { [weak self] in self?.undoErrors.append($0) }
        )
        startTask = await startMenu(sut)
        sut.beginEditing()
    }

    /// Passes on what the open reader would observe.
    private func updateLikely() async throws {
        var iterator = service.readingBookmarksSequence(quran: quran).makeAsyncIterator()
        let bookmarks = try await iterator.next()
        likely.bookmarksChanged(to: try XCTUnwrap(bookmarks))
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
