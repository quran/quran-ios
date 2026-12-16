#if QURAN_SYNC
import AppDependenciesFake
import QuranKit
import ReadingBookmarkMenuFeature
import XCTest
@testable import QuranViewFeature

/// The reader bar's popover closes once the pages it acts on no longer show, like when audio turns the page.
@MainActor
final class ReaderReadingBookmarkPopoverTests: XCTestCase {
    // MARK: Internal

    func test_samePages_keepThePopover() {
        let popover = makePopover()
        let sut = ReaderReadingBookmarkPopover(popover, pages: [page(20), page(21)])

        XCTAssertFalse(sut.isStale(showing: [page(20), page(21)]))
    }

    func test_otherPages_closeThePopover() {
        let popover = makePopover()
        let sut = ReaderReadingBookmarkPopover(popover, pages: [page(20)])

        XCTAssertTrue(sut.isStale(showing: [page(21)]))
        XCTAssertTrue(sut.isStale(showing: [page(20), page(21)]))
    }

    func test_aClosedPopover_hasNothingToClose() {
        var popover: ReadingBookmarkBarMenuViewController? = makePopover()
        let sut = ReaderReadingBookmarkPopover(popover, pages: [page(20)])
        popover = nil

        XCTAssertFalse(sut.isStale(showing: [page(21)]))
        XCTAssertFalse(ReaderReadingBookmarkPopover().isStale(showing: [page(21)]))
    }

    // MARK: Private

    private func makePopover() -> ReadingBookmarkBarMenuViewController {
        ReadingBookmarkMenuBuilder(container: AppDependenciesFake()).buildBar(
            page: page(20),
            pages: [page(20)],
            showsList: false,
            toggleLikely: { _, _ in true },
            listShown: {}
        )
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
#endif
