import Foundation
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

@MainActor
final class LikelyReadingBookmarkTests: XCTestCase {
    // MARK: Opening

    func test_openingAtAnAyah_guessesTheOneOnIt() {
        let ayah = page(100).firstVerse
        let bookmarks = bookmarks([bookmark(.teal, page: 100, at: 2), bookmark(.orange, .ayah(ayah), at: 1)])

        sut.quranOpened(at: .ayah(ayah), from: nil)

        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(200)]).slot, .orange)
        XCTAssertEqual(sut.suggested(in: bookmarks, on: page(200).firstVerse).slot, .orange)
    }

    func test_openingAgain_forgetsTheLastUsed() {
        let bookmarks = bookmarks([bookmark(.teal, page: 99, at: 2), bookmark(.red, page: 200, at: 3)])
        sut.quranOpened(at: .page(page(10)), from: .orange)
        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(10)]).slot, .orange)

        sut.quranOpened(at: .page(page(100)), from: nil)

        XCTAssertNil(sut.lastUsed)
        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(150)]).slot, .teal, "Close behind where the Quran opened")
    }

    func test_openingInAnotherMushaf_offersTheNewestWithoutAGuess() {
        let bookmarks = bookmarks([bookmark(.teal, page: 99, at: 2), bookmark(.red, page: 200, at: 3)])

        sut.quranOpened(at: .page(Page(quran: .hafsMadani1440, pageNumber: 100)!), from: nil)

        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(100)]).slot, .red)
    }

    func test_deleted_guessesAgainFromWhereTheQuranOpened() {
        let teal = bookmark(.teal, page: 9, at: 1)
        let red = bookmark(.red, page: 200, at: 2)
        sut.quranOpened(at: .page(page(10)), from: .orange)

        sut.deleted(.orange)

        XCTAssertEqual(sut.suggested(in: bookmarks([teal, red]), on: [page(100)]).slot, .teal)
    }

    func test_justAdded_isSuggestedUntilItsUsedOrTheUserSignsOut() {
        let teal = bookmark(.teal, page: 95, at: 1)
        let added = ReadingBookmark(id: "red", slot: .red, place: nil, modifiedOn: .distantPast, name: "Memorization")
        let bookmarks = bookmarks([teal, added])
        sut.added(.red)
        sut.quranOpened(at: .page(page(100)), from: nil)
        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(100)]).slot, .red)

        let undoPoint = sut.undoPoint
        sut.use(.red)
        sut.undone(to: undoPoint)
        sut.quranOpened(at: .page(page(100)), from: nil)
        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(100)]).slot, .red, "Setting it was undone")

        sut.signedOut()
        XCTAssertEqual(sut.suggested(in: bookmarks, on: [page(100)]).slot, .teal)
    }

    // MARK: Undo

    func test_undo_offersTheOneBeforeEvenWhenItWasCleared() {
        sut.quranOpened(at: .page(page(10)), from: nil)
        let unused = sut.undoPoint
        sut.use(.teal)
        let cleared = sut.undoPoint
        sut.use(.orange)

        sut.undone(to: cleared)
        XCTAssertEqual(sut.lastUsed, .teal)
        sut.undone(to: unused)
        XCTAssertNil(sut.lastUsed)
    }

    func test_undoingAfterTheQuranOpenedAgain_keepsTheOneItOpenedFrom() {
        sut.quranOpened(at: .page(page(10)), from: .teal)
        let undoPoint = sut.undoPoint
        sut.use(.orange)

        sut.quranOpened(at: .page(page(200)), from: .red)
        sut.undone(to: undoPoint)

        XCTAssertEqual(sut.lastUsed, .red)
    }

    func test_undoingAfterSigningOut_isIgnored() {
        sut.quranOpened(at: .page(page(10)), from: .teal)
        let undoPoint = sut.undoPoint

        sut.signedOut()
        sut.undone(to: undoPoint)

        XCTAssertNil(sut.lastUsed)
    }

    // MARK: Private

    private let sut = LikelyReadingBookmark()

    private func bookmarks(_ bookmarks: [ReadingBookmark]) -> ReadingBookmarks {
        ReadingBookmarks(bookmarks, quran: .hafsMadani1405)
    }

    private func bookmark(_ slot: ReadingBookmarkSlot, page number: Int, at time: TimeInterval) -> ReadingBookmark {
        bookmark(slot, .page(page(number)), at: time)
    }

    private func bookmark(_ slot: ReadingBookmarkSlot, _ place: ReadingBookmarkPlace, at time: TimeInterval) -> ReadingBookmark {
        ReadingBookmark(id: "\(slot)", slot: slot, place: place, modifiedOn: Date(timeIntervalSince1970: time), name: nil)
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
