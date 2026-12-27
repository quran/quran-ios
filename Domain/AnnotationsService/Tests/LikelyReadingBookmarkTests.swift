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

    // MARK: Reading

    func test_deletedElsewhere_staysTheLastUsedUntilTheQuranOpensAgain() {
        let red = bookmark(.red, page: 200, at: 1)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 10, at: 2), red]))

        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, nil, at: 3), red]))
        XCTAssertEqual(sut.lastUsed, .teal)

        sut.quranOpened(at: .page(page(10)), from: nil)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, nil, at: 3), red]))
        XCTAssertEqual(sut.lastUsed, .red)
    }

    func test_deletedHere_suggestsAnotherFromWhereTheQuranOpened() {
        let red = bookmark(.red, page: 200, at: 1)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.bookmarksChanged(to: bookmarks([bookmark(.teal, page: 10, at: 2), red]))

        sut.deleted(bookmark(.teal, nil, at: 3))

        XCTAssertEqual(sut.lastUsed, .red)
    }

    // MARK: Undo

    func test_undoingTheFirstSet_beforeItsObserved_offersTheEmptyTeal() {
        sut.quranOpened(at: .page(page(10)), from: nil)
        sut.bookmarksChanged(to: bookmarks([]))
        let orange = bookmark(.orange, page: 10, at: 1)
        let undoPoint = sut.undoPoint
        sut.use(.orange)
        sut.bookmarksChanged(to: bookmarks([orange]))

        let undone = bookmark(.orange, nil, at: 2)
        sut.undone(to: undoPoint)
        sut.bookmarksChanged(to: bookmarks([undone]))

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

    func test_undoingASetElsewhere_keepsOfferingTheOneTheReaderHadCleared() {
        let red = bookmark(.red, page: 200, at: 1)
        let cleared = bookmark(.teal, nil, at: 2)
        sut.quranOpened(at: .page(page(10)), from: .teal)
        sut.use(.teal)
        sut.bookmarksChanged(to: bookmarks([cleared, red]))
        let orange = bookmark(.orange, page: 10, at: 3)
        let undoPoint = sut.undoPoint
        sut.use(.orange)
        sut.bookmarksChanged(to: bookmarks([cleared, orange, red]))

        let undone = bookmark(.orange, nil, at: 4)
        sut.undone(to: undoPoint)
        sut.bookmarksChanged(to: bookmarks([cleared, undone, red]))

        XCTAssertEqual(sut.lastUsed, .teal)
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
