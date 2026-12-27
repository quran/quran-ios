import FeaturesSupport
import QuranAnnotations
import QuranKit
import XCTest
@testable import QuranViewFeature

/// A ribbon's tap, which changes the only bookmark in use at once.
@MainActor
final class ReaderReadingBookmarkRibbonTests: ReaderReadingBookmarksTestCase {
    // MARK: Internal

    // MARK: Set, move and clear

    func test_tap_setsAnUnplacedBookmarkHere_andUndoClearsIt() async throws {
        await observe { $0.isEmpty }

        let change = try await tap(drawnButton(at: [20]))
        let teal = try await stored(.teal)
        XCTAssertEqual(change?.action, .setHere)
        XCTAssertEqual(teal.place, .page(page(20)))
        XCTAssertTrue(try drawnButton(at: [20]).isHere)

        try undo(change)
        try await waitForStoredBookmark(in: .teal) { $0?.place == nil }
    }

    func test_tap_movesABookmarkFromAnotherPage_andUndoReturnsIt() async throws {
        try await place(.red, at: page(10))
        await observe { $0.count == 1 }

        let change = try await tap(drawnButton(at: [20]))
        let red = try await stored(.red)
        XCTAssertEqual(change?.action, .moveHere)
        XCTAssertEqual(red.place, .page(page(20)))

        try undo(change)
        try await waitForStoredBookmark(in: .red) { $0?.place == .page(self.page(10)) }
    }

    func test_tap_clearsABookmarkOnTheSpreadsOtherPage_andUndoReturnsItThere() async throws {
        try await place(.teal, at: page(21))
        await observe { $0.count == 1 }

        let change = try await tap(drawnButton(at: [20, 21]))
        let teal = try await stored(.teal)
        XCTAssertEqual(change?.action, .clear)
        XCTAssertNil(teal.place)

        try undo(change)
        try await waitForStoredBookmark(in: .teal) { $0?.place == .page(self.page(21)) }
    }

    func test_tap_movesABookmarkFromAnAyahOfThePageToThePage_andUndoReturnsItToTheAyah() async throws {
        let ayah = page(20).firstVerse
        try await service.setReadingBookmark(at: .ayah(ayah), slot: .teal)
        await observe { $0.count == 1 }

        let button = try drawnButton(at: [20])
        XCTAssertFalse(button.isHere)
        let change = try await tap(button)
        let teal = try await stored(.teal)
        XCTAssertEqual(change?.action, .moveHere)
        XCTAssertEqual(teal.place, .page(page(20)))

        try undo(change)
        try await waitForStoredBookmark(in: .teal) { $0?.place == .ayah(ayah) }
    }

    // MARK: Quick taps

    func test_secondTap_withinHalfASecond_isIgnored() async throws {
        await observe { $0.isEmpty }

        try await tap(drawnButton(at: [20]))
        time.uptime += 0.49
        let second = try await tap(drawnButton(at: [20]))
        let teal = try await stored(.teal)
        XCTAssertNil(second)
        XCTAssertEqual(teal.place, .page(page(20)))

        time.uptime += 0.01
        let third = try await tap(drawnButton(at: [20]))
        XCTAssertEqual(third?.action, .clear)
    }

    func test_secondTap_afterTheClockIsSet_isStillIgnored() async throws {
        await observe { $0.isEmpty }

        try await tap(drawnButton(at: [20]))
        time.now += 3600
        time.uptime += 0.2
        let second = try await tap(drawnButton(at: [20]))

        XCTAssertNil(second)
    }

    func test_tap_rightAfterOneThatClosedThePopover_isIgnored() async throws {
        await observe { $0.isEmpty }

        sut.noteRibbonTap()
        let change = try await tap(drawnButton(at: [20]))

        XCTAssertNil(change)
    }

    func test_tap_whileTheFirstIsSaving_isIgnored() async throws {
        await observe { $0.isEmpty }
        let button = try drawnButton(at: [20])

        let first = Task { try await tap(button) }
        while !sut.isChanging {
            await Task.yield()
        }
        time.uptime += 10
        let second = try await tap(button)
        let firstChange = try await first.value

        XCTAssertNil(second)
        XCTAssertEqual(firstChange?.action, .setHere)
    }

    // MARK: More than one in use

    func test_afterClearingAnUnnamedBookmark_withANamedOneElsewhere_aTapOffersTheClearedOnesChoices() async throws {
        try await place(.teal, at: page(20))
        _ = try await service.addReadingBookmark(in: .red, name: "Khatmah", at: .page(page(293)), quran: .hafsMadani1405)
        await observe { $0.count == 2 }
        _ = try await sut.toggle(stored(.teal), at: pages([20]), undoFailed: { XCTFail("Undo failed: \($0)") })
        await observe { $0.count == 1 }

        let button = try drawnButton(at: [20])

        XCTAssertEqual(button.slot, .teal)
        XCTAssertEqual(button.tap, .choices)
    }

    func test_afterClearingAnUnnamedBookmark_theOneLeftOnThePageWaitsForTheReaderToClose() async throws {
        try await place(.teal, at: page(20))
        try await place(.red, at: page(20))
        await observe { $0.count == 2 }
        _ = try await sut.toggle(stored(.teal), at: pages([20]), undoFailed: { XCTFail("Undo failed: \($0)") })
        await observe { $0.map(\.slot) == [.red] }

        XCTAssertEqual(try drawnButton(at: [20]).slot, .red)
        XCTAssertEqual(try drawnButton(at: [20]).tap, .choices)
        XCTAssertNil(clearedByPageRibbonTap)

        // Only the last used one changes, as the next reader opens.
        sut = makeSUT(openedAt: page(20))
        likely.bookmarksChanged(to: try XCTUnwrap(observer.readingBookmarks))

        guard case .change = try drawnButton(at: [20]).tap else {
            return XCTFail("The only one left changes at once")
        }
        XCTAssertEqual(clearedByPageRibbonTap, .red)
    }

    func test_undoingAnAdd_leavesOneInUse_soTheNextTapChangesIt() async throws {
        try await place(.red, at: page(20))
        await observe { $0.count == 1 }
        let actions = ReadingBookmarkActions(service: service, likely: likely)
        let added = try await actions.add(
            named: "Khatmah",
            in: .teal,
            at: .page(page(20)),
            quran: .hafsMadani1405,
            undoFailed: { XCTFail("Undo failed: \($0)") }
        )
        await observe { $0.count == 2 }
        XCTAssertNil(clearedByPageRibbonTap)

        try XCTUnwrap(added.toast?.action).handler()
        try await waitForStoredBookmark(in: .teal) { $0?.place == nil }
        await observe { $0.map(\.slot) == [.red] }

        XCTAssertEqual(likely.lastUsed, .red)
        XCTAssertEqual(clearedByPageRibbonTap, .red)
        guard case .change = try drawnButton(at: [20]).tap else {
            return XCTFail("The only one left changes at once")
        }
    }

    func test_aNamedBookmarkWithNoPlace_countsAsASecondOne() async throws {
        _ = try await service.addReadingBookmark(in: .red, name: "Khatmah", at: nil, quran: .hafsMadani1405)
        try await place(.teal, at: page(10))
        await observe { $0.count == 1 }

        XCTAssertEqual(try drawnButton(at: [20]).tap, .choices)
    }

    // MARK: Sync

    func test_aSyncBetweenDrawingAndTapping_changesNeitherTheTapNorItsUndo() async throws {
        try await place(.teal, at: page(20))
        await observe { $0.count == 1 }
        let drawn = try drawnButton(at: [20])

        try await place(.teal, at: page(50))
        await observe { $0.map(\.place) == [.page(self.page(50))] }
        let change = try await tap(drawn)
        let teal = try await stored(.teal)

        XCTAssertEqual(change?.action, .clear)
        XCTAssertNil(teal.place)
        try undo(change)
        try await waitForStoredBookmark(in: .teal) { $0?.place == .page(self.page(20)) }
    }

    // MARK: Private

    private var clearedByPageRibbonTap: ReadingBookmarkSlot? {
        overlayService.overlays.readingBookmarkClearedByTap(on: page(20))?.slot
    }

    private func drawnButton(at numbers: [Int]) throws -> ReaderReadingBookmarkButton {
        try XCTUnwrap(sut.button(for: numbers.map(page)))
    }

    @discardableResult
    private func tap(_ button: ReaderReadingBookmarkButton) async throws -> ReadingBookmarkChange? {
        guard case .change(let bookmark, let target) = button.tap else {
            XCTFail("A tap changes nothing at once")
            return nil
        }
        return try await sut.changeFromRibbon(bookmark, at: target, undoFailed: { XCTFail("Undo failed: \($0)") })
    }

    private func undo(_ change: ReadingBookmarkChange?) throws {
        try XCTUnwrap(change?.toast.action).handler()
    }
}
