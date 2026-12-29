import UIKit
import XCTest
@testable import NoorUI

@MainActor
final class PagerSwipeTests: PagerTestCase {
    // MARK: - Swipes

    func test_mostVisibleViewControllerFollowsTheSwipe() throws {
        let fixture = try makeFixture(selection: 5)
        fixture.beginDrag()

        fixture.scroll(byPages: -0.4)
        XCTAssertEqual(fixture.visiblePage, 5)

        fixture.scroll(byPages: -0.2)
        XCTAssertEqual(fixture.visiblePage, 6)
    }

    func test_swipeSelectsThePageItSettlesOn() throws {
        let fixture = try makeFixture(selection: 5)

        fixture.swipe(byPages: -1)

        XCTAssertEqual(fixture.model.selection.id, 6)
        XCTAssertEqual(fixture.visiblePage, 6)
        XCTAssertEqual(fixture.model.visiblePageChanges, 2)
    }

    func test_selectionChangesDuringASwipeAreDroppedAndNotReplayed() throws {
        for phase in [ScrollPhase.touching, .dragging, .decelerating] {
            let fixture = try makeFixture(selection: 5)
            fixture.beginDrag()
            fixture.phase = phase
            fixture.scroll(byPages: -0.6)

            fixture.model.selection = TestPage(id: 12)
            fixture.settle()
            XCTAssertEqual(try fixture.pageMinX(6), -0.4 * fixture.slotWidth, accuracy: 0.5, "The pages don't move")

            fixture.scroll(byPages: -0.4)
            fixture.endScrolling()
            fixture.settle()
            XCTAssertEqual(fixture.visiblePage, 6)
            XCTAssertEqual(fixture.model.selection.id, 6)

            // Later updates don't bring the dropped page back.
            fixture.model.objectWillChange.send()
            fixture.settle()
            XCTAssertEqual(fixture.visiblePage, 6)
            XCTAssertEqual(fixture.model.selection.id, 6)
            fixture.close()
        }
    }

    func test_droppedSelectionReturnsToThePageOnScreenWhenTheSwipeDoesNotChangeIt() throws {
        let fixture = try makeFixture(selection: 5)
        fixture.beginDrag()
        fixture.scroll(byPages: -0.3)
        fixture.model.selection = TestPage(id: 12)
        fixture.settle()

        fixture.scroll(byPages: 0.3)
        fixture.endScrolling()
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.visiblePage, 5)
        XCTAssertEqual(fixture.model.visiblePageChanges, 1)
    }

    func test_selectionChangeWhileAFingerHoldsThePagerBetweenPagesIsDropped() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.beginDrag()
        fixture.scroll(byPages: -0.6)
        fixture.phase = .decelerating
        // A new touch stops the deceleration.
        fixture.touch()

        fixture.model.selection = TestPage(id: 12)
        fixture.settle()
        XCTAssertEqual(try fixture.pageMinX(6), -0.4 * fixture.slotWidth, accuracy: 0.5, "The pages don't move")

        fixture.liftTouch()
        fixture.settle()
        fixture.advanceAnimation()
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 6)
        XCTAssertEqual(fixture.visiblePage, 6)
        XCTAssertEqual(try fixture.pageMinX(6), 0, accuracy: 0.5)
    }

    func test_showsProgrammaticPageAfterDragEndsWithoutDeceleration() throws {
        let fixture = try makeFixture(selection: 1)
        fixture.beginDrag()
        fixture.scroll(byPages: -0.1)
        fixture.scroll(byPages: 0.1)
        fixture.phase = .idle
        fixture.pager.scrollViewDidEndDragging(fixture.pager.collectionView, willDecelerate: false)
        fixture.settle()

        fixture.model.selection = TestPage(id: 2)
        fixture.settle()

        XCTAssertEqual(fixture.visiblePage, 2)
        XCTAssertEqual(fixture.model.visiblePageChanges, 2)
    }

    func test_snapsToTheNearestPageWhenATouchLeavesThePagerBetweenPages() throws {
        let fixture = try makeFixture(selection: 5)
        fixture.beginDrag()
        fixture.scroll(byPages: -0.7)

        fixture.phase = .idle
        fixture.pager.collectionView.touchObserver.onTouchesEnded?()
        fixture.settle()
        fixture.advanceAnimation()
        fixture.settle()

        XCTAssertEqual(try fixture.pageMinX(6), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.visiblePage, 6)
        XCTAssertEqual(fixture.model.selection.id, 6)
    }

    func test_snapsToTheNearestPageWhenThePagerLeavesTheScreenBetweenPages() throws {
        let fixture = try makeFixture(selection: 5)
        fixture.beginDrag()
        fixture.phase = .decelerating
        fixture.scroll(byPages: -0.7)

        fixture.pager.viewDidDisappear(false)
        fixture.settle()

        XCTAssertEqual(try fixture.pageMinX(6), 0, accuracy: 0.5)
        XCTAssertEqual(fixture.model.selection.id, 6)
    }

    // MARK: - Resting finger

    func test_selectionChangeUnderARestingFingerShowsTheSelectedPage() throws {
        for page in [6, 15] {
            let fixture = try makeFixture(selection: 5, animated: true)
            fixture.touch()

            fixture.model.selection = TestPage(id: page)
            fixture.settle()
            fixture.advanceAnimation()
            fixture.settle()
            XCTAssertEqual(fixture.visiblePage, page)
            XCTAssertEqual(fixture.model.visiblePageChanges, 2, "Reports without waiting for the finger")

            fixture.liftTouch()
            fixture.settle()
            XCTAssertEqual(fixture.visiblePage, page)
            XCTAssertEqual(fixture.model.selection.id, page)
            XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)
            fixture.close()
        }
    }

    func test_liftingARestingFingerDuringASlideStillEndsOnTheSelectedPage() throws {
        for page in [6, 15] {
            let fixture = try makeFixture(selection: 5, animated: true)
            fixture.touch()
            fixture.model.selection = TestPage(id: page)
            fixture.settle()
            fixture.advanceAnimation(to: 0.4)

            fixture.liftTouch()
            fixture.settle()
            fixture.advanceAnimation()
            fixture.settle()

            XCTAssertEqual(fixture.visiblePage, page)
            XCTAssertEqual(fixture.model.selection.id, page)
            XCTAssertEqual(try fixture.pageMinX(page), 0, accuracy: 0.5)
            fixture.close()
        }
    }

    func test_restingFingerThatStartsToDragDuringASlideTakesOver() throws {
        let fixture = try makeFixture(selection: 5, animated: true)
        fixture.touch()
        fixture.model.selection = TestPage(id: 6)
        fixture.settle()
        fixture.advanceAnimation(to: 0.3)

        fixture.beginDrag()
        XCTAssertNil(SimulatedCollectionView.animation, "The slide stops under the finger")
        XCTAssertEqual(try fixture.pageMinX(5), 0.3 * fixture.slotWidth, accuracy: 0.5)
        fixture.show(page: 5)
        fixture.liftTouch()
        fixture.endScrolling()
        fixture.settle()

        XCTAssertEqual(fixture.model.selection.id, 5)
        XCTAssertEqual(fixture.visiblePage, 5)
    }
}
