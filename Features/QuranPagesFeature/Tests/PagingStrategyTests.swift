import QuranKit
import QuranPagesFeature
import XCTest

final class PagingStrategyTests: XCTestCase {
    func testSinglePagesShowThePageAlone() {
        let quran = Quran.hafsMadani1405

        XCTAssertEqual(visiblePages(.singlePage, containing: 4, in: quran), [4])
    }

    func testDoublePagesShowThePageSpread() {
        let quran = Quran.hafsMadani1405

        XCTAssertEqual(visiblePages(.doublePage, containing: 1, in: quran), [1, 2])
        XCTAssertEqual(visiblePages(.doublePage, containing: 2, in: quran), [1, 2])
        XCTAssertEqual(visiblePages(.doublePage, containing: 4, in: quran), [3, 4])
    }

    func testDoublePagesShowTheLastPageSpread() {
        let quran = Quran.hafsMadani1405

        XCTAssertEqual(visiblePages(.doublePage, containing: 604, in: quran), [603, 604])
    }

    func testIndoPakSpreadsPairPagesFromItsFirstPage() {
        let quran = Quran.hafsIndoPak
        let lastPage = quran.pages.last!.pageNumber

        XCTAssertEqual(quran.pages.first?.pageNumber, 2)
        XCTAssertEqual(visiblePages(.doublePage, containing: 2, in: quran), [2, 3])
        XCTAssertEqual(visiblePages(.doublePage, containing: 3, in: quran), [2, 3])
        XCTAssertEqual(visiblePages(.doublePage, containing: lastPage, in: quran), [lastPage - 1, lastPage])
    }

    // MARK: Private

    private func visiblePages(_ strategy: PagingStrategy, containing pageNumber: Int, in quran: Quran) -> [Int] {
        let page = Page(quran: quran, pageNumber: pageNumber)!
        return strategy.visiblePages(containing: page, in: quran.pages).map(\.pageNumber)
    }
}
