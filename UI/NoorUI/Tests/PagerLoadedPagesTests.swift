import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class PagerLoadedPagesTests: PagerTestCase {
    // MARK: - Loaded pages

    func test_neighborsAreLoadedAtRest() throws {
        let fixture = try makeFixture(selection: 5)

        XCTAssertEqual(fixture.loadedPages, [4, 5, 6])
        XCTAssertEqual(fixture.model.appearedPages.sorted(), [4, 5, 6])
        XCTAssertEqual(Set(fixture.pager.children), Set(fixture.pager.pages.values))
        XCTAssertTrue(fixture.pager.children.allSatisfy { $0.view.window != nil })
    }

    func test_showingALoadedNeighborDoesNotAppearAgain() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.swipe(byPages: -1)

        XCTAssertEqual(fixture.model.appearedPages.filter { $0 == 6 }.count, 1)
        XCTAssertEqual(fixture.model.disappearedPages, [4])
    }

    func test_longSwipingWithoutSettlingKeepsFewPagesLoaded() throws {
        let fixture = try makeFixture(selection: 0)
        fixture.beginDrag()

        for _ in 0 ..< 40 {
            fixture.scroll(byPages: -0.45)
            XCTAssertLessThanOrEqual(fixture.pager.pages.count, 4)
            XCTAssertEqual(fixture.pager.children.count, fixture.pager.pages.count)
        }
        fixture.show(page: 18)
        fixture.endScrolling()
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 18)
        XCTAssertEqual(fixture.loadedPages, [17, 18, 19])
    }

    func test_chainedSwipesPreloadTheNextPage() throws {
        let fixture = try makeFixture(selection: 5)
        fixture.beginDrag()
        fixture.scroll(byPages: -0.6)
        fixture.phase = .decelerating
        XCTAssertEqual(fixture.loadedPages, [5, 6])

        // The next swipe begins before the pager settles.
        fixture.beginDrag()

        XCTAssertEqual(fixture.loadedPages, [5, 6, 7])
    }

    // Regression: UIKit keeps the last touched page's view, whose preferences pointed taps at the wrong page's verses.
    func test_unloadedPageStopsSettingPreferencesWhileItsViewIsAlive() throws {
        let fixture = try makeFixture(selection: 5)
        XCTAssertEqual(fixture.model.pagesSettingPreferences.sorted(), [4, 5, 6])
        let touchedView = fixture.pager.mostVisibleViewController?.view

        fixture.model.selection = TestPage(id: 15)
        fixture.settle()

        XCTAssertNotNil(touchedView)
        XCTAssertEqual(fixture.model.pagesSettingPreferences.sorted(), [14, 15, 16])
    }

    // MARK: - Changing the pages

    func test_changingThePagesKeepsThePageOnScreen() throws {
        let fixture = try makeFixture(selection: 5)
        let page = fixture.pager.mostVisibleViewController

        fixture.model.pages = [30, 31, 32, 5, 7].map { TestPage(id: $0) }
        fixture.settle()

        XCTAssertIdentical(fixture.pager.mostVisibleViewController, page)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(try fixture.pageMinX(5), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.loadedPages, [5, 7, 32])
        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    func test_removingThePageOnScreenShowsAndSelectsAnotherOne() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.model.pages = (0 ..< 3).map { TestPage(id: $0) }
        fixture.settle()

        XCTAssertEqual(fixture.visiblePage, 2)
        XCTAssertEqual(fixture.model.selection.id, 2)
        XCTAssertEqual(fixture.loadedPages, [1, 2])
    }

    func test_changedElementReloadsOnlyItsPage() throws {
        let fixture = try makeFixture(selection: 5)
        let oldPages = fixture.pager.pages

        for page in [5, 6, 12] {
            fixture.model.pages[page].title = "New"
        }
        fixture.settle()

        XCTAssertEqual(fixture.loadedPages, [4, 5, 6])
        XCTAssertIdentical(fixture.pager.pages[4], oldPages[4])
        XCTAssertNotIdentical(fixture.pager.pages[5], oldPages[5])
        XCTAssertNotIdentical(fixture.pager.pages[6], oldPages[6])
        XCTAssertEqual(fixture.model.appearedTitles.filter { $0 == "New" }.count, 2)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(try fixture.pageMinX(5), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.pager.children.count, 3)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    func test_changingThePagesDuringADragKeepsTheNearestPage() throws {
        for (amount, page) in [(-0.3, 5), (-0.7, 6)] {
            let fixture = try makeFixture(selection: 5)
            fixture.beginDrag()
            fixture.scroll(byPages: amount)

            fixture.model.pages = [30, 31, 5, 6, 7].map { TestPage(id: $0) }
            fixture.settle()
            fixture.endScrolling()
            fixture.settle()

            XCTAssertEqual(fixture.visiblePage, page)
            XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)
            XCTAssertEqual(fixture.model.selection.id, page)
            fixture.close()
        }
    }

    func test_changingThePagesDuringASlideShowsItsDestination() throws {
        for destination in [6, 15] {
            let fixture = try makeFixture(selection: 5, animated: true)
            fixture.model.selection = TestPage(id: destination)
            fixture.settle()
            fixture.advanceAnimation(to: 0.3)

            fixture.model.pages = [5, 30, destination, 31].map { TestPage(id: $0) }
            fixture.settle()

            // UIKit may animate to the offset it's already at after the content size changes, but nothing else.
            let offset = fixture.pager.collectionView.contentOffset
            XCTAssertEqual(SimulatedCollectionView.animation?.end ?? offset, offset)
            XCTAssertEqual(fixture.visiblePage, destination)
            XCTAssertEqual(try fixture.pageMinX(destination), 0, accuracy: 0.5)
            XCTAssertEqual(fixture.model.selection.id, destination)
            XCTAssertEqual(fixture.loadedPages, [30, 31, destination].sorted())
            XCTAssertTrue(fixture.pager.collectionView.isScrollEnabled)
            fixture.close()
        }
    }

    func test_removingTheDestinationDuringASlideSelectsThePageOnScreen() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.model.selection = TestPage(id: 15)
        fixture.settle()
        fixture.advanceAnimation(to: 0.3)

        fixture.model.pages = (0 ..< 10).map { TestPage(id: $0) }
        fixture.settle()

        let visiblePage = try XCTUnwrap(fixture.visiblePage)
        XCTAssertEqual(try fixture.pageMinX(visiblePage), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, visiblePage)
    }

    // MARK: - Few pages

    func test_pagerWithoutPagesShowsTheSelectionOncePagesArrive() throws {
        let fixture = try makeFixture(selection: 2, pageCount: 0)
        XCTAssertEqual(fixture.loadedPages, [])
        XCTAssertNil(fixture.pager.mostVisibleViewController)
        XCTAssertFalse(fixture.pager.collectionView.accessibilityScroll(.left))
        fixture.resize(to: CGSize(width: 844, height: 390))
        XCTAssertEqual(fixture.model.visiblePageChanges, 0)

        fixture.model.pages = (0 ..< 5).map { TestPage(id: $0) }
        fixture.settle()

        XCTAssertEqual(fixture.visiblePage, 2)
        XCTAssertEqual(fixture.loadedPages, [1, 2, 3])
        XCTAssertEqual(try fixture.pageMinX(2), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    func test_removingAllPagesKeepsThePageOnScreen() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.model.pages = []
        fixture.settle()
        fixture.swipe(byPages: -0.2)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(fixture.model.selection.id, 5)

        fixture.model.pages = [5, 6].map { TestPage(id: $0) }
        fixture.settle()
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(fixture.loadedPages, [5, 6])
    }

    func test_singlePageStaysOnScreen() throws {
        let fixture = try makeFixture(selection: 0, pageCount: 1)
        XCTAssertEqual(fixture.loadedPages, [0])
        XCTAssertEqual(try fixture.pageMinX(0), 0, accuracy: 0.5)

        fixture.swipe(byPages: -1)
        fixture.swipe(byPages: 1)

        XCTAssertFalse(fixture.pager.collectionView.accessibilityScroll(.left))
        XCTAssertFalse(fixture.pager.collectionView.accessibilityScroll(.right))
        XCTAssertEqual(try fixture.pageMinX(0), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, 0)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    // MARK: - Layout

    func test_layoutHandlesInfiniteAndNullRects() throws {
        let fixture = try makeFixture(selection: 5)
        let layout = fixture.pager.collectionView.collectionViewLayout
        func itemCount(in rect: CGRect) -> Int? {
            layout.layoutAttributesForElements(in: rect)?.count
        }

        XCTAssertEqual(itemCount(in: .infinite), 20)
        XCTAssertEqual(itemCount(in: .null), 0)
        XCTAssertEqual(itemCount(in: CGRect(x: -5000, y: 0, width: 100, height: 100)), 0)
        XCTAssertEqual(itemCount(in: CGRect(x: 0, y: 0, width: fixture.slotWidth * 2, height: 100)), 2)
    }
}
