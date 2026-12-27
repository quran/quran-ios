import AppDependenciesFake
import QuranKit
import ReadingBookmarkMenuFeature
import XCTest
@testable import QuranViewFeature

@MainActor
final class ReaderReadingBookmarkPopoverTests: XCTestCase {
    // MARK: Internal

    func test_anOpenPopover_closesOnceOtherPagesShow() {
        var popover: ReadingBookmarkBarMenuViewController? = makePopover()
        let sut = ReaderReadingBookmarkPopover(popover, pages: [page(20)])

        XCTAssertFalse(sut.isStale(showing: [page(20)]))
        XCTAssertTrue(sut.isStale(showing: [page(21)]))
        XCTAssertTrue(sut.isStale(showing: [page(20), page(21)]))
        popover = nil
        XCTAssertFalse(sut.isStale(showing: [page(21)]), "A closed popover has nothing to close")
    }

    // MARK: Private

    private func makePopover() -> ReadingBookmarkBarMenuViewController {
        ReadingBookmarkMenuBuilder(container: AppDependenciesFake()).buildBar(
            page: page(20),
            pages: [page(20)],
            showsList: false,
            toggleLikely: { _, _ in true },
            listShown: {},
            add: { _, _ in },
            undoFailed: { _ in }
        )
    }

    private func page(_ number: Int) -> Page {
        Page(quran: .hafsMadani1405, pageNumber: number)!
    }
}
