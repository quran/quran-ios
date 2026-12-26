import Foundation
import QuranAnnotations
import QuranKit
import XCTest
@testable import AnnotationsService

@MainActor
final class LikelyReadingBookmarkTests: XCTestCase {
    // MARK: Opening

    func test_openingFromAReadingBookmark_makesItTheLastUsed() {
        sut.quranOpened(at: .page(page(10)), from: .red)
        sut.bookmarksChanged(to: bookmarks([bookmark(.red, page: 10, at: 1), bookmark(.orange, page: 9, at: 2)]))

        XCTAssertEqual(sut.lastUsed, .red)
    }

    func test_openingFromElsewhere_keepsTheFirstSuggestionWhileReadingPastAnother() {
        let bookmarks = bookmarks([bookmark(.teal, page: 95, at: 1), bookmark(.red, page: 110, at: 2)])
        sut.quranOpened(at: .page(page(10)), from: .red)

        sut.quranOpened(at: .page(page(100)), from: nil)
        XCTAssertNil(sut.lastUsed, "Nothing is guessed before the bookmarks load")
        sut.bookmarksChanged(to: bookmarks)

        XCTAssertEqual(sut.lastUsed, .teal)
        XCTAssertEqual(bookmarks.suggested(pages: [page(111)], lastUsed: sut.lastUsed).slot, .teal)
    }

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

    // MARK: Leaving the list

    func test_deletedOrClearedElsewhere_asksAgain() {
        let red = bookmark(.red, page: 200, at: 1)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 10, at: 1), red]))

        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, nil, at: 2), red]))

        XCTAssertEqual(sut.lastUsed, .red)
    }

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

    func test_clearedByTheReader_staysTheLastUsed_untilASyncSetsItAndDeletesIt() {
        let red = bookmark(.red, page: 200, at: 1)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 10, at: 1), red]))
        let cleared = bookmark(.teal, nil, at: 2)

        sut.saved(cleared)
        sut.bookmarksChanged(to: bookmarks([cleared, red]))
        XCTAssertEqual(sut.lastUsed, .teal)

        let synced = bookmarks([bookmark(.teal, page: 30, at: 3), red])
        sut.bookmarksChanged(to: synced)
        XCTAssertEqual(synced.suggested(pages: [page(10)], lastUsed: sut.lastUsed), synced[.teal])

        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, nil, at: 4), red]))
        XCTAssertEqual(sut.lastUsed, .red)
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

    // MARK: Signing out

    func test_signingOut_offersTheEmptyTeal() {
        sut.quranOpened(at: .page(page(10)), from: .orange)
        sut.saved(bookmark(.orange, nil, at: 1))

        sut.signedOut()
        let empty = bookmarks([])
        sut.bookmarksChanged(to: empty)

        XCTAssertNil(sut.lastUsed)
        XCTAssertEqual(empty.suggested(pages: [page(10)], lastUsed: sut.lastUsed).slot, .teal)
    }

    // MARK: Private

    private let sut = LikelyReadingBookmark()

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
