import Foundation
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

@MainActor
final class LikelyReadingBookmarkTests: XCTestCase {
    // MARK: Opening

    func test_openingAtAnAyah_asksForTheAyah() {
        let ayah = page(100).firstVerse
        sut.quranOpened(at: .ayah(ayah), from: nil)

        sut.bookmarksChanged(to: bookmarks([
            bookmark(.teal, page: 100, at: 2),
            bookmark(.orange, .ayah(ayah), at: 1),
        ]))

        XCTAssertEqual(sut.lastUsed, .orange)
    }

    func test_openingWithNonePlaced_afterUsingOrange_waitsForOneThatIs() {
        sut.quranOpened(at: .page(page(10)), from: .orange)
        sut.quranOpened(at: .page(page(100)), from: nil)

        sut.bookmarksChanged(to: bookmarks([bookmark(.orange, nil, at: 1, name: "Khatmah")]))
        XCTAssertNil(sut.lastUsed)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 99, at: 2), bookmark(.red, page: 200, at: 3)]))

        XCTAssertEqual(sut.lastUsed, .teal, "Asked with the page the Quran opened at")
    }

    // MARK: Just added

    func test_justAdded_comesBeforeANearbyOne_everyTimeTheQuranOpens() {
        let added = bookmark(.red, nil, at: 2, name: "Memorization")
        let all = bookmarks([bookmark(.teal, page: 95, at: 1), added])
        sut.added(added)

        for _ in 1 ... 2 {
            sut.quranOpened(at: .page(page(100)), from: nil)
            sut.bookmarksChanged(to: all)
            XCTAssertEqual(sut.lastUsed, .red)
        }

        sut.quranOpened(at: .page(page(95)), from: .teal)
        sut.bookmarksChanged(to: all)
        XCTAssertEqual(sut.lastUsed, .teal, "Opened from a reading bookmark")
    }

    func test_justAdded_whileAReaderIsOpen_waitsUntilItOpensAgain() {
        let teal = bookmark(.teal, page: 95, at: 1)
        let added = bookmark(.red, nil, at: 2, name: "Memorization")
        sut.quranOpened(at: .page(page(100)), from: nil)
        sut.bookmarksChanged(to: bookmarks([teal]))

        sut.added(added)
        // From before the add.
        sut.bookmarksChanged(to: bookmarks([teal]))
        sut.bookmarksChanged(to: bookmarks([teal, added]))
        XCTAssertEqual(sut.lastUsed, .teal)

        sut.quranOpened(at: .page(page(100)), from: nil)
        XCTAssertEqual(sut.lastUsed, .red)
    }

    func test_justAdded_stopsOnceItsPlaced_andUndoBringsItBack() {
        let teal = bookmark(.teal, page: 95, at: 1)
        let added = bookmark(.red, nil, at: 2, name: "Memorization")
        sut.added(added)
        sut.quranOpened(at: .page(page(100)), from: nil)
        sut.bookmarksChanged(to: bookmarks([teal, added]))
        let undoPoint = sut.undoPoint

        let placed = bookmark(.red, .page(page(300)), at: 3, name: "Memorization")
        sut.saved(placed)
        XCTAssertEqual(lastUsedOnOpening(with: [teal, placed]), .teal)

        let undone = bookmark(.red, nil, at: 4, name: "Memorization")
        sut.undone(undone, to: undoPoint)
        XCTAssertEqual(lastUsedOnOpening(with: [teal, undone]), .teal, "Too late once the Quran opened again")

        sut.added(undone)
        let secondUndoPoint = sut.undoPoint
        sut.deleted(bookmark(.red, nil, at: 5))
        sut.undone(undone, to: secondUndoPoint)
        XCTAssertEqual(lastUsedOnOpening(with: [teal, undone]), .red)
    }

    func test_justAdded_stopsOnceItsDeletedOrTheUserSignsOut() {
        let teal = bookmark(.teal, page: 95, at: 1)
        let added = bookmark(.red, nil, at: 2, name: "Memorization")

        sut.added(added)
        sut.deleted(bookmark(.red, nil, at: 3))
        XCTAssertEqual(lastUsedOnOpening(with: [teal]), .teal)

        sut.added(added)
        sut.signedOut()
        XCTAssertEqual(lastUsedOnOpening(with: [teal, added]), .teal)
    }

    func test_justAdded_placedOnAnotherDevice_isLikeAnyOther() {
        sut.added(bookmark(.red, nil, at: 2, name: "Memorization"))

        let placed = bookmark(.red, .page(page(300)), at: 3, name: "Memorization")

        XCTAssertEqual(lastUsedOnOpening(with: [bookmark(.teal, page: 95, at: 1), placed]), .teal)
    }

    func test_justAdded_placedFromAClockBehind_isLikeAnyOther() {
        let teal = bookmark(.teal, page: 95, at: 1)
        let added = bookmark(.red, nil, at: 10, name: "Memorization")
        let placed = bookmark(.red, .page(page(300)), at: 5, name: "Memorization")

        sut.added(added)
        XCTAssertEqual(lastUsedOnOpening(with: [teal, placed]), .teal, "Placed before the Quran opened")

        sut.added(added)
        XCTAssertEqual(lastUsedOnOpening(with: [teal, added]), .red)
        sut.bookmarksChanged(to: bookmarks([teal, placed]))
        XCTAssertEqual(lastUsedOnOpening(with: [teal, placed]), .teal, "Placed while it was open")
    }

    func test_cleared_doesntComeFirstLikeOneJustAdded() {
        let cleared = bookmark(.red, nil, at: 2, name: "Memorization")

        sut.saved(cleared)

        XCTAssertEqual(lastUsedOnOpening(with: [bookmark(.teal, page: 95, at: 1), cleared]), .teal)
    }

    // MARK: Leaving the list

    func test_deletedByTheReader_beforeItsObserved_asksAgain() {
        let orange = bookmark(.orange, page: 10, at: 2)
        sut.quranOpened(at: .page(page(10)), from: .orange)
        sut.bookmarksChanged(to: bookmarks([orange, bookmark(.red, page: 200, at: 1)]))

        sut.deleted(bookmark(.orange, nil, at: 3))

        XCTAssertEqual(sut.lastUsed, .red)
    }

    func test_clearedElsewhereButNamed_staysTheLastUsed() {
        sut.quranOpened(at: .page(page(10)), from: .teal)

        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, nil, at: 2, name: "Hifz"), bookmark(.red, page: 200, at: 1)]))

        XCTAssertEqual(sut.lastUsed, .teal)
    }

    func test_setByTheReader_ignoresBookmarksFromBeforeTheSave() {
        let red = bookmark(.red, page: 200, at: 1)
        sut.quranOpened(at: .page(page(10)), from: .red)
        sut.bookmarksChanged(to: bookmarks([red]))

        sut.saved(bookmark(.orange, page: 10, at: 3))
        sut.bookmarksChanged(to: bookmarks([bookmark(.red, page: 201, at: 2)]))

        XCTAssertEqual(sut.lastUsed, .orange)
    }

    func test_setByTheReader_thenDeletedElsewhere_asksAgain() {
        let red = bookmark(.red, page: 200, at: 1)
        let orange = bookmark(.orange, page: 10, at: 2)
        sut.quranOpened(at: .page(page(10)), from: .red)
        // The observer can show the save before it returns.
        sut.bookmarksChanged(to: bookmarks([orange, red]))
        sut.saved(orange)

        sut.bookmarksChanged(to: bookmarks([bookmark(.orange, nil, at: 3), red]))

        XCTAssertEqual(sut.lastUsed, .red)
    }

    // MARK: Clocks

    func test_clearedByTheReader_overAWriteFromAClockAhead_staysTheLastUsed() {
        let red = bookmark(.red, page: 200, at: 1)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 10, at: 9), red]))
        let cleared = bookmark(.teal, nil, at: 5)

        sut.saved(cleared)
        sut.bookmarksChanged(to: bookmarks([cleared, red]))

        XCTAssertEqual(sut.lastUsed, .teal)
    }

    func test_clearedByTheReader_thenSetAndDeletedFromAClockBehind_asksAgain() {
        let red = bookmark(.red, page: 200, at: 1)
        let cleared = bookmark(.teal, nil, at: 10)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 10, at: 2), red]))
        sut.saved(cleared)
        sut.bookmarksChanged(to: bookmarks([cleared, red]))

        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 30, at: 7), red]))
        XCTAssertEqual(sut.lastUsed, .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, nil, at: 8), red]))

        XCTAssertEqual(sut.lastUsed, .red)
    }

    // MARK: Undo

    func test_undoingTheFirstSet_beforeItsObserved_offersTheEmptyTeal() {
        sut.quranOpened(at: .page(page(10)), from: nil)
        sut.bookmarksChanged(to: bookmarks([]))
        let orange = bookmark(.orange, page: 10, at: 1)
        let undoPoint = sut.undoPoint
        sut.saved(orange)
        sut.bookmarksChanged(to: bookmarks([orange]))

        let undone = bookmark(.orange, nil, at: 2)
        sut.undone(undone, to: undoPoint)
        sut.bookmarksChanged(to: bookmarks([undone]))

        XCTAssertNil(sut.lastUsed)
    }

    func test_undoingAfterTheQuranOpenedAgain_keepsTheOneItOpenedFrom() {
        sut.quranOpened(at: .page(page(10)), from: .teal)
        let undoPoint = sut.undoPoint
        sut.saved(bookmark(.orange, page: 10, at: 1))

        sut.quranOpened(at: .page(page(200)), from: .red)
        sut.undone(bookmark(.orange, nil, at: 2), to: undoPoint)

        XCTAssertEqual(sut.lastUsed, .red)
    }

    func test_undoingASetElsewhere_keepsOfferingTheOneTheReaderHadCleared() {
        let red = bookmark(.red, page: 200, at: 1)
        let cleared = bookmark(.teal, nil, at: 2)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.saved(cleared)
        sut.bookmarksChanged(to: bookmarks([cleared, red]))
        let orange = bookmark(.orange, page: 10, at: 3)
        let undoPoint = sut.undoPoint
        sut.saved(orange)
        sut.bookmarksChanged(to: bookmarks([cleared, orange, red]))

        let undone = bookmark(.orange, nil, at: 4)
        sut.undone(undone, to: undoPoint)
        sut.bookmarksChanged(to: bookmarks([cleared, undone, red]))

        XCTAssertEqual(sut.lastUsed, .teal)
    }

    // MARK: Private

    private let sut = LikelyReadingBookmark()

    private func lastUsedOnOpening(with stored: [ReadingBookmark]) -> ReadingBookmarkSlot? {
        sut.quranOpened(at: .page(page(100)), from: nil)
        sut.bookmarksChanged(to: bookmarks(stored))
        return sut.lastUsed
    }

    private func bookmarks(_ bookmarks: [ReadingBookmark]) -> ReadingBookmarks {
        ReadingBookmarks(bookmarks, quran: .hafsMadani1405)
    }

    private func bookmark(_ slot: ReadingBookmarkSlot, page number: Int, at time: TimeInterval) -> ReadingBookmark {
        bookmark(slot, .page(page(number)), at: time)
    }

    private func bookmark(
        _ slot: ReadingBookmarkSlot,
        _ place: ReadingBookmarkPlace?,
        at time: TimeInterval,
        name: String? = nil
    ) -> ReadingBookmark {
        ReadingBookmark(id: "\(slot)", slot: slot, place: place, modifiedOn: Date(timeIntervalSince1970: time), name: name)
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
