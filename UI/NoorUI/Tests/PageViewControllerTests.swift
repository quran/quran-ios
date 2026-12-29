import SwiftUI
import UIx
import XCTest
@testable import NoorUI

@MainActor
final class PageViewControllerTests: PagerTestCase {
    // MARK: - Visible page callback

    func test_notifiesWhenInitialAndProgrammaticPagesBecomeVisible() throws {
        let fixture = try makeFixture(selection: 1)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)

        fixture.model.selection = TestPage(id: 2)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1, "Reports later, not during the change")
        fixture.settle()

        XCTAssertEqual(fixture.model.visiblePageChanges, 2)
        XCTAssertEqual(fixture.visiblePage, 2)
    }

    func test_selectingTheVisiblePageDoesNothing() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.model.selection = TestPage(id: 5)
        fixture.settle()

        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
        XCTAssertEqual(fixture.visiblePage, 5)
    }

    // MARK: - Page order

    func test_rightToLeftOrderPutsTheNextPageOnTheLeft() throws {
        for deviceDirection in [UITraitEnvironmentLayoutDirection.leftToRight, .rightToLeft] {
            let fixture = try makeFixture(selection: 5, deviceDirection: deviceDirection)

            fixture.scroll(byPages: -0.4)

            XCTAssertEqual(try fixture.pageMinX(5), 0.4 * fixture.slotWidth, accuracy: 0.5)
            XCTAssertEqual(try fixture.pageMinX(6), -0.6 * fixture.slotWidth, accuracy: 0.5)
            fixture.close()
        }
    }

    func test_leftToRightOrderPutsTheNextPageOnTheRight() throws {
        let fixture = try makeFixture(selection: 5, pageDirection: .leftToRight)

        fixture.scroll(byPages: 0.4)

        XCTAssertEqual(try fixture.pageMinX(5), -0.4 * fixture.slotWidth, accuracy: 0.5)
        XCTAssertEqual(try fixture.pageMinX(6), 0.6 * fixture.slotWidth, accuracy: 0.5)
    }

    func test_firstAndLastPagesAreReachable() throws {
        let fixture = try makeFixture(selection: 0)
        XCTAssertEqual(try fixture.pageMinX(0), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.loadedPages, [0, 1])

        fixture.model.selection = TestPage(id: 19)
        fixture.settle()

        XCTAssertEqual(try fixture.pageMinX(19), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.loadedPages, [18, 19])
    }

    func test_pagesFillThePagerAndSpacingShowsOnlyBetweenThem() throws {
        let fixture = try makeFixture(selection: 5)
        let page = try XCTUnwrap(fixture.pager.mostVisibleViewController?.view)
        XCTAssertEqual(page.convert(page.bounds, to: nil), fixture.window.bounds)

        fixture.scroll(byPages: -0.5)

        let gap = try fixture.pageMinX(5) - fixture.pageMinX(6) - fixture.window.bounds.width
        XCTAssertEqual(gap, PagerFixture.spacing, accuracy: 0.5)
    }

    // MARK: - Programmatic changes

    func test_animatedChangesEndOnTheSelectedPage() throws {
        let fixture = try makeFixture(selection: 5, animated: true)

        for page in [6, 5, 15, 0] {
            let changes = fixture.model.visiblePageChanges
            fixture.model.selection = TestPage(id: page)
            fixture.settle()
            fixture.advanceAnimation(to: 0.5)
            fixture.settle()
            XCTAssertEqual(fixture.model.visiblePageChanges, changes, "Reports once the slide ends")

            fixture.advanceAnimation()
            fixture.settle()

            XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)
            XCTAssertEqual(fixture.visiblePage, page)
            XCTAssertEqual(fixture.model.selection.id, page)
            XCTAssertEqual(fixture.model.visiblePageChanges, changes + 1)
        }
    }

    func test_farChangeSlidesOverASinglePage() throws {
        for (page, side) in [(15, -1.0), (0, 1.0)] {
            let fixture = try makeFixture(selection: 5, animated: true)

            fixture.model.selection = TestPage(id: page)
            fixture.settle()
            fixture.advanceAnimation(to: 0.25)

            // The selected page starts right beside the visible one, and the pages between them never load.
            XCTAssertEqual(try fixture.pageMinX(5), -side * 0.25 * fixture.slotWidth, accuracy: 0.5)
            XCTAssertEqual(try fixture.pageMinX(page), side * 0.75 * fixture.slotWidth, accuracy: 0.5)
            XCTAssertEqual(fixture.loadedPages, [4, 5, 6, page].sorted())
            fixture.close()
        }
    }

    // Regression: replacing a running slide called its end delegate method, which restarted the slide forever.
    func test_overlappingAnimatedChangesEndOnTheLastSelection() throws {
        let fixture = try makeFixture(selection: 5, animated: true)

        for page in [6, 15, 0, 1, 2] {
            fixture.model.selection = TestPage(id: page)
            fixture.settle()
            fixture.advanceAnimation(to: 0.4)
            XCTAssertLessThanOrEqual(fixture.pager.pages.count, 4)
        }
        XCTAssertEqual(SimulatedCollectionView.startedAnimations, 5)
        fixture.advanceAnimation()
        fixture.settle()

        XCTAssertEqual(try fixture.pageMinX(2), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.visiblePage, 2)
        XCTAssertEqual(fixture.loadedPages, [1, 2, 3])
        XCTAssertEqual(fixture.model.selection.id, 2)
        XCTAssertTrue(fixture.pager.collectionView.isScrollEnabled)
    }

    // Regression: the slide went on after the selection returned, then replaced the selection with its page.
    func test_returningToThePageBeforeTheSlideMovesStopsTheSlide() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.model.selection = TestPage(id: 6)
        fixture.settle()
        XCTAssertNotNil(SimulatedCollectionView.animation)

        fixture.model.selection = TestPage(id: 5)
        fixture.settle()

        XCTAssertNil(SimulatedCollectionView.animation)
        XCTAssertEqual(try fixture.pageMinX(5), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    // Regression: the second change moved the pages back before sliding to its page.
    func test_quickChangesToNextPagesSlideOnFromTheCurrentOffset() throws {
        for side in [1, -1] {
            let fixture = try makeFixture(selection: 10, animated: true)
            fixture.model.selection = TestPage(id: 10 + side)
            fixture.settle()
            fixture.advanceAnimation(to: 0.3)
            let offset = try fixture.pageMinX(10)
            XCTAssertEqual(offset, CGFloat(side) * 0.3 * fixture.slotWidth, accuracy: 0.5)

            for page in [10 + 2 * side, 10 + 3 * side] {
                fixture.model.selection = TestPage(id: page)
                fixture.settle()
                XCTAssertEqual(try fixture.pageMinX(10), offset, accuracy: 0.5, "The pages don't jump")
            }

            // It passes over the pages between.
            for page in [10 + side, 10 + 2 * side, 10 + 3 * side] {
                fixture.show(page: page)
                XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)
                XCTAssertLessThanOrEqual(fixture.pager.pages.count, 4)
            }
            fixture.close()
        }
    }

    func test_quickChangesToNextPagesEndOnTheLastOne() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        for page in [6, 7, 8] {
            fixture.model.selection = TestPage(id: page)
            fixture.settle()
            fixture.advanceAnimation(to: 0.1)
        }
        fixture.advanceAnimation()
        fixture.settle()

        XCTAssertEqual(try fixture.pageMinX(8), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, 8)
        XCTAssertEqual(fixture.loadedPages, [7, 8, 9])
        XCTAssertEqual(fixture.model.visiblePageChanges, 2)
    }

    func test_touchDuringAnAnimatedChangeWinsOverTheSelection() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.model.selection = TestPage(id: 6)
        fixture.settle()
        fixture.advanceAnimation(to: 0.3)

        fixture.phase = .touching
        fixture.interruptAnimation()
        fixture.phase = .decelerating
        fixture.show(page: 5)
        fixture.endScrolling()
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    // MARK: - Unknown selection

    func test_unknownSelectionReturnsToThePageOnScreen() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.model.selection = TestPage(id: 99)
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)

        fixture.model.selection = TestPage(id: 6)
        fixture.settle()
        XCTAssertEqual(fixture.visiblePage, 6)
    }

    func test_unknownSelectionDuringAnAnimatedChangeReturnsToTheDestination() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.model.selection = TestPage(id: 6)
        fixture.settle()
        fixture.advanceAnimation(to: 0.3)

        fixture.model.selection = TestPage(id: 99)
        fixture.settle()
        fixture.advanceAnimation()
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 6)
        XCTAssertEqual(fixture.visiblePage, 6)
    }

    func test_unknownSelectionThatNeverChangesIsReportedOncePerUpdate() throws {
        let fixture = try makeFixture(selection: 5)
        let pager = fixture.pager
        var reports: [Int] = []
        pager.onSelectionOutdated = { reports.append($0) }

        for count in 1 ... 3 {
            pager.update(pageIDs: Array(0 ..< 20), selection: 99, isRightToLeft: true, animated: false) { _ in
                XCTFail("The loaded pages stay")
                return UIViewController()
            }
            fixture.settle()
            XCTAssertEqual(reports, Array(repeating: 5, count: count))
        }
    }

    // MARK: - Resizing

    func test_resizingKeepsThePage() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.resize(to: CGSize(width: 844, height: 390))

        let page = try XCTUnwrap(fixture.pager.mostVisibleViewController?.view)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(page.convert(page.bounds, to: nil), CGRect(x: 0, y: 0, width: 844, height: 390))
        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)

        fixture.resize(to: CGSize(width: 390, height: 844))

        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(try fixture.pageMinX(5), 0, accuracy: 0.5)
    }

    func test_resizingDuringAnAnimatedChangeEndsOnTheSelectedPage() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.model.selection = TestPage(id: 15)
        fixture.settle()
        fixture.advanceAnimation(to: 0.3)

        fixture.resize(to: CGSize(width: 844, height: 390))

        XCTAssertEqual(fixture.visiblePage, 15)
        XCTAssertEqual(try fixture.pageMinX(15), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, 15)
    }

    // MARK: - Accessibility

    func test_onlyThePageOnScreenIsAccessible() throws {
        let fixture = try makeFixture(selection: 5)
        XCTAssertEqual(fixture.accessiblePages, [5])

        fixture.swipe(byPages: -1)

        XCTAssertEqual(fixture.accessiblePages, [6])
    }

    func test_accessibilityScrollMovesBySinglePages() throws {
        let fixture = try makeFixture(selection: 1, animated: true)
        let collectionView = fixture.pager.collectionView

        XCTAssertTrue(collectionView.accessibilityScroll(.left))
        fixture.settle()
        XCTAssertEqual(fixture.model.selection.id, 2)
        XCTAssertEqual(fixture.visiblePage, 2)

        XCTAssertTrue(collectionView.accessibilityScroll(.right))
        XCTAssertTrue(collectionView.accessibilityScroll(.right))
        fixture.settle()
        XCTAssertEqual(fixture.model.selection.id, 0)

        XCTAssertFalse(collectionView.accessibilityScroll(.right), "There's no page before the first one")
        XCTAssertFalse(collectionView.accessibilityScroll(.down))
    }

    func test_accessibilityScrollBackToThePageStopsASlideThatJustStarted() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.model.selection = TestPage(id: 6)
        fixture.settle()

        XCTAssertTrue(fixture.pager.collectionView.accessibilityScroll(.right))
        fixture.settle()

        XCTAssertNil(SimulatedCollectionView.animation)
        XCTAssertEqual(try fixture.pageMinX(5), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, 5)
    }

    func test_keyboardDoesNotScrollThePager() throws {
        guard #available(iOS 17.0, *) else {
            throw XCTSkip("Keyboard scrolling can be turned off since iOS 17")
        }
        let fixture = try makeFixture(selection: 5)

        XCTAssertFalse(fixture.pager.collectionView.allowsKeyboardScrolling)
    }

    func test_resizingWhileTheUserMovesThePagesShowsTheNearestPage() throws {
        for phase in [ScrollPhase.dragging, .decelerating] {
            for (amount, page) in [(-0.3, 5), (-0.7, 6)] {
                let fixture = try makeFixture(selection: 5)
                fixture.beginDrag()
                fixture.scroll(byPages: amount)
                fixture.phase = phase

                fixture.resize(to: CGSize(width: 844, height: 390))
                XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)

                fixture.endScrolling()
                fixture.settle()
                XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)
                XCTAssertEqual(fixture.visiblePage, page)
                XCTAssertEqual(fixture.model.selection.id, page)
                XCTAssertEqual(fixture.loadedPages, [page - 1, page, page + 1])
                fixture.close()
            }
        }
    }

    // MARK: - Removing the pager

    func test_removedPagerAndItsPagesDeallocate() throws {
        weak var pager: PagingViewController?
        var pages: [() -> UIViewController?] = []
        var window: UIWindow?
        try autoreleasepool {
            let fixture = try makeFixture(selection: 5, animated: true)
            fixture.swipe(byPages: -1)
            fixture.model.selection = TestPage(id: 15)
            fixture.settle()
            fixture.advanceAnimation(to: 0.3)
            pager = fixture.pager
            pages = fixture.pager.pages.values.map { page in { [weak page] in page } }
            window = fixture.window
            fixture.removePager()
            fixture.settle()
            SimulatedCollectionView.animation = nil
            self.fixture = nil
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.1))

        XCTAssertNotNil(window)
        XCTAssertNil(pager)
        XCTAssertEqual(pages.count, 4)
        XCTAssertTrue(pages.allSatisfy { $0() == nil })
        window?.isHidden = true
    }

    // Regression: a pager replaced after a rotation wrote its page to the selection of the pager that replaced it.
    func test_removedPagerLeavesTheSelectionAlone() throws {
        let fixture = try makeFixture(selection: 5)
        fixture.beginDrag()
        fixture.scroll(byPages: -0.7)
        // Queues a report.
        fixture.pager.viewDidDisappear(false)
        XCTAssertEqual(fixture.visiblePage, 6)

        fixture.removePager()
        XCTAssertNil(fixture.pager.onSelectionOutdated)
        XCTAssertNil(fixture.pager.onVisiblePageChanged)
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }
}
